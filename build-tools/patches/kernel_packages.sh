# Pakete, die vor dem Bau des Kernelmoduls installiert sein müssen. install.sh bindet diese Datei anstelle seiner festen
# Zeile packages=(...) ein; die Ersetzung macht build.sh.
kernel=$(uname -r)

if [[ "$kernel" == *-pve ]]; then
	# Proxmox: eigene Header-Pakete, linux-headers-<Kernel> gibt es dort nicht. Beide stehen vor dkms, weil dkms sonst
	# über seine Empfehlungen die unpassenden Debian-Header (linux-headers-amd64) nachzieht.
	series=$(echo "$kernel" | cut -d. -f1,2) # 7.3.9-1-pve -> 7.3
	packages=(
		"proxmox-headers-${kernel}"
		# Metapaket der Serie, bringt bei Kernel-Updates die neuen Header mit. Das "+" heißt für apt nur "installieren".
		# Es verhindert, dass die Prüfung in install.sh (grep nach dem Namensanfang) proxmox-headers-7.3.9-1-pve für das
		# Metapaket proxmox-headers-7.3 hält und es auslässt.
		"proxmox-headers-${series}+"
		dkms
		make
	)
else
	# Unverändert wie im Original von Synology.
	packages=(linux-headers-${kernel} dkms make)
fi
