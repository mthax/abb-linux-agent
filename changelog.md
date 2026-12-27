# 2026-12-27

- Basis auf Synology 3.2.4-5568 mit `synosnap` 0.12.12 gehoben (AB19, Auftrag Manuel; nicht kompiliert, nicht gebaut, auf keinem Host getestet):
  - Modulquellen durch Synologys Original ersetzt und die Änderungen des Forks einzeln übertragen; Liste mit Fundstellen in `FORK.md`. Modulversion `0.12.1201` (AB10, AB20).
  - Neu gegenüber dem bisherigen Fork: `file_write_block()` erkennt eigene Schreibzugriffe über den Zeiger `sd_direct_bio` statt über Bit 28 in `bi_opf`, und `strncpy()` ist ersetzt, weil Kernel 7.3 die Funktion nicht mehr hat.
  - `genconfig.sh` entspricht wieder Synologys Original, der Rückfall auf `/proc/kallsyms` entfällt (AB1).
  - `build-tools/build.sh` prüft die SHA-256-Summen der Original-DEBs (AB3), ändert am Agenten nur noch die Treiberversion in `DRIVER_INFO` und ersetzt keine Build-Nummern in den Programmen mehr. `build-tools/patches/variables.sh` nachgezogen.
  - `FORK.md` um „Basis wechseln“, das Versionsschema und die Abweichungen am Modul ergänzt, `TODO.md` und einen Kommentar in `.gitlab-ci.yml` nachgezogen.
- `TODO.md` um AB19 bis AB22 ergänzt (veraltete Basis, Versionskollision `synosnap` 0.12.12, Patch-Dateien statt ganzer Dateien, Aktualisierung durch den Backup-Server) und in `FORK.md` den Stand der Vorlage (Originale bis 3.2.4-5568) vermerkt; nur Doku.
- Proxmox-Unterstützung im Installer (Auftrag Manuel; kein vollständiger Build, nicht auf einem Host getestet): `build-tools/build.sh` ersetzt in Synologys `install.sh` die feste Paketliste durch das Einbinden von `build-tools/patches/kernel_packages.sh` und bricht ab, wenn die erwartete Zeile nicht genau einmal vorkommt. Auf Kerneln mit der Endung `-pve` verlangt der Installer jetzt `proxmox-headers-<Kernel>` und das Metapaket der Kernelserie, überall sonst wie bisher `linux-headers-<Kernel>`.
- Kompiliertest des Kernelmoduls als GitLab-CI (AB8, Auftrag Manuel; Pipeline noch nicht gelaufen): `.gitlab-ci.yml` baut `synosnap` per DKMS gegen Proxmox `7.3.9-1-pve`, `7.3.11-1-pve`, `7.0.14-36-pve` und Ubuntu `7.0.0-56-generic`.
- `FORK.md` um die Abweichungen am Code und den Abschnitt „Proxmox“ ergänzt, `TODO.md` nachgezogen.
- Repository als eigener Fork von `Peppershade/abb-linux-agent` aufgenommen (Upstream-Commit `d04e7ee` vom 11.06.2026, Agent 3.2.0-5055, synosnap 0.12.12). `AGENTS.md`, `CLAUDE.md`, `FORK.md`, `TODO.md` und `changelog.md` angelegt, `.gitignore` um `.idea/`, `.SynologyWorkingDirectory/` und `Icon?` ergänzt. Code, Build-Skripte, CI-Workflow und `README.md` sind unverändert.
