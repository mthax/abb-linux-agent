#!/bin/bash
# build.sh - Rebuild Synology Active Backup for Business Agent with kernel 6.15-7.3 patches
#
# Usage:
#   ./build.sh /path/to/original-install.run              # from original .run file
#   ./build.sh /path/to/extracted-directory                # from already-extracted dir
#
# Output: install.run in current directory (or $OUTPUT_DIR if set)
#
# Requirements: dpkg-deb, tar, gzip, makeself (optional, falls back to manual)
# Must run on Linux (or WSL).

set -euo pipefail
# Feste Rechte im Paket, unabhaengig von der umask des Aufrufers (AB25)
umask 022

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PATCHES_DIR="$SCRIPT_DIR/patches"
AGENT_VERSION="3.2.4-5568"
SYNOSNAP_VERSION="0.12.1204"
# Originale, auf denen die Patches beruhen. Andere Fassungen lehnt das Skript ab.
ORIG_SYNOSNAP_VERSION="0.12.12"
ORIG_AGENT_SHA256="4c77380a1ba955e2bf456e71d8ceff521b24c31b19768109978d502e3456f332"
ORIG_SYNOSNAP_SHA256="e26ee642caaf33c164595537aabae1c10b5b46d3ef6ef23c3c7b81d7851dfbf9"
OUTPUT_DIR="${OUTPUT_DIR:-$(pwd)}"
TEMP_DIR="${TEMP_DIR:-/tmp}"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
CYAN='\033[0;36m'
NC='\033[0m'

info()  { echo -e "${CYAN}[INFO]${NC} $*"; }
ok()    { echo -e "${GREEN}[ OK ]${NC} $*"; }
fail()  { echo -e "${RED}[FAIL]${NC} $*"; exit 1; }

