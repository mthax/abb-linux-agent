# Fork von Peppershade/abb-linux-agent

Eigenständig gepflegte Fassung. Beschreibung, Kernel-Tabelle und Bauanleitung des Upstreams stehen unverändert in der [README.md](README.md). Das Projekt steht in keiner Verbindung zu Synology.

## Herkunft und Stand

| | |
|---|---|
| Upstream | <https://github.com/Peppershade/abb-linux-agent>, Standard-Branch `master` |
| Übernommener Stand | `d04e7ee` vom 11.06.2026 (jüngster Tag davor: `v3.2.0-5055`) |
| Versionen | Agent 3.2.0-5055, Kernelmodul `synosnap` 0.12.12 |
| Vorlage von Synology | Agent 3.2.0-5053 mit `synosnap` 0.12.10 (laut Upstream). Neuere Originale gibt es bis 3.2.4-5568 (21.12.2026); der Fork beruht noch auf 3.2.0-5053. Deren `synosnap` 0.12.12 ist ein anderer Treiber und trägt dieselbe Nummer wie das Modul dieses Forks. |
| Herkunft des Moduls | `dattobd` (Datto) → `elastio-snap` (Elastio, heute [Axcient](https://github.com/Axcient/elastio-snap)) → `synosnap` (Synology) |

## Lizenz

- Die Quellen des Kernelmoduls stehen unter der GPL v2 (Kennzeichnung `SPDX-License-Identifier: GPL-2.0-only` in den Dateien, Aussage in der Upstream-README). Eine eigene `LICENSE`-Datei hat der Upstream nicht.
- Der Synology-Installer und die darin enthaltenen Programme des Agenten sind proprietär. Sie gehören nicht in dieses Repository. Ein gebautes `install.run` enthält sie und wird nicht öffentlich weitergegeben.

## Branches und Remotes

- `main`: eigener Stand. Upstream-Änderungen kommen per Merge hinein.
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
- Danach den vorgemerkten Merge prüfen, Tabelle und Abweichungen in dieser Datei sowie `changelog.md` nachziehen und erst dann committen. Abbrechen geht mit `git merge --abort`.
- Zusätzlich lohnt der Blick auf `Axcient/elastio-snap`: Dort erscheinen Anpassungen an neue Kernel oft früher.

## Versionsnummern

Die Version steht an mehreren Stellen und wird beim Bauen nicht aus einer Quelle abgeleitet:

- `build-tools/build.sh`: `AGENT_VERSION`, `AGENT_BUILD_TAG`, `SYNOSNAP_VERSION` und die Ersetzung der Build-Nummer in den Programmen
- `build-tools/patches/variables.sh`: Dateinamen und Versionen für den Installer
- `build-tools/patches/synosnap/elastio-snap.h`: `ELASTIO_SNAP_VERSION`, das ist die Version, die `modinfo` zeigt (derzeit noch 0.12.10)
- `build-tools/patches/synosnap/dkms.conf`: `PACKAGE_VERSION`; diese Datei übernimmt `build.sh` nicht, sondern setzt die Version in der `dkms.conf` aus dem Synology-Paket

## Eigene Abweichungen

- Verwaltungsdateien: `AGENTS.md`, `CLAUDE.md`, `FORK.md`, `TODO.md`, `changelog.md`
- `.gitignore`: drei Muster für Entwicklungsumgebung, Synology Drive und macOS ergänzt
- `build-tools/build.sh`: ersetzt beim Packen in Synologys `install.sh` die Zeile `packages=(linux-headers-$(uname -r) dkms make)` durch das Einbinden von `kernel_packages.sh`. Steht sie im Original nicht genau einmal, bricht der Build ab.
- `build-tools/patches/kernel_packages.sh` (neu): Paketliste des Installers, mit eigenem Zweig für Proxmox
- `.gitlab-ci.yml` (neu): Kompiliertest des Moduls gegen die eingesetzten Kernel
- Am Kernelmodul (`build-tools/patches/synosnap/`) und am GitHub-Workflow: keine. Der Workflow ist in GitLab wirkungslos.

## Proxmox

Stand 27.12.2026: umgesetzt, aber weder vollständig gebaut noch auf einem Host getestet. Synologys Installer scheitert auf Proxmox, weil es `linux-headers-<Kernel>` dort nicht gibt.

Auf Kerneln mit der Endung `-pve` installiert der Installer vor `dkms` und `make`:

- `proxmox-headers-<Kernel>` für den laufenden Kernel, damit DKMS das Modul bauen kann.
- `proxmox-headers-<Serie>` (z. B. `proxmox-headers-7.3`), damit bei Kernel-Updates dieser Serie die neuen Header mitkommen. Das Paket geht bei jedem Lauf an `apt`; ist es schon aktuell, passiert nichts.

Grenzen und Betrieb:

- **Kernel:** Der Upstream hat das Modul nur bis Kernel 7.0 getestet. Ob es gegen 7.3 baut, zeigt der Kompiliertest; ob Snapshots und Backups dort funktionieren, zeigt er nicht.
- **Gebaut wird nicht für alle Kernel:** Bei der Installation entsteht das Modul nur für den laufenden und den neuesten installierten Kernel, für den neuesten nur mit vorhandenen Headern. Für einen älteren Rückfall-Kernel die Header installieren und `dkms autoinstall -k <Kernel>` ausführen.
- **Kernel-Updates:** Baut das Modul gegen einen neuen Kernel nicht, schlägt auch die Konfiguration des Kernelpakets fehl, und `apt` endet mit Fehler (aus den Paketskripten hergeleitet: Der Kernel ruft DKMS mit `run-parts --exit-on-error` auf). Vor einem Kernel-Update deshalb den Kompiliertest um diesen Kernel ergänzen und danach `dkms status` prüfen.
- **Wechsel der Kernelserie** (z. B. 7.3 auf 7.4): Das Metapaket der alten Serie bringt die neuen Header nicht mit, DKMS überspringt den neuen Kernel dann ohne Fehler. Vor dem Neustart `proxmox-headers-<neue Serie>` installieren und `dkms autoinstall -k <neuer Kernel>` ausführen.
- **Secure Boot:** Das Modul lädt nur mit eigener Signatur. Ist Secure Boot aktiv und `mokutil` vorhanden, erzeugt das Synology-Paket einen Schlüssel unter `/opt/synosnap/` und signiert damit. Den Schlüssel trägt man danach einmal von Hand ein (`mokutil --import /opt/synosnap/MOK.der`, Neustart, Bestätigung an der Konsole). Auf Proxmox nicht getestet.
- **ZFS:** Der Agent sichert ZFS-Pools vermutlich nicht mit (Annahme, nicht geprüft). Für Daten auf ZFS einen anderen Weg vorsehen.
- **Alte Proxmox-Versionen**, deren Header nur `pve-headers-<Kernel>` heißen (Proxmox VE 7), werden nicht unterstützt.

## Kompiliertest

- `.gitlab-ci.yml` baut das Modul für jeden Kernel aus den Listen `KERNEL`: bei Änderungen an `build-tools/patches/synosnap/` oder der CI-Datei selbst, dazu jederzeit von Hand oder per Zeitplan.
- Bestanden ist der Test, wenn `synosnap.ko` entsteht und `modinfo` als `vermagic` den Zielkernel nennt. Das Bau-Log hängt als Artefakt am Job.
- Die Images sind mit Digest gebunden und werden von Hand angehoben.
