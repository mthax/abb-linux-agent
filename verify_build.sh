#!/bin/bash
# verify_build.sh - prüft ein gebautes install.run gegen diesen Checkout
#
# Aufruf:
#   ./verify_build.sh [install.run] [Original-install.run von Synology]
#
# Ohne Angabe wird install.run neben diesem Skript geprüft. Mit dem Original als zweitem Argument belegt das Skript
# zusätzlich, dass sich der Installer nur an den vorgesehenen Stellen vom Original unterscheidet. Beide Argumente
# dürfen auch schon ausgepackte Verzeichnisse sein.
#
# Das Skript liest nur und packt in ein temporäres Verzeichnis aus; es installiert nichts und braucht kein root.
# Voraussetzungen: dpkg-deb, tar, gzip (Linux). Ende mit 0, wenn alle Prüfungen bestanden sind, sonst mit 1.
#
# Die erwarteten Versionen liest das Skript aus build-tools/build.sh, damit sie hier nicht veralten.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PATCHES_DIR="$SCRIPT_DIR/build-tools/patches"
BUILD_SH="$SCRIPT_DIR/build-tools/build.sh"
RUNFILE="${1:-$SCRIPT_DIR/install.run}"
ORIGINAL="${2:-}"

# Dateien, die build.sh aus build-tools/patches/synosnap/ ins Modulpaket kopiert. Muss zur Liste in build.sh passen;
# weicht sie ab, fällt das unten auf (Datei ungleich Checkout oder unerwartete Abweichung vom Original).
SYNOSNAP_FILES="genconfig.sh includes.h main.c extract_mount_params.c extract_mount_params.h elastio-snap.h nl_debug.c nl_debug.h Makefile configure-tests/config-tests configure-tests/symbol-tests"

FAILED=0
ok()   { echo "[ OK ] $*"; }
bad()  { echo "[FAIL] $*"; FAILED=$((FAILED + 1)); }
info() { echo "[INFO] $*"; }
die()  { echo "[FAIL] $*" >&2; exit 1; }

# check "<Beschreibung>" <Befehl...>: besteht, wenn der Befehl mit 0 endet
check() {
    local text="$1"
    shift
    if "$@" >/dev/null 2>&1; then ok "$text"; else bad "$text"; fi
}

read_var() { # Wert von NAME="..." aus build.sh
    sed -n "s/^$1=\"\(.*\)\"\$/\1/p" "$BUILD_SH" | head -1
}

command -v dpkg-deb >/dev/null || die "dpkg-deb fehlt; das Skript läuft nur unter Linux mit dpkg"
[ -f "$BUILD_SH" ] || die "build-tools/build.sh nicht gefunden; das Skript muss im Checkout liegen"

AGENT_VERSION=$(read_var AGENT_VERSION)
SYNOSNAP_VERSION=$(read_var SYNOSNAP_VERSION)
ORIG_SYNOSNAP_VERSION=$(read_var ORIG_SYNOSNAP_VERSION)
[ -n "$AGENT_VERSION" ] && [ -n "$SYNOSNAP_VERSION" ] && [ -n "$ORIG_SYNOSNAP_VERSION" ] \
    || die "Versionen in build.sh nicht gefunden"

WORKDIR=$(mktemp -d "${TEMP_DIR:-/tmp}/abb-verify.XXXXXX")
trap 'rm -rf "$WORKDIR"' EXIT

# Packt ein install.run nach $2 aus oder nimmt ein Verzeichnis, wie es ist. Ergebnis in UNPACKED.
# Zwei Formate wie in build.sh: Marke __ARCHIVE_BELOW__ (eigener Build ohne makeself) oder makeself (Synology).
unpack() {
    local input="$1" target="$2" skip end offset
    if [ -d "$input" ]; then
        [ -f "$input/install.sh" ] || die "$input: kein ausgepackter Installer (install.sh fehlt)"
        UNPACKED="$input"
        return
    fi
    [ -f "$input" ] || die "$input nicht gefunden"
    mkdir -p "$target"
    skip=$(awk '/^__ARCHIVE_BELOW__$/{print NR+1; exit}' "$input")
    if [ -n "$skip" ]; then
        tail -n+"$skip" "$input" | tar xzf - -C "$target"
    else
        end=$(grep -a -n 'eval $finish; exit $res' "$input" | head -1 | cut -d: -f1)
        [ -n "$end" ] || die "$input: Format nicht erkannt (weder __ARCHIVE_BELOW__ noch makeself)"
        offset=$(head -n "$end" "$input" | wc -c | tr -d ' ')
        dd if="$input" bs="$offset" skip=1 2>/dev/null | gzip -cd | tar xf - -C "$target"
    fi
    [ -f "$target/install.sh" ] || die "$input: Auspacken gescheitert, install.sh fehlt"
    UNPACKED="$target"
}

