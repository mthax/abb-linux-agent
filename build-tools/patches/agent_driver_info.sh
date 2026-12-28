# Agentenpaket bei gleicher Agentenversion neu installieren, wenn es eine andere Treiberversion nennt. install.sh bindet
# diese Datei nach kernel_packages.sh ein; die Zeile setzt build.sh.
#
# Grund: Synologys install.sh installiert den Agenten nur, wenn seine Build-Nummer steigt. Bringt ein Release dieses Forks
# nur ein neues Kernelmodul mit, bliebe der installierte Agent stehen und seine Datei DRIVER_INFO nennte weiter die alte
# Modulversion. Ist das Modul einmal nicht geladen, ruft der Agent "dkms install synosnap/<Version aus DRIVER_INFO>" auf
# und gibt auf, weil es diese Version nicht mehr gibt.
SYNO_DRIVER_INFO="/opt/Synology/ActiveBackupforBusiness/data/DRIVER_INFO"

# Synologys Funktion unter anderem Namen behalten und zuerst unverändert ausführen.
eval "$(declare -f check_and_install_service | sed '1s/^check_and_install_service/syno_check_and_install_service/')"

function check_and_install_service() {
	syno_check_and_install_service || return $?

	local result=($(dpkg -l | grep ${AGENT_PACKAGE_NAME}))
	local version=$(echo ${result[2]} | cut -d- -f2)

	# Nur bei gleicher Build-Nummer: Ein neuerer Agent bleibt unangetastet, ein älterer ist oben schon ersetzt worden.
	if [[ "${version}" == "${AGENT_VERSION}" ]] && [[ -f "${SYNO_DRIVER_INFO}" ]] \
		&& ! grep -qF "\"version\": \"${DATTOBD_VERSION}\"" "${SYNO_DRIVER_INFO}"; then
		echo " * installed agent service names another snapshot driver version, reinstalling agent service"
		install_deb "${AGENT_PACKAGE}"
		return $?
	fi

	return 0
}
