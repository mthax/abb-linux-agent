#!/bin/bash
# build-rpm.sh - packt Synologys RPM-Installer für Fedora mit dem Kernelmodul dieses Forks neu
#
# Aufruf (auf Fedora, ohne root):
#   bash build-tools/build-rpm.sh /pfad/zum/original-install.run
#
# Ergebnis: install.run im aktuellen Verzeichnis (oder in $OUTPUT_DIR). Zwischenstände (mehrere hundert MB) liegen unter
# $TEMP_DIR, Vorgabe /var/tmp, weil /tmp auf Fedora im Arbeitsspeicher liegt.
#
# Voraussetzungen: rpmbuild (Paket rpm-build), rpm2cpio, cpio, tar, gzip
#
# Das Gegenstück für Debian, Ubuntu und Proxmox ist build.sh. Die Versionen stehen nur dort, hier nur die Prüfsummen der
# RPM-Originale. Aufbau und Gründe: FORK.md, Abschnitt "Fedora".

set -Eeuo pipefail
trap 'echo "[FAIL] unerwarteter Abbruch in Zeile $LINENO" >&2' ERR
umask 022

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PATCHES_DIR="$SCRIPT_DIR/patches"
BUILD_SH="$SCRIPT_DIR/build.sh"
ORIG_AGENT_SHA256="2342f01f5ae80ee97ee2966ce5936b3efdb90a5a250b1aa174d4498c1d5c2e28"
ORIG_SYNOSNAP_SHA256="09360c6659dda1f738cf6a23ed668e901f228ba36250abb1a2b6e0daffd00dbd"
OUTPUT_DIR="${OUTPUT_DIR:-$(pwd)}"
TEMP_DIR="${TEMP_DIR:-/var/tmp}"
# Fester Zeitstempel wie in build.sh: derselbe Stand soll auf derselben Fedora-Version bitgleich dasselbe ergeben.
export SOURCE_DATE_EPOCH="${SOURCE_DATE_EPOCH:-1797811200}"
# Auswertung von rpm-Ausgaben und Sortierung unabhängig von der Sprache des Systems
export LC_ALL=C

info() { echo "[INFO] $*"; }
ok()   { echo "[ OK ] $*"; }
fail() { echo "[FAIL] $*" >&2; exit 1; }

read_var() { sed -n "s/^$1=\"\(.*\)\"$/\1/p" "$BUILD_SH" | head -1; }

# Ersetzt in Datei $1 den festen Text $2 durch $3 (ganze Zeile bei $4 = "line"). Kommt $2 nicht genau einmal vor, bricht
# der Bau ab: Dann ist das Original anders als erwartet.
replace_once() {
	FILE="$1" OLD="$2" NEW="$3" MODE="${4:-text}" python3 -I - <<'PY' || fail "$(basename "$1"): '$2' nicht genau einmal gefunden, Original geändert?"
import os, sys
path, old, new = os.environ["FILE"], os.environ["OLD"], os.environ["NEW"]
data = open(path, encoding="utf-8", newline="").read()
if os.environ["MODE"] == "line":
    old, new, data = "\n" + old + "\n", "\n" + new + "\n", "\n" + data
if data.count(old) != 1:
    sys.exit(1)
data = data.replace(old, new)
if os.environ["MODE"] == "line":
    data = data[1:]
open(path, "w", encoding="utf-8", newline="").write(data)
PY
}

# Abfrage an ein RPM. Synologys Signatur (SHA-1) prüft rpm nicht mehr; maßgeblich ist die SHA-256-Summe oben.
query() { rpm -qp --nosignature --nodigest "$@"; }

# Dateiliste mit Rechten, Besitzer und Prüfsumme, zum Vergleich mit dem Original
file_list() { query --qf '[%{FILEMODES:octal} %{FILEUSERNAME} %{FILEGROUPNAME} %{FILEDIGESTS} %{FILENAMES}\n]' "$1" | sort -k5; }

# Dateinamen, die in einem der beiden Pakete fehlen oder dort anders sind ($3: sed-Ausdruck für Pfade des Originals)
changed_files() {
	diff <(file_list "$1" | sed "${3:-}") <(file_list "$2") | sed -n 's/^[<>] [^ ]* [^ ]* [^ ]* [^ ]* //p' | sort -u || true
}