# --- Validate input ---
if [ $# -lt 1 ]; then
    echo "Usage: $0 <original-install.run | extracted-directory>"
    echo ""
    echo "Examples:"
    echo "  $0 ./install.run"
    echo "  $0 ./Synology\\ Active\\ Backup\\ for\\ Business\\ Agent-3.2.4-5568-x64-deb/extracted"
    exit 1
fi

INPUT="$1"
WORKDIR=$(mktemp -d "$TEMP_DIR/abb-rebuild.XXXXXX")
trap 'rm -rf "$WORKDIR"' EXIT

info "Work directory: $WORKDIR"

# --- Step 1: Get extracted directory ---
if [ -d "$INPUT" ]; then
    # Input is a directory — check if it looks like the extracted payload
    if [ -f "$INPUT/install.sh" ] && [ -f "$INPUT/variables.sh" ]; then
        EXTRACTED="$INPUT"
        info "Using provided extracted directory: $EXTRACTED"
    elif [ -d "$INPUT/extracted" ]; then
        EXTRACTED="$INPUT/extracted"
        info "Using extracted subdirectory: $EXTRACTED"
    else
        fail "Directory doesn't look like an extracted installer. Expected install.sh + variables.sh"
    fi
elif [ -f "$INPUT" ]; then
    info "Extracting original install.run..."
    EXTRACTED="$WORKDIR/extracted"
    mkdir -p "$EXTRACTED"

    # The Synology .run is a shell script header + gzipped tar payload.
    # Find the line with __ARCHIVE_BELOW__ or the end of the shell header.
    # The original uses makeself-style format: skip N lines of shell header.
    SKIP_LINES=$(awk '/^__ARCHIVE_BELOW__/{print NR+1; exit}' "$INPUT" 2>/dev/null || true)

    if [ -n "$SKIP_LINES" ]; then
        tail -n+"$SKIP_LINES" "$INPUT" | tar xzf - -C "$EXTRACTED"
    else
        # Makeself format: offset is at a fixed line count in the header
        # Try to find the offset by looking for the payload marker
        SCRIPT_END_LINE=$(grep -a -n 'eval $finish; exit $res' "$INPUT" | sed -r 's/^([0-9]+?)\:.+$/\1/')
        OFFSET=$(head -n $SCRIPT_END_LINE "$INPUT" | wc -c | tr -d ' ')
        dd if="$INPUT" bs="$OFFSET" skip=1 2>/dev/null | gzip -cd | tar xf - -C "$EXTRACTED"
    fi

    if [ ! -f "$EXTRACTED/install.sh" ]; then
        fail "Extraction failed — install.sh not found in payload"
    fi
    ok "Extracted installer payload"
else
    fail "Input '$INPUT' is neither a file nor a directory"
fi

# --- Locate the original DEBs ---
ORIG_AGENT_DEB=$(find "$EXTRACTED" -maxdepth 1 -name "Synology Active Backup for Business Agent-*.deb" | head -1)
ORIG_SYNOSNAP_DEB=$(find "$EXTRACTED" -maxdepth 1 -name "synosnap-*.deb" | head -1)

[ -z "$ORIG_AGENT_DEB" ] && fail "Original agent DEB not found in $EXTRACTED"
[ -z "$ORIG_SYNOSNAP_DEB" ] && fail "Original synosnap DEB not found in $EXTRACTED"

info "Original agent DEB: $(basename "$ORIG_AGENT_DEB")"
info "Original synosnap DEB: $(basename "$ORIG_SYNOSNAP_DEB")"

# Verify it's the expected source version
echo "$ORIG_AGENT_SHA256  $ORIG_AGENT_DEB" | sha256sum -c --quiet - \
    || fail "Agent DEB ist nicht das Original ${AGENT_VERSION} von Synology (SHA-256 weicht ab)"
echo "$ORIG_SYNOSNAP_SHA256  $ORIG_SYNOSNAP_DEB" | sha256sum -c --quiet - \
    || fail "synosnap DEB ist nicht das Original ${ORIG_SYNOSNAP_VERSION} von Synology (SHA-256 weicht ab)"
ok "Originale geprüft: Agent ${AGENT_VERSION}, synosnap ${ORIG_SYNOSNAP_VERSION}"

# --- Step 2: Repackage synosnap DEB with patched sources ---
info "Repacking synosnap DEB with kernel 6.15-7.3 patches..."

SNAP_WORK="$WORKDIR/synosnap_repack"
mkdir -p "$SNAP_WORK"

dpkg-deb -R "$ORIG_SYNOSNAP_DEB" "$SNAP_WORK/repack"
chmod 0755 "$SNAP_WORK/repack/DEBIAN"

# Rename the source tree to the new version and update control/dkms.conf
ORIG_SNAP_SRC=$(find "$SNAP_WORK/repack/usr/src" -maxdepth 1 -name "synosnap-*" -type d | head -1)
[ -z "$ORIG_SNAP_SRC" ] && fail "synosnap source directory not found in unpacked DEB"
SNAP_SRC="$SNAP_WORK/repack/usr/src/synosnap-${SYNOSNAP_VERSION}"
if [ "$ORIG_SNAP_SRC" != "$SNAP_SRC" ]; then
    mv "$ORIG_SNAP_SRC" "$SNAP_SRC"
fi
sed -i "s/^Version: .*/Version: ${SYNOSNAP_VERSION}/" "$SNAP_WORK/repack/DEBIAN/control"
if [ -f "$SNAP_SRC/dkms.conf" ]; then
    sed -i "s/^PACKAGE_VERSION=.*/PACKAGE_VERSION=\"${SYNOSNAP_VERSION}\"/" "$SNAP_SRC/dkms.conf"
fi

# Copy all patched synosnap source files
info "  Copying patched configure-tests..."
for f in "$PATCHES_DIR/synosnap/configure-tests/feature-tests/"*; do
    dest="$SNAP_SRC/configure-tests/feature-tests/$(basename "$f")"
    sed 's/\r//' "$f" > "$dest"
    chmod 0644 "$dest"
done
sed 's/\r//' "$PATCHES_DIR/synosnap/configure-tests/config-tests" \
    > "$SNAP_SRC/configure-tests/config-tests"
sed 's/\r//' "$PATCHES_DIR/synosnap/configure-tests/symbol-tests" \
    > "$SNAP_SRC/configure-tests/symbol-tests"
chmod 0644 "$SNAP_SRC/configure-tests/config-tests" "$SNAP_SRC/configure-tests/symbol-tests"

info "  Copying patched source files..."
for f in genconfig.sh includes.h main.c extract_mount_params.c extract_mount_params.h \
         elastio-snap.h nl_debug.c nl_debug.h Makefile; do
    sed 's/\r//' "$PATCHES_DIR/synosnap/$f" > "$SNAP_SRC/$f"
    # Rechte nicht aus dem Checkout uebernehmen: der haengt von der umask beim Klonen ab (AB25)
    if [[ "$f" == *.sh ]]; then chmod 0755 "$SNAP_SRC/$f"; else chmod 0644 "$SNAP_SRC/$f"; fi
done

# Disable the Debian 12+ block in postinst that strips AUTOINSTALL="yes" from dkms.conf
# (ABB #11026 — without AUTOINSTALL, DKMS refuses to build the module automatically)
info "  Patching postinst: disabling Debian 12+ DKMS autoinstall removal..."
sed -i "s|sed -i '/AUTOINSTALL=\"yes\"/d' /usr/src/|# sed -i '/AUTOINSTALL=\"yes\"/d' /usr/src/|" \
    "$SNAP_WORK/repack/DEBIAN/postinst"

# Build the patched synosnap DEB
PATCHED_SYNOSNAP_DEB="$WORKDIR/synosnap-${SYNOSNAP_VERSION}.deb"
dpkg-deb --root-owner-group -b "$SNAP_WORK/repack" "$PATCHED_SYNOSNAP_DEB"
ok "Built patched synosnap DEB"

# --- Step 3: Repackage agent DEB, only the driver version in DRIVER_INFO changes ---
# Ist das Modul nicht geladen, ruft der Agent "dkms install synosnap/<version aus DRIVER_INFO>" auf und gibt auf, wenn das
# scheitert. Die Datei muss deshalb die Version des gepatchten Moduls nennen. Programme und Paketversion bleiben unverändert.
info "Repacking agent DEB with driver version ${SYNOSNAP_VERSION}..."

AGENT_WORK="$WORKDIR/agent_repack"
mkdir -p "$AGENT_WORK"

dpkg-deb -R "$ORIG_AGENT_DEB" "$AGENT_WORK/repack"
chmod 0755 "$AGENT_WORK/repack/DEBIAN"

DRIVER_INFO="$AGENT_WORK/repack/opt/Synology/ActiveBackupforBusiness/data/DRIVER_INFO"
sed -i "s/\"version\": \"${ORIG_SYNOSNAP_VERSION}\"/\"version\": \"${SYNOSNAP_VERSION}\"/" "$DRIVER_INFO"
grep -qF "\"version\": \"${SYNOSNAP_VERSION}\"" "$DRIVER_INFO" || fail "DRIVER_INFO: Ersetzung der Treiberversion hat nicht gegriffen"

# Build the patched agent DEB
PATCHED_AGENT_DEB="$WORKDIR/Synology Active Backup for Business Agent-${AGENT_VERSION}.deb"
dpkg-deb --root-owner-group -b "$AGENT_WORK/repack" "$PATCHED_AGENT_DEB"
ok "Built patched agent DEB (version ${AGENT_VERSION})"

# --- Step 4: Build the install.run self-extracting archive ---
info "Building install.run..."

PAYLOAD_DIR="$WORKDIR/payload"
mkdir -p "$PAYLOAD_DIR"

# Copy installer scripts from original
cp "$EXTRACTED/install.sh" "$PAYLOAD_DIR/"
cp "$EXTRACTED/dkms_common.postinst" "$PAYLOAD_DIR/"

# Proxmox-Unterstützung: Synologys install.sh verlangt fest linux-headers-<Kernel>. Die Zeile wird durch das Einbinden von
# kernel_packages.sh ersetzt. Steht sie im Original nicht genau einmal, bricht der Build ab.
info "  Patching install.sh: Paketliste aus kernel_packages.sh (Proxmox-Unterstützung)..."
if [ "$(grep -cxF 'packages=(linux-headers-$(uname -r) dkms make)' "$PAYLOAD_DIR/install.sh")" != "1" ]; then
    fail "install.sh: Zeile 'packages=(linux-headers-\$(uname -r) dkms make)' nicht genau einmal gefunden, Original geändert?"
fi
sed -i 's|^packages=(linux-headers-$(uname -r) dkms make)$|. ./kernel_packages.sh\n. ./agent_driver_info.sh|' "$PAYLOAD_DIR/install.sh"
grep -qxF '. ./kernel_packages.sh' "$PAYLOAD_DIR/install.sh" || fail "install.sh: Ersetzung der Paketliste hat nicht gegriffen"
sed 's/\r//' "$PATCHES_DIR/kernel_packages.sh" > "$PAYLOAD_DIR/kernel_packages.sh"

# Gleich danach wird agent_driver_info.sh eingebunden: Der Agent wird auch bei gleicher Agentenversion neu installiert,
# wenn seine DRIVER_INFO eine andere Modulversion nennt (Release mit neuem Modul, aber unverändertem Agenten).
grep -qxF '. ./agent_driver_info.sh' "$PAYLOAD_DIR/install.sh" || fail "install.sh: Einbinden von agent_driver_info.sh hat nicht gegriffen"
grep -q '^function check_and_install_service() {$' "$PAYLOAD_DIR/install.sh" || fail "install.sh: Funktion check_and_install_service nicht gefunden, Original geändert?"
sed 's/\r//' "$PATCHES_DIR/agent_driver_info.sh" > "$PAYLOAD_DIR/agent_driver_info.sh"

# Copy patched variables.sh (strip CRLF in case of Windows checkout)
sed 's/\r//' "$PATCHES_DIR/variables.sh" > "$PAYLOAD_DIR/variables.sh"

# Copy patched DEBs (with the names the installer expects from variables.sh)
cp "$PATCHED_SYNOSNAP_DEB" "$PAYLOAD_DIR/synosnap-${SYNOSNAP_VERSION}.deb"
cp "$PATCHED_AGENT_DEB" "$PAYLOAD_DIR/Synology Active Backup for Business Agent-${AGENT_VERSION}.deb"

OUTPUT_FILE="$OUTPUT_DIR/install.run"

# Try makeself first, fall back to manual tar+shell approach
if command -v makeself &>/dev/null; then
    info "Using makeself..."
    makeself --gzip "$PAYLOAD_DIR" "$OUTPUT_FILE" \
        "Synology Active Backup for Business Agent ${AGENT_VERSION}" \
        ./install.sh
else
    info "makeself not found, building archive manually..."
    PAYLOAD_TAR="$WORKDIR/payload.tar.gz"
    (cd "$PAYLOAD_DIR" && tar czf "$PAYLOAD_TAR" .)

    cat > "$OUTPUT_FILE" << 'HEADER'
#!/bin/bash
# Synology Active Backup for Business Agent - Patched installer
# Kernel 6.15-7.3 patches (3.2.4-5568, synosnap 0.12.1204)
echo "Synology Active Backup for Business Agent"
echo "Extracting..."

TMPDIR=$(mktemp -d)
ARCHIVE=$(awk '/^__ARCHIVE_BELOW__/ {print NR + 1; exit 0; }' "$0")

tail -n+${ARCHIVE} "$0" | tar xzf - -C "$TMPDIR"
if [ $? -ne 0 ]; then
    echo "Error extracting archive"
    exit 1
fi

echo "Running installer..."
cd "$TMPDIR"
bash ./install.sh "$@"
RET=$?
cd /
rm -rf "$TMPDIR"
exit $RET

__ARCHIVE_BELOW__
HEADER

    cat "$PAYLOAD_TAR" >> "$OUTPUT_FILE"
    chmod +x "$OUTPUT_FILE"
fi

ok "Created: $OUTPUT_FILE"
ls -lh "$OUTPUT_FILE"

echo ""
info "Done! Deploy with:  sudo bash install.run"
