# Aufgaben

Details und Begründung zu jeder Nummer in den [Befunden](../../doc/befunde/abb-linux-agent.md) bzw. in [Aufgaben und Ideen](../../doc/aufgaben/abb-linux-agent-ideen.md) (setzt den lokalen Checkout unter `ansible/repos/` voraus).

## Als Nächstes

Von Manuel am 27.12.2026 gewählt, Umsetzung nach Fork und Doku.

- [x] AB8 Kompiliertest des Moduls in GitLab-CI gegen die eingesetzten Kernel. Stand 27.12.2026: Pipeline laut Manuel durchgelaufen; derselbe Test läuft als GitHub Action im Spiegel, erster Lauf am 27.12.2026 für alle vier Kernel grün.
- [x] AB14 Proxmox-Header im Installer. Stand 27.12.2026: auf einem Proxmox Backup Server 4 mit Kernel 7.3.9-1-pve installiert; Header, DKMS-Bau und Laden des Moduls ohne Fehler.
- [x] AB15 Modul gegen Kernel 7.3 bauen. Stand 27.12.2026: `strncpy()` ersetzt, das es in 7.3 nicht mehr gibt; Syntax und Symbole gegen die Proxmox-Header geprüft, Kompiliertest steht aus. Stand 28.12.2026: gebaut, geladen, Voll- und inkrementelle Folgesicherung auf Kernel 7.3.9-1-pve ohne Fehler; Neustart am 28.12.2026 ohne Fehler: Modul aus dem Initramfs geladen, Änderungsverfolgung übernommen; offen ist nur die erste Sicherung danach. Die Wiederherstellung wird nicht getestet (Entscheidung 28.12.2026). Erledigt 29.12.2026: auf Kernel 7.3 sind Bau, Laden, Voll- und inkrementelle Sicherung und der Neustart mit übernommener Änderungsverfolgung belegt; die erste Sicherung nach dem Neustart lief inkrementell.
- [x] AB26 Zweiter Aufruf von `IOCTL_TRANSITION_INC` nach der Sicherung endet mit `-EINVAL` und einer Fehlerzeile im Agentenprotokoll. Geklärt am 28.12.2026: Die Folgesicherung läuft trotzdem inkrementell, es ist nur eine Logmeldung. Offen: entscheiden, ob die Upstream-Änderung (Erfolg melden) übernommen wird, damit die Fehlerzeile verschwindet (Modulversion dann 0.12.1202). Stand 28.12.2026: Upstream-Änderung übernommen (Erfolg statt `-EINVAL`), Modul 0.12.1202 für Release 1.0.1; Der Installer tauscht dabei auch den gleich alten Agenten (`agent_driver_info.sh`). Kompiliertest, Build-Lauf und Erprobung auf einem Rechner stehen aus. Erledigt 28.12.2026: Sicherung mit Release 1.0.3 auf einem Proxmox Backup Server ohne die Fehlerzeilen.
- [x] AB9 Reproduzierbarer Build und nicht öffentliche Ablage von `install.run` mit Prüfsumme. Stand 28.12.2026: erster Teil umgesetzt, `build.sh` baut reproduzierbar (zwei Läufe unter verschiedenen Bedingungen auf einem Rechner bitgleich); Abgeschlossen 28.12.2026 (Entscheidung): Ablage in einer Paket-Registry, Build in der CI und Verteilung per Playbook entfallen; gebaut wird weiter auf dem Zielrechner. Bei Gelegenheit die Prüfsumme eines Builds auf einem zweiten Rechner vergleichen.

## Befunde der Analyse vom 27.12.2026

Nur Vorschläge, noch nicht beauftragt.

### Korrigieren