# Baut aus dem Original $1 und dem geänderten Dateibaum $2 das Paket $3 mit Version $4 und Release $5. Alles Übrige (Name,
# Abhängigkeiten, Skripte, Dateiliste, Rechte) kommt aus dem Kopf des Originals. Die Skripte liegen, falls geändert, in $6.
repack() {
	local orig="$1" tree="$2" out="$3" version="$4" release="$5" scripts="$6"
	local top spec name built tag prog section
	top="$(mktemp -d "$WORKDIR/rpmbuild.XXXXXX")"
	spec="$top/package.spec"
	name="$(query --qf '%{NAME}' "$orig")"

	{
		# Nichts nachbearbeiten: Fedora würde sonst Programme strippen, Debug-Pakete bauen und Links auf Build-IDs anlegen.
		echo "%global __os_install_post %{nil}"
		echo "%global debug_package %{nil}"
		echo "%global _build_id_links none"
		echo "Name: $name"
		echo "Version: $version"
		echo "Release: $release"
		query --qf 'Summary: %{SUMMARY}\nLicense: %{LICENSE}\nVendor: %{VENDOR}\n' "$orig" | sed 's/%/%%/g'
		echo "Packager: abb-linux-agent (Fork, nicht von Synology)"
		# Abhängigkeiten aus dem Original statt neu ermittelt; rpmlib(...) und /bin/sh der Skripte ergänzt rpmbuild selbst.
		echo "AutoReqProv: no"
		query --qf '[Requires: %{REQUIRENAME} %{REQUIREFLAGS:depflags} %{REQUIREVERSION}\n]' "$orig" \
			| grep -v -e '^Requires: rpmlib(' -e '^Requires: /bin/sh ' | sort -u || true
		query --qf '[Provides: %{PROVIDENAME} %{PROVIDEFLAGS:depflags} %{PROVIDEVERSION}\n]' "$orig" \
			| grep -v -e "^Provides: $name " -e "^Provides: $name(" | sort -u || true
		echo "%description"
		query --qf '%{DESCRIPTION}\n' "$orig" | sed 's/%/%%/g'
		echo "%install"
		echo "mkdir -p %{buildroot}"
		echo "cp -a '$tree/.' %{buildroot}/"
		for section in pre post preun postun; do
			echo "%$section -p /bin/sh"
			sed 's/%/%%/g' "$scripts/$section"
			echo
		done
		echo "%files"
		while read -r mode path; do
			case "$mode" in
				40*) echo "%dir %attr(${mode: -4},root,root) $path" ;;
				100*) echo "%attr(${mode: -4},root,root) $path" ;;
				*) fail "unerwarteter Dateityp $mode: $path" ;;
			esac
		done < "$scripts/files"
	} > "$spec"

	rpmbuild -bb --quiet --target x86_64 \
		--define "_topdir $top" \
		--define "_rpmdir $top/RPMS" \
		--define "_buildhost localhost" \
		--define "_rpmformat 4" \
		--define "_binary_payload w19.zstdio" \
		--define "use_source_date_epoch_as_buildtime 1" \
		"$spec" > "$top/log" 2>&1 || { tail -n 30 "$top/log" >&2; fail "rpmbuild für $name gescheitert"; }
	built="$(find "$top/RPMS" -name '*.rpm')"
	[ -f "$built" ] || fail "rpmbuild hat für $name kein Paket erzeugt"
	mv "$built" "$out"
	rm -rf "$top"

	# Gegenprobe am fertigen Paket: gleiche Abhängigkeiten, gleiche Skripte bis auf die beabsichtigten Änderungen.
	diff <(query --requires "$orig" | grep -v '^rpmlib(' | sort -u) <(query --requires "$out" | grep -v '^rpmlib(' | sort -u) >&2 \
		|| fail "$name: Abhängigkeiten weichen vom Original ab"
	for section in pre:PREIN post:POSTIN preun:PREUN postun:POSTUN; do
		tag="${section#*:}"; section="${section%%:*}"
		diff "$scripts/$section" <(query --qf "%{$tag}\n" "$out") >&2 || fail "$name: Skript %$section ist nicht unverändert im Paket"
	done
}

# Skripte und Dateiliste des Originals $1 nach $2 schreiben
dump_scripts() {
	local section tag
	mkdir -p "$2"
	for section in pre:PREIN post:POSTIN preun:PREUN postun:POSTUN; do
		tag="${section#*:}"; section="${section%%:*}"
		[ "$(query --qf "%{${tag}PROG}" "$1")" = "/bin/sh" ] || fail "$(basename "$1"): Skript %$section fehlt oder ist kein Shell-Skript"
		query --qf "%{$tag}\n" "$1" > "$2/$section"
	done
	query --qf '[%{FILEMODES:octal} %{FILENAMES}\n]' "$1" > "$2/files"
}

