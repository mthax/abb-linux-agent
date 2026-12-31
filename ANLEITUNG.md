# Anleitung: von null bis zur geprüften Sicherung

Diese Anleitung führt Schritt für Schritt vom leeren Rechner bis zur ersten geprüften Sicherung. Sie gilt für Release 1.2.0 (Agent 3.2.4-5568, Kernelmodul `synosnap` 0.12.1206) auf Proxmox VE, Proxmox Backup Server, Debian und Ubuntu.

Für Fedora und Gentoo gilt diese Anleitung nicht; dort gibt es kein `dpkg` und eigene Wege, siehe [README, Fedora](README.md#fedora) und [README, Gentoo](README.md#gentoo).

Was mit diesem Stand getestet ist und was nicht, steht in der [README](README.md#getestet). Schritte, die hier beschrieben, aber von uns noch nicht getestet sind, sind als solche markiert.

> Das Kernelmodul greift tief in die Verarbeitung von Schreibzugriffen ein. Ein Fehler kann den Rechner einfrieren oder Daten beschädigen. Zuerst auf einem Rechner ausprobieren, der sich zurücksetzen lässt.

## Überblick

| Schritt | Wo | Dauer |
|---|---|---|
| [1. NAS vorbereiten](#1-nas-vorbereiten) | NAS | wenige Minuten |
| [2. Zielrechner prüfen](#2-zielrechner-prüfen) | Zielrechner | wenige Minuten |
| [3. Rückweg schaffen](#3-rückweg-schaffen) | Zielrechner oder Hypervisor | je nach Weg |
| [4. Installer bauen](#4-installer-bauen) | beliebiges Debian, Ubuntu oder Proxmox | unter einer Minute |
| [5. Installieren](#5-installieren) | Zielrechner | 3 bis 8 Minuten |
| [6. Installation prüfen](#6-installation-prüfen) | Zielrechner | eine Minute |
| [7. Mit dem NAS verbinden](#7-mit-dem-nas-verbinden) | Zielrechner | eine Minute |
| [8. Erste Sicherung](#8-erste-sicherung) | NAS und Zielrechner | je nach Datenmenge |
| [9. Folgesicherung prüfen](#9-folgesicherung-prüfen) | NAS und Zielrechner | wenige Minuten |
| [10. Wiederherstellung testen](#10-wiederherstellung-testen) | NAS | je nach Umfang |
| [11. Neustart testen](#11-neustart-testen) | Zielrechner | wenige Minuten |

Die Dauern stammen aus unseren Tests und hängen vom Rechner ab.

## 1. NAS vorbereiten

- Auf dem NAS ist das Paket „Active Backup for Business“ installiert und aktiviert. Es sollte mindestens so neu sein wie der Agent. In unserem Test nahm ein NAS mit 3.2.3 den Agenten 3.2.4 trotzdem an.
- Es gibt ein DSM-Konto, mit dem sich der Agent anmelden darf. Welche Rechte es braucht, steht in Synologys [Admin Guide für Linux](https://kb.synology.com/en-us/UG/Synology_ABB_admin_guide_Linux/4).
- Der Zielrechner erreicht das NAS auf **TCP-Port 5510**. Liegt eine Firewall dazwischen, braucht sie eine Freigabe dafür.
- QuickConnect funktioniert für den Agenten nicht. Nötig ist ein Name oder eine IP-Adresse, unter der das NAS direkt erreichbar ist.
- Das Ziel der Sicherung liegt auf einem Btrfs-Volume des NAS.

Erreichbarkeit vom Zielrechner aus prüfen (`nas.example.com` durch die eigene Adresse ersetzen):

```bash
timeout 5 bash -c '</dev/tcp/nas.example.com/5510' && echo offen || echo "nicht erreichbar"
```

## 2. Zielrechner prüfen

```bash
uname -m
uname -r
lsblk -f
ls /boot/System.map-$(uname -r)
df -h / /boot
mokutil --sb-state
```

Worauf es ankommt:

| Prüfung | Erwartet | Sonst |
|---|---|---|
| `uname -m` | `x86_64` | Der Agent läuft nur auf x86_64 |
| `uname -r` | ein Kernel aus der Tabelle im [Kompiliertest](README.md#kompiliertest) oder ein naher Verwandter | Für andere Kernel zuerst den Kompiliertest ergänzen |
| `lsblk -f` | die zu sichernden Volumes sind ext2, ext3, ext4 oder XFS, auch auf LVM | ZFS und Btrfs sichert der Agent nicht; sie werden stillschweigend ausgelassen |
| `System.map` | die Datei ist da | Ohne sie baut das Modul nicht |
| `df -h` | einige hundert MB frei auf `/` und rund 100 MB je Kernel auf `/boot` | Der Installer legt eine Kopie jedes Initramfs an |
| `mokutil --sb-state` | `SecureBoot disabled` oder Befehl nicht vorhanden | Mit Secure Boot lädt das unsignierte Modul nicht, siehe [FORK.md](FORK.md#proxmox). Nicht getestet |

Außerdem:

- Der Rechner braucht Zugriff auf seine Paketquellen. Der Installer holt die Kernel-Header, `dkms` und `make` selbst; `gcc` kommt mit `dkms`.
- Auf Proxmox wird nur das System des Hosts gesichert, nicht die Gäste und keine Daten auf ZFS.
- Ist schon ein älterer Agent installiert, sind die Schritte dieselben. Der Installer ersetzt Agent und Modul, die Anmeldung am NAS bleibt erhalten, Schritt 7 entfällt. Die erste Sicherung danach ist eine Vollsicherung. Getestet von Agent 3.2.0-5055 mit dem Modul des Upstreams aus.

## 3. Rückweg schaffen

Vor der Installation einen Weg zurück schaffen:

- Virtuelle Maschine: einen Snapshot anlegen.
- Physischer Rechner: eine Sicherung mit einem anderen Werkzeug, und ein Weg an die Konsole, falls der Rechner nicht mehr startet.

Der Installer legt neben jedes neu erzeugte Initramfs die vorherige Fassung als `/boot/initrd.img-<Kernel>.old-syno`. Startet der Rechner nicht mehr, lässt sich diese Datei von einem Rettungssystem aus zurückkopieren.

Die Installation nicht in ein Zeitfenster legen, in dem auf dem Rechner andere Sicherungen oder schwere Aufgaben laufen.

## 4. Installer bauen

Gebaut wird auf einem beliebigen Debian, Ubuntu oder Proxmox, als normaler Benutzer. Das kann der Zielrechner selbst sein.

Werkzeuge und Quellen holen:

```bash
sudo apt install git unzip
git clone --branch v1.2.0 https://github.com/mthax/abb-linux-agent.git
cd abb-linux-agent
```

Den Original-Installer **3.2.4-5568 für Linux (x64, deb)** aus dem [Synology-Archiv](https://archive.synology.com/download/Utility/ActiveBackupBusinessAgent/3.2.4-5568) laden. Es ist ein Zip, darin liegen `install.run` und eine `README`. Das Zip in den Ordner `abb-linux-agent` legen, dann:

```bash
mkdir -p original out
unzip /pfad/zum/heruntergeladenen.zip -d original
OUTPUT_DIR="$PWD/out" bash build-tools/build.sh original/install.run
```

Erwartet: Die letzte Zeile lautet `Done! Deploy with:  sudo bash install.run`, und der fertige Installer liegt unter `out/install.run`.

- Das Skript bricht ab, wenn das Original nicht genau die erwartete Fassung ist. Dann die Version des Downloads prüfen.
- Was das Skript am Original ändert, steht in der [README](README.md#bauen).
- `out/install.run` enthält proprietäre Programme von Synology. Nicht weitergeben und nicht in ein Repository legen.

Wurde nicht auf dem Zielrechner gebaut, den Installer dorthin kopieren:

```bash
scp out/install.run benutzer@zielrechner:
```

## 5. Installieren

Auf dem Zielrechner, als root:

```bash
sudo bash install.run 2>&1 | tee install.log
```

Der Installer fragt nichts. Er

1. installiert die Kernel-Header, `dkms` und `make` (auf Proxmox `proxmox-headers-<Kernel>` und das Metapaket der Kernelserie),
2. installiert das Paket `synosnap`, baut das Modul per DKMS und lädt es,
3. erzeugt das Initramfs der betroffenen Kernel neu,
4. installiert den Agenten und startet seinen Dienst.

Erwartet: Die letzte Zeile beginnt mit `The installation is complete.`

Die Verbindung nicht trennen, solange der Installer läuft. Wer über eine unsichere Verbindung arbeitet, startet ihn in `tmux` oder `screen`.

## 6. Installation prüfen

```bash
dpkg -l | grep -E 'synosnap|synology-active'
sudo dkms status
cat /sys/module/synosnap/version
systemctl is-active synology-active-backup-business-linux-service
sudo dmesg | tail -20
```

| Prüfung | Erwartet |
|---|---|
| `dpkg -l` | beide Pakete mit `ii`: `synosnap` 0.12.1206 und `synology-active-backup-business-linux-service` 3.2.4-5568 |
| `dkms status` | `synosnap/0.12.1206, <Kernel>, x86_64: installed` für den laufenden Kernel |
| Modulversion | `0.12.1206` |
| Dienst | `active` |
| Kernel-Log | `module verification failed … tainting kernel` ist erwartet, weil das Modul nicht signiert ist. Sonst keine Fehler |

Steht bei `dkms status` kein `installed`, ist der Bau gescheitert. Das Protokoll liegt unter `/var/lib/dkms/synosnap/0.12.1206/build/make.log`.

## 7. Mit dem NAS verbinden

```bash
sudo abb-cli -c
```

Der Befehl fragt nach der Adresse des NAS, dem Benutzernamen und dem Kennwort. Das Kennwort nicht mit der Option `-p` übergeben, es stünde sonst im Verlauf der Shell.

Danach:

```bash
sudo abb-cli -s
```

Erwartet: Adresse des NAS, Benutzername und ein `Service Status`.

Auf dem NAS erscheint der Rechner jetzt in Active Backup for Business unter den physischen Servern bei Linux. Das NAS legt aus seiner Vorlage selbst eine Sicherungsaufgabe an. **Sofort prüfen, wann diese Aufgabe laut Zeitplan läuft**, und den Zeitplan und die Aufbewahrung an den eigenen Bedarf anpassen. In unserem Test plante das NAS die erste Sicherung ungefragt für die folgende Nacht.

## 8. Erste Sicherung

Die erste Sicherung von Hand starten und dabei zusehen: auf dem NAS in Active Backup for Business die Aufgabe des Rechners auswählen und die Sicherung starten.

Auf dem Zielrechner mitlesen:

```bash
sudo watch -n 10 'abb-cli -s | grep "Service Status"; cat /proc/loadavg'
sudo dmesg -w
```

| Was | Erwartet |
|---|---|
| `Service Status` während der Sicherung | `Backing up... - <übertragen> / <gesamt>` |
| `Service Status` am Ende | `Idle - Completed` |
| Kernel-Log | keine Fehler außer der unten genannten Zeile |
| NAS | die Version erscheint in der Aufgabe als erfolgreich |

Bis Release 1.0 stand am Ende im Kernel-Log `device specified is not in active snapshot mode: -22` und im Protokoll des Agenten `Failed to transition`. Das war nur eine Meldung; seit Release 1.0.1 entfallen die Zeilen. Auf einem Host mit Containern kann `failed to find the dentry in current mount namespace: -2` im Kernel-Log stehen, nach einem Neustart beim Start der Container auch gehäuft, ohne Auswirkung auf die Sicherung (siehe [README](README.md#getestet)).

Unsere Messwerte zur Einordnung: 16 GB in rund drei Minuten, 251 GB in rund neun Minuten. Die Last auf dem Rechner stieg dabei spürbar.

Das Protokoll des Agenten liegt unter `/opt/Synology/ActiveBackupforBusiness/data/log/log.txt`.

## 9. Folgesicherung prüfen

Eine zweite Sicherung starten. Sie soll inkrementell laufen, also nur Geändertes übertragen, und deutlich schneller fertig sein als die erste.

```bash
sudo grep -E 'CBT context|changed bitmap' /opt/Synology/ActiveBackupforBusiness/data/log/log.txt | tail -5
```

| Zeile im Protokoll | Bedeutung |
|---|---|
| `Initializing CBT context … based on …`, danach kein Fehler | inkrementell über die Änderungsverfolgung des Moduls |
| `failed to get changed bitmap` | diese Sicherung lief als Vollsicherung. Direkt nach einem Wechsel des Moduls ist das erwartet, sonst nicht |

Getestet unter Ubuntu 26.04, auf Proxmox Backup Server 4 und auf Proxmox VE 9.

## 10. Wiederherstellung testen

**Mit diesem Fork nicht getestet und nicht geplant** (Begründung in der [README](README.md#getestet)); den Test macht jeder auf dem eigenen System. Eine Sicherung ist erst belegt, wenn sich daraus etwas zurückholen lässt. Synology bietet zwei Wege:

- Einzelne Dateien und Ordner: über das [Active Backup for Business Portal](https://kb.synology.com/en-global/DSM/help/ActiveBackup/activebackupforbusinessportal?version=7) auf dem NAS, zurück an den alten Ort oder als Download. Als erster Test genügt eine einzelne Datei, deren Inhalt man mit dem Original vergleicht.
- Der ganze Rechner oder ein Volume: nur mit Synologys Wiederherstellungsmedium für Linux (ISO), siehe [Admin Guide, Wiederherstellung](https://kb.synology.com/en-eu/UG/Synology_ABB_admin_guide_Linux/5). Den Test auf einer leeren Test-VM machen, nicht auf dem Original.

Laut Synology lassen sich symbolische Links über das Portal nicht zurückholen.

## 11. Neustart testen

Getestet auf einem Proxmox Backup Server 4 (Release 1.0.3) und auf Proxmox VE 9 (Stand von Release 1.0.5), unter Ubuntu noch nicht. Das Modul liegt im Initramfs und wird beim Start geladen. Nach einem Neustart prüfen:

```bash
cat /sys/module/synosnap/version
sudo abb-cli -s
sudo dmesg | grep -i synosnap | tail
```

Danach noch eine Sicherung laufen lassen.

## Im Betrieb

- **Kernel-Update:** DKMS baut das Modul für den neuen Kernel selbst, wenn dessen Header installiert sind. Vor dem Neustart mit `dkms status` prüfen, ob für den neuen Kernel `installed` dasteht. Vor einem Sprung auf eine neue Kernelversion den [Kompiliertest](README.md#kompiliertest) um diesen Kernel ergänzen. Noch nicht getestet.
- **Kernel-Update scheitert am Modul:** Baut das Modul gegen den neuen Kernel nicht, endet DKMS mit einem Fehler, das Kernelpaket bleibt unkonfiguriert und `apt` bricht ab. Der laufende Kernel ist davon nicht betroffen, der Rechner startet weiter mit ihm. Ausweg: das Modul entfernen und die Paketeinrichtung abschließen, siehe [unten](#wenn-etwas-nicht-klappt). Danach gibt es keine Sicherungen mehr, bis ein Stand dieses Forks den neuen Kernel unterstützt und neu installiert ist. Aus den Paketskripten von DKMS und Kernelpaket hergeleitet, nicht getestet.
- **Proxmox, neue Kernelserie** (zum Beispiel 7.3 auf 7.4): Die Header der neuen Serie kommen nicht von selbst mit. Die nötigen Schritte stehen in [FORK.md](FORK.md#proxmox).
- **Neuer Stand dieses Forks:** Installer neu bauen und wie in Schritt 5 installieren. Die Anmeldung am NAS bleibt, die erste Sicherung danach ist eine Vollsicherung. Nicht während einer laufenden Sicherung aktualisieren.
- **Aktualisierung durch das NAS:** Nach unserer Erfahrung mit Active Backup for Business 3.2.3 aktualisiert das NAS Linux-Agenten nicht von selbst. Täte es das doch, käme Synologys Original ohne die Änderungen dieses Forks.
- **Deinstallieren:** siehe [README](README.md#deinstallieren). Nicht getestet.

## Wenn etwas nicht klappt

| Anzeichen | Wo nachsehen |
|---|---|
| `build.sh` bricht mit einer Prüfsumme ab | falsche Version des Originals geladen |
| Installer endet mit einem Fehler von `apt` | Paketquellen des Rechners; auf Proxmox muss eine Quelle mit `proxmox-headers-<Kernel>` eingerichtet sein |
| `dkms status` ohne `installed` | `/var/lib/dkms/synosnap/0.12.1206/build/make.log`; fehlt `System.map` oder passt der Kernel nicht |
| Kernel-Update bricht ab, `apt` meldet einen Fehler von DKMS für `synosnap` | `sudo dpkg -r synosnap`, dann `sudo dpkg --configure -a`; der Agent bleibt installiert, sichert aber erst wieder, wenn das Modul neu installiert ist |
| Modul lädt nicht | `sudo modprobe synosnap`, dann `sudo dmesg \| tail`; bei Secure Boot siehe [FORK.md](FORK.md#proxmox) |
| `abb-cli -c` findet das NAS nicht | Port 5510, Firewall, Adresse; QuickConnect geht nicht |
| `abb-cli` meldet einen Fehler am Dienst | `sudo systemctl restart synology-active-backup-business-linux-service` |
| Sicherung bricht ab | Protokoll des Agenten und `sudo dmesg`; beides vor einem Neustart sichern |

Dieses Projekt bietet keinen Support.
