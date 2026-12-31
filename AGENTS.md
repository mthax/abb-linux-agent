# Repository instructions

- Dieses Repository ist der eigene Fork von `Peppershade/abb-linux-agent`: gepatchtes Kernelmodul `synosnap` und Build-Skript, das den originalen Synology-Installer von „Active Backup for Business Agent“ für neuere Linux-Kernel umpackt (Überblick in `README.md`, Herkunft und Pflege in `FORK.md`).
- Zusätzlich gelten die zentralen Homelab-Anweisungen in [AGENTS.md](../../AGENTS.md); der Link setzt den lokalen Checkout unter `ansible/repos/` voraus.
- Hintergrund: [Bestand](../../doc/bestand/abb-linux-agent.md), [Befunde](../../doc/befunde/abb-linux-agent.md) und [Aufgaben und Ideen](../../doc/aufgaben/abb-linux-agent-ideen.md); Kurzaufgaben in `TODO.md`. Die Links setzen den lokalen Checkout voraus.

# Fork und Upstream

- Das Remote `upstream` (GitHub) wird nur gelesen; seine Push-URL steht auf `DISABLED` und bleibt so. Eigene Arbeit liegt auf `main`.
- Neuen Upstream-Stand per Merge übernehmen, nicht per Rebase: Die veröffentlichte Historie bleibt unverändert. Ablauf in `FORK.md`. Vor dem Merge den Diff lesen, weil das Ergebnis als root installiert wird und Code im Kernel ausführt.
- Upstream-Dateien nur ändern, wo es fachlich nötig ist, und nicht umformatieren, damit Merges konfliktarm bleiben. Eigene Dokumentation gehört in eigene Dateien (`README.md`, `FORK.md`, `TODO.md`, `changelog.md`). Die `README.md` ist seit 27.12.2026 eine eigene Fassung (Auftrag Manuel) und bleibt bei Upstream-Merges erhalten; seit 31.12.2026 ist sie auf Auftrag Manuel englisch und bleibt englisch, alle übrigen Dateien bleiben deutsch (Verweise auf ihre Abschnitte nutzen die englischen Überschriften). Sie bei jeder Änderung an Basis, Versionen, Kernel-Liste oder Ablauf nachziehen. Dasselbe gilt für die `ANLEITUNG.md` (eigene Datei seit 28.12.2026): Versionen, Befehle und erwartete Ausgaben aktuell halten und nur als getestet bezeichnen, was belegt ist.
- Jede Abweichung an Upstream-Dateien in `FORK.md` unter „Eigene Abweichungen“ eintragen.
- `build-tools/install-gentoo.sh` (eigene Datei seit 29.12.2026) installiert auf Gentoo ohne `dpkg`: Versionen und Prüfsummen liest es aus `build.sh`, die Liste der Modulquellen steht dort ein zweites Mal und muss zu `build.sh` passen. Bei jeder Änderung am Skript die Anleitung in der `README.md` (Abschnitt „Gentoo“) und den Aufbau in `FORK.md` nachziehen und nur als getestet bezeichnen, was auf einem Gentoo-Rechner belegt ist.
- `build-tools/build-rpm.sh` (eigene Datei seit 31.12.2026) baut den Installer für Fedora aus Synologys RPM-Original: Versionen liest es aus `build.sh`, die Prüfsummen der RPMs stehen im Skript selbst, die Liste der Modulquellen steht dort ein weiteres Mal und muss zu `build.sh` passen. Dateien nur für den RPM-Installer liegen unter `build-tools/patches/rpm/`. Bei jeder Änderung daran den Abschnitt „Fedora“ in `README.md` und `FORK.md` nachziehen und nur als getestet bezeichnen, was auf einem Fedora-Rechner belegt ist.
- Der Kompiliertest steht zweimal im Repository: `.gitlab-ci.yml` (GitLab) und `.github/workflows/kompiliertest.yml` (GitHub-Spiegel). Kernel-Liste, Images und Bauschritte bei jeder Änderung in beiden Dateien nachziehen. Der Upstream-Workflow `test-dkms.yml` ist entfernt und bleibt es auch nach einem Merge.
- Das Repository wird seit 27.12.2026 öffentlich nach GitHub gespiegelt (`mthax/abb-linux-agent`): keine Hostnamen, IP-Adressen, Zugangsdaten oder sonstigen Homelab-Details in Dateien und Commit-Messages. Verweise auf die zentrale Doku bleiben relative Links, die nur im lokalen Checkout funktionieren.
- Gebaute Installer (`install.run`), Synology-Originale und daraus entpackte Dateien (`*.deb`, `*.rpm`) nie einchecken und nie öffentlich ablegen; sie enthalten proprietäre Programme von Synology.

# Kernelmodul

- Änderungen unter `build-tools/patches/synosnap/` nie ohne Kompiliertest gegen die eingesetzten Kernel ausrollen und nie zuerst auf einem produktiven Host. Ein erfolgreicher Kompiliertest belegt nur, dass das Modul baut, nicht dass Snapshots oder Backups funktionieren.
- Bei jeder Änderung am Modul die Version anheben; DKMS und dpkg erkennen gleiche Versionsnummern nicht als neuen Stand. Fundstellen der Versionen stehen in `FORK.md`.
- `build.sh`, `build-rpm.sh`, `verify_build.sh` und `make` nur auf Auftrag und nur in einer Testumgebung ausführen.

# Commit-Messages

- Schreibe Commit-Messages (Betreff und Text) immer auf Deutsch. Englische Fachbegriffe wie Disk, Compiler oder Commit sind erlaubt, wo sie sich anbieten; Satzbau und übrige Wörter sind deutsch.
- Beispiel: `README.md um Build-Anleitung ergänzt` statt `Add build instructions to README.md`.

# Changelog

- Halte Änderungen in `changelog.md` dieses Repos fest, nicht im zentralen Changelog des Ansible-Projekts: neue Punkte oben im Abschnitt des aktuellen Datums; fehlt er, oben `# JJJJ-MM-TT`, eine Leerzeile und den Punkt als Listeneintrag anlegen.
