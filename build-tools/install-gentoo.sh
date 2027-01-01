#!/bin/bash
# install-gentoo.sh - installiert Agent und Kernelmodul auf Gentoo, ohne dpkg, apt und DKMS
#
# Aufruf (als root):
#   bash build-tools/install-gentoo.sh /pfad/zum/original-install.run    Erstinstallation und neuer Stand des Forks,
#                                                                         aus dem Checkout
#   /opt/synosnap/install-gentoo.sh --rebuild-module [Kernel]             nur das Modul neu bauen; mit Kernel auch für
#                                                                         einen gebauten, noch nicht gestarteten Kernel
#   /opt/synosnap/install-gentoo.sh --uninstall
#   /opt/synosnap/install-gentoo.sh --kernel-hook <Kernel>                ruft nur der Haken von kernel-install auf
#
# Das Skript entpackt Synologys Original-Installer, prüft die beiden enthaltenen Pakete per SHA-256 und legt ihre Dateien
# an dieselben Orte wie dpkg auf Debian. Das Modul baut es mit make gegen den laufenden Kernel.
#
# Voraussetzungen: x86_64, systemd, Kernelquellen unter /lib/modules/<Kernel>/build mit System.map und .config,
# im Kernel CONFIG_MODULES, FUNCTION_TRACER, DYNAMIC_FTRACE, KPROBES und KALLSYMS.
#
# Kernel-Updates: Die Installation legt eine Kopie dieses Skripts nach /opt/synosnap und einen Haken nach
# /etc/kernel/install.d. kernel-install (und damit "make install" über installkernel mit USE=systemd) ruft ihn auf, er
# baut das Modul für den neuen Kernel. Ohne kernel-install nach jedem Kernel-Neubau --rebuild-module <Kernel> aufrufen.
#
# Nicht enthalten: Initramfs (Übernahme der Änderungsverfolgung beim Start).

set -euo pipefail
umask 022

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PATCHES_DIR="$SCRIPT_DIR/patches"
BUILD_SH="$SCRIPT_DIR/build.sh"

SERVICE="synology-active-backup-business-linux-service"
AGENT_DIR="/opt/Synology/ActiveBackupforBusiness"
SNAP_DIR="/opt/synosnap"
GUARD="$SNAP_DIR/gentoo-modprobe-guard"
MODPROBE_CONF="/etc/modprobe.d/synosnap.conf"
SHUTDOWN_HOOK="/usr/lib/systemd/system-shutdown/synosnap.shutdown"
# Kopie dieses Skripts und installierte Modulversion: damit laufen --rebuild-module und der Haken ohne Checkout.
SELF_COPY="$SNAP_DIR/install-gentoo.sh"
STATE="$SNAP_DIR/gentoo.conf"
KERNEL_HOOK="/etc/kernel/install.d/95-synosnap.install"
REVDEP_MASK="/etc/revdep-rebuild/60-synology-active-backup"
RUNNING="$(uname -r)"
# Kennung des Kernels, für den das Modul gebaut ist. Auf Gentoo wird ein Kernel oft unter gleicher Versionsnummer neu
# gebaut; dann ändern sich die Adressen aus der System.map, die das Modul fest einkompiliert, und das alte Modul liefe
# mit falschen Adressen. Der Wächter (siehe unten) lädt das Modul deshalb nur, wenn diese Kennung zum laufenden Kernel passt.
# Datei: /lib/modules/<Kernel>/extra/synosnap.built-for, Inhalt wie "uname -r" und "uname -v".

info() { echo "[INFO] $*"; }
ok()   { echo "[ OK ] $*"; }
fail() { echo "[FAIL] $*" >&2; exit 1; }

# Versionen und Prüfsummen stehen nur in build.sh, damit sie hier nicht veralten.
read_var() { sed -n "s/^$1=\"\(.*\)\"$/\1/p" "$BUILD_SH" | head -1; }

