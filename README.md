> **Hinweis:** Dieses Projekt steht in keiner Verbindung zu Synology Inc. und wird von Synology weder unterstützt noch gebilligt.
> Es gibt keinen Support. Benutzung auf eigene Gefahr.

# abb-linux-agent

[![Kompiliertest](https://github.com/mthax/abb-linux-agent/actions/workflows/kompiliertest.yml/badge.svg?branch=main)](https://github.com/mthax/abb-linux-agent/actions/workflows/kompiliertest.yml)

**Synology Active Backup for Business Agent für Proxmox, Fedora, Gentoo und neuere Linux-Kernel.**

Dieser Fork von [Peppershade/abb-linux-agent](https://github.com/Peppershade/abb-linux-agent) ist entstanden, um den Agenten auf **Proxmox VE und Proxmox Backup Server** installieren zu können. Synologys Installer bricht dort ab, weil die Kernel-Header auf Proxmox anders heißen, und Synologys Kernelmodul unterstützt keine Kernel über 6.14. Seit Release 1.1.0 gibt es zusätzlich einen Weg für **Gentoo**, wo Synologys Installer mangels `dpkg` gar nicht läuft; er ist noch in Arbeit. Release 1.2.0 bringt **Fedora** dazu, mit neu gepackten RPM-Paketen.

Der Agent sichert einen Linux-Rechner blockweise auf ein Synology-NAS. Dafür baut er auf dem Rechner per DKMS das Kernelmodul `synosnap`. Das Repository enthält die geänderten Modulquellen, je ein Build-Skript für Debian und Fedora, das Synologys Original-Installer damit neu packt, und für Gentoo ein Installationsskript, das ohne `dpkg` und DKMS auskommt.

| | |
|---|---|
| Wofür | Proxmox VE, Proxmox Backup Server sowie Debian und Ubuntu mit Kernel über 6.14; Fedora 45 ([Fedora](#fedora)); Gentoo ist in Arbeit ([Gentoo](#gentoo)) |
| Gesichert | ext2, ext3, ext4 und XFS, auch auf LVM. **Nicht ZFS, nicht Btrfs**; auf Proxmox also das System des Hosts, nicht die Gäste ([Einzelheiten](#unterstützte-dateisysteme)) |
| Stand | Release 1.2.0: Synology-Agent 3.2.4-5568 vom 21.12.2026 mit unveränderten Programmen, Kernelmodul `synosnap` 0.12.1206 |
| Neu in 1.2.0 | Fedora mit eigenem Build-Skript für Synologys RPM-Installer, von DKMS signiertem Modul und Hinweis bei Secure Boot; Kompiliertest gegen einen Fedora-Kernel. Das Kernelmodul ist gegenüber 1.0.5 unverändert |
| Getestet | Installation, Voll- und inkrementelle Sicherung auf Proxmox VE 9, Proxmox Backup Server 4 und Ubuntu 26.04, Neustart auf beiden Proxmox-Systemen. Auf Gentoo bisher nur Installation, Laden des Moduls, Start des Dienstes und ein Kernel-Neubau mit Neustart, noch keine Sicherung. Auf Fedora 45 mit Secure Boot Installation, Aktualisierung, Entfernen, Eintrag des Schlüssels und Start mit dem Modul aus dem Initramfs, aber noch keine Anmeldung und keine Sicherung. Die Wiederherstellung nirgends ([Einzelheiten](#getestet)) |

## Schnellstart

Auf dem Zielrechner (Debian, Ubuntu oder Proxmox, x86_64). Vorher einen Rückweg schaffen: Snapshot oder Sicherung. Für Fedora und Gentoo gelten eigene Abläufe, siehe [Fedora](#fedora) und [Gentoo](#gentoo).

```bash
sudo apt install git unzip wget
git clone --branch v1.2.0 https://github.com/mthax/abb-linux-agent.git
cd abb-linux-agent
wget -O original.zip 'https://global.synologydownload.com/download/Utility/ActiveBackupBusinessAgent/3.2.4-5568/Linux/x86_64/Synology%20Active%20Backup%20for%20Business%20Agent-3.2.4-5568-x64-deb.zip'
unzip original.zip -d original
bash build-tools/build.sh original/install.run
sudo bash install.run
sudo abb-cli -c
```

Prüfen:

```bash
sudo dkms status
sudo abb-cli -s
```

- `wget` lädt Synologys Original-Installer 3.2.4-5568 (Linux, x64, deb) aus dem [Synology-Archiv](https://archive.synology.com/download/Utility/ActiveBackupBusinessAgent/3.2.4-5568). `build.sh` packt ihn mit dem Modul dieses Forks neu und bricht ab, wenn es nicht genau diese Fassung ist.
- `abb-cli -c` fragt nach Adresse, Benutzer und Kennwort des NAS und entfällt bei einer Aktualisierung. `abb-cli -h` zeigt alle Befehle.
- `dkms status` soll `synosnap/0.12.1206, <Kernel>, x86_64: installed` zeigen.
- Jeden Schritt mit Prüfungen und erwarteten Ausgaben, bis zur geprüften Sicherung, beschreibt die [ANLEITUNG.md](ANLEITUNG.md).

## Unterstützte Dateisysteme

Welche Dateisysteme gesichert werden, bestimmt Synologys Agent. Dieser Fork ändert daran nichts. Laut [Synology](https://kb.synology.com/en-us/DSM/help/ActiveBackup/activebackup_business_requireandlimit?version=7) gilt für Linux:

| | |
|---|---|
| Dateisysteme | ext2, ext3, ext4, XFS |
| Geräte | `/dev/sdX`, `/dev/hdX`, `/dev/vdX`, `/dev/nvmeX`, `/dev/mdX` |
| Nicht gesichert | Laufwerke mit 4Kn-Sektoren, externe Geräte |
| Ziel auf dem NAS | Volume mit Btrfs |

- Das Agentenprogramm 3.2.4 kennt selbst keine weiteren Dateisysteme; es erkennt daneben nur LVM, Swap und VFAT.
- Volumes auf LVM werden gesichert, obwohl Synologys Geräteliste sie nicht nennt (im eigenen Betrieb mit ext4 auf LVM belegt).
- Auf Proxmox wird deshalb nur das System auf ext4 oder XFS erfasst. Für ZFS-Pools und die Volumes der Gäste auf LVM-Thin einen anderen Weg vorsehen.

## Getestet

Stand 31.12.2026, mit Release 1.0, wo nichts anderes dabeisteht. Die Releases 1.0.1 bis 1.0.5 ändern am Modul nur die Antwort auf einen doppelten `IOCTL_TRANSITION_INC`, Fehlerzweige (Zählung nach einem Lesefehler, Freigabe einer Sperre, Aufräumen eines Speicherbereichs) und den Download des Debug-Pakets in `genconfig.sh`. Im Betrieb belegt sind davon Release 1.0.3 (Proxmox Backup Server 4) und der Stand von Release 1.0.5 (Proxmox VE 9), siehe Tabelle; die geänderten Fehlerzweige selbst sind nur am Quelltext geprüft, der Download des Debug-Pakets nur mit Attrappen. Release 1.1.0 ändert das Modul nicht (weiter 0.12.1206); neu sind dort der reproduzierbare Build, mit dem die Tests auf Proxmox VE 9 liefen, und der Weg für [Gentoo](#gentoo). Auch Release 1.2.0 ändert das Modul nicht; neu ist der Weg für [Fedora](#fedora).

**Vor dem produktiven Einsatz selbst testen:** zuerst auf einem Rechner installieren, der sich zurücksetzen lässt (Snapshot oder Sicherung), dort sichern und eine Wiederherstellung prüfen.

| Was | Wo | Ergebnis |
|---|---|---|
| Kompiliertest per DKMS | die vier Kernel des [Kompiliertests](#kompiliertest) | Modul baut, `vermagic` passt zum Zielkernel |
| Installer bauen (`build.sh`) | Debian 13 | Der gebaute Installer weicht nur an den vorgesehenen Stellen von Synologys Original ab; Programme, Rechte und Besitzer des Agentenpakets sind gleich |
| Neuinstallation | Proxmox Backup Server 4, Kernel `7.3.9-1-pve` | Installer holt `proxmox-headers-<Kernel>`, das Metapaket der Kernelserie und `dkms`; keine Debian-Header |
| DKMS-Bau und Laden des Moduls | Proxmox Backup Server 4, Kernel `7.3.9-1-pve` | ohne Fehler im Kernel-Log |
| Aktualisierung von Agent 3.2.0-5055 mit `synosnap` 0.12.12 des Upstreams | Ubuntu 26.04, Kernel `7.0.0-56-generic` | altes Modul entladen und entfernt, neues gebaut und geladen, Agent bleibt an der NAS angemeldet |
| Aktualisierung bei zwei installierten Kerneln | Ubuntu 26.04, laufend `7.0.0-48-generic`, dazu `7.0.0-56-generic` | Modul für beide Kernel gebaut, Initramfs beider Kernel erneuert |
| Anmeldung an der NAS (`abb-cli -c`) | NAS mit Active Backup for Business 3.2.3 | angenommen, obwohl der Agent neuer ist |
| Vollsicherung des Systemvolumes | Proxmox Backup Server 4, ext4 auf LVM, rund 16 GB | abgeschlossen in rund drei Minuten, ohne Fehler im Kernel-Log; Swap und eine Platte mit ZFS wurden wie erwartet ausgelassen |
| Vollsicherung nach der Aktualisierung | Ubuntu 26.04, Kernel `7.0.0-56-generic` und `7.0.0-48-generic`, jeweils `/boot` (ext4) und `/` (ext4 auf LVM) | abgeschlossen, ohne Fehler im Kernel-Log; nach dem Modulwechsel wie erwartet als Vollsicherung (251 GB in rund neun Minuten auf dem zweiten Rechner) |
| Inkrementelle Folgesicherung | Ubuntu 26.04, Kernel `7.0.0-56-generic` | baut auf der Änderungsverfolgung des Moduls auf und ist nach gut einer Minute abgeschlossen |
| Inkrementelle Folgesicherung | Proxmox Backup Server 4, Kernel `7.3.9-1-pve`, Release 1.0.3 | baut auf der Änderungsverfolgung des Moduls auf und ist nach 25 Sekunden abgeschlossen, ohne Fehler im Kernel-Log und im Protokoll des Agenten |
| Neustart | Proxmox Backup Server 4, Kernel `7.3.9-1-pve`, Release 1.0.3 | Modul wird aus dem Initramfs geladen und übernimmt die Änderungsverfolgung (`journal merged`), ohne Fehler im Kernel-Log; der Agent bleibt angemeldet, die nächste Sicherung läuft inkrementell weiter |
| Installation | Proxmox VE 9, Kernel `7.3.11-1-pve`, Stand nach Release 1.0.5 (Modul 0.12.1206, reproduzierbarer Build) | Installer läuft ohne Fehler durch, installiert die Proxmox-Header, DKMS baut das Modul, es lädt und liegt im Initramfs, der Dienst des Agenten läuft; danach Anmeldung am NAS und erste Vollsicherung des Hostsystems (27 GB in rund anderthalb Minuten) und eine inkrementelle Folgesicherung ohne Fehler im Kernel-Log |
| Neustart | Proxmox VE 9, Kernel `7.3.11-1-pve`, Stand nach Release 1.0.5 (Modul 0.12.1206) | Modul wird aus dem Initramfs geladen und übernimmt die Änderungsverfolgung (`journal merged: 13 records applied, 0 dropped`), das Gerät bleibt im inkrementellen Modus, der Agent meldet sich wieder am NAS an; die erste Sicherung danach steht noch aus |
| Modul bauen, laden, entladen | Gentoo, selbst gebauter Kernel `7.4.0-gentoo`, gcc 16.2, Modul 0.12.1206 | baut ohne Warnung und ohne Änderung am Quelltext, erkennt dieselben Kernel-Merkmale wie für `7.3.11-1-pve`; lädt und entlädt ohne Fehler im Kernel-Log |
| Installation mit `install-gentoo.sh` | Gentoo, Kernel `7.4.0-gentoo`, systemd, `/` auf XFS, kein Initramfs | Modul geladen, Dienst des Agenten läuft, `abb-cli -s` meldet „No connection found“; erneute Installation über den vorhandenen Stand ohne Fehler |
| Wächter und Haken für Kernel-Updates | Gentoo, Kernel `7.4.0-gentoo`, Haken von Hand und durch ein echtes `make install` aufgerufen | ein Modul mit falscher Kernel-Kennung wird nicht geladen; der Haken baut es neu, lässt ein geladenes Modul unberührt und bricht bei einem Fehler nicht ab |
| Kernel-Neubau und Neustart | Gentoo, Kernel `7.4.0-gentoo` unter gleicher Version neu gebaut, Modul 0.12.1206, Agent nicht angemeldet | `make install` baut das Modul für den neuen Kernel; nach dem Neustart lädt `systemd-modules-load` es, der Dienst des Agenten läuft, keine fehlgeschlagene Unit |
| Installer bauen (`build-rpm.sh`) | Fedora 45 | zwei Läufe unter verschiedenen Bedingungen bitgleich; die Pakete weichen nur bei den Modulquellen, der Version und `DRIVER_INFO` von Synologys Originalen ab; ein fremdes oder verändertes Original wird abgelehnt |
| Installation mit Secure Boot, Schlüssel nicht eingetragen | Fedora 45 Server, Kernel `7.3.11-300.fc45.x86_64`, SELinux „enforcing“, `/` auf XFS über LVM | Installer läuft ohne Fehler durch, DKMS baut und signiert das Modul, es liegt im Initramfs, der Dienst des Agenten läuft; der Kernel lehnt das Modul wie erwartet ab, und der Installer nennt die Schritte dafür. SELinux hat Agent und Modul nichts verweigert |
| Erneute Installation, erzwungene Neuinstallation, Aktualisierung auf eine höhere Modulversion | dieselbe Fedora-VM, Modul nicht geladen | gleicher Stand bleibt unangetastet; bei höherer Version wird das Modul ersetzt und die Version beim Agenten nachgetragen, dessen Daten bleiben erhalten |
| Schlüssel eintragen, Neustart mit dem Modul | dieselbe Fedora-VM, Modul 0.12.1206, `/` auf XFS über LVM, Agent nicht angemeldet | `mokutil --test-key` meldet `is already enrolled`; das Modul lädt beim Start aus dem Initramfs, und Synologys Initramfs-Skript läuft mit `/` auf XFS über LVM ohne Fehler durch (im Kernel-Log `root block device`, `lvm vgchange`, `mounting … as xfs`). Das System ist `running`, keine Unit ist fehlgeschlagen (`systemd-modules-load` aktiv), der Dienst des Agenten läuft, `/` ist normal `rw` eingehängt, SELinux hat nichts verweigert, und der Agent hat das Initramfs nicht noch einmal neu gebaut. `abb-cli -s` meldet „No connection found“ |
| Entfernen mit `dnf remove` | dieselbe Fedora-VM, Modul nicht geladen | Pakete, DKMS-Modul, SELinux-Modul, Dienst und der Teil im Initramfs sind weg, es bleiben nur leere Ordner und der Schlüssel von DKMS |

Noch nicht getestet:

- Neustart unter Ubuntu (auf Proxmox belegt, siehe Tabelle)
- Aus- und Einhängen eines gesicherten Volumes im laufenden Betrieb
- gezielte Schreiblast während der Sicherung (belegt ist nur der normale Betrieb der Rechner)
- Gentoo: Installation, Laden des Moduls und Start des Dienstes laufen auf Kernel `7.4.0-gentoo` ([Gentoo](#gentoo)); auch nach einem Kernel-Neubau mit `make install` und Neustart; Anmeldung, Sicherung und ein Neustart mit laufender Änderungsverfolgung sind dort nicht getestet
- Fedora: Anmeldung am NAS, Voll- und Folgesicherung, Übernahme der Änderungsverfolgung über einen Neustart (es gab noch keine Sicherung), Kernel-Update mit Neubau durch DKMS; RHEL, Rocky und Alma
- Kernel-Update mit Neubau durch DKMS
- XFS, ext2 und ext3
- Secure Boot mit eingetragenem Schlüssel auf Debian, Ubuntu und Proxmox (auf Fedora belegt: Signatur, Ablehnung ohne Schlüssel, Eintrag und Laden beim Start)
- Deinstallation auf Debian, Ubuntu, Proxmox und Gentoo

Nicht getestet und nicht geplant: die Wiederherstellung, weder einzelner Dateien noch des ganzen Rechners. Zu viel hängt dabei von Hardware, Startverfahren und Aufbau der Datenträger ab; ein Test hier würde nur einen kleinen Teil der Fälle abdecken. Wer sich auf die Sicherung verlassen will, prüft die Wiederherstellung auf dem eigenen System.

Bekannte Auffälligkeiten:

- Bis Release 1.0 lehnte das Modul den zweiten Wechsel in den inkrementellen Modus ab, den der Agent nach jeder Sicherung anfordert, wie Synologys Original. Im Kernel-Log stand dann `device specified is not in active snapshot mode: -22`, im Protokoll des Agenten `Failed to transition`. Das war nur eine Meldung; seit Release 1.0.1 meldet das Modul Erfolg, die Zeilen entfallen (mit Release 1.0.3 belegt).
- Auf einem Host mit Containern (Proxmox VE) schreibt das Modul `failed to find the dentry in current mount namespace: -2` ins Kernel-Log, im Betrieb vereinzelt, beim Start der Container nach einem Neustart gehäuft (45 Zeilen in fünf Minuten bei zehn Containern). Die Zeile entsteht, wenn ein Dateisystem aus einem anderen Mount-Namensraum auf nur lesend umgehängt wird; der Aufruf geht danach unverändert an den Kernel. Auf die Sicherung des Hosts hatte das keine Auswirkung. Auf Gentoo mit systemd 262 steht die Zeile auch ohne Container einige Male im Kernel-Log, beim Start der ersten Dienste nach dem Laden des Moduls. Auf Fedora 45 ohne Container steht sie beim Start 16-mal im Kernel-Log (Sekunde 1 bis 6), ohne Folgen.

## Kompiliertest

Der Kompiliertest baut das Modul per DKMS gegen diese Kernel, ohne den Synology-Installer und ohne etwas zu installieren oder zu laden:

| Kernel | Distribution |
|---|---|
| `7.3.9-1-pve` | Proxmox Backup Server 4 |
| `7.3.11-1-pve` | Proxmox VE 9 |
| `7.0.14-36-pve` | Proxmox VE 9, Proxmox Backup Server 4 |
| `7.0.0-56-generic` | Ubuntu 26.04 |
| `7.3.11-300.fc45.x86_64` | Fedora 45 |

- Ein bestandener Test heißt nur, dass das Modul baut. Sicherung und Wiederherstellung prüft kein automatischer Test.
- Es gibt ihn zweimal mit denselben Kerneln, Images und Bauschritten: `.gitlab-ci.yml` für das GitLab-Projekt, in dem entwickelt wird, und `.github/workflows/kompiliertest.yml` für den öffentlichen Spiegel bei GitHub. Das Abzeichen oben und die [Läufe in GitHub Actions](https://github.com/mthax/abb-linux-agent/actions/workflows/kompiliertest.yml) zeigen das Ergebnis.
- Kernel ergänzt man in beiden Dateien. Auslöser und Einzelheiten in [FORK.md](FORK.md#kompiliertest).
- Die Kernel-Tabelle des Upstreams (6.12 bis 7.0) gilt für dessen Modul auf der älteren Synology-Basis und ist nicht übertragbar.

## Was der Fork ändert

- **Proxmox:** Auf Kerneln mit der Endung `-pve` verlangt der Installer `proxmox-headers-<Kernel>` und das Metapaket der Kernelserie statt `linux-headers-<Kernel>`. Besonderheiten im Betrieb, etwa Kernel-Updates und der Wechsel der Kernelserie, stehen in [FORK.md](FORK.md#proxmox).
- **Neuere Kernel:** `freeze_super()` mit drittem Argument (ab 6.17), kein eigenes Flag mehr auf Bit 28 von `bio->bi_opf` (der Kernel belegt es selbst; in 6.17 und 6.18 führte das zu beschädigten Dateien), Ersatz für `strncpy()` (fehlt ab 7.3).
- **Eigene Modulversion:** `0.12.1206` statt `0.12.12`, damit dpkg und DKMS das Modul von Synologys Original unterscheiden.
- **Geprüfte Eingabe:** Der Build bricht ab, wenn der Original-Installer nicht die erwartete Fassung ist.
- **Korrekturen am Modul (Releases 1.0.1 bis 1.0.5):** keine Fehlermeldung mehr beim zweiten Wechsel in den inkrementellen Modus, drei Fehlerzweige berichtigt (Zählung nach einem Lesefehler, Freigabe einer Sperre, Aufräumen eines Speicherbereichs), und `genconfig.sh` lädt das Debug-Paket über `apt-get download` mit Echtheitsprüfung.
- **Installer:** Der Agent wird auch bei gleicher Agentenversion neu installiert, wenn sich nur das Modul geändert hat; der Build ist reproduzierbar (ab Release 1.1.0).
- **Fedora (ab Release 1.2.0):** eigenes Build-Skript für Synologys RPM-Installer; das Modul signiert DKMS, bei Secure Boot sagt der Installer, was zu tun ist, siehe [Fedora](#fedora).
- **Gentoo (ab Release 1.1.0, in Arbeit):** eigenes Installationsskript ohne `dpkg` und DKMS, mit Haken für Kernel-Updates, siehe [Gentoo](#gentoo).

Alle Änderungen mit Fundstellen, das Versionsschema und der Abgleich mit dem Upstream stehen in [FORK.md](FORK.md).

## Voraussetzungen auf dem Zielrechner

Für Fedora und Gentoo gelten andere Voraussetzungen, siehe [Fedora](#fedora) und [Gentoo](#gentoo).

- x86_64, Debian, Ubuntu oder Proxmox mit `apt` und `dpkg`
- Zugriff auf die Paketquellen: Der Installer installiert die Kernel-Header, `dkms` und `make` selbst.
- `gcc`
- `/boot/System.map-<Kernel>` für den Kernel, für den gebaut wird
- Secure Boot: Das Modul ist nicht mit einem vertrauenswürdigen Schlüssel signiert. Entweder Secure Boot abschalten oder einen eigenen Schlüssel eintragen, siehe [FORK.md](FORK.md#proxmox).

## Bauen

Gilt für Debian, Ubuntu und Proxmox. Auf Fedora baut `build-rpm.sh` das `install.run` ([Fedora](#fedora)), auf Gentoo wird keines gebaut ([Gentoo](#gentoo)).

Voraussetzungen für `build-tools/build.sh`: Linux mit `dpkg-deb`, `tar`, `gzip` und `sha256sum`. Der Build ist reproduzierbar: Derselbe Stand ergibt aus demselben Original bitgleich dasselbe `install.run`, das Skript gibt am Ende dessen SHA-256-Summe aus. Gebaut werden kann auf dem Zielrechner oder auf einem anderen Rechner; dann `install.run` hinüberkopieren.

Das Skript:

1. entpackt den Original-Installer und prüft die SHA-256-Summen der beiden enthaltenen Pakete,
2. ersetzt im Paket `synosnap` die Quellen durch die aus `build-tools/patches/synosnap/`, setzt die Modulversion und lässt den automatischen DKMS-Bau ab Debian 12 eingeschaltet,
3. trägt im Agentenpaket die Modulversion in die Datei `DRIVER_INFO` ein; sonst bleibt das Paket unverändert,
4. ersetzt im Installationsskript die feste Paketliste durch `kernel_packages.sh` und bindet `agent_driver_info.sh` ein, damit der Agent auch bei gleicher Agentenversion neu installiert wird, wenn sich nur das Kernelmodul geändert hat,
5. schreibt das neue `install.run` in das aktuelle Verzeichnis (oder nach `OUTPUT_DIR`).

Das gebaute `install.run` enthält proprietäre Programme von Synology. Es gehört nicht in dieses Repository und wird nicht öffentlich weitergegeben.

## Installieren und aktualisieren

Erstinstallation und Aktualisierung laufen auf Debian, Ubuntu und Proxmox gleich, mit `sudo bash install.run`. Auf Fedora ebenso, mit dem dort gebauten Installer ([Fedora](#fedora)), auf Gentoo mit `install-gentoo.sh` ([Gentoo](#gentoo)).

- Bei einer Aktualisierung ersetzt der Installer den Agenten, wenn dessen Build-Nummer größer ist als die installierte, und das Modul, wenn dessen Version größer ist.
- Das Paket „Active Backup for Business“ auf dem NAS sollte mindestens so neu sein wie der Agent.
- Nach einem Wechsel des Moduls ist die erste Sicherung laut Synology eine Vollsicherung.
- Nicht während einer laufenden Sicherung aktualisieren.

## Fedora

**Stand:** Bauen, Installieren, Aktualisieren und Entfernen sind auf einer VM mit Fedora 45 Server getestet (Kernel `7.3.11-300.fc45.x86_64`, Secure Boot an, SELinux „enforcing“). Der Eintrag des Schlüssels und der Neustart sind ebenfalls getestet: Das Modul lädt beim Start aus dem Initramfs, der Dienst läuft. **Nicht getestet** sind dort bisher Anmeldung am NAS, Voll- und Folgesicherung, die Änderungsverfolgung über einen Neustart, ein Kernel-Update mit DKMS-Neubau und andere Red-Hat-artige Systeme. Das Modul lädt mit Secure Boot erst, wenn der Schlüssel eingetragen ist. Aufbau und Gründe stehen in [FORK.md](FORK.md#fedora).

Synology bietet für Red-Hat-artige Systeme einen eigenen Installer mit RPM-Paketen an, offiziell für Fedora 38 bis 42. Auf Fedora 45 lehnt `rpm` diese Pakete ab, und das enthaltene Modul unterstützt den Kernel nicht. `build-tools/build-rpm.sh` packt sie mit dem Modul dieses Forks neu. Es entstehen echte RPM-Pakete: Sie stehen in der Paketdatenbank, DKMS baut das Modul bei Kernel-Updates neu, und `dnf remove` entfernt sie wieder.

### Installieren

Vorher einen Rückweg schaffen (Snapshot der VM oder Sicherung). Der laufende Kernel muss der neueste aus den Paketquellen sein, weil Fedora nur für diesen die Header (`kernel-devel`) bereithält; sonst zuerst `sudo dnf upgrade` und neu starten.

```bash
sudo dnf install git unzip rpm-build cpio
git clone --branch v1.2.0 https://github.com/mthax/abb-linux-agent.git
cd abb-linux-agent
curl -fL -o original.zip 'https://global.synologydownload.com/download/Utility/ActiveBackupBusinessAgent/3.2.4-5568/Linux/x86_64/Synology%20Active%20Backup%20for%20Business%20Agent-3.2.4-5568-x64-rpm.zip'
unzip original.zip -d original
bash build-tools/build-rpm.sh original/install.run
sudo bash install.run
```

- Den RPM-Installer laden (`…-x64-rpm.zip`), nicht den für Debian. `build-rpm.sh` bricht ab, wenn es nicht genau diese Fassung ist.
- Gebaut wird als normaler Benutzer, auf dem Zielrechner oder einem anderen Fedora. Das dauert rund 40 Sekunden.
- Der Installer holt `kernel-devel` für den laufenden Kernel, `make`, `bc` und `dkms` selbst; `gcc` kommt als Abhängigkeit mit.

Prüfen:

```bash
rpm -q synosnap synology-active-backup-business-linux-service
sudo dkms status
modinfo -F signer synosnap
lsmod | grep synosnap
sudo abb-cli -s
```

- `dkms status` zeigt `synosnap/0.12.1206, <Kernel>, x86_64: installed`, `modinfo` zeigt `DKMS module signing key`.
- `abb-cli -s` meldet vor der Anmeldung `No connection found`.
- Zeigt `lsmod` nichts, ist meistens Secure Boot der Grund (nächster Abschnitt).

Ohne Secure Boot, oder wenn der Schlüssel schon eingetragen ist, folgt die Anmeldung mit `sudo abb-cli -c`.

### Secure Boot

Ob es an ist, zeigt `mokutil --sb-state`. DKMS signiert das Modul beim Bau mit einem eigenen Schlüssel. Solange dieser nicht eingetragen ist, lehnt der Kernel das Modul ab (`Key was rejected by service`), und es gibt keine Sicherung. Der Installer läuft trotzdem durch und nennt am Ende diese Schritte:

```bash
sudo mokutil --import /var/lib/dkms/mok.pub
sudo reboot
```

1. `mokutil` fragt nach einem Einmalkennwort; es wird nur für den nächsten Start gebraucht.
2. Beim Neustart erscheint **an der Konsole des Rechners** (nicht per SSH erreichbar) ein blauer Bildschirm (MOK-Manager). Dort **innerhalb weniger Sekunden eine beliebige Taste drücken**, sonst startet der Rechner normal weiter. Dann: „Enroll MOK“, „Continue“, „Yes“, Kennwort eingeben, „Reboot“. Wurde keine Taste gedrückt, beide Befehle wiederholen.
3. Danach muss `lsmod | grep synosnap` das Modul zeigen, und `mokutil --test-key /var/lib/dkms/mok.pub` meldet `is already enrolled`.

Das ist einmal nötig, auch für spätere Kernel und Modulversionen, solange `/var/lib/dkms/mok.key` erhalten bleibt. Wer den Schlüssel einträgt, vertraut damit jedem Modul, das mit ihm signiert ist; die Datei `mok.key` ist nur für root lesbar und soll es bleiben.

Bis das Modul lädt, gilt `systemd-modules-load.service` als fehlgeschlagen, und der Agent versucht es bei jedem Start seines Dienstes noch einmal: Er ruft `dkms install` auf, und DKMS erneuert dabei das Initramfs. Nach der Installation deshalb erst neu starten, wenn `pgrep dracut` nichts mehr anzeigt.

### Kernel-Updates

DKMS baut das Modul bei `dnf upgrade` für den neuen Kernel, bevor dessen Initramfs entsteht. Die passenden Header kommen mit, weil `dkms` auf Fedora das Paket `kernel-devel-matched` mitbringt. Das ist aus den Paketen und Haken abgelesen, ein Kernel-Update selbst ist nicht getestet.

- Vor dem Neustart prüfen: `sudo dkms status` nennt den neuen Kernel mit `installed`.
- Fedora wechselt innerhalb einer Version auf neue Kernelserien (z. B. 7.3 auf 7.4), früher als Debian oder Proxmox. Baut das Modul dagegen nicht, startet der neue Kernel ohne Modul und damit ohne Sicherung. Dann den vorigen Kernel im Bootmenü wählen, bis es einen neuen Stand dieses Forks gibt. Auch wenn es baut, müssen die nachgebauten Kernelstrukturen zur neuen Serie passen ([Grenzen und Risiken](#grenzen-und-risiken)).

### Neuer Stand dieses Forks

Checkout aktualisieren, `build-rpm.sh` und `install.run` wie bei der Erstinstallation aufrufen. Der Installer ersetzt das Modul, wenn seine Version höher ist, und trägt sie beim Agenten ein; Anmeldung und Protokolle bleiben erhalten. Nicht während einer laufenden Sicherung.

### Entfernen

```bash
sudo dnf remove synology-active-backup-business-linux-service
sudo dnf remove synosnap
sudo rmdir /opt/Synology
```

- In dieser Reihenfolge: zuerst den Agenten, dann das Modul. `synosnap` entfernt auch das DKMS-Modul, das SELinux-Modul und seinen Teil im Initramfs, dazu die Snapshot-Daten auf den eingehängten Dateisystemen.
- `rpm` meldet dabei zweimal „remove failed“ für Dateien, die Synologys Skript schon selbst gelöscht hat; das ist harmlos.
- Es bleiben `dkms`, `kernel-devel` und die Bauwerkzeuge, der Schlüssel unter `/var/lib/dkms` und die leeren Ordner `/etc/kernel/postinst.d` und `/etc/kernel/prerm.d`.

### Grenzen auf Fedora

- Andere Red-Hat-artige Systeme (RHEL, CentOS Stream, Rocky, Alma) sind nicht getestet. RHEL 6 wird nicht unterstützt; Synologys altes Modul 0.10.19 dafür ist nicht enthalten.
- Synologys Installer legt vor dem Umbau eine Kopie des Initramfs an (`/boot/initramfs-<Kernel>.img.old-syno`). Auf Fedora taugt sie nicht als Rückweg: DKMS hat das Initramfs da schon mit dem Modul erneuert. Startet der Rechner nicht, den Rettungseintrag oder einen älteren Kernel im Bootmenü wählen.
- Die Pakete sind nicht signiert, `dnf upgrade` aktualisiert sie nicht.

## Gentoo

**Stand: in Arbeit.** Auf einer Gentoo-VM mit selbst gebautem Kernel `7.4.0-gentoo` laufen Bau und Laden des Moduls, die Installation und der Start des Agentendienstes. Der Haken für Kernel-Updates ist dort von Hand aufgerufen getestet; mit einem echten `make install` baut er das Modul für einen neu gebauten Kernel neu und lässt es bei unverändertem Kernel stehen, und nach dem Neustart in den neuen Kernel wird es geladen. Anmeldung am NAS, Sicherung und ein Neustart mit laufender Änderungsverfolgung sind noch nicht getestet. Aufbau und Gründe stehen in [FORK.md](FORK.md#gentoo).

Der Schnellstart oben gilt für Gentoo nicht: Es gibt dort kein `dpkg`, also auch kein `install.run`. Stattdessen installiert `build-tools/install-gentoo.sh` direkt aus Synologys Original, ohne DKMS.

### Voraussetzungen

- x86_64, systemd (OpenRC wird nicht unterstützt), `gcc`, `make`, `git`, `wget`, `unzip`; `ar` und `xz` sind auf Gentoo ohnehin da.
- `/` auf ext4 oder XFS ([Unterstützte Dateisysteme](#unterstützte-dateisysteme)).
- Der gebaute Kernelquellbaum, erreichbar als `/lib/modules/<Kernel>/build` (bei `make modules_install` aus `/usr/src/linux` ist das so), mit `.config` und `System.map`.
- Diese Kerneloptionen, fest eingebaut:

| Option | Wozu |
|---|---|
| `CONFIG_MODULES`, `CONFIG_MODULE_UNLOAD` | das Modul laden und beim Aktualisieren entladen |
| `CONFIG_FTRACE`, `CONFIG_FUNCTION_TRACER`, `CONFIG_DYNAMIC_FTRACE` | darüber hängt sich das Modul in die Mount-Aufrufe |
| `CONFIG_KPROBES` | Adressen von Kernelfunktionen ermitteln |
| `CONFIG_KALLSYMS`, `CONFIG_KALLSYMS_ALL` | Symbole des Kernels auflösen |

Setzen und prüfen (oder über `make menuconfig`; die Tracer stehen unter „Kernel hacking“):

```bash
cd /usr/src/linux
sudo scripts/config --enable MODULES --enable MODULE_UNLOAD --enable FTRACE --enable FUNCTION_TRACER --enable DYNAMIC_FTRACE --enable KPROBES --enable KALLSYMS --enable KALLSYMS_ALL
sudo make olddefconfig
grep -E "^CONFIG_(MODULES|MODULE_UNLOAD|FUNCTION_TRACER|DYNAMIC_FTRACE|KPROBES|KALLSYMS|KALLSYMS_ALL)=y" .config
```

`grep` muss sieben Zeilen zeigen. Danach den Kernel bauen, installieren und in ihn starten. Auf der Test-VM wurden die Optionen über `make menuconfig` gesetzt; der Weg über `scripts/config` ist nicht eigens getestet. Das Installationsskript prüft die Optionen selbst und bricht sonst ab.

Nicht nötig: ein Initramfs, DKMS, Modulsignaturen. Mit Secure Boot oder Kernel-Lockdown ist das nicht getestet.

### Installieren

Vorher einen Rückweg schaffen (Snapshot der VM oder Sicherung). Dann im laufenden Zielkernel:

```bash
git clone --branch v1.2.0 https://github.com/mthax/abb-linux-agent.git
cd abb-linux-agent
wget -O original.zip 'https://global.synologydownload.com/download/Utility/ActiveBackupBusinessAgent/3.2.4-5568/Linux/x86_64/Synology%20Active%20Backup%20for%20Business%20Agent-3.2.4-5568-x64-deb.zip'
unzip original.zip -d original
sudo bash build-tools/install-gentoo.sh original/install.run
sudo abb-cli -c
```

`install-gentoo.sh` gibt es ab Release 1.1.0. Das Skript endet mit `[ OK ] Agent 3.2.4-5568 installiert, Dienst läuft`. Prüfen:

```bash
lsmod | grep synosnap
cat /sys/module/synosnap/version
sudo cat /proc/synosnap-info
systemctl is-active synology-active-backup-business-linux-service
sudo abb-cli -s
```

- `/sys/module/synosnap/version` zeigt `0.12.1206`.
- `abb-cli -s` meldet vor der Anmeldung `No connection found`.
- Im Kernel-Log (`sudo dmesg | grep -i -E "synosnap|netlink"`) stehen nur `loading out-of-tree module taints kernel` und `netlink init`.

### Kernel neu bauen oder aktualisieren

Das Modul muss zu genau dem Kernelbau passen, mit dem der Rechner läuft, auch wenn sich die Versionsnummer nicht ändert. Passt es nicht, lädt ein Wächter es nicht ([Einzelheiten](FORK.md#der-wächter)); es gibt dann keine Sicherung, aber auch keinen Schaden.

**Automatisch:** Die Installation legt den Haken `/etc/kernel/install.d/95-synosnap.install` an. Ist `sys-kernel/installkernel` mit `USE=systemd` gebaut, ruft `make install` ihn über `kernel-install` auf, und er baut das Modul für den neuen Kernel. Der gewohnte Ablauf bleibt:

```bash
cd /usr/src/linux
sudo make -j"$(nproc)"
sudo make modules_install
sudo make install
sudo reboot
```

- Prüfen, ob `installkernel` so gebaut ist: `grep -c systemd /var/db/pkg/sys-kernel/installkernel-*/USE` zeigt `1`.
- In der Ausgabe von `make install` steht `[ OK ] Modul für '<Kernel> <Bauzeile>' abgelegt`, bei unverändertem Kernel stattdessen `… liegt schon bereit`. Je nach Einstellung zeigt `kernel-install` die Ausgabe der Haken nur mit `KERNEL_INSTALL_VERBOSE=1`.
- Vor dem Neustart prüfen: `cat /lib/modules/<Kernel>/extra/synosnap.built-for` zeigt die Version und die Bauzeile des neuen Kernels.
- Nach dem Neustart prüfen: `lsmod | grep synosnap` und `sudo abb-cli -s`.
- Reihenfolge einhalten: erst `make`, dann `make install`. Wer danach noch einmal baut, ruft auch `make install` noch einmal auf.
- Scheitert der Bau des Moduls, steht in der Ausgabe `synosnap: Modul fuer <Kernel> NICHT gebaut`. Der Kernel wird trotzdem installiert und startet, nur ohne Sicherung.

**Von Hand** (ohne `kernel-install`, oder wenn der Haken nicht gelaufen ist):

```bash
sudo /opt/synosnap/install-gentoo.sh --rebuild-module <Kernel>   # vor dem Neustart, für den neu gebauten Kernel
sudo /opt/synosnap/install-gentoo.sh --rebuild-module            # nach dem Neustart, für den laufenden Kernel
```

Woran man ein fehlendes Modul nach dem Neustart erkennt: `lsmod` zeigt `synosnap` nicht, `systemctl --failed` nennt `systemd-modules-load.service`, und im Kernel-Log steht `synosnap: Modul ist nicht fuer diesen Kernel gebaut`.

**Neue Kernelserie** (z. B. 7.4 auf 7.5): Vorher prüfen, ob das Modul dagegen baut und ob die nachgebauten Kernelstrukturen noch stimmen ([Grenzen und Risiken](#grenzen-und-risiken)). Bei `make oldconfig` die Optionen aus der Tabelle behalten.

### Neuer Stand dieses Forks

Checkout aktualisieren (`git pull`), bei einer neuen Synology-Basis das neue Original laden, dann das Skript wie bei der Erstinstallation aufrufen. Anmeldung und Protokolle des Agenten bleiben erhalten. Nicht während einer laufenden Sicherung; die erste Sicherung danach ist laut Synology eine Vollsicherung.

### Entfernen

```bash
sudo /opt/synosnap/install-gentoo.sh --uninstall
```

Entfernt Agent, Modul, Haken, Wächter und die Snapshot-Daten (`.synosnap_data`) auf den eingehängten Dateisystemen. Nicht getestet.

### Grenzen auf Gentoo

- Ohne Initramfs fehlt der Schritt, der auf Debian beim Start die Änderungsverfolgung übernimmt. Zu rechnen ist mit einer Vollsicherung nach jedem Neustart; getestet ist es nicht.
- Der Kompiliertest deckt Gentoo nicht ab. Jeder selbst konfigurierte Kernel ist ein eigener Fall.
- Portage kennt die installierten Dateien nicht; sie verschwinden nur über `--uninstall`.

## Deinstallieren

```bash
sudo dpkg -r synology-active-backup-business-linux-service
sudo dpkg -r synosnap
```

Auf Fedora stattdessen mit `dnf remove` ([Fedora](#entfernen)), auf Gentoo mit `sudo /opt/synosnap/install-gentoo.sh --uninstall` ([Gentoo](#gentoo)).

Bleibt nach einem gescheiterten Bau ein Rest in DKMS zurück:

```bash
sudo dkms remove synosnap/0.12.1206 --all
```

## Aufbau

```
build-tools/
  build.sh                  Build-Skript für Debian, Ubuntu und Proxmox
  build-rpm.sh              Build-Skript für Fedora (RPM-Pakete)
  install-gentoo.sh         Installation auf Gentoo ohne dpkg und DKMS, mit Haken für Kernel-Updates (in Arbeit)
  patches/
    variables.sh            Dateinamen und Versionen für den Installer
    kernel_packages.sh      Paketliste des Installers, mit Zweig für Proxmox
    agent_driver_info.sh    Agent neu installieren, wenn nur das Modul neu ist
    rpm/                    dasselbe für den RPM-Installer, dazu der Hinweis bei Secure Boot
    synosnap/               Quellen des Kernelmoduls
      configure-tests/      Tests, die die Fähigkeiten des Zielkernels erkennen
.gitlab-ci.yml              Kompiliertest in GitLab
.github/workflows/          Kompiliertest im GitHub-Spiegel
LICENSE                     GPL v2
ANLEITUNG.md                Schritt für Schritt von null bis zur geprüften Sicherung
FORK.md                     Herkunft, Abweichungen, Versionen, Upstream-Abgleich
TODO.md                     offene Aufgaben
changelog.md                Änderungen
verify_build.sh             prüft ein mit build.sh gebautes install.run gegen den Checkout und das Original
```

## Grenzen und Risiken

- Der Kernel bietet Modulen keine stabile Schnittstelle. Jede neue Kernelversion kann dazu führen, dass das Modul nicht mehr baut oder falsch arbeitet. Vor einem Kernel-Update den Kompiliertest um den neuen Kernel ergänzen.
- Das Modul greift tief in die Verarbeitung von Schreibzugriffen ein, bildet interne Kernelstrukturen nach und ruft Kernelfunktionen über Adressen aus der `System.map` auf. Fehler dort findet kein Compiler; sie können den Rechner einfrieren oder Daten beschädigen.
- Unter Schreiblast hält das Modul die alten Daten im Arbeitsspeicher, bis sie in der COW-Datei stehen; eine Obergrenze gibt es nicht, es gibt den Snapshot erst unter 5 % verfügbarem Speicher auf. Liegt eine Swap-Datei auf dem gesicherten Volume, braucht jede ausgelagerte Seite zuerst weiteren Speicher. Ein Rechner mit knappem Speicher kann sich so während der Sicherung festlaufen. Aus dem Quelltext hergeleitet und als Erklärung für einen früheren Hänger vermutet, nicht belegt. Abhilfe: genug Arbeitsspeicher, oder den Swap auf ein Volume legen, das nicht gesichert wird.
- Baut das Modul gegen einen neu installierten Kernel nicht, kann die Einrichtung des Kernelpakets scheitern und `apt` mit Fehler enden.

## Herkunft und Mitwirkende

- Upstream dieses Forks: [Peppershade/abb-linux-agent](https://github.com/Peppershade/abb-linux-agent). Von dort stammen das Build-Verfahren und die Anpassungen für die Kernel 6.15 bis 7.0.
- [Árpád Szász](https://github.com/arpadszasz): `TEMP_DIR`, Korrektur beim Entpacken, DKMS-Autoinstall ab Debian 12 (im Upstream).
- [noidvan](https://github.com/noidvan): Ursache und Korrektur der Datenbeschädigung ab Kernel 6.17 (im Upstream).
- Das Modul `synosnap` von Synology beruht auf [elastio-snap](https://github.com/Axcient/elastio-snap) (heute Axcient), das wiederum auf [dattobd](https://github.com/datto/dattobd) von Datto.

## Lizenz

Die Quellen des Kernelmoduls stehen unter der GPL v2 (`GPL-2.0-only`). Die Änderungen in diesem Repository stehen unter derselben Lizenz. Der Lizenztext steht in [LICENSE](LICENSE). Der Synology-Installer und die Programme des Agenten sind proprietär und nicht Teil dieses Repositorys.
