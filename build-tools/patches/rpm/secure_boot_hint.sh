# Läuft als letzter Schritt des RPM-Installers: Ist Secure Boot an und der Schlüssel von DKMS nicht eingetragen, lehnt der
# Kernel das Modul ab. Synologys Installer meldet trotzdem Erfolg; deshalb steht hier, was noch zu tun ist.
[ -d /sys/module/synosnap ] && exit 0
command -v mokutil >/dev/null || exit 0
LC_ALL=C mokutil --sb-state 2>/dev/null | grep -q '^SecureBoot enabled' || exit 0

# Pfad wie in dkms: Vorgabe, in /etc/dkms/framework.conf(.d) überschreibbar
mok_certificate=/var/lib/dkms/mok.pub
for conf in /etc/dkms/framework.conf /etc/dkms/framework.conf.d/*.conf; do
	[ -f "$conf" ] && . "$conf"
done

echo
echo "****"
if LC_ALL=C mokutil --test-key "$mok_certificate" 2>/dev/null | grep -q 'is already enrolled'; then
	echo "The snapshot driver is NOT loaded although its signing key is enrolled. See: dmesg | grep -i synosnap"
else
	echo "Secure Boot is enabled and the DKMS signing key is not enrolled yet."
	echo "The snapshot driver is installed but NOT loaded, backups will not work until you do this:"
	echo "  1. sudo mokutil --import $mok_certificate    (choose a one-time password)"
	echo "  2. sudo reboot"
	echo "  3. at the console of this machine: Enroll MOK > Continue > Yes, enter the password, reboot"
	echo "  4. lsmod | grep synosnap"
fi
echo "****"
exit 0