# Baut das Modul aus /usr/src/synosnap-<Version> für den Kernel $1 und legt es samt Kennung ab. Geladen wird es nur,
# wenn der Quellbaum genau der laufende Kernel ist; sonst liegt es für den nächsten Start bereit. Mit $2 = "live" ist
# alles andere ein Fehler (Erstinstallation). Mit $2 = "stage" (Haken von kernel-install) bleibt ein geladenes Modul
# unangetastet, und es wird nichts gebaut, wenn schon ein Modul für genau diesen Kernelbau daliegt.
build_module() {
	local kernel="$1" kdir="/lib/modules/$1/build" extra="/lib/modules/$1/extra" tree_version id log live=no
	local src="/usr/src/synosnap-${SYNOSNAP_VERSION}"

	[ -f "$kdir/.config" ] && [ -f "$kdir/System.map" ] \
		|| fail "Kernelquellen mit .config und System.map unter $kdir nicht gefunden"
	for o in MODULES FUNCTION_TRACER DYNAMIC_FTRACE KPROBES KALLSYMS; do
		grep -qx "CONFIG_$o=y" "$kdir/.config" || fail "Kernel $kernel ohne CONFIG_$o; das Modul braucht diese Option"
	done
	[ "$(cat "$kdir/include/config/kernel.release" 2>/dev/null)" = "$kernel" ] \
		|| fail "Quellbaum $kdir ist nicht für Kernel $kernel gebaut"
	tree_version="$(sed -n 's/^#define UTS_VERSION "\(.*\)"$/\1/p' "$kdir/include/generated/utsversion.h" 2>/dev/null || true)"
	[ -n "$tree_version" ] || fail "Quellbaum $kdir ist nicht gebaut (utsversion.h fehlt)"
	# Die Adressen kommen aus der System.map des Quellbaums. Zum laufenden Kernel passen sie nur, wenn der Quellbaum genau
	# dieser Kernel ist. Ist er neuer (gleiche Version neu gebaut) oder für einen anderen Kernel, gilt seine Kennung;
	# passt sie beim Start nicht zum dann laufenden Kernel, lädt der Wächter das Modul nicht.
	id="$kernel $tree_version"
	[ "$id" = "$RUNNING $(uname -v)" ] && live=yes
	if [ "${2:-}" = "stage" ] && [ -f "$extra/synosnap.ko" ] && [ "$(cat "$extra/synosnap.built-for" 2>/dev/null)" = "$id" ]; then
		ok "Modul für '$id' liegt schon bereit"
		return 0
	fi
	if [ "$live" = "no" ] && [ "${2:-}" = "live" ]; then
		fail "Quellbaum ($id) ist nicht der laufende Kernel ($RUNNING $(uname -v)); erst in den neuen Kernel starten"
	fi

	# genconfig.sh sucht die System.map zuerst unter /lib/modules/<Kernel>/System.map. Ein selbst gebauter Kernel legt sie
	# dort nicht ab, ohne sie fiele das Skript auf /proc/kallsyms zurück.
	if [ ! -e "/lib/modules/$kernel/System.map" ] && [ ! -e "/boot/System.map-$kernel" ]; then
		ln -s build/System.map "/lib/modules/$kernel/System.map"
	fi

	info "Modul synosnap ${SYNOSNAP_VERSION} für $kernel bauen"
	log="$(mktemp)"
	# Reste eines Baus für einen anderen Kernel entfernen, vor allem kernel-config.h mit dessen Adressen
	# Leere Umgebung: Aus dem Haken heraus läuft der Bau unter dem "make install" des Kernels, dessen exportierte
	# Variablen (MAKEFLAGS, sub_make_done, srctree ...) einen zweiten Kernel-Bau durcheinanderbringen.
	env -i PATH="$PATH" LC_ALL=C make -C "$src" KERNELVERSION="$kernel" clean > "$log" 2>&1 || true
	env -i PATH="$PATH" LC_ALL=C make -C "$src" KERNELVERSION="$kernel" >> "$log" 2>&1 \
		|| { tail -n 30 "$log" >&2; rm -f "$log"; fail "Modul baut nicht gegen $kernel"; }
	rm -f "$log"
	[ -f "$src/synosnap.ko" ] || fail "synosnap.ko fehlt nach dem Bau"
	ok "Modul gebaut"

	if [ "$live" = "yes" ] && [ -d /sys/module/synosnap ] && [ "${2:-}" != "stage" ]; then
		systemctl stop "$SERVICE" 2>/dev/null || true
		# nach einem Modulwechsel ist die erste Sicherung eine Vollsicherung
		rmmod synosnap || fail "geladenes Modul lässt sich nicht entladen (läuft eine Sicherung?)"
	fi
	install -D -m 0644 "$src/synosnap.ko" "$extra/synosnap.ko"
	echo "$id" > "$extra/synosnap.built-for"
	depmod -a "$kernel"

	if [ "$live" = "yes" ] && [ -d /sys/module/synosnap ]; then
		ok "Modul für '$id' abgelegt; das geladene Modul bleibt bis zum Neustart"
	elif [ "$live" = "yes" ]; then
		modprobe synosnap || fail "Modul lässt sich nicht laden, siehe dmesg"
		[ "$(cat /sys/module/synosnap/version)" = "$SYNOSNAP_VERSION" ] || fail "geladen ist nicht Modul ${SYNOSNAP_VERSION}"
		ok "Modul ${SYNOSNAP_VERSION} geladen"
	else
		ok "Modul für '$id' abgelegt; es wird beim Start dieses Kernels geladen"
	fi
}

