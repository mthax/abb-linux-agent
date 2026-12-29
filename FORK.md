# Fork von Peppershade/abb-linux-agent

Eigenständig gepflegte Fassung. Überblick, Bauen und Installieren stehen in der [README.md](README.md); diese Datei beschreibt Herkunft, Abweichungen und Pflege. Das Projekt steht in keiner Verbindung zu Synology.

## Herkunft und Stand

| | |
|---|---|
| Upstream | <https://github.com/Peppershade/abb-linux-agent>, Standard-Branch `master` |
| Übernommener Stand | `d04e7ee` vom 11.06.2026 (jüngster Tag davor: `v3.2.0-5055`) |
| Versionen | Agent 3.2.4-5568 (Nummer von Synology), Kernelmodul `synosnap` 0.12.1206 (eigene Nummer) |
| Vorlage von Synology | Agent 3.2.4-5568 vom 21.12.2026 mit `synosnap` 0.12.12, seit 27.12.2026. Der Upstream beruht weiter auf 3.2.0-5053 mit `synosnap` 0.12.10; sein gepatchtes Modul heißt ebenfalls 0.12.12, ist aber ein anderer Treiber. |
| Herkunft des Moduls | `dattobd` (Datto) → `elastio-snap` (Elastio, heute [Axcient](https://github.com/Axcient/elastio-snap)) → `synosnap` (Synology) |

## Lizenz

- Die Quellen des Kernelmoduls stehen unter der GPL v2 (Kennzeichnung `SPDX-License-Identifier: GPL-2.0-only` in den Dateien, Aussage in der Upstream-README). Der Upstream stellt seine Änderungen laut README unter dieselbe Lizenz, hat aber keine `LICENSE`-Datei. Dieser Fork führt den unveränderten Lizenztext seit 27.12.2026 als `LICENSE` (Quelle: <https://www.gnu.org/licenses/old-licenses/gpl-2.0.txt>).
- Der Synology-Installer und die darin enthaltenen Programme des Agenten sind proprietär. Sie gehören nicht in dieses Repository. Ein gebautes `install.run` enthält sie und wird nicht öffentlich weitergegeben.

## Branches und Remotes

- `main`: eigener Stand. Upstream-Änderungen kommen per Merge hinein.
- Releases: Tags der Form `v1.0.1` (drei Stellen, seit 28.12.2026, Entscheidung Manuel: lieber oft kleine Releases) zählen die Stände dieses Forks; nur das erste Release heißt `v1.0`. Die letzte Stelle steigt bei jeder Korrektur, die mittlere bei einer neuen Synology-Basis oder neuen unterstützten Systemen (die Tags `v3.x` stammen vom Upstream). Den Tag in GitLab anlegen, der Spiegel überträgt ihn; erst danach das Release bei GitHub auf diesem Tag erstellen. Nie einen Tag direkt bei GitHub anlegen und nie ein `install.run` anhängen. Die Notizen nennen, was getestet ist und was nicht. Erstes Release: `v1.0` am 27.12.2026, zunächst als Vorabversion, nach Installation und erster Vollsicherung auf einem Proxmox Backup Server noch am selben Tag als reguläres Release veröffentlicht (Entscheidung Manuel; inkrementelle Sicherung, Wiederherstellung und Neustart waren da noch ungetestet).
- Öffentlicher Spiegel: <https://github.com/mthax/abb-linux-agent> (seit 27.12.2026). Er wird nur vom GitLab-Projekt per Push-Mirror beschrieben; dort nichts direkt ändern. Dort läuft der Kompiliertest als GitHub Action (`.github/workflows/kompiliertest.yml`); Wiki ist abgeschaltet, Dokumentation steht nur im Repository.
- `upstream`: GitHub, nur lesend. Die Push-URL ist absichtlich ungültig. In einem frischen Klon einrichten:

```bash
git remote add upstream https://github.com/Peppershade/abb-linux-agent.git
git remote set-url --push upstream DISABLED
```

## Upstream abgleichen

```bash
git fetch upstream
git log --oneline main..upstream/master
git diff --stat main...upstream/master
git diff main...upstream/master
git merge --no-ff --no-commit upstream/master
```

- Zuerst den Diff vollständig lesen: neue Downloads, Änderungen an `build.sh`, `genconfig.sh`, `dkms.conf` und eingecheckte Binärdateien besonders beachten.
- Der Upstream beruht auf einer älteren Synology-Basis. Unter `build-tools/` sind deshalb Konflikte zu erwarten: nie den Upstream-Stand von `main.c` übernehmen, sondern einzelne Korrekturen von Hand übertragen (siehe „Basis wechseln“).
- Danach den vorgemerkten Merge prüfen, Tabelle und Abweichungen in dieser Datei sowie `changelog.md` nachziehen und erst dann committen. Abbrechen geht mit `git merge --abort`.
- Zusätzlich lohnt der Blick auf `Axcient/elastio-snap`: Dort erscheinen Anpassungen an neue Kernel oft früher.

## Basis wechseln

Neue Fassung des Synology-Installers als Grundlage übernehmen:

1. Installer aus dem Synology-Archiv laden, in einen leeren Ordner außerhalb des Repos entpacken und nur lesen. Prüfsummen beider DEBs notieren.
2. `usr/src/synosnap-<Version>/` mit dem bisherigen Original vergleichen und Synologys Änderungen lesen. Ebenso `install.sh`, `dkms_common.postinst` und die Paketskripte.
3. Die Quellen unter `build-tools/patches/synosnap/` durch das Original ersetzen. `freeze_super_3.c` bleibt, Synologys `.gitignore` kommt nicht mit.
4. Jede Änderung aus „Eigene Abweichungen“ einzeln übertragen, nicht blind per `patch`. Danach neue Stellen suchen, die dasselbe Problem haben, z. B. weitere Verwendungen von `ELASTIO_SNAP_PASSTHROUGH`.
5. Kernel-Header der eingesetzten Kernel gegen die benutzten Funktionen prüfen, dazu die nachgebauten Strukturen `mount` und `mnt_namespace`.
6. Versionen und Prüfsummen nachziehen (nächster Abschnitt), Kompiliertest laufen lassen, zuerst auf einem Testhost installieren.

## Versionsnummern

- **Agent:** Nummer von Synology, derzeit `3.2.4-5568`. Der Agent ist bis auf die Datei `DRIVER_INFO` unverändert.
- **Modul:** `0.12.1206` = Synologys `0.12.12` plus zwei Stellen für die Fassung des Forks (`06`; `01` war Release 1.0, danach je Release eine weiter). Die nächste Fassung auf derselben Basis ist `0.12.1207`, auf einer Basis 0.12.13 wäre es `0.12.1301`.
- Eine vierte Stelle (`0.12.12.1`) geht nicht: Synologys `install.sh` vergleicht nur drei Felder und hielte das Modul für gleich alt. Dieselbe Nummer wie Synology geht auch nicht, weil dpkg und DKMS den Unterschied dann nicht erkennen.
- **Folge:** Für `install.sh` ist `0.12.1206` neuer als jedes Original `0.12.x`. Ein späterer Original-Installer ersetzt das Modul also nicht, wohl aber den Agenten. Wer zu Synologys Treiber zurück will, entfernt vorher das Paket `synosnap`.

Die Version steht an mehreren Stellen und wird beim Bauen nicht aus einer Quelle abgeleitet:

- `build-tools/build.sh`: `AGENT_VERSION`, `SYNOSNAP_VERSION`, `ORIG_SYNOSNAP_VERSION` und die Prüfsummen der Originale
- `build-tools/patches/variables.sh`: Dateinamen und Versionen für den Installer
- `build-tools/patches/synosnap/elastio-snap.h`: `ELASTIO_SNAP_VERSION`, das ist die Version, die `modinfo` zeigt
- `build-tools/patches/synosnap/dkms.conf`: `PACKAGE_VERSION`; nur der Kompiliertest liest sie hier. `build.sh` übernimmt die Datei nicht, sondern setzt die Version in der `dkms.conf` aus dem Synology-Paket.
- `DRIVER_INFO` im Agentenpaket: setzt `build.sh`. Ist das Modul nicht geladen, ruft der Agent `dkms install synosnap/<diese Version>` auf und gibt auf, wenn das scheitert.

Bekommt nur das Modul eine neue Fassung, der Agent aber nicht, ließe Synologys `install.sh` den installierten Agenten stehen, und dort bliebe die alte Version in `DRIVER_INFO`. Seit Release 1.0.1 fängt der Installer das ab: `agent_driver_info.sh` installiert das Agentenpaket bei gleicher Build-Nummer neu, wenn die `DRIVER_INFO` auf dem Rechner eine andere Modulversion nennt. Ein neuerer Agent bleibt unangetastet.

## Eigene Abweichungen

- Verwaltungsdateien: `AGENTS.md`, `CLAUDE.md`, `FORK.md`, `TODO.md`, `changelog.md`
- `ANLEITUNG.md` (neu, 28.12.2026): Schritt-für-Schritt-Anleitung für den Stand dieses Forks
- `.gitignore`: drei Muster für Entwicklungsumgebung, Synology Drive und macOS ergänzt
- `build-tools/build.sh`: baut auf 3.2.4-5568 auf und bricht ab, wenn eine der beiden Original-DEBs nicht die hinterlegte SHA-256-Summe hat. Am Agenten ändert es nur die Treiberversion in `DRIVER_INFO`; die Ersetzung der Build-Nummer in den Programmen (Upstream) ist entfallen.
- `build-tools/build.sh`: ersetzt beim Packen in Synologys `install.sh` die Zeile `packages=(linux-headers-$(uname -r) dkms make)` durch das Einbinden von `kernel_packages.sh`. Steht sie im Original nicht genau einmal, bricht der Build ab.
- `build-tools/build.sh`: baut reproduzierbar (AB9, 28.12.2026). Fester Zeitstempel `SOURCE_DATE_EPOCH` (21.12.2026 UTC, Tag des Synology-Originals; von außen überschreibbar), `dpkg-deb` immer mit `-Zxz -z6` und einem Thread, Archiv im Installer sortiert, ohne Besitzer und mit festem Zeitstempel, `gzip -n`, feste Rechte für die sieben Dateien im Installer. `makeself` wird nicht mehr benutzt, auch wenn es installiert ist; das Ergebnis hinge sonst vom Baurechner ab. Am Ende gibt das Skript die SHA-256-Summe aus.
- `build-tools/build.sh`: setzt `umask 022` und vergibt für die Modulquellen feste Rechte (`0644`, `genconfig.sh` `0755`) statt sie per `chmod --reference` aus dem Checkout zu übernehmen; sonst hingen die Rechte im Paket von der umask beim Klonen und Bauen ab (AB25, 28.12.2026).
- `build-tools/build.sh`: bindet in Synologys `install.sh` direkt nach `kernel_packages.sh` die Datei `agent_driver_info.sh` ein und bricht ab, wenn die Funktion `check_and_install_service` im Original fehlt (28.12.2026).
- `build-tools/patches/agent_driver_info.sh` (neu, 28.12.2026): umhüllt `check_and_install_service` aus `install.sh`; Synologys Fassung läuft zuerst unverändert, danach wird das Agentenpaket bei gleicher Build-Nummer neu installiert, wenn `DRIVER_INFO` eine andere Modulversion nennt.
- `build-tools/patches/synosnap/genconfig.sh`: Das Debug-Paket mit der `System.map` holt `apt-get download` statt `wget` auf die von `apt-get --print-uris` gemeldete Adresse. Damit prüft APT das Paket gegen den signierten Index der eingerichteten Paketquellen, bevor daraus als root eine Datei nach `/` entpackt wird; der Aufruf von `sudo` entfällt. Scheitert Download, Auspacken oder Entpacken, löscht die Funktion das Paket und seine Teile aus dem Bauverzeichnis, statt sie liegen zu lassen. Der Zweig greift nur, wenn `System.map` fehlt oder leer ist (Debian) und für einen nicht laufenden Kernel gebaut wird (AB2, 28.12.2026). Im Original und beim Upstream unverändert.
- `build-tools/patches/kernel_packages.sh` (neu): Paketliste des Installers, mit eigenem Zweig für Proxmox
- `.gitlab-ci.yml` (neu): Kompiliertest des Moduls gegen die eingesetzten Kernel
- `.github/workflows/kompiliertest.yml` (neu): derselbe Kompiliertest für den GitHub-Spiegel
- `.github/workflows/test-dkms.yml` (entfernt, 27.12.2026): Der Upstream-Workflow baute den Installer aus einer geheimen Download-Adresse, prüfte Kernel 6.14 bis 6.19 und reagierte nur auf Branches, die es hier nicht gibt. Ändert der Upstream die Datei, meldet der Merge einen Konflikt; die Datei bleibt entfernt.
- `README.md`: seit 27.12.2026 eigene, deutsche Fassung für den Stand dieses Forks. Bei einem Upstream-Merge bleibt die eigene Fassung; Änderungen der Upstream-README nur lesen und bei Bedarf von Hand übernehmen.
- `verify_build.sh`: seit 28.12.2026 eigene Fassung (AB7), die Upstream-Fassung prüfte noch 3.1.0-4969 und `synosnap` 0.11.6. Das Skript packt ein gebautes `install.run` in ein temporäres Verzeichnis aus und prüft es gegen den Checkout: Dateiliste, Versionen, eingebundene Skripte in `install.sh`, Modulquellen, Rechte, `DRIVER_INFO`. Mit dem Synology-Original als zweitem Argument belegt es zusätzlich, dass Installer, Agentenpaket und Modulpaket nur an den vorgesehenen Stellen abweichen. Die Versionen liest es aus `build.sh`; die Liste der kopierten Modulquellen steht doppelt (dort und in `build.sh`) und ist bei Änderungen in beiden nachzuziehen. Bei einem Upstream-Merge bleibt die eigene Fassung.

### Kernelmodul gegen Synologys 0.12.12

Alle Änderungen gegenüber dem Original; Zeilen in `build-tools/patches/synosnap/main.c`, wenn nichts anderes dabeisteht. Herkunft „Upstream“ heißt: aus dem Upstream-Fork auf den neuen Quelltext übertragen.

| Änderung | Fundstelle | Herkunft |
|---|---|---|
| `freeze_super()` und `thaw_super()` mit drittem Argument (Kernel ab 6.17), eigener Feature-Test | 6286, 6360, `configure-tests/feature-tests/freeze_super_3.c` | Upstream |
| Eigene Schreibzugriffe von `snap_mrf_thread` am Thread erkennen statt an Bit 28 in `bio->bi_opf`; Makros `ELASTIO_SNAP_PASSTHROUGH` entfernt | 969–989, 5441–5444, 6007 | Upstream |
| Direkte Schreibzugriffe in COW-Datei und Journal (`file_write_block()`, neu in 0.12.12) am Zeiger `sd_direct_bio` erkennen statt an Bit 28 | 1240, 2031–2033, 6007 | eigen |
| `strncpy()` ersetzt, die Funktion gibt es in Kernel 7.3 nicht mehr | 1763, 1808, 1884, 1886, `nl_debug.c:34` | eigen |
| Keine Fehlermeldung im Kernel-Log für nicht vorhandene Geräte und unbekannte ioctls; Rückgabewerte unverändert | 7353, 7459, 7572, 7594, 7743 | Upstream |
| `IOCTL_TRANSITION_INC` meldet Erfolg statt `-EINVAL`, wenn das Gerät schon inkrementell läuft (Agent 3.2.4 ruft es nach jeder Sicherung zweimal auf); ein nicht aktives Gerät bleibt ein Fehler | `ioctl_transition_inc()` | Upstream |
| Lesefehler beim Kopieren der alten Daten: Der Klon zählt trotzdem als empfangen und verarbeitet. Sonst endet `snap_cow_thread()` beim Beenden des Snapshots nie (Schleife mit höchster Priorität) und `wait_for_bio_complete()` läuft jedes Mal in die Zeitüberschreitung. Im Original und in `elastio/elastio-snap` (Stand 28.12.2026) nicht behoben | `__on_bio_read_complete()`, Fehlerzweig | eigen |
| Lage einer Datei ermitteln: Findet sich kein freier Adressbereich, wird die Sperre auf die Speicherkarte des aufrufenden Prozesses vor der Rückkehr wieder freigegeben. Im Original und in `elastio/elastio-snap` (Stand 28.12.2026) bleibt sie gehalten | `elastio_snap_get_file_extents()` | eigen |
| Lage einer Datei ermitteln: Scheitert nach dem Eintragen des Hilfsbereichs in die Speicherkarte des aufrufenden Prozesses die Seitenanforderung oder das Einblenden, wird der Bereich wie am regulären Ende mit `vm_munmap()` ausgetragen. Im Original und in `elastio/elastio-snap` (Stand 28.12.2026) wird er direkt freigegeben und bleibt in der Speicherkarte hängen. Auf Kerneln mit `vm_lock` gibt `elastio_snap_vm_area_free()` zusätzlich dessen Speicher frei | `elastio_snap_get_file_extents()`, `elastio_snap_vm_area_free()` | eigen |
| Modulversion | `elastio-snap.h:19`, `dkms.conf:2` | eigen |

Nicht übernommen ist der Rückfall des Upstreams auf `/proc/kallsyms` in `genconfig.sh`: Er kann beim Bau für einen nicht laufenden Kernel falsche Adressen einbauen. Es gilt Synologys Ablauf: Fehlt die `System.map` eines nicht laufenden Kernels, versucht das Skript, ein Debug-Paket zu laden (seit AB2 über `apt-get download`, siehe oben), und bricht ab, wenn das scheitert.

Zu Bit 28: Der Kernel belegt es selbst, in 6.17 und 6.18 mit `REQ_P2PDMA`, in 6.16 und ab 6.19 mit `REQ_NOUNMAP`. Die vom Upstream beschriebene Datenkorruption betrifft 6.17 und 6.18; in den übrigen Kerneln ist die Belegung trotzdem falsch.

## Proxmox

Stand 29.12.2026: umgesetzt und auf Proxmox Backup Server 4 mit Kernel `7.3.9-1-pve` getestet (Installation, Laden des Moduls, Voll- und inkrementelle Sicherung, Neustart); auf Proxmox VE 9 mit Kernel `7.3.11-1-pve` Installation (Header, Bau per DKMS, Laden des Moduls, Initramfs, Dienst), Anmeldung, erste Vollsicherung, inkrementelle Folgesicherung und Neustart (Modul aus dem Initramfs, Änderungsverfolgung übernommen); die erste Sicherung nach dem Neustart steht dort aus. Einzelheiten in der README unter „Getestet“. Synologys Installer scheitert auf Proxmox, weil es `linux-headers-<Kernel>` dort nicht gibt.

Auf Kerneln mit der Endung `-pve` installiert der Installer vor `dkms` und `make`:

- `proxmox-headers-<Kernel>` für den laufenden Kernel, damit DKMS das Modul bauen kann.
- `proxmox-headers-<Serie>` (z. B. `proxmox-headers-7.3`), damit bei Kernel-Updates dieser Serie die neuen Header mitkommen. Das Paket geht bei jedem Lauf an `apt`; ist es schon aktuell, passiert nichts.

Grenzen und Betrieb:

- **Kernel:** Der Upstream hat sein Modul (alte Basis) nur bis Kernel 7.0 getestet. Ob dieser Stand gegen 7.3 baut, zeigt der Kompiliertest; ob Snapshots und Backups dort funktionieren, zeigt er nicht.
- **Erste Sicherung nach dem Wechsel:** Das alte Modul wird beim Upgrade entladen. Laut Synology ist die erste Sicherung danach eine Vollsicherung.
- **Gebaut wird nicht für alle Kernel:** Bei der Installation entsteht das Modul nur für den laufenden und den neuesten installierten Kernel, für den neuesten nur mit vorhandenen Headern. Für einen älteren Rückfall-Kernel die Header installieren und `dkms autoinstall -k <Kernel>` ausführen.
- **Kernel-Updates:** Baut das Modul gegen einen neuen Kernel nicht, schlägt auch die Konfiguration des Kernelpakets fehl, und `apt` endet mit Fehler (aus den Paketskripten hergeleitet: Der Kernel ruft DKMS mit `run-parts --exit-on-error` auf). Vor einem Kernel-Update deshalb den Kompiliertest um diesen Kernel ergänzen und danach `dkms status` prüfen.
- **Wechsel der Kernelserie** (z. B. 7.3 auf 7.4): Das Metapaket der alten Serie bringt die neuen Header nicht mit, DKMS überspringt den neuen Kernel dann ohne Fehler. Vor dem Neustart `proxmox-headers-<neue Serie>` installieren und `dkms autoinstall -k <neuer Kernel>` ausführen.
- **Secure Boot:** Das Modul lädt nur mit eigener Signatur. Ist Secure Boot aktiv und `mokutil` vorhanden, erzeugt das Synology-Paket einen Schlüssel unter `/opt/synosnap/` und signiert damit. Den Schlüssel trägt man danach einmal von Hand ein (`mokutil --import /opt/synosnap/MOK.der`, Neustart, Bestätigung an der Konsole). Auf Proxmox nicht getestet.
- **ZFS:** Der Agent sichert ZFS-Pools nicht. Synology nennt für Linux nur ext2, ext3, ext4 und XFS, und das Agentenprogramm 3.2.4 kennt selbst nur diese (siehe README, „Unterstützte Dateisysteme“). Für Daten auf ZFS und für die Volumes der Gäste einen anderen Weg vorsehen.
- **Alte Proxmox-Versionen**, deren Header nur `pve-headers-<Kernel>` heißen (Proxmox VE 7), werden nicht unterstützt.

## Gentoo

Stand 29.12.2026: in Arbeit. Getestet auf einer VM mit selbst gebautem Kernel `7.4.0-gentoo` (gcc 16.2, systemd, kein Initramfs, `/` auf XFS): Bau und Laden des Moduls, Installation mit `build-tools/install-gentoo.sh`, Start des Agentendienstes, der Wächter und der Neubau des Moduls. **Nicht getestet:** Anmeldung am NAS, Sicherung, Neustart, ein echter Kernel-Neubau.

Gentoo hat weder `dpkg` noch `apt`, deshalb gibt es dort kein `install.run`. `build-tools/install-gentoo.sh` nimmt Synologys Original-Installer, prüft die beiden Pakete per SHA-256 (Versionen und Summen aus `build.sh`), entpackt sie mit `ar` und `tar` und legt die Dateien an dieselben Orte wie `dpkg` auf Debian. Das Modul baut es mit `make` aus `/usr/src/synosnap-<Version>` gegen den Kernel, ohne DKMS.

```bash
sudo bash build-tools/install-gentoo.sh original/install.run     # Erstinstallation, neuer Stand des Forks
sudo bash build-tools/install-gentoo.sh --rebuild-module          # Modul für den laufenden Kernel neu bauen
sudo bash build-tools/install-gentoo.sh --rebuild-module 7.4.1-gentoo   # für einen gebauten, noch nicht gestarteten Kernel
sudo bash build-tools/install-gentoo.sh --uninstall
```

Voraussetzungen:

- systemd (der Agent bringt nur eine systemd-Unit mit), x86_64, `gcc`, `make`, `ar`, `xz`.
- Kernel mit `CONFIG_MODULES`, `CONFIG_FUNCTION_TRACER`, `CONFIG_DYNAMIC_FTRACE`, `CONFIG_KPROBES` und `CONFIG_KALLSYMS`. Das Skript prüft das und bricht sonst ab.
- Gebauter Kernelquellbaum unter `/lib/modules/<Kernel>/build` mit `.config` und `System.map`. Das Skript legt `/lib/modules/<Kernel>/System.map` als Link darauf an, weil `genconfig.sh` die Datei dort sucht.

Der Wächter: Das Modul kompiliert Adressen aus der `System.map` fest ein. Baut man einen Kernel unter gleicher Versionsnummer neu, ändern sich diese Adressen, `vermagic` aber nicht; das alte Modul würde geladen und liefe mit falschen Adressen. Das Skript legt deshalb neben das Modul die Kennung des Kernels, für den es gebaut ist (`/lib/modules/<Kernel>/extra/synosnap.built-for`, Inhalt wie `uname -r` und `uname -v`), und trägt in `/etc/modprobe.d/synosnap.conf` einen Wächter ein (`/opt/synosnap/gentoo-modprobe-guard`). Passt die Kennung nicht zum laufenden Kernel, wird das Modul nicht geladen, im Kernel-Log steht eine Zeile dazu, und `systemd-modules-load.service` gilt als fehlgeschlagen. Es gibt dann keine Sicherung, bis das Modul neu gebaut ist.

Abläufe bei Updates:

- **Kernel neu gebaut, gleiche oder neue Version:** nach `make`, `make modules_install` und `make install`, aber vor dem Neustart `--rebuild-module <Kernel>` aufrufen. Das Modul wird gegen den neuen Quellbaum gebaut und abgelegt, das geladene bleibt bis zum Neustart. Danach neu starten und mit `lsmod` und `abb-cli -s` prüfen. Wichtig: zwischen `--rebuild-module` und dem Neustart den Kernel nicht noch einmal bauen, sonst passt die Kennung nicht mehr.
- **Vergessen:** Nach dem Neustart lädt der Wächter das Modul nicht. `--rebuild-module` ohne Kernelangabe baut es für den laufenden Kernel, lädt es und startet den Dienst.
- **Neue Kernelserie** (z. B. 7.4 auf 7.5): vorher prüfen, ob das Modul dagegen baut und ob die nachgebauten Kernelstrukturen noch stimmen (siehe README, „Grenzen und Risiken“). Baut es nicht, bricht `--rebuild-module` mit Fehler ab; der Kernel startet trotzdem, nur ohne Sicherung. Die ftrace-Optionen bei `make oldconfig` behalten.
- **Neuer Stand dieses Forks** (neues Modul oder neue Synology-Basis): Checkout aktualisieren, bei neuer Basis das neue Original laden, dann das Skript wie bei der Erstinstallation aufrufen. Anmeldung und Protokolle des Agenten bleiben erhalten. Nicht während einer laufenden Sicherung.
- **Nach jedem Wechsel des Moduls** ist die erste Sicherung laut Synology eine Vollsicherung.
- **Paket-Updates über Portage** berühren die Dateien nicht; Portage kennt sie nicht. Der Agent bringt seine Bibliotheken selbst mit.

Grenzen:

- **Kein Initramfs:** Auf Debian lädt ein Skript im Initramfs das Modul und übernimmt die Änderungsverfolgung, bevor `/` eingehängt wird. Das fehlt hier. Ob die Sicherung nach einem Neustart inkrementell bleibt, ist nicht getestet; zu rechnen ist mit einer Vollsicherung nach jedem Neustart.
- **Kein automatischer Neubau:** Anders als mit DKMS baut nichts das Modul von selbst neu.
- **OpenRC** wird nicht unterstützt.

## Kompiliertest

- `.gitlab-ci.yml` baut das Modul für jeden Kernel aus den Listen `KERNEL`: bei Änderungen an `build-tools/patches/synosnap/` oder der CI-Datei selbst, dazu jederzeit von Hand oder per Zeitplan.
- Bestanden ist der Test, wenn `synosnap.ko` entsteht und `modinfo` als `vermagic` den Zielkernel nennt. Das Bau-Log hängt als Artefakt am Job.
- Die Images sind mit Digest gebunden und werden von Hand angehoben.
- `.github/workflows/kompiliertest.yml` ist derselbe Test für den GitHub-Spiegel: gleiche Kernel, Images, Prüfsumme und Bauschritte, auf GitHubs Rechnern. Er läuft bei Änderungen am Modul oder am Workflow auf `main`, bei Pull Requests und von Hand; einen Zeitplan hat er nicht. Das Bau-Log steht im letzten Schritt des Laufs. Die Checkout-Action ist an einen Commit gebunden (v7.0.1).
- Beide Dateien gleich halten: Kernel, Images und Bauschritte bei jeder Änderung in beiden nachziehen. GitLab führt den GitHub-Workflow nicht aus und umgekehrt.
