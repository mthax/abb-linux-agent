# RPM-Gegenstück zu patches/agent_driver_info.sh: Agentenpaket bei gleicher Agentenversion neu installieren, wenn es eine
# andere Treiberversion nennt. install.sh bindet diese Datei vor seiner Paketliste ein; die Zeile setzt build-rpm.sh.
# Der Grund steht in patches/agent_driver_info.sh.
SYNO_DRIVER_INFO="/opt/Synology/ActiveBackupforBusiness/data/DRIVER_INFO"

# Synologys Funktion unter anderem Namen behalten und zuerst unverändert ausführen.
eval "$(declare -f check_and_install_service | sed '1s/^check_and_install_service/syno_check_and_install_service/')"

function check_and_install_service() {
	syno_check_and_install_service || return $?

	# Die Build-Nummer des Agenten ist das Release des RPM-Pakets.
	local version=$(rpm -q --qf '%{RELEASE}' "${AGENT_PACKAGE_NAME}")

	# Nur bei gleicher Build-Nummer: Ein neuerer Agent bleibt unangetastet, ein älterer ist oben schon ersetzt worden. Und nur,
	# wenn das Modul dieses Installers installiert ist: Ein neueres lässt install.sh stehen, dann passt dessen DRIVER_INFO.
	if [[ "${version}" == "${AGENT_VERSION}" ]] \
		&& [[ "$(rpm -q --qf '%{VERSION}' "${DATTOBD_PACKAGE_NAME}")" == "${DATTOBD_VERSION}" ]] && [[ -f "${SYNO_DRIVER_INFO}" ]] \
		&& ! grep -qF "\"version\": \"${DATTOBD_VERSION}\"" "${SYNO_DRIVER_INFO}"; then
		echo " * installed agent service names another snapshot driver version, reinstalling agent service"
		force_reinstall_rpm "${AGENT_PACKAGE}"
		return $?
	fi

	return 0
}