uninstall() {
	info "Agent und Modul entfernen"
	systemctl disable --now "$SERVICE" 2>/dev/null || true
	if [ -x "$AGENT_DIR/bin/service-ctrl" ]; then
		LD_LIBRARY_PATH="$AGENT_DIR/lib" "$AGENT_DIR/bin/service-ctrl" uninstall || true
	fi
	if [ -d /sys/module/synosnap ]; then
		rmmod synosnap || fail "Modul lässt sich nicht entladen (läuft eine Sicherung?); nichts weiter entfernt"
	fi
	rm -rf "$AGENT_DIR" /bin/abb-cli "/etc/systemd/system/$SERVICE.service"
	rmdir /opt/Synology 2>/dev/null || true
	# wie Synologys postrm: Snapshot-Daten auf allen eingehängten Dateisystemen
	for m in $(findmnt -rn -o TARGET); do
		[ -e "$m/.synosnap_data" ] && rm -rf "$m/.synosnap_data"
		[ -e "$m/snapshot_data/.synosnap.raw" ] && rm -rf "$m/snapshot_data"
	done
	rm -rf "$SNAP_DIR" /etc/synosnap /usr/lib/synosnap /usr/src/synosnap-*
	rm -f /bin/sbdctl /etc/modules-load.d/synosnap.conf "$MODPROBE_CONF" "$SHUTDOWN_HOOK" "$KERNEL_HOOK" "$REVDEP_MASK"
	for d in /lib/modules/*/extra; do
		rm -f "$d/synosnap.ko" "$d/synosnap.built-for"
		rmdir "$d" 2>/dev/null || true
	done
	for l in /lib/modules/*/System.map; do
		[ -L "$l" ] && [ "$(readlink "$l")" = "build/System.map" ] && rm -f "$l"
	done
	depmod -a "$RUNNING"
	systemctl daemon-reload
	ok "entfernt"
}

[ "$(id -u)" = "0" ] || fail "als root ausführen"
if [ "${1:-}" = "--uninstall" ]; then
	uninstall
	exit 0
fi

# --- Voraussetzungen ---
[ "$(uname -m)" = "x86_64" ] || fail "nur x86_64"
[ -d /run/systemd/system ] || fail "nur mit systemd (der Agent bringt eine systemd-Unit mit)"
for c in ar tar xz gzip sha256sum make gcc modprobe depmod findmnt; do
	command -v "$c" >/dev/null || fail "Befehl fehlt: $c"
done

