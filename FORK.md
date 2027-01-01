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

1. Installer aus dem Synology-Archiv laden (deb und rpm), in einen leeren Ordner außerhalb des Repos entpacken und nur lesen. Prüfsummen beider DEBs und beider RPMs notieren.
2. `usr/src/synosnap-<Version>/` mit dem bisherigen Original vergleichen und Synologys Änderungen lesen. Ebenso `install.sh`, `dkms_common.postinst` und die Paketskripte.
3. Die Quellen unter `build-tools/patches/synosnap/` durch das Original ersetzen. `freeze_super_3.c` bleibt, Synologys `.gitignore` kommt nicht mit.
4. Jede Änderung aus „Eigene Abweichungen“ einzeln übertragen, nicht blind per `patch`. Danach neue Stellen suchen, die dasselbe Problem haben, z. B. weitere Verwendungen von `ELASTIO_SNAP_PASSTHROUGH`.
5. Kernel-Header der eingesetzten Kernel gegen die benutzten Funktionen prüfen, dazu die nachgebauten Strukturen `mount` und `mnt_namespace`.
6. Versionen und Prüfsummen nachziehen (nächster Abschnitt), Kompiliertest laufen lassen, zuerst auf einem Testhost installieren.

## Versionsnummern

- **Agent:** Nummer von Synology, derzeit `3.2.4-5568`. Der Agent ist bis auf die Datei `DRIVER_INFO` unverändert.
- **Modul:** `0.12.1206` = Synologys `0.12.12` plus zwei Stellen für die Fassung des Forks (`06`; `01` war Release 1.0, bis Release 1.0.5 je Release eine weiter). Sie steigt nur, wenn sich das Modul ändert: Release 1.1.0 (Gentoo, reproduzierbarer Build), Release 1.2.0 (Fedora) und Release 1.2.1 (Maske für `revdep-rebuild` auf Gentoo) behalten `0.12.1206`. Die nächste Fassung auf derselben Basis ist `0.12.1207`, auf einer Basis 0.12.13 wäre es `0.12.1301`.
- Eine vierte Stelle (`0.12.12.1`) geht nicht: Synologys `install.sh` vergleicht nur drei Felder und hielte das Modul für gleich alt. Dieselbe Nummer wie Synology geht auch nicht, weil dpkg und DKMS den Unterschied dann nicht erkennen.
- **Folge:** Für `install.sh` ist `0.12.1206` neuer als jedes Original `0.12.x`. Ein späterer Original-Installer ersetzt das Modul also nicht, wohl aber den Agenten. Wer zu Synologys Treiber zurück will, entfernt vorher das Paket `synosnap`.

Die Version steht an mehreren Stellen und wird beim Bauen nicht aus einer Quelle abgeleitet:

- `build-tools/build.sh`: `AGENT_VERSION`, `SYNOSNAP_VERSION`, `ORIG_SYNOSNAP_VERSION` und die Prüfsummen der Originale (deb)
- `build-tools/build-rpm.sh`: nur die Prüfsummen der RPM-Originale; die Versionen liest es aus `build.sh` und setzt sie in `variables.sh`, `dkms.conf`, Paketkopf und Paketskripten selbst. Nennt `elastio-snap.h` eine andere Modulversion, bricht es ab.
- `build-tools/patches/variables.sh`: Dateinamen und Versionen für den Installer
- `build-tools/patches/synosnap/elastio-snap.h`: `ELASTIO_SNAP_VERSION`, das ist die Version, die `modinfo` zeigt
- `build-tools/patches/synosnap/dkms.conf`: `PACKAGE_VERSION`; nur der Kompiliertest liest sie hier. `build.sh` übernimmt die Datei nicht, sondern setzt die Version in der `dkms.conf` aus dem Synology-Paket.
- `DRIVER_INFO` im Agentenpaket: setzt `build.sh` bzw. `build-rpm.sh`. Ist das Modul nicht geladen, ruft der Agent `dkms install synosnap/<diese Version>` auf und gibt auf, wenn das scheitert.

Bekommt nur das Modul eine neue Fassung, der Agent aber nicht, ließe Synologys `install.sh` den installierten Agenten stehen, und dort bliebe die alte Version in `DRIVER_INFO`. Seit Release 1.0.1 fängt der Installer das ab: `agent_driver_info.sh` installiert das Agentenpaket bei gleicher Build-Nummer neu, wenn die `DRIVER_INFO` auf dem Rechner eine andere Modulversion nennt. Ein neuerer Agent bleibt unangetastet. Für Fedora macht das `patches/rpm/agent_driver_info.sh`.