# Rechte und Besitzer aller Einträge eines Pakets, ohne Datum und Größe: "<Rechte> <Besitzer> <Pfad>"
deb_modes() {
    dpkg-deb -c "$1" | awk '{ $3 = ""; $4 = ""; $5 = ""; print }' | sed 's/  */ /g' | sort
}

echo "=== Installer auspacken ==="
unpack "$RUNFILE" "$WORKDIR/built"
BUILT="$UNPACKED"
info "geprüft wird: $RUNFILE"
info "erwartet: Agent $AGENT_VERSION, synosnap $SYNOSNAP_VERSION"

AGENT_DEB="$BUILT/Synology Active Backup for Business Agent-${AGENT_VERSION}.deb"
SNAP_DEB="$BUILT/synosnap-${SYNOSNAP_VERSION}.deb"

echo ""
echo "=== Inhalt des Installers ==="
EXPECTED_LIST=$(printf '%s\n' "$(basename "$AGENT_DEB")" agent_driver_info.sh dkms_common.postinst install.sh \
    kernel_packages.sh "$(basename "$SNAP_DEB")" variables.sh | LC_ALL=C sort)
ACTUAL_LIST=$(cd "$BUILT" && find . -mindepth 1 | sed 's|^\./||' | LC_ALL=C sort)
if [ "$EXPECTED_LIST" = "$ACTUAL_LIST" ]; then
    ok "genau die sieben erwarteten Dateien"
else
    bad "Dateiliste weicht ab:"
    diff <(echo "$EXPECTED_LIST") <(echo "$ACTUAL_LIST") | sed 's/^/       /' || true
fi
[ -f "$AGENT_DEB" ] && [ -f "$SNAP_DEB" ] || die "Pakete mit den erwarteten Versionen fehlen, weitere Prüfungen nicht möglich"

for f in variables.sh kernel_packages.sh agent_driver_info.sh; do
    check "$f gleich dem Checkout" cmp -s "$PATCHES_DIR/$f" "$BUILT/$f"
done
check "variables.sh nennt synosnap $SYNOSNAP_VERSION" grep -qxF "DATTOBD_VERSION=\"$SYNOSNAP_VERSION\"" "$BUILT/variables.sh"
check "variables.sh nennt das Agentenpaket $AGENT_VERSION" \
    grep -qxF "AGENT_PACKAGE=\"$(basename "$AGENT_DEB")\"" "$BUILT/variables.sh"

echo ""
echo "=== install.sh ==="
check "bindet kernel_packages.sh genau einmal ein" \
    test "$(grep -cxF '. ./kernel_packages.sh' "$BUILT/install.sh")" = 1
check "bindet agent_driver_info.sh genau einmal ein" \
    test "$(grep -cxF '. ./agent_driver_info.sh' "$BUILT/install.sh")" = 1
check "feste Paketliste mit linux-headers ist ersetzt" \
    test "$(grep -c '^packages=(linux-headers-' "$BUILT/install.sh")" = 0
check "Syntax von install.sh, kernel_packages.sh und agent_driver_info.sh" \
    bash -c 'for f in "$@"; do bash -n "$f" || exit 1; done' _ \
    "$BUILT/install.sh" "$BUILT/kernel_packages.sh" "$BUILT/agent_driver_info.sh"

echo ""
echo "=== Modulpaket synosnap ==="
SNAP_DIR="$WORKDIR/snap"
dpkg-deb -R "$SNAP_DEB" "$SNAP_DIR"
SNAP_SRC="$SNAP_DIR/usr/src/synosnap-${SYNOSNAP_VERSION}"
check "Paketname synosnap" test "$(dpkg-deb -f "$SNAP_DEB" Package)" = synosnap
check "Paketversion $SYNOSNAP_VERSION" test "$(dpkg-deb -f "$SNAP_DEB" Version)" = "$SYNOSNAP_VERSION"
check "genau ein Quellverzeichnis usr/src/synosnap-$SYNOSNAP_VERSION" \
    test "$(cd "$SNAP_DIR/usr/src" && ls)" = "synosnap-$SYNOSNAP_VERSION"
[ -d "$SNAP_SRC" ] || die "Quellverzeichnis des Moduls fehlt, weitere Prüfungen nicht möglich"
check "dkms.conf nennt $SYNOSNAP_VERSION" grep -qxF "PACKAGE_VERSION=\"$SYNOSNAP_VERSION\"" "$SNAP_SRC/dkms.conf"
check "dkms.conf behält AUTOINSTALL=\"yes\"" grep -qxF 'AUTOINSTALL="yes"' "$SNAP_SRC/dkms.conf"
check "elastio-snap.h nennt $SYNOSNAP_VERSION (zeigt modinfo)" \
    grep -qF "#define ELASTIO_SNAP_VERSION \"$SYNOSNAP_VERSION\"" "$SNAP_SRC/elastio-snap.h"