if [ "${1:-}" = "--rebuild-module" ] || [ "${1:-}" = "--kernel-hook" ]; then
	[ $# -le 2 ] || fail "Aufruf: $0 $1 [Kernel]"
	# Die Version kommt aus der Installation, nicht aus einem Checkout: gebaut wird, was unter /usr/src liegt.
	SYNOSNAP_VERSION="$(sed -n 's/^SYNOSNAP_VERSION="\(.*\)"$/\1/p' "$STATE" 2>/dev/null || true)"
	[ -n "$SYNOSNAP_VERSION" ] && [ -d "/usr/src/synosnap-${SYNOSNAP_VERSION}" ] && [ -x "$GUARD" ] \
		|| fail "synosnap ist nicht installiert; zuerst mit dem Original-Installer installieren"
	if [ "$1" = "--kernel-hook" ]; then
		[ $# -eq 2 ] || fail "Aufruf: $0 --kernel-hook <Kernel>"
		build_module "$2" stage
	else
		build_module "${2:-$RUNNING}"
	fi
	# Der Agent prüft das Modul beim Start des Dienstes.
	if [ -d /sys/module/synosnap ] && systemctl is-enabled --quiet "$SERVICE" 2>/dev/null \
		&& ! systemctl is-active --quiet "$SERVICE"; then
		systemctl start "$SERVICE"
		ok "Dienst gestartet"
	fi
	exit 0
fi

[ -f "$BUILD_SH" ] || fail "build-tools/build.sh nicht gefunden; für die Installation muss das Skript im Checkout liegen"
AGENT_VERSION="$(read_var AGENT_VERSION)"
SYNOSNAP_VERSION="$(read_var SYNOSNAP_VERSION)"
ORIG_SYNOSNAP_VERSION="$(read_var ORIG_SYNOSNAP_VERSION)"
ORIG_AGENT_SHA256="$(read_var ORIG_AGENT_SHA256)"
ORIG_SYNOSNAP_SHA256="$(read_var ORIG_SYNOSNAP_SHA256)"
[ -n "$AGENT_VERSION" ] && [ -n "$SYNOSNAP_VERSION" ] && [ -n "$ORIG_SYNOSNAP_VERSION" ] \
	&& [ -n "$ORIG_AGENT_SHA256" ] && [ -n "$ORIG_SYNOSNAP_SHA256" ] || fail "Versionen in build.sh nicht gefunden"
[ $# -eq 1 ] && [ -f "$1" ] || fail "Aufruf: $0 <original-install.run> | --rebuild-module [Kernel] | --uninstall"
INPUT="$1"

WORKDIR="$(mktemp -d "${TEMP_DIR:-/tmp}/abb-gentoo.XXXXXX")"
trap 'rm -rf "$WORKDIR"' EXIT

# --- Original entpacken (makeself, wie in build.sh; der Kopf des Installers wird nicht ausgeführt) ---
info "Original-Installer entpacken"
mkdir -p "$WORKDIR/payload" "$WORKDIR/snap/data" "$WORKDIR/agent/data"
SCRIPT_END_LINE="$(grep -a -n 'eval $finish; exit $res' "$INPUT" | head -1 | cut -d: -f1 || true)"
[ -n "$SCRIPT_END_LINE" ] || fail "kein makeself-Installer von Synology"
OFFSET="$(head -n "$SCRIPT_END_LINE" "$INPUT" | wc -c)"
tail -c +"$((OFFSET + 1))" "$INPUT" | gzip -cd | tar -xf - -C "$WORKDIR/payload"

AGENT_DEB="$WORKDIR/payload/Synology Active Backup for Business Agent-${AGENT_VERSION}.deb"
SNAP_DEB="$WORKDIR/payload/synosnap-${ORIG_SYNOSNAP_VERSION}.deb"
[ -f "$AGENT_DEB" ] && [ -f "$SNAP_DEB" ] || fail "Pakete von Agent ${AGENT_VERSION} und synosnap ${ORIG_SYNOSNAP_VERSION} nicht im Installer"
echo "$ORIG_AGENT_SHA256  $AGENT_DEB" | sha256sum -c --quiet - || fail "Agentenpaket ist nicht das Original von Synology"
echo "$ORIG_SYNOSNAP_SHA256  $SNAP_DEB" | sha256sum -c --quiet - || fail "synosnap-Paket ist nicht das Original von Synology"
ok "Originale geprüft: Agent ${AGENT_VERSION}, synosnap ${ORIG_SYNOSNAP_VERSION}"

(cd "$WORKDIR/snap" && ar x "$SNAP_DEB" && tar -xf data.tar.xz -C data)
(cd "$WORKDIR/agent" && ar x "$AGENT_DEB" && tar -xf data.tar.xz -C data)
SNAP_DATA="$WORKDIR/snap/data"
AGENT_DATA="$WORKDIR/agent/data"

# --- Modulquellen ablegen ---
SRC="/usr/src/synosnap-${SYNOSNAP_VERSION}"
# auch ältere Fassungen und für andere Kernel vorgebaute Module: sie gehören zum alten Stand
rm -rf /usr/src/synosnap-*
for d in /lib/modules/*/extra; do
	[ "$d" = "/lib/modules/$RUNNING/extra" ] || rm -f "$d/synosnap.ko" "$d/synosnap.built-for"
done
mkdir -p /usr/src
cp -a "$SNAP_DATA/usr/src/synosnap-${ORIG_SYNOSNAP_VERSION}" "$SRC"
# dieselben Dateien wie in build.sh
cp "$PATCHES_DIR/synosnap/configure-tests/feature-tests/"* "$SRC/configure-tests/feature-tests/"
cp "$PATCHES_DIR/synosnap/configure-tests/config-tests" "$PATCHES_DIR/synosnap/configure-tests/symbol-tests" "$SRC/configure-tests/"
for f in genconfig.sh includes.h main.c extract_mount_params.c extract_mount_params.h elastio-snap.h nl_debug.c nl_debug.h Makefile; do
	cp "$PATCHES_DIR/synosnap/$f" "$SRC/$f"
done
find "$SRC" -type f -exec chmod 0644 {} +
chmod 0755 "$SRC/genconfig.sh"
chown -R root:root "$SRC"

# --- Modul und Treiberdateien ---
info "Dateien installieren"
systemctl stop "$SERVICE" 2>/dev/null || true
install -D -m 0755 "$SNAP_DATA/bin/sbdctl" /bin/sbdctl
install -D -m 0755 "$SNAP_DATA/usr/lib/synosnap/libsynosnap.so" /usr/lib/synosnap/libsynosnap.so
install -D -m 0755 "$SNAP_DATA/usr/lib/synosnap/libsynosnap.so.1" /usr/lib/synosnap/libsynosnap.so.1
install -D -m 0644 "$SNAP_DATA/etc/modules-load.d/synosnap.conf" /etc/modules-load.d/synosnap.conf
install -D -m 0755 "$SNAP_DATA/lib/systemd/system-shutdown/synosnap.shutdown" "$SHUTDOWN_HOOK"
install -D -m 0644 "$SNAP_DATA/opt/synosnap/COPYING" "$SNAP_DIR/COPYING"
install -D -m 0644 "$SNAP_DATA/opt/synosnap/COPYING.LIB" "$SNAP_DIR/COPYING.LIB"
install -D -m 0755 "$SNAP_DATA/opt/synosnap/dla/reload" "$SNAP_DIR/dla/reload"
# Nicht übernommen: Haken für apt, dpkg, initramfs-tools und Kernelpakete; es gibt sie auf Gentoo nicht.

# Wächter: modprobe lädt das Modul nur, wenn es für genau diesen Kernel gebaut ist.
cat > "$GUARD" <<'EOF'
#!/bin/sh
# von build-tools/install-gentoo.sh angelegt
stamp="/lib/modules/$(uname -r)/extra/synosnap.built-for"
if [ "$(cat "$stamp" 2>/dev/null)" != "$(uname -r) $(uname -v)" ]; then
	echo "synosnap: Modul ist nicht fuer diesen Kernel gebaut, wird nicht geladen; /opt/synosnap/install-gentoo.sh --rebuild-module ausfuehren" > /dev/kmsg
	exit 1
fi
exec /sbin/modprobe --ignore-install synosnap "$@"
EOF
chmod 0755 "$GUARD"
mkdir -p "$(dirname "$MODPROBE_CONF")"
echo "install synosnap $GUARD \$CMDLINE_OPTS" > "$MODPROBE_CONF"

# Kopie des Skripts und Haken für kernel-install: baut das Modul bei jedem installierten Kernel neu.
install -m 0755 "$0" "$SELF_COPY"
echo "SYNOSNAP_VERSION=\"${SYNOSNAP_VERSION}\"" > "$STATE"
mkdir -p "$(dirname "$KERNEL_HOOK")"
cat > "$KERNEL_HOOK" <<'EOF'
#!/bin/sh
# von build-tools/install-gentoo.sh angelegt. kernel-install ruft: <add|remove> <Kernel> <Eintragsverzeichnis> [Abbild]
case "$1" in
add)
	# Ein Fehler bricht die Installation des Kernels nicht ab. Ohne passendes Modul lädt der Wächter beim Start nichts,
	# es gibt dann keine Sicherung, bis "/opt/synosnap/install-gentoo.sh --rebuild-module" gelaufen ist.
	/opt/synosnap/install-gentoo.sh --kernel-hook "$2" \
		|| echo "synosnap: Modul fuer $2 NICHT gebaut; nach dem Neustart gibt es keine Sicherung (siehe oben)" >&2
	;;
remove)
	rm -f "/lib/modules/$2/extra/synosnap.ko" "/lib/modules/$2/extra/synosnap.built-for"
	rmdir "/lib/modules/$2/extra" 2>/dev/null
	[ "$(readlink "/lib/modules/$2/System.map" 2>/dev/null)" = "build/System.map" ] && rm -f "/lib/modules/$2/System.map"
	;;
esac
exit 0
EOF
chmod 0755 "$KERNEL_HOOK"

build_module "$RUNNING" live
# liest der Agent wie nach Synologys postinst
echo "DRIVER_INSTALL_RESULT=0" > "$SNAP_DIR/result"
if [ -f "$AGENT_DIR/data/snapshot-history-db.sqlite" ]; then
	mv "$AGENT_DIR/data/snapshot-history-db.sqlite" "$SNAP_DIR/snapshot-history-db.sqlite"
fi

# --- Agent ---
# Programme und Bibliotheken ersetzen; data/ mit Anmeldung und Protokollen bleibt, nur DRIVER_INFO kommt neu.
rm -rf "$AGENT_DIR/bin" "$AGENT_DIR/lib"
mkdir -p "$AGENT_DIR"
cp -a "$AGENT_DATA$AGENT_DIR/." "$AGENT_DIR/"
install -m 0700 "$AGENT_DATA/bin/abb-cli" /bin/abb-cli
# abb-cli findet seine Bibliotheken über den eingebauten RPATH unter $AGENT_DIR/lib. revdep-rebuild (gentoolkit) wertet
# den RPATH nicht aus und meldet die Datei sonst als "Broken orphaned files". Die Maske nimmt nur diese eine Datei aus.
mkdir -p "$(dirname "$REVDEP_MASK")"
echo 'SEARCH_DIRS_MASK="/bin/abb-cli /usr/bin/abb-cli"' > "$REVDEP_MASK"
install -D -m 0644 "$AGENT_DATA/etc/systemd/system/$SERVICE.service" "/etc/systemd/system/$SERVICE.service"
# Der Agent liest hier, welche Modulversion er erwartet (wie in build.sh).
sed -i "s/\"version\": \"${ORIG_SYNOSNAP_VERSION}\"/\"version\": \"${SYNOSNAP_VERSION}\"/" "$AGENT_DIR/data/DRIVER_INFO"
grep -qF "\"version\": \"${SYNOSNAP_VERSION}\"" "$AGENT_DIR/data/DRIVER_INFO" || fail "DRIVER_INFO: Ersetzung der Treiberversion hat nicht gegriffen"

systemctl daemon-reload
systemctl enable "$SERVICE"
systemctl restart "$SERVICE"
systemctl is-active --quiet "$SERVICE" || fail "Dienst $SERVICE läuft nicht, siehe journalctl -u $SERVICE"
ok "Agent ${AGENT_VERSION} installiert, Dienst läuft"

echo
info "Anmelden am NAS: abb-cli -c    Status: abb-cli -s"
info "Kernel-Updates: 'make install' (kernel-install) baut das Modul über $KERNEL_HOOK neu."
info "Ohne kernel-install nach jedem Kernel-Neubau: $SELF_COPY --rebuild-module <Kernel>"