- [x] AB1 `genconfig.sh`: Rückfall auf `/proc/kallsyms` liefert für einen nicht laufenden Kernel falsche Adressen. Stand 27.12.2026: Rückfall entfernt (Synologys Original), Kompiliertest steht aus. Erledigt 28.12.2026: Kompiliertest grün, DKMS-Bau auf einem Proxmox Backup Server.
- [x] AB2 `genconfig.sh`: lädt ein Debug-Paket ohne Signaturprüfung und entpackt es als root. Stand 28.12.2026: Das Paket holt jetzt `apt-get download`, das die Echtheit prüft (Modul 0.12.1206, Release 1.0.5); im Fehlerfall wird aufgeräumt. Mit Attrappen getestet, mit echtem Paket lief der Zweig nicht (kein Debian-Rechner). Als Vorabversion 1.0.5 veröffentlicht. Erledigt 29.12.2026 (Entscheidung): geschlossen; der Zweig ist nur mit Attrappen getestet, mit einem echten Debug-Paket auf Debian nicht.
- [x] AB3 `build.sh`: prüft Version und Prüfsumme des Originals nicht und meldet Ersetzungen als erfolgt, die nicht gegriffen haben. Stand 27.12.2026: Prüfsummen und Kontrolle von `DRIVER_INFO` eingebaut, noch kein Build gelaufen. Erledigt 28.12.2026: `build.sh` lief mit Prüfsummenprüfung durch.
- [x] AB4 `main.c`: Lesefehler beim COW-Klon führt beim Beenden zur Endlosschleife im COW-Thread. Stand 28.12.2026: Zähler im Fehlerzweig ergänzt, Modul 0.12.1203 für Release 1.0.2; Kompiliertest steht aus, der Fehlerfall selbst ist nicht nachgestellt. Erledigt 28.12.2026: in Release 1.0.2, Normalfall mit 1.0.3 erprobt, Fehlerfall ungetestet.
- [x] AB5 `main.c`: Verdacht auf Überlast des COW-Threads (Ersteinschätzung, Hypothese; ohne Vorrang). Bearbeitet 28.12.2026: Bauart am aktuellen Quelltext bestätigt (Warteschlange ohne Obergrenze, Abbruch erst unter 5 % verfügbarem Speicher, keine Ausnahme für eine Swap-Datei). Keine Änderung am Modul, weil sich der Fall nicht nachstellen lässt und eine Bremse im Schreibpfad selbst blockieren könnte; Hinweis in der `README.md` unter „Grenzen und Risiken“.
- [x] AB6 `main.c`: Schwächen beim Einhängen in den I/O-Pfad (doppelte Queue-Referenz bei Partitionen, Wiedereintritt aus dem Device-Mapper). Stand 28.12.2026: Die fehlende Freigabe der Sperre in `elastio_snap_get_file_extents()` ist behoben (Modul 0.12.1204, Release 1.0.3); die beiden anderen Punkte bleiben. Abgehakt 28.12.2026 (Entscheidung Manuel): Die beiden anderen Punkte sind nicht behoben und nie beobachtet.
- [x] AB27 `main.c`: `elastio_snap_get_file_extents()` gibt seinen Hilfsbereich in zwei Fehlerzweigen frei, obwohl er noch in der Speicherkarte des aufrufenden Prozesses hängt. Stand 28.12.2026: behoben, der Bereich wird mit `vm_munmap()` ausgetragen (Modul 0.12.1205, Release 1.0.4); Kompiliertest grün, als Vorabversion veröffentlicht. Erprobung auf einem Rechner steht aus, der Fehlerfall selbst ist nicht nachgestellt. Erledigt 29.12.2026: Der Stand läuft auf einem Proxmox-VE-Host, Voll- und inkrementelle Sicherung ohne Fehler; die Fehlerzweige selbst sind nur gegen die Kernelquellen geprüft.
- [x] AB7 `verify_build.sh` prüft noch die alten Versionen 3.1.0-4969 und 0.11.6. Stand 28.12.2026: neu geschrieben, prüft den gebauten Installer gegen den Checkout und wahlweise gegen das Original, Versionen aus `build.sh`; Erledigt 28.12.2026: gegen den Installer von Release 1.0.3 und das Original gelaufen, zehn veränderte Installer als Gegenprobe erkannt.
- [x] AB20 Versionskollision: Synologys `synosnap` 0.12.12 (im Original 3.2.4-5568) trägt dieselbe Nummer wie das gepatchte Modul des Forks, aber anderen Quelltext. Stand 27.12.2026: Modul heißt jetzt 0.12.1201, noch nicht gebaut oder installiert. Erledigt 28.12.2026: eigene Nummer auf drei Rechnern installiert, Aktualisierungen laufen damit.

### Klären

- [ ] AB16 Secure Boot auf einem Proxmox-Host: Signatur und Eintrag des Schlüssels klären, bevor der Agent dort installiert wird.
- [x] AB17 Header beim Wechsel der Proxmox-Kernelserie von Hand nachziehen (Betriebshinweis in `FORK.md`). Erledigt 28.12.2026 (Entscheidung): bleibt Betriebshinweis in `FORK.md` und `ANLEITUNG.md`; eine neue Kernelserie wird auf Proxmox nur von Hand installiert, dabei gehören die Header dazu.
- [x] AB18 Fehlgeschlagener Modulbau hält ein Kernel-Update auf. Erledigt 28.12.2026 (Entscheidung): keine Änderung am Code, der laute Fehler ist gewollt; Ausweg steht in der `ANLEITUNG.md`.
- [x] AB13 Abstand zum unveränderten Synology-Quelltext und Herkunft der installierten Pakete belegen. Erledigt 28.12.2026: Die früher installierten Pakete stammten aus dem Release des Upstream-Forks; der heutige Stand beruht auf per Prüfsumme festgelegten Originalen, und `verify_build.sh` belegt den Abstand.
- [x] AB22 Klären, ob der Backup-Server Linux-Agenten selbst aktualisiert (Agenten-Log, Aufgabenstatus); Risiko: Synologys Treiber 0.12.12 ohne die Kernel-Korrekturen des Forks. Geklärt 28.12.2026: Der Backup-Server aktualisiert Linux-Agenten nicht selbst.

### Verbessern

- [x] AB10 `modinfo` zeigt 0.12.10 statt 0.12.12 (`elastio-snap.h`). Stand 27.12.2026: Version überall 0.12.1201, am gebauten Modul noch zu prüfen. Erledigt 28.12.2026: Paket und geladenes Modul melden 0.12.1201.
- [x] AB11 `LICENSE`-Datei mit dem GPL-v2-Text ergänzt (27.12.2026).
- [x] AB12 `main.c`: nachgebaute interne Kernelstrukturen und Aufrufe über Symboladressen bei jedem neuen Kernel prüfen. Stand 28.12.2026: für 7.0 und 7.3 geprüft; bei jeder neuen Kernelserie erneut prüfen.
- [x] AB19 Basis auf Synology 3.2.4-5568 heben. Stand 27.12.2026: Kernel-Korrekturen auf den neuen Journal-Treiber übertragen; Kompiliertest grün, Installer am 27.12.2026 erstmals vollständig gebaut und gegen das Original geprüft; offen ist der Test von Snapshot, Aushängen und Sicherung. Erledigt 28.12.2026: Release 1.0 im Einsatz.
- [x] AB21 `build.sh` ersetzt ganze Dateien statt Patches anzuwenden; Änderungen als Patch-Dateien gegen ein per Prüfsumme festgelegtes Original führen. Verworfen 28.12.2026 (Entscheidung): `build.sh` lehnt jedes andere Original per Prüfsumme ab (AB3), `verify_build.sh` belegt die Abweichungen (AB7); Patch-Dateien würden Kompiliertest und Upstream-Merges erschweren.