## Eigene Abweichungen

- Verwaltungsdateien: `AGENTS.md`, `CLAUDE.md`, `FORK.md`, `TODO.md`, `changelog.md`
- `ANLEITUNG.md` (neu, 28.12.2026): Schritt-für-Schritt-Anleitung für den Stand dieses Forks
- `.gitignore`: drei Muster für Entwicklungsumgebung, Synology Drive und macOS ergänzt, dazu `*.rpm`
- `build-tools/build-rpm.sh`, `build-tools/patches/rpm/` (neu, 31.12.2026): Installer für Fedora aus Synologys RPM-Original, siehe [Fedora](#fedora)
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
- `README.md`: seit 27.12.2026 eigene Fassung für den Stand dieses Forks, seit 31.12.2026 auf Englisch (Auftrag Manuel); alle übrigen Dateien bleiben deutsch. Bei einem Upstream-Merge bleibt die eigene Fassung; Änderungen der Upstream-README nur lesen und bei Bedarf von Hand übernehmen.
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
- **ZFS:** Der Agent sichert ZFS-Pools nicht. Synology nennt für Linux nur ext2, ext3, ext4 und XFS, und das Agentenprogramm 3.2.4 kennt selbst nur diese (siehe README, „Supported file systems“). Für Daten auf ZFS und für die Volumes der Gäste einen anderen Weg vorsehen.
- **Alte Proxmox-Versionen**, deren Header nur `pve-headers-<Kernel>` heißen (Proxmox VE 7), werden nicht unterstützt.

## Fedora

Stand 31.12.2026, enthalten ab Release 1.2.0. Die Anleitung steht in der [README](README.md#fedora), hier stehen Aufbau und Gründe.

Getestet auf einer VM mit Fedora 45 Server (Kernel `7.3.11-300.fc45.x86_64`, gcc 16.2, rpm 6.1, dnf5, dkms 3.5.1, Secure Boot an, SELinux „enforcing“, `/` auf XFS über LVM): Bau zweimal bitgleich, Installation, erneute Installation, erzwungene Neuinstallation (`/opt/synosnap/SYNOSNAP_REINSTALL`), Aktualisierung auf eine zum Test erhöhte Modulversion, älterer Installer über neuerem Stand, Entfernen. Danach Schlüssel eingetragen (31.12.2026, MOK-Manager an der Konsole) und neu gestartet: `mokutil --test-key` meldet `is already enrolled`, das Modul 0.12.1206 lädt beim Start aus dem Initramfs, Synologys Initramfs-Skript läuft mit `/` auf XFS über LVM ohne Fehler durch, keine Unit ist fehlgeschlagen, der Dienst läuft, SELinux verweigert nichts, der Agent baut das Initramfs nicht erneut. Im Kernel-Log steht beim Start 16-mal die bekannte, folgenlose Zeile `failed to find the dentry in current mount namespace: -2` (ohne Container). Die Anmeldung am NAS ist ebenfalls belegt (`abb-cli -s` meldet `Idle`). **Nicht getestet:** Voll- und Folgesicherung, Änderungsverfolgung über einen Neustart, Kernel-Update mit DKMS-Neubau, RHEL, Rocky, Alma.

### Warum neu gepackte RPMs

Synologys RPM-Installer ist gleich aufgebaut wie der für Debian. Unverändert läuft er auf Fedora 45 nicht: `rpm` lehnt beide Pakete ab, auch mit `--nosignature`, weil sie nur alte Prüfsummen enthalten („keine Prüfsumme“), und das Modul 0.12.12 unterstützt keine Kernel über 6.14. Dateien am Paketsystem vorbei zu kopieren wie auf Gentoo ist hier nicht nötig: Mit echten Paketen übernehmen rpm und DKMS Aktualisierung, Kernel-Updates und Entfernen.

`build-rpm.sh` baut die Pakete mit `rpmbuild` aus einer erzeugten Spec-Datei. `rpm-build` liegt in den Paketquellen von Fedora; `rpmrebuild` wäre ein zusätzliches Werkzeug, dessen Zwischenschritte sich schlechter prüfen lassen. Ablauf:

1. Original entpacken, ohne seinen Kopf auszuführen, und beide RPMs per SHA-256 prüfen. Die Versionen kommen aus `build.sh`.
2. Dateien mit `rpm2cpio` auspacken. Name, Abhängigkeiten, Paketskripte, Dateiliste und Rechte liest das Skript aus dem Kopf des Originals und schreibt sie in die Spec-Datei. Fedoras Nachbearbeitung (Strippen, Debug-Pakete, Build-ID-Links) ist abgeschaltet.
3. Im Modulpaket die Quellen aus `build-tools/patches/synosnap/` einsetzen (dieselbe Liste wie in `build.sh`) und die Modulversion in Paketkopf, `dkms.conf` und den beiden Skriptzeilen mit `dkms` setzen.
4. Im Agentenpaket nur die Modulversion in `DRIVER_INFO` ändern.
5. Die fertigen Pakete mit den Originalen vergleichen: Abhängigkeiten und Skripte, dazu alle Dateien mit Rechten, Besitzer und Prüfsumme. Weicht mehr ab als vorgesehen, bricht der Bau ab. `verify_build.sh` kennt nur den deb-Installer.
6. `install.run` schreiben, reproduzierbar wie bei `build.sh`. Bitgleich ist das Ergebnis nur mit gleichen Fassungen von `rpm` und `zstd`, also auf demselben Stand von Fedora.

### Änderungen gegenüber Synologys RPM-Installer

| Änderung | Grund |
|---|---|
| Modulquellen, Modulversion, `DRIVER_INFO` | wie beim deb-Installer |
| `dkms.conf`: `PRE_INSTALL="dkms_pre_install"` entfernt | siehe „Signatur“ |
| `install.sh`: `rpm` mit `--nosignature` aufgerufen (drei Stellen) | `rpm` ab Version 6 installiert keine unsignierten Pakete (`%_pkgverify_level all`). Die Pakete sind auf dem eigenen Rechner gebaut und haben keine Signatur. Die Prüfsummen kontrolliert `rpm` weiterhin, die Einstellung des Systems bleibt unverändert |
| `install.sh`: bindet `agent_driver_info.sh` ein | Gegenstück zum deb-Installer; greift nur, wenn das Modul dieses Installers installiert ist |
| letzter Schritt `secure_boot_hint.sh` | Synologys Installer meldet Erfolg, auch wenn der Kernel das Modul ablehnt |
| `synosnap-0.10.19.rpm` und `OLD_DATTOBD_*` weggelassen | Synologys unveränderter Treiber für RHEL 6; hier weder gebaut noch geprüft. `install.sh` bricht auf RHEL 6 dann selbst mit einer Meldung ab |
| Packager im Paketkopf | Es ist nicht mehr Synologys Paket |

Nicht nötig waren auf Fedora: eine eigene Paketliste (`kernel-devel-$(uname -r)` stimmt dort) und der Eingriff in den DKMS-Autoinstall (das RPM entfernt ihn nicht). Synologys Versionsvergleich über `yum list installed` funktioniert mit dnf5, wenn auch zufällig: dnf5 hält „installed“ für einen Paketnamen und meldet dazu „Keine Übereinstimmungen“, listet das gesuchte Paket aber richtig auf.

### Signatur und Secure Boot

Mit Secure Boot lädt der Kernel nur Module, deren Schlüssel er kennt. Zwei Stellen könnten signieren: DKMS signiert auf Fedora beim Bau mit `/var/lib/dkms/mok.key` (legt es beim ersten Bau an), und Synologys `dkms_pre_install` hängte bei aktivem Secure Boot eine zweite Signatur mit einem eigenen Schlüssel unter `/opt/synosnap` an. Der Kernel prüft nur die äußere. Es bleibt deshalb bei der von DKMS: ein Schlüssel für alle DKMS-Module, und er überlebt eine Deinstallation des Agenten. Das Skript `dkms_pre_install` liegt weiter im Paket, wird aber nicht aufgerufen.

Eingetragen wird der Schlüssel von Hand (README); der Installer trägt nichts ein, sondern nennt nur die Schritte. Der Ablauf ist auf Fedora 45 belegt: `mokutil --import`, Neustart, im MOK-Manager innerhalb weniger Sekunden eine Taste, dann „Enroll MOK“, „Continue“, „Yes“, Kennwort, „Reboot“; danach lädt das Modul. Auf Debian und Proxmox bleibt es bei Synologys Ablauf ([Proxmox](#proxmox), „Secure Boot“).

### Kernel-Updates und Initramfs

- `kernel-install` ruft `40-dkms.install` vor `50-dracut.install` auf: Erst wird das Modul gebaut, dann entsteht das Initramfs damit. `dkms.service` holt einen fehlenden Bau beim Start nach.
- Synologys dracut-Modul `90synosnap` lädt das Modul im Initramfs, sperrt das Gerät von `/` kurz gegen Schreiben, hängt es nur lesend ein und übernimmt die Änderungsverfolgung. Es liegt nachweislich im Initramfs; ob es mit XFS auf LVM durchläuft, zeigt erst der Neustart mit geladenem Modul. Davor einen Snapshot der VM anlegen.
- DKMS erneuert auf Fedora nach jeder Installation selbst alle Initramfs (`post_transaction` in `/etc/dkms/framework.conf`). Synologys Sicherungskopie `*.old-syno` entsteht erst danach und enthält das Modul schon.
- Ist das Modul beim Start des Dienstes nicht geladen, ruft der Agent `dkms install` auf, und auch das erneuert das Initramfs. Wird der Dienst dabei gestoppt, bleibt ein Ordner `/var/tmp/dracut.*` liegen; das Initramfs selbst ersetzt dracut erst am Ende in einem Schritt.

### Nachgebaute Kernelstrukturen

Am laufenden Fedora-Kernel mit `pahole` geprüft (Typinformationen des Kernels gegen die Debug-Daten des gebauten Moduls): Von den nachgebauten Strukturen benutzt das Modul auf Kerneln ab 6.8 nur `mnt_namespace.mounts` (Versatz 328), `mount.mnt_node` (64) und `mount.mnt` (32); alle drei liegen im Kernel an derselben Stelle. Weiter hinten weichen beide Strukturen ab (z. B. `mnt_ns` 240 statt 232, `user_ns` 344 statt 352); diese Felder liest das Modul auf solchen Kerneln nicht. Das ist bei jeder Änderung an `main.c` und jeder neuen Kernelserie zu beachten. Erkannt werden dieselben 57 Kernel-Merkmale wie für `7.3.11-1-pve`.

## Gentoo

Stand 29.12.2026: in Arbeit, enthalten ab Release 1.1.0. Die Anleitung zum Nachbauen steht in der [README](README.md#gentoo), hier stehen Aufbau und Gründe.

Getestet auf einer VM mit selbst gebautem Kernel `7.4.0-gentoo` (gcc 16.2, glibc 2.44, systemd, BIOS-Start mit GRUB, kein Initramfs, `/` auf XFS direkt auf einer Partition): Bau des Moduls ohne Warnung und ohne Änderung am Quelltext (dieselben 57 erkannten Kernel-Merkmale wie für `7.3.11-1-pve`), Laden und Entladen, Installation und erneute Installation mit `build-tools/install-gentoo.sh`, Start des Agentendienstes, der Wächter bei verfälschter Kennung, `--rebuild-module` und der Haken für `kernel-install`, von Hand aufgerufen (Modul passt schon, Neubau bei geladenem und bei entladenem Modul, auch unter den Variablen eines Kernel-`make`, unbekannter Kernel, `remove`). Später belegt: ein echtes `make install` mit neu gebautem Kernel samt Neustart (29./30.12.2026) und die Anmeldung am NAS (31.12.2026, `abb-cli -s` meldet `Idle`). **Nicht getestet:** Sicherung, Neustart mit aktiver Änderungsverfolgung und `--uninstall`.

### Warum ein eigenes Skript

Gentoo hat weder `dpkg` noch `apt`; Synologys `install.sh` bricht dort ab, und `build.sh` braucht `dpkg-deb`. `install-gentoo.sh` arbeitet deshalb direkt mit Synologys Original-Installer:

1. entpackt ihn, ohne seinen Kopf auszuführen, und prüft die beiden Pakete per SHA-256 (Versionen und Summen liest es aus `build.sh`),
2. entpackt die Pakete mit `ar` und `tar`,
3. legt die Modulquellen nach `/usr/src/synosnap-<Version>` und kopiert die Dateien aus `build-tools/patches/synosnap/` darüber (dieselbe Liste wie in `build.sh`),
4. baut das Modul mit `make` gegen den Kernel und legt es nach `/lib/modules/<Kernel>/extra/`, ohne DKMS,
5. legt die übrigen Dateien an dieselben Orte wie `dpkg` und setzt in `DRIVER_INFO` die Modulversion,
6. aktiviert und startet die systemd-Unit des Agenten.

Was auf dem Rechner landet:

| Datei | Herkunft | Zweck |
|---|---|---|
| `/lib/modules/<Kernel>/extra/synosnap.ko` | gebaut | Kernelmodul |
| `/lib/modules/<Kernel>/extra/synosnap.built-for` | Skript | Kennung des Kernelbaus, für den das Modul gebaut ist |
| `/lib/modules/<Kernel>/System.map` | Skript, Link auf `build/System.map` | `genconfig.sh` sucht die Datei dort; nur angelegt, wenn sie dort und unter `/boot` fehlt |
| `/usr/src/synosnap-<Version>/` | Synology und dieser Fork | Modulquellen für spätere Neubauten |
| `/etc/modules-load.d/synosnap.conf` | Synology | lädt das Modul beim Start |
| `/etc/modprobe.d/synosnap.conf`, `/opt/synosnap/gentoo-modprobe-guard` | Skript | Wächter, siehe unten |
| `/etc/kernel/install.d/95-synosnap.install` | Skript | Haken für `kernel-install`, siehe unten |
| `/opt/synosnap/install-gentoo.sh`, `/opt/synosnap/gentoo.conf` | Skript | Kopie des Skripts und installierte Modulversion, damit Haken und `--rebuild-module` ohne Checkout laufen |
| `/bin/sbdctl`, `/usr/lib/synosnap/libsynosnap.so*`, `/opt/synosnap/` | Synology | Werkzeug und Bibliothek zum Modul |
| `/usr/lib/systemd/system-shutdown/synosnap.shutdown` | Synology | hängt `/` beim Herunterfahren nur lesend ein |
| `/bin/abb-cli`, `/opt/Synology/ActiveBackupforBusiness/`, `/etc/systemd/system/synology-active-backup-business-linux-service.service` | Synology | Agent |
| `/etc/revdep-rebuild/60-synology-active-backup` | Skript | nimmt `abb-cli` von der Prüfung durch `revdep-rebuild` aus, siehe unten |

Nicht übernommen werden Synologys Haken für `apt`, `dpkg`, initramfs-tools und die Kernelpakete von Debian; es gibt sie auf Gentoo nicht. Portage kennt keine dieser Dateien.

`revdep-rebuild` (gentoolkit) durchsucht `/usr/bin` nach Programmen mit fehlenden Bibliotheken, wertet dabei aber den RPATH nicht aus. `abb-cli` findet `libicuuc.so.56`, `libicudata.so.56`, `libssl.so.3` und `libcrypto.so.3` über seinen RPATH unter `/opt/Synology/ActiveBackupforBusiness/lib` (`ldd` meldet nichts als fehlend); ohne Maske meldet `revdep-rebuild` die Datei trotzdem als „Broken orphaned files“. Die Meldung ist folgenlos, es wird nichts neu gebaut. Das Skript legt deshalb eine Maske (`SEARCH_DIRS_MASK`) nur für diese eine Datei an, wie es Binärpakete in Portage tun. Belegt am 02.01.2027 mit gentoolkit 0.8.3: mit der Maske als Umgebungsvariable und danach mit der von Hand angelegten Datei meldet `revdep-rebuild -p -i` „Your system is consistent“. **Nicht getestet:** das Anlegen der Datei durch das Skript.

### Der Wächter

Das Modul kompiliert Adressen aus der `System.map` fest ein (`kernel-config.h`). Auf Gentoo baut man einen Kernel oft unter gleicher Versionsnummer neu, etwa nach einer geänderten Option. Dann ändern sich die Adressen, `vermagic` aber nicht: Das alte Modul würde geladen und riefe Kernelfunktionen an falschen Adressen auf. DKMS kennt den Fall nicht, weil Distributionskernel bei jedem Bau eine neue Versionsnummer tragen.

Das Skript schreibt deshalb neben das Modul, für welchen Kernelbau es gebaut ist: Version und Bauzeile, wie `uname -r` und `uname -v` sie ausgeben (aus `include/generated/utsversion.h` des Quellbaums). `/etc/modprobe.d/synosnap.conf` leitet jedes `modprobe synosnap` über den Wächter. Der lädt nur, wenn die Kennung zum laufenden Kernel passt. Sonst schreibt er eine Zeile ins Kernel-Log, `systemd-modules-load.service` gilt als fehlgeschlagen, und es gibt keine Sicherung, bis das Modul neu gebaut ist. `insmod` umgeht den Wächter.

### Kernel-Updates: Haken für kernel-install

`kernel-install` (systemd) führt beim Installieren eines Kernels alle Skripte unter `/etc/kernel/install.d/*.install` aus. Auf Gentoo ruft `make install` das Programm `installkernel` auf, und das reicht an `kernel-install` weiter, wenn `sys-kernel/installkernel` mit `USE=systemd` gebaut ist. Der Haken `95-synosnap.install` ruft bei `add` die Kopie des Skripts mit `--kernel-hook <Kernel>` auf:

- Das Modul wird gegen den Quellbaum unter `/lib/modules/<Kernel>/build` gebaut und samt Kennung abgelegt. Ein geladenes Modul bleibt bis zum Neustart unangetastet.
- Liegt schon ein Modul für genau diesen Kernelbau da, passiert nichts.
- Der Bau läuft in leerer Umgebung (`env -i`), weil das `make install` des Kernels Variablen exportiert, die einen zweiten Kernel-Bau stören.
- Scheitert der Bau, meldet der Haken das und endet trotzdem mit 0: Der Kernel wird installiert und startet, nur ohne Modul und ohne Sicherung. Das ist anders als auf Debian, wo ein gescheiterter Modulbau das Kernel-Update aufhält. Grund: Ein selbst gebauter Kernel soll nicht an einem Sicherungsmodul hängen bleiben; der Wächter und die fehlgeschlagene Unit zeigen den Zustand an.
- Bei `remove` löscht der Haken Modul, Kennung und den Link auf die `System.map` aus `/lib/modules/<Kernel>`.

Was der Haken nicht abdeckt: einen von Hand nach `/boot` kopierten Kernel, ein `installkernel` ohne `USE=systemd` und einen erneuten Bau nach `make install` ohne erneutes `make install`. In allen drei Fällen greift der Wächter, und `/opt/synosnap/install-gentoo.sh --rebuild-module [Kernel]` behebt es.

### Grenzen

- **Kein Initramfs:** Auf Debian lädt ein Skript im Initramfs das Modul, hängt `/` kurz nur lesend ein und übernimmt die Änderungsverfolgung (`/etc/synosnap/dla/reload_*`), bevor `/` eingehängt wird. Das fehlt hier. Ob die Sicherung nach einem Neustart inkrementell bleibt, ist nicht getestet; zu rechnen ist mit einer Vollsicherung nach jedem Neustart.
- **Neue Kernelserie:** Der Kompiliertest deckt Gentoo nicht ab. Vor einem Sprung (z. B. 7.4 auf 7.5) prüfen, ob das Modul baut und ob die nachgebauten Kernelstrukturen noch stimmen (README, „Limitations and risks“).
- **OpenRC** wird nicht unterstützt, der Agent bringt nur eine systemd-Unit mit.
- **Der Agent ruft `dkms install` auf**, wenn das Modul beim Start des Dienstes nicht geladen ist. Das scheitert auf Gentoo ohne Folgen; geladen wird über `modules-load.d` und den Wächter.

## Kompiliertest

- `.gitlab-ci.yml` baut das Modul für jeden Kernel aus den Listen `KERNEL`: bei Änderungen an `build-tools/patches/synosnap/` oder der CI-Datei selbst, dazu jederzeit von Hand oder per Zeitplan.
- Bestanden ist der Test, wenn `synosnap.ko` entsteht und `modinfo` als `vermagic` den Zielkernel nennt. Das Bau-Log hängt als Artefakt am Job.
- Die Images sind mit Digest gebunden und werden von Hand angehoben.
- Der Fedora-Job holt `kernel-core` und `kernel-devel` von Fedoras Bauserver Koji, weil die Paketquellen nur den neuesten Kernel behalten. Die Pakete sind dort unsigniert und deshalb per SHA-256 gebunden: Wer den Kernel wechselt, vergleicht sie vorher mit den signierten Paketen aus dem Repository (`rpm -qp --qf '%{SHA256HEADER} %{PAYLOADSHA256}\n'`) und trägt die neuen Summen in beiden Dateien ein.
- `.github/workflows/kompiliertest.yml` ist derselbe Test für den GitHub-Spiegel: gleiche Kernel, Images, Prüfsumme und Bauschritte, auf GitHubs Rechnern. Er läuft bei Änderungen am Modul oder am Workflow auf `main`, bei Pull Requests und von Hand; einen Zeitplan hat er nicht. Das Bau-Log steht im letzten Schritt des Laufs. Die Checkout-Action ist an einen Commit gebunden (v7.0.1).
- Beide Dateien gleich halten: Kernel, Images und Bauschritte bei jeder Änderung in beiden nachziehen. GitLab führt den GitHub-Workflow nicht aus und umgekehrt.
