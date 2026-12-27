> **Hinweis:** Dieses Projekt steht in keiner Verbindung zu Synology Inc. und wird von Synology weder unterstützt noch gebilligt.
> Es gibt keinen Support. Benutzung auf eigene Gefahr.

# abb-linux-agent

[![Kompiliertest](https://github.com/mthax/abb-linux-agent/actions/workflows/kompiliertest.yml/badge.svg?branch=main)](https://github.com/mthax/abb-linux-agent/actions/workflows/kompiliertest.yml)

**Synology Active Backup for Business Agent für Proxmox und neuere Linux-Kernel.**

Dieser Fork von [Peppershade/abb-linux-agent](https://github.com/Peppershade/abb-linux-agent) ist entstanden, um den Agenten auf **Proxmox VE und Proxmox Backup Server** installieren zu können. Synologys Installer bricht dort ab: Er verlangt das Paket `linux-headers-<Kernel>`, das auf Proxmox `proxmox-headers-<Kernel>` heißt. Dazu kommen Anpassungen des Kernelmoduls an Kernel über 6.14, die Synologys Original nicht unterstützt.

| | |
|---|---|
| Wofür | Proxmox VE, Proxmox Backup Server sowie Debian und Ubuntu mit Kernel über 6.14 |
| Gesicherte Dateisysteme | **ext2, ext3, ext4 und XFS**, auch auf LVM. **Nicht ZFS, nicht Btrfs** |
| Auf Proxmox | Gesichert wird das System des Hosts. Gäste und Daten auf ZFS werden nicht gesichert |
| Stand | Release 1.0: Basis Synology 3.2.4-5568, Kernelmodul `synosnap` 0.12.1201. Auf Proxmox Backup Server 4 und Ubuntu 26.04 installiert und gesichert; Wiederherstellung noch nicht getestet |

**Anleitung:** Schritt für Schritt vom leeren Rechner bis zur geprüften Sicherung in [ANLEITUNG.md](ANLEITUNG.md).

Der Agent sichert einen Linux-Rechner blockweise auf ein Synology-NAS. Dafür baut er auf dem Rechner per DKMS das Kernelmodul `synosnap`. Das Repository enthält die geänderten Modulquellen und ein Build-Skript, das Synologys Original-Installer damit neu packt. Der Original-Installer selbst liegt nicht im Repository.

## Unterstützte Dateisysteme

Welche Dateisysteme gesichert werden, bestimmt Synologys Agent. Dieser Fork ändert daran nichts. Laut [Synology](https://kb.synology.com/en-us/DSM/help/ActiveBackup/activebackup_business_requireandlimit?version=7) gilt für Linux:

| | |
|---|---|
| Dateisysteme | ext2, ext3, ext4, XFS |
| Geräte | `/dev/sdX`, `/dev/hdX`, `/dev/vdX`, `/dev/nvmeX`, `/dev/mdX` |
| Nicht gesichert | Laufwerke mit 4Kn-Sektoren, externe Geräte |
| Ziel auf dem NAS | Volume mit Btrfs |

- Das Agentenprogramm 3.2.4 kennt selbst nur ext2, ext3, ext4 und XFS und erkennt daneben LVM, Swap und VFAT.
- Volumes auf LVM mit einem dieser Dateisysteme werden gesichert, obwohl Synologys Geräteliste sie nicht nennt (im eigenen Betrieb mit ext4 auf LVM belegt).
- **ZFS und Btrfs werden nicht gesichert.** Auf Proxmox heißt das: Das System auf ext4 oder XFS wird erfasst, ZFS-Pools und die Volumes der Gäste auf LVM-Thin nicht. Dafür einen anderen Weg vorsehen.

## Stand

| | |
|---|---|
| Basis | Synology Active Backup for Business Agent 3.2.4-5568 vom 21.12.2026 |
| Agent | 3.2.4-5568, Programme unverändert von Synology |
| Kernelmodul | `synosnap` 0.12.1201: Synologys 0.12.12 mit den Änderungen dieses Forks |
| Getestet | siehe [Getestet](#getestet) |

**Vor dem produktiven Einsatz selbst testen:** zuerst auf einem Rechner installieren, der sich zurücksetzen lässt (Snapshot oder Sicherung), dort sichern und eine Wiederherstellung prüfen. Was getestet ist und was nicht, steht unter [Getestet](#getestet).

## Getestet

Stand 28.12.2026, alles mit Release 1.0 (Agent 3.2.4-5568, `synosnap` 0.12.1201).

| Was | Wo | Ergebnis |
|---|---|---|
| Kompiliertest per DKMS | `7.3.9-1-pve`, `7.3.11-1-pve`, `7.0.14-36-pve`, `7.0.0-56-generic` | Modul baut, `vermagic` passt zum Zielkernel |
| Installer bauen (`build.sh`) | Debian 13 | Der gebaute Installer weicht nur an den vorgesehenen Stellen von Synologys Original ab; Programme, Rechte und Besitzer des Agentenpakets sind gleich |
| Neuinstallation | Proxmox Backup Server 4, Kernel `7.3.9-1-pve` | Installer holt `proxmox-headers-<Kernel>`, das Metapaket der Kernelserie und `dkms`; keine Debian-Header |
| DKMS-Bau und Laden des Moduls | Proxmox Backup Server 4, Kernel `7.3.9-1-pve` | ohne Fehler im Kernel-Log |
| Aktualisierung von Agent 3.2.0-5055 mit `synosnap` 0.12.12 des Upstreams | Ubuntu 26.04, Kernel `7.0.0-56-generic` | altes Modul entladen und entfernt, neues gebaut und geladen, Agent bleibt an der NAS angemeldet |
| Aktualisierung bei zwei installierten Kerneln | Ubuntu 26.04, laufend `7.0.0-48-generic`, dazu `7.0.0-56-generic` | Modul für beide Kernel gebaut, Initramfs beider Kernel erneuert |
| Anmeldung an der NAS (`abb-cli -c`) | NAS mit Active Backup for Business 3.2.3 | angenommen, obwohl der Agent neuer ist |
| Vollsicherung des Systemvolumes | Proxmox Backup Server 4, ext4 auf LVM, rund 16 GB | abgeschlossen in rund drei Minuten, ohne Fehler im Kernel-Log; Swap und eine Platte mit ZFS wurden wie erwartet ausgelassen |
| Vollsicherung nach der Aktualisierung | Ubuntu 26.04, Kernel `7.0.0-56-generic` und `7.0.0-48-generic`, jeweils `/boot` (ext4) und `/` (ext4 auf LVM) | abgeschlossen, ohne Fehler im Kernel-Log; nach dem Modulwechsel wie erwartet als Vollsicherung (251 GB in rund neun Minuten auf dem zweiten Rechner) |
| Inkrementelle Folgesicherung | Ubuntu 26.04, Kernel `7.0.0-56-generic` | baut auf der Änderungsverfolgung des Moduls auf und ist nach gut einer Minute abgeschlossen |

Noch nicht getestet:

- inkrementelle Folgesicherung auf Proxmox
- Wiederherstellung, weder einzelner Dateien noch des ganzen Rechners
- Neustart mit dem Modul im Initramfs
- Kernel-Update mit Neubau durch DKMS
- Installation auf Proxmox VE
- XFS, ext2 und ext3
- Secure Boot
- Deinstallation

Bekannte Auffälligkeit: Nach der Sicherung fordert der Agent den Wechsel in den inkrementellen Modus zweimal an. Den zweiten Aufruf lehnt das Modul ab, wie Synologys Original. Im Kernel-Log steht dann `device specified is not in active snapshot mode: -22`, im Protokoll des Agenten `Failed to transition`. Die Sicherung wird trotzdem als abgeschlossen gemeldet, und die folgende Sicherung läuft inkrementell. Es ist also nur eine Meldung im Protokoll.

## Kernel

Der Kompiliertest baut das Modul gegen diese Kernel:

| Kernel | Distribution |
|---|---|
| `7.3.9-1-pve` | Proxmox Backup Server 4 |
| `7.3.11-1-pve` | Proxmox VE 9 |
| `7.0.14-36-pve` | Proxmox VE 9, Proxmox Backup Server 4 |
| `7.0.0-56-generic` | Ubuntu 26.04 |

- Ob der Test für einen Kernel besteht, zeigen das Abzeichen oben und die [Läufe in GitHub Actions](https://github.com/mthax/abb-linux-agent/actions/workflows/kompiliertest.yml).
- Ein bestandener Test heißt nur, dass das Modul baut. Ob Snapshots und Sicherungen funktionieren, zeigt er nicht.
- Die Kernel-Tabelle des Upstreams (6.12 bis 7.0) gilt für dessen Modul auf der älteren Synology-Basis und ist nicht übertragbar.

## Was der Fork ändert

- **Proxmox:** Auf Kerneln mit der Endung `-pve` verlangt der Installer `proxmox-headers-<Kernel>` und das Metapaket der Kernelserie.
- **Neuere Kernel:** `freeze_super()` mit drittem Argument (ab 6.17), kein eigenes Flag mehr auf Bit 28 von `bio->bi_opf` (der Kernel belegt es selbst; in 6.17 und 6.18 führte das zu beschädigten Dateien), Ersatz für `strncpy()` (fehlt ab 7.3).
- **Eigene Modulversion:** `0.12.1201` statt `0.12.12`, damit dpkg und DKMS das Modul von Synologys Original unterscheiden.
- **Geprüfte Eingabe:** Der Build bricht ab, wenn der Original-Installer nicht die erwartete Fassung ist.

Alle Änderungen mit Fundstellen, das Versionsschema und der Abgleich mit dem Upstream stehen in [FORK.md](FORK.md).

## Voraussetzungen auf dem Zielrechner

- x86_64, Debian, Ubuntu oder Proxmox mit `apt` und `dpkg`
- Zugriff auf die Paketquellen: Der Installer installiert die Kernel-Header, `dkms` und `make` selbst.
- `gcc`
- `/boot/System.map-<Kernel>` für den Kernel, für den gebaut wird
- Secure Boot: Das Modul ist nicht mit einem vertrauenswürdigen Schlüssel signiert. Entweder Secure Boot abschalten oder einen eigenen Schlüssel eintragen, siehe [FORK.md](FORK.md#proxmox).

## Bauen

Die Abschnitte „Bauen“ und „Installieren und aktualisieren“ sind die Kurzfassung. Den ganzen Weg mit Prüfungen und erwarteten Ausgaben beschreibt die [Anleitung](ANLEITUNG.md).

Voraussetzungen: Linux mit `dpkg-deb`, `tar`, `gzip` und `sha256sum`; `makeself` ist optional.

1. Den Original-Installer 3.2.4-5568 für Linux (x64, deb) aus dem [Synology-Archiv](https://archive.synology.com/download/Utility/ActiveBackupBusinessAgent/3.2.4-5568) laden und das Zip entpacken. Darin liegt `install.run`.
2. Bauen:

```bash
bash build-tools/build.sh /pfad/zum/original/install.run
```

Das Skript:

1. entpackt den Original-Installer und prüft die SHA-256-Summen der beiden enthaltenen Pakete,
2. ersetzt im Paket `synosnap` die Quellen durch die aus `build-tools/patches/synosnap/`, setzt die Modulversion und lässt den automatischen DKMS-Bau ab Debian 12 eingeschaltet,
3. trägt im Agentenpaket die Modulversion in die Datei `DRIVER_INFO` ein; sonst bleibt das Paket unverändert,
4. ersetzt im Installationsskript die feste Paketliste durch `kernel_packages.sh`,
5. schreibt das neue `install.run` in das aktuelle Verzeichnis (oder nach `OUTPUT_DIR`).

Das gebaute `install.run` enthält proprietäre Programme von Synology. Es gehört nicht in dieses Repository und wird nicht öffentlich weitergegeben.

## Installieren und aktualisieren

Erstinstallation und Aktualisierung laufen gleich, als root:

```bash
sudo bash install.run
```

- Bei der Erstinstallation danach mit `abb-cli -c` die Verbindung zum NAS einrichten. `abb-cli -h` zeigt alle Befehle.
- Bei einer Aktualisierung ersetzt der Installer den Agenten, wenn dessen Build-Nummer größer ist als die installierte, und das Modul, wenn dessen Version größer ist.
- Das Paket „Active Backup for Business“ auf dem NAS sollte mindestens so neu sein wie der Agent.
- Nach einem Wechsel des Moduls ist die erste Sicherung laut Synology eine Vollsicherung.
- Nicht während einer laufenden Sicherung aktualisieren.

Danach prüfen:

```bash
dpkg -l | grep -E 'synosnap|synology-active'
dkms status
modinfo synosnap | grep '^version'
```

## Proxmox

Proxmox war der Anlass für diesen Fork. Der Installer erkennt Proxmox am Kernelnamen und installiert die passenden Header-Pakete. Gesichert wird das System des Hosts, nicht die Gäste und keine Daten auf ZFS (siehe [Unterstützte Dateisysteme](#unterstützte-dateisysteme)). Besonderheiten im Betrieb, unter anderem Kernel-Updates, der Wechsel der Kernelserie und Secure Boot, stehen in [FORK.md](FORK.md#proxmox).

## Deinstallieren

```bash
sudo dpkg -r synology-active-backup-business-linux-service
sudo dpkg -r synosnap
```

Bleibt nach einem gescheiterten Bau ein Rest in DKMS zurück:

```bash
sudo dkms remove synosnap/0.12.1201 --all
```

## Kompiliertest

Der Kompiliertest baut das Modul per DKMS gegen die oben genannten Kernel, ohne den Synology-Installer und ohne etwas zu installieren oder zu laden. Es gibt ihn zweimal mit denselben Kerneln, Images und Bauschritten:

- `.gitlab-ci.yml` für das GitLab-Projekt, in dem entwickelt wird. Er läuft bei Änderungen am Modul oder an der CI-Datei, außerdem von Hand und, wenn in GitLab eingerichtet, per Zeitplan.
- `.github/workflows/kompiliertest.yml` für den öffentlichen Spiegel bei GitHub. Er läuft bei Änderungen am Modul oder am Workflow, bei Pull Requests und von Hand. Sein Ergebnis zeigt das Abzeichen oben.

Kernel ergänzt man in beiden Dateien. Einzelheiten in [FORK.md](FORK.md#kompiliertest).

## Aufbau

```
build-tools/
  build.sh                  Build-Skript
  patches/
    variables.sh            Dateinamen und Versionen für den Installer
    kernel_packages.sh      Paketliste des Installers, mit Zweig für Proxmox
    synosnap/               Quellen des Kernelmoduls
      configure-tests/      Tests, die die Fähigkeiten des Zielkernels erkennen
.gitlab-ci.yml              Kompiliertest in GitLab
.github/workflows/          Kompiliertest im GitHub-Spiegel
LICENSE                     GPL v2
ANLEITUNG.md                Schritt für Schritt von null bis zur geprüften Sicherung
FORK.md                     Herkunft, Abweichungen, Versionen, Upstream-Abgleich
TODO.md                     offene Aufgaben
changelog.md                Änderungen
verify_build.sh             vom Upstream, prüft noch ältere Versionen
```

## Grenzen und Risiken

- Der Kernel bietet Modulen keine stabile Schnittstelle. Jede neue Kernelversion kann dazu führen, dass das Modul nicht mehr baut oder falsch arbeitet. Vor einem Kernel-Update den Kompiliertest um den neuen Kernel ergänzen.
- Das Modul greift tief in die Verarbeitung von Schreibzugriffen ein, bildet interne Kernelstrukturen nach und ruft Kernelfunktionen über Adressen aus der `System.map` auf. Fehler dort findet kein Compiler; sie können den Rechner einfrieren oder Daten beschädigen.
- Baut das Modul gegen einen neu installierten Kernel nicht, kann die Einrichtung des Kernelpakets scheitern und `apt` mit Fehler enden.
- Es gibt keinen automatischen Test für Sicherung und Wiederherstellung.

## Herkunft und Mitwirkende

- Upstream dieses Forks: [Peppershade/abb-linux-agent](https://github.com/Peppershade/abb-linux-agent). Von dort stammen das Build-Verfahren und die Anpassungen für die Kernel 6.15 bis 7.0.
- [Árpád Szász](https://github.com/arpadszasz): `TEMP_DIR`, Korrektur beim Entpacken, DKMS-Autoinstall ab Debian 12 (im Upstream).
- [noidvan](https://github.com/noidvan): Ursache und Korrektur der Datenbeschädigung ab Kernel 6.17 (im Upstream).
- Das Modul `synosnap` von Synology beruht auf [elastio-snap](https://github.com/Axcient/elastio-snap) (heute Axcient), das wiederum auf [dattobd](https://github.com/datto/dattobd) von Datto.

## Lizenz

Die Quellen des Kernelmoduls stehen unter der GPL v2 (`GPL-2.0-only`). Die Änderungen in diesem Repository stehen unter derselben Lizenz. Der Lizenztext steht in [LICENSE](LICENSE). Der Synology-Installer und die Programme des Agenten sind proprietär und nicht Teil dieses Repositorys.