# --- Voraussetzungen und Eingabe ---
for c in rpm rpmbuild rpm2cpio cpio tar gzip sha256sum python3; do
	command -v "$c" >/dev/null || fail "Befehl fehlt: $c (sudo dnf install rpm-build cpio)"
done
[ $# -eq 1 ] && [ -f "$1" ] || fail "Aufruf: $0 <original-install.run>"
INPUT="$1"
AGENT_VERSION="$(read_var AGENT_VERSION)"
SYNOSNAP_VERSION="$(read_var SYNOSNAP_VERSION)"
ORIG_SYNOSNAP_VERSION="$(read_var ORIG_SYNOSNAP_VERSION)"
[ -n "$AGENT_VERSION" ] && [ -n "$SYNOSNAP_VERSION" ] && [ -n "$ORIG_SYNOSNAP_VERSION" ] || fail "Versionen in build.sh nicht gefunden"

WORKDIR="$(mktemp -d "$TEMP_DIR/abb-rpm.XXXXXX")"
trap 'rm -rf "$WORKDIR"' EXIT

# --- Original entpacken (makeself; der Kopf des Installers wird nicht ausgeführt) ---
info "Original-Installer entpacken"
EXTRACTED="$WORKDIR/extracted"
mkdir -p "$EXTRACTED"
SCRIPT_END_LINE="$(grep -a -n 'eval $finish; exit $res' "$INPUT" | head -1 | cut -d: -f1 || true)"
[ -n "$SCRIPT_END_LINE" ] || fail "kein makeself-Installer von Synology"
OFFSET="$(head -n "$SCRIPT_END_LINE" "$INPUT" | wc -c)"
tail -c +"$((OFFSET + 1))" "$INPUT" | gzip -cd | tar -xf - -C "$EXTRACTED"

AGENT_NAME="Synology Active Backup for Business Agent-${AGENT_VERSION}.rpm"
ORIG_AGENT="$EXTRACTED/$AGENT_NAME"
ORIG_SNAP="$EXTRACTED/synosnap-${ORIG_SYNOSNAP_VERSION}.rpm"
[ -f "$ORIG_AGENT" ] && [ -f "$ORIG_SNAP" ] \
	|| fail "Pakete von Agent ${AGENT_VERSION} und synosnap ${ORIG_SYNOSNAP_VERSION} nicht im Installer (deb-Fassung geladen?)"
echo "$ORIG_AGENT_SHA256  $ORIG_AGENT" | sha256sum -c --quiet - || fail "Agentenpaket ist nicht das Original von Synology"
echo "$ORIG_SYNOSNAP_SHA256  $ORIG_SNAP" | sha256sum -c --quiet - || fail "synosnap-Paket ist nicht das Original von Synology"
ok "Originale geprüft: Agent ${AGENT_VERSION}, synosnap ${ORIG_SYNOSNAP_VERSION}"

# --- synosnap: Quellen dieses Forks, neue Version ---
info "Paket synosnap ${SYNOSNAP_VERSION} bauen"
SNAP_TREE="$WORKDIR/snap"
SNAP_SCRIPTS="$WORKDIR/snap-scripts"
SRC="/usr/src/synosnap-${SYNOSNAP_VERSION}"
mkdir -p "$SNAP_TREE"
(cd "$SNAP_TREE" && rpm2cpio "$ORIG_SNAP" | cpio -idm --quiet)
mv "$SNAP_TREE/usr/src/synosnap-${ORIG_SYNOSNAP_VERSION}" "$SNAP_TREE$SRC"
dump_scripts "$ORIG_SNAP" "$SNAP_SCRIPTS"
sed -i "s|^\([0-7]*\) /usr/src/synosnap-${ORIG_SYNOSNAP_VERSION}\(/.*\)\?$|\1 $SRC\2|" "$SNAP_SCRIPTS/files"

# dieselben Dateien wie in build.sh
put_source() {
	sed 's/\r//' "$PATCHES_DIR/synosnap/$1" > "$SNAP_TREE$SRC/$1"
	touch -d "@$SOURCE_DATE_EPOCH" "$SNAP_TREE$SRC/$1"
	grep -q " $SRC/$1$" "$SNAP_SCRIPTS/files" || echo "100644 $SRC/$1" >> "$SNAP_SCRIPTS/files"
}
for f in "$PATCHES_DIR/synosnap/configure-tests/feature-tests/"*; do
	put_source "configure-tests/feature-tests/$(basename "$f")"
done
for f in configure-tests/config-tests configure-tests/symbol-tests genconfig.sh includes.h main.c extract_mount_params.c \
	extract_mount_params.h elastio-snap.h nl_debug.c nl_debug.h Makefile; do
	put_source "$f"
done
grep -qF "\"$SYNOSNAP_VERSION\"" "$SNAP_TREE$SRC/elastio-snap.h" || fail "elastio-snap.h nennt nicht Version $SYNOSNAP_VERSION"

replace_once "$SNAP_TREE$SRC/dkms.conf" "PACKAGE_VERSION=\"${ORIG_SYNOSNAP_VERSION}\"" "PACKAGE_VERSION=\"${SYNOSNAP_VERSION}\"" line
# Signieren überlassen wir DKMS (/var/lib/dkms/mok.key). Synologys dkms_pre_install legte bei Secure Boot eine zweite
# Signatur mit eigenem Schlüssel darüber; der Kernel prüft nur die äußere, einzutragen wäre dann ein weiterer Schlüssel.
replace_once "$SNAP_TREE$SRC/dkms.conf" 'PRE_INSTALL="dkms_pre_install"' '# PRE_INSTALL: entfernt, DKMS signiert selbst' line
touch -d "@$SOURCE_DATE_EPOCH" "$SNAP_TREE$SRC/dkms.conf"
replace_once "$SNAP_SCRIPTS/post" "/dkms_common.postinst synosnap ${ORIG_SYNOSNAP_VERSION}" "/dkms_common.postinst synosnap ${SYNOSNAP_VERSION}"
replace_once "$SNAP_SCRIPTS/preun" "dkms remove -m synosnap/${ORIG_SYNOSNAP_VERSION} --all" "dkms remove -m synosnap/${SYNOSNAP_VERSION} --all"

SNAP_RPM="$WORKDIR/synosnap-${SYNOSNAP_VERSION}.rpm"
# Version und Release sind bei Synology gleich; install.sh liest die Modulversion aus dem Release.
repack "$ORIG_SNAP" "$SNAP_TREE" "$SNAP_RPM" "$SYNOSNAP_VERSION" "$SYNOSNAP_VERSION" "$SNAP_SCRIPTS"
UNEXPECTED="$(changed_files "$ORIG_SNAP" "$SNAP_RPM" "s|/usr/src/synosnap-${ORIG_SYNOSNAP_VERSION}|$SRC|" | grep -v "^$SRC/" || true)"
[ -z "$UNEXPECTED" ] || fail "synosnap: unerwartete Unterschiede zum Original: $UNEXPECTED"
ok "synosnap ${SYNOSNAP_VERSION} gebaut; außerhalb der Modulquellen gleich mit Synologys Paket"

# --- Agent: nur die Treiberversion in DRIVER_INFO ---
info "Paket des Agenten bauen (Treiberversion ${SYNOSNAP_VERSION}); das dauert"
AGENT_TREE="$WORKDIR/agent"
AGENT_SCRIPTS="$WORKDIR/agent-scripts"
DRIVER_INFO="/opt/Synology/ActiveBackupforBusiness/data/DRIVER_INFO"
mkdir -p "$AGENT_TREE"
(cd "$AGENT_TREE" && rpm2cpio "$ORIG_AGENT" | cpio -idm --quiet)
dump_scripts "$ORIG_AGENT" "$AGENT_SCRIPTS"
replace_once "$AGENT_TREE$DRIVER_INFO" "\"version\": \"${ORIG_SYNOSNAP_VERSION}\"" "\"version\": \"${SYNOSNAP_VERSION}\""
touch -d "@$SOURCE_DATE_EPOCH" "$AGENT_TREE$DRIVER_INFO"
AGENT_RPM="$WORKDIR/$AGENT_NAME"
repack "$ORIG_AGENT" "$AGENT_TREE" "$AGENT_RPM" "${AGENT_VERSION%-*}" "${AGENT_VERSION#*-}" "$AGENT_SCRIPTS"
[ "$(changed_files "$ORIG_AGENT" "$AGENT_RPM")" = "$DRIVER_INFO" ] || fail "Agent: Paket weicht nicht nur in DRIVER_INFO vom Original ab"
ok "Agent ${AGENT_VERSION} gebaut; bis auf DRIVER_INFO gleich mit Synologys Paket"

# --- Installer ---
info "install.run bauen"
PAYLOAD="$WORKDIR/payload"
mkdir -p "$PAYLOAD"
cp "$EXTRACTED/install.sh" "$EXTRACTED/dkms_common.postinst" "$PAYLOAD/"
# Versionen für install.sh. Das Paket 0.10.19 für RHEL 6 (OLD_...) kommt nicht mit; install.sh bricht dort dann selbst ab.
grep -v '^OLD_DATTOBD_' "$EXTRACTED/variables.sh" > "$PAYLOAD/variables.sh"
replace_once "$PAYLOAD/variables.sh" "DATTOBD_PACKAGE=\"synosnap-${ORIG_SYNOSNAP_VERSION}.rpm\"" "DATTOBD_PACKAGE=\"synosnap-${SYNOSNAP_VERSION}.rpm\""
replace_once "$PAYLOAD/variables.sh" "DATTOBD_VERSION=\"${ORIG_SYNOSNAP_VERSION}\"" "DATTOBD_VERSION=\"${SYNOSNAP_VERSION}\""

# Agent bei gleicher Agentenversion neu installieren, wenn nur das Modul neu ist
replace_once "$PAYLOAD/install.sh" 'packages=(kernel-devel-$(uname -r) make bc)' $'. ./agent_driver_info.sh\npackages=(kernel-devel-$(uname -r) make bc)' line
grep -q '^function check_and_install_service() {$' "$PAYLOAD/install.sh" || fail "install.sh: Funktion check_and_install_service nicht gefunden"
sed 's/\r//' "$PATCHES_DIR/rpm/agent_driver_info.sh" > "$PAYLOAD/agent_driver_info.sh"
sed 's/\r//' "$PATCHES_DIR/rpm/secure_boot_hint.sh" > "$PAYLOAD/secure_boot_hint.sh"
# rpm ab Version 6 (Fedora 43) lehnt unsignierte Pakete ab. Die beiden Pakete sind hier gebaut und tragen keine Signatur, also
# gilt für genau diese Aufrufe --nosignature; ihre Prüfsummen kontrolliert rpm weiterhin.
for call in 'rpm -i --force' 'rpm -i' 'rpm -U'; do
	replace_once "$PAYLOAD/install.sh" $'\t'"$call \"\${rpm_file}\"" $'\t'"$call --nosignature \"\${rpm_file}\"" line
done
mv "$SNAP_RPM" "$AGENT_RPM" "$PAYLOAD/"
chmod 0755 "$PAYLOAD" "$PAYLOAD/install.sh" "$PAYLOAD/dkms_common.postinst"
chmod 0644 "$PAYLOAD/variables.sh" "$PAYLOAD/agent_driver_info.sh" "$PAYLOAD/secure_boot_hint.sh" "$PAYLOAD"/*.rpm

OUTPUT_FILE="$OUTPUT_DIR/install.run"
cat > "$OUTPUT_FILE" <<HEADER
#!/bin/bash
# Synology Active Backup for Business Agent - RPM installer repacked by abb-linux-agent, not by Synology
# Agent ${AGENT_VERSION}, synosnap ${SYNOSNAP_VERSION}
HEADER
cat >> "$OUTPUT_FILE" <<'HEADER'
echo "Synology Active Backup for Business Agent"
echo "Extracting..."
WORK=$(mktemp -d)
ARCHIVE=$(awk '/^__ARCHIVE_BELOW__/ {print NR + 1; exit 0; }' "$0")
if ! tail -n+${ARCHIVE} "$0" | tar xzf - -C "$WORK"; then
    echo "Error extracting archive"
    rm -rf "$WORK"
    exit 1
fi
echo "Running installer..."
cd "$WORK"
bash ./install.sh "$@"
RET=$?
[ $RET -eq 0 ] && bash ./secure_boot_hint.sh
cd /
rm -rf "$WORK"
exit $RET

__ARCHIVE_BELOW__
HEADER
# Feste Reihenfolge, Zeit und Besitzer im Archiv; gzip -n lässt Name und Zeit im Kopf weg (wie build.sh)
(cd "$PAYLOAD" && tar --sort=name --format=gnu --mtime="@${SOURCE_DATE_EPOCH}" --owner=0 --group=0 --numeric-owner -cf - . \
	| gzip -n) >> "$OUTPUT_FILE"
chmod 0755 "$OUTPUT_FILE"

ok "Erstellt: $OUTPUT_FILE ($(du -h "$OUTPUT_FILE" | cut -f1))"
info "SHA-256: $(sha256sum "$OUTPUT_FILE" | cut -d' ' -f1)"
info "Installieren mit: sudo bash install.run"