check "postinst entfernt AUTOINSTALL nicht mehr" \
    test "$(grep -c "^[^#]*sed -i '/AUTOINSTALL=\"yes\"/d'" "$SNAP_DIR/DEBIAN/postinst")" = 0

SRC_DIFF=0
for f in $SYNOSNAP_FILES; do
    cmp -s "$PATCHES_DIR/synosnap/$f" "$SNAP_SRC/$f" || { bad "Modulquelle $f weicht vom Checkout ab"; SRC_DIFF=1; }
done
for f in "$PATCHES_DIR/synosnap/configure-tests/feature-tests/"*; do
    cmp -s "$f" "$SNAP_SRC/configure-tests/feature-tests/$(basename "$f")" \
        || { bad "Feature-Test $(basename "$f") weicht vom Checkout ab"; SRC_DIFF=1; }
done
[ "$SRC_DIFF" = 0 ] && ok "Modulquellen und Feature-Tests gleich dem Checkout"

# Rechte dürfen nicht von der umask beim Klonen oder Bauen abhängen (AB25)
WRONG_MODES=$(deb_modes "$SNAP_DEB" | awk -v src="./usr/src/synosnap-$SYNOSNAP_VERSION/" '
    index($3, src) == 1 && $1 !~ /^d/ && $1 != "-rw-r--r--" && $1 != "-rwxr-xr-x" { print }
    $2 != "root/root" { print }' | sort -u)
if [ -z "$WRONG_MODES" ]; then
    ok "Rechte der Modulquellen nur 644 oder 755, Besitzer überall root"
else
    bad "unerwartete Rechte oder Besitzer im Modulpaket:"
    echo "$WRONG_MODES" | sed 's/^/       /'
fi
check "genconfig.sh ist ausführbar" \
    test "$(deb_modes "$SNAP_DEB" | awk -v f="./usr/src/synosnap-$SYNOSNAP_VERSION/genconfig.sh" '$3 == f { print $1 }')" = "-rwxr-xr-x"

echo ""
echo "=== Agentenpaket ==="
AGENT_DIR="$WORKDIR/agent"
dpkg-deb -R "$AGENT_DEB" "$AGENT_DIR"
DRIVER_INFO="opt/Synology/ActiveBackupforBusiness/data/DRIVER_INFO"
info "Paket: $(dpkg-deb -f "$AGENT_DEB" Package) $(dpkg-deb -f "$AGENT_DEB" Version)"
check "DRIVER_INFO nennt synosnap $SYNOSNAP_VERSION" \
    grep -qF "\"version\": \"$SYNOSNAP_VERSION\"" "$AGENT_DIR/$DRIVER_INFO"

if [ -z "$ORIGINAL" ]; then
    echo ""
    info "Kein Original angegeben: Der Vergleich mit Synologys Installer entfällt."
else
    echo ""
    echo "=== Vergleich mit dem Original ==="
    unpack "$ORIGINAL" "$WORKDIR/orig"
    ORIG="$UNPACKED"
    ORIG_AGENT_DEB="$ORIG/$(basename "$AGENT_DEB")"
    ORIG_SNAP_DEB="$ORIG/synosnap-${ORIG_SYNOSNAP_VERSION}.deb"
    [ -f "$ORIG_AGENT_DEB" ] && [ -f "$ORIG_SNAP_DEB" ] \
        || die "Original enthält nicht Agent $AGENT_VERSION und synosnap $ORIG_SYNOSNAP_VERSION"

    check "dkms_common.postinst unverändert" cmp -s "$ORIG/dkms_common.postinst" "$BUILT/dkms_common.postinst"

    # install.sh: einzige Abweichung ist die ersetzte Paketliste
    sed 's|^packages=(linux-headers-$(uname -r) dkms make)$|. ./kernel_packages.sh\n. ./agent_driver_info.sh|' \
        "$ORIG/install.sh" > "$WORKDIR/install.sh.expected"
    check "install.sh weicht nur in der Paketliste ab" cmp -s "$WORKDIR/install.sh.expected" "$BUILT/install.sh"

    # Agent: alles außer DRIVER_INFO gleich, auch Rechte und Besitzer
    ORIG_AGENT_DIR="$WORKDIR/orig-agent"
    dpkg-deb -R "$ORIG_AGENT_DEB" "$ORIG_AGENT_DIR"
    AGENT_DIFF=$(diff -rq "$ORIG_AGENT_DIR" "$AGENT_DIR" 2>&1 | grep -vF "/$DRIVER_INFO " || true)
    if [ -z "$AGENT_DIFF" ]; then
        ok "Agentenpaket: Inhalt bis auf DRIVER_INFO gleich dem Original"
    else
        bad "Agentenpaket weicht vom Original ab:"
        echo "$AGENT_DIFF" | sed 's/^/       /'
    fi
    check "DRIVER_INFO: nur die Treiberversion geändert" cmp -s \
        <(sed "s/\"version\": \"${ORIG_SYNOSNAP_VERSION}\"/\"version\": \"${SYNOSNAP_VERSION}\"/" "$ORIG_AGENT_DIR/$DRIVER_INFO") \
        "$AGENT_DIR/$DRIVER_INFO"
    check "Agentenpaket: Rechte und Besitzer gleich dem Original" \
        cmp -s <(deb_modes "$ORIG_AGENT_DEB") <(deb_modes "$AGENT_DEB")

    # Modul: was nicht aus dem Checkout kommt, muss dem Original entsprechen
    ORIG_SNAP_DIR="$WORKDIR/orig-snap"
    dpkg-deb -R "$ORIG_SNAP_DEB" "$ORIG_SNAP_DIR"
    ORIG_SNAP_SRC="$ORIG_SNAP_DIR/usr/src/synosnap-${ORIG_SYNOSNAP_VERSION}"
    ALLOWED=$(
        for f in $SYNOSNAP_FILES dkms.conf; do echo "$f"; done
        for f in "$PATCHES_DIR/synosnap/configure-tests/feature-tests/"*; do
            echo "configure-tests/feature-tests/$(basename "$f")"
        done
    )
    UNEXPECTED=""
    while IFS= read -r f; do
        [ -n "$f" ] || continue
        echo "$ALLOWED" | grep -qxF "$f" && continue
        if [ ! -e "$ORIG_SNAP_SRC/$f" ]; then
            UNEXPECTED="$UNEXPECTED$f (fehlt im Original)"$'\n'
        elif [ ! -e "$SNAP_SRC/$f" ]; then
            UNEXPECTED="$UNEXPECTED$f (fehlt im Build)"$'\n'
        elif [ -f "$SNAP_SRC/$f" ] && ! cmp -s "$ORIG_SNAP_SRC/$f" "$SNAP_SRC/$f"; then
            UNEXPECTED="$UNEXPECTED$f (geändert)"$'\n'
        fi
    done < <( { (cd "$ORIG_SNAP_SRC" && find . -type f); (cd "$SNAP_SRC" && find . -type f); } | sed 's|^\./||' | sort -u)
    if [ -z "$UNEXPECTED" ]; then
        ok "Modulquellen: außerhalb der Dateien aus dem Checkout gleich dem Original"
    else
        bad "Modulquellen weichen unerwartet vom Original ab:"
        printf '%s' "$UNEXPECTED" | sed 's/^/       /'
    fi
    check "dkms.conf: nur die Version geändert" cmp -s \
        <(sed "s/^PACKAGE_VERSION=.*/PACKAGE_VERSION=\"${SYNOSNAP_VERSION}\"/" "$ORIG_SNAP_SRC/dkms.conf") "$SNAP_SRC/dkms.conf"

    # Paketskripte: control nur in der Version, postinst nur in der auskommentierten Zeile
    for f in $(cd "$ORIG_SNAP_DIR/DEBIAN" && ls); do
        case "$f" in
            control)
                check "DEBIAN/control: nur die Version geändert" cmp -s \
                    <(sed "s/^Version: .*/Version: ${SYNOSNAP_VERSION}/" "$ORIG_SNAP_DIR/DEBIAN/control") "$SNAP_DIR/DEBIAN/control" ;;
            postinst)
                check "DEBIAN/postinst: nur die AUTOINSTALL-Zeile auskommentiert" cmp -s \
                    <(sed "s|sed -i '/AUTOINSTALL=\"yes\"/d' /usr/src/|# sed -i '/AUTOINSTALL=\"yes\"/d' /usr/src/|" "$ORIG_SNAP_DIR/DEBIAN/postinst") \
                    "$SNAP_DIR/DEBIAN/postinst" ;;
            *)
                check "DEBIAN/$f unverändert" cmp -s "$ORIG_SNAP_DIR/DEBIAN/$f" "$SNAP_DIR/DEBIAN/$f" ;;
        esac
    done
    check "Modulpaket: keine zusätzlichen Paketskripte" \
        test "$(cd "$ORIG_SNAP_DIR/DEBIAN" && ls)" = "$(cd "$SNAP_DIR/DEBIAN" && ls)"
fi

echo ""
if [ "$FAILED" = 0 ]; then
    echo "=== Alle Prüfungen bestanden ==="
else
    echo "=== $FAILED Prüfung(en) fehlgeschlagen ==="
    exit 1
fi
