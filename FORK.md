# Fork von Peppershade/abb-linux-agent

Eigenständig gepflegte Fassung. Beschreibung, Kernel-Tabelle und Bauanleitung des Upstreams stehen unverändert in der [README.md](README.md). Das Projekt steht in keiner Verbindung zu Synology.

## Herkunft und Stand

| | |
|---|---|
| Upstream | <https://github.com/Peppershade/abb-linux-agent>, Standard-Branch `master` |
| Übernommener Stand | `d04e7ee` vom 11.06.2026 (jüngster Tag davor: `v3.2.0-5055`) |
| Versionen | Agent 3.2.0-5055, Kernelmodul `synosnap` 0.12.12 |
| Vorlage von Synology | Agent 3.2.0-5053 mit `synosnap` 0.12.10 (laut Upstream) |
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
- Am Code, an den Build-Skripten und am CI-Workflow: keine
