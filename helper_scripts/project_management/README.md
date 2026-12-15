# Projektverwaltung

Shell und die installierte Raycast-Erweiterung verwenden `~/.config/dav/projects.json`.
Alle Änderungen an dieser Datei laufen über `dav_project_registry.py` (Python 3,
Standardbibliothek). `newstory` nutzt dieselbe Registrierung, auch beim Aufruf
über einen Raycast-Symlink.

```bash
source /Users/rk/projects/personal/davR/helper_scripts/project_management/dav_project_manager.sh
pj refresh
pj refresh --dry-run
pj doctor
pj open lobau cd
```

`newstory` ohne Argumente fragt im Terminal Redaktion (fzf), Titel (gum), Land und die
zu öffnenden Programme ab (fzf, Mehrfachauswahl mit LEERTASTE). `newdst`/`newndr` fragen
den Titel, das Land und die Programme. Ohne Terminal (Raycast, Tests) gilt das Land der
Redaktion und Central do Trabalho öffnet den Projektordner mit `README.md`.

Das Land bestimmt die Koordinatensysteme (`dav_story_crs.py`): bei einem Land dessen
nationales System (Österreich EPSG:31287, Deutschland 25832, sonst das Landessystem
oder eine UTM-Zone), bei mehreren europäischen EPSG:3035 (LAEA Europe), sobald ein Land
außerhalb Europas dabei ist EPSG:8857 (Equal Earth). Europäische Stories bekommen 3035
immer als flächentreue Alternative. Das erste System wird CRS des QGIS-Projekts, alle
stehen in `README.md` (unter Daten) und `AGENTS.md`. Ist ein Land nicht in der Liste,
nimmt das Suchfeld auch EPSG-Codes; unbekannte Codes schlägt `projinfo` nach. Ohne
Rückfrage: `NEWSTORY_LAND="at de" newdst Titel`. ESC nimmt das Land der Redaktion
(dst und personal Österreich, ndr Deutschland). Neue Länder kommen in `COUNTRIES` in
`dav_story_crs.py`, danach `python3 dav_story_crs.py refresh` (schreibt
`templates/crs.json` mit `projinfo`).

Alles zu einer Story steht im Projektordner: `README.md` mit Robins Notizen (Frage,
Daten, Quellen und Links, Gesprächspartner, Notizen, Methodik, Ergebnisse) und eine
kurze `AGENTS.md` für Codex und Claude, die auf die README verweist. Den Überblick über
alle Stories führt das Wiki in `vault_work_ai` (Investigation-Notizen, `ingest`).
Rohe Mails zur Story kommen als `.eml` (aus dem Mailprogramm hineingezogen) in den
Ordner `mails/` ganz oben im Projekt; er steht in `.gitignore`, damit Mails von
Quellen nicht in ein Repository gelangen.
Unterlagen wie PDFs kommen nach `unterlagen/pdfs/`. Bei dst und ndr legt `newstory`
im Vault eu nur noch einen leeren Ordner `links/` an, in den clip-to-obsidian
Web-Clippings speichert (der Clipper schreibt nur in Vaults). Im Projekt zeigt der
Symlink `unterlagen/links/` darauf; bei personal ist es ein normaler Ordner.
Bis 2026-10-13 kamen dazu ein Hardlink
der `AGENTS.md` nach `vault_work_ai/stories/` sowie `Readme.md`, `Texto.md` und ein
Raycast-Befehl im Vault eu; bestehende Stories behalten sie.
Jede Story bekommt `<slug>.Rproj` und ein leeres QGIS-3.44-LTR-Projekt (`<slug>.qgs`,
Solothurn); die Programmauswahl öffnet nur. QGIS in der Liste startet `QGIS.app` (3.44),
nicht die 4.2-Installation.

`pj notes` (oder `notestory`) schreibt für eine ältere dst- oder ndr-Story den
Raycast-Befehl, der `Readme.md` im Vault eu öffnet. Im Projektordner reicht `pj notes`.
Eine vorhandene `Readme.md` bleibt unverändert. Neue Stories brauchen das nicht.

`rmstory` (ohne Argument per fzf, sonst Name oder Pfad) verschiebt Projektordner und
den Story-Ordner im Vault eu, bei älteren Stories auch Vault-Notiz und Raycast-Skript,
in den Papierkorb und entfernt den Registry-Eintrag. Vorher zeigt es alles an und fragt nach; `--yes` überspringt das.
Es entfernt nur registrierte Projekte oder datierte Story-Ordner.

`pj refresh` durchsucht standardmäßig `~/projects`, höchstens sieben Ebenen tief.
R-/QGIS-Dateien, Git-Projekte, `.dav-project` und datierte Story-Ordner gelten als
Projektmarker. Erkannte Projekte werden nicht weiter durchsucht. Datenordner,
Abhängigkeiten, versteckte Ordner und Verzeichnis-Symlinks werden übersprungen.
Die Tiefe lässt sich mit `pj refresh --max-depth 10` ändern. Ein ausdrücklich
angegebenes Verzeichnis kann auch außerhalb von `~/projects` liegen.

`pj doctor` meldet fehlende Verzeichnisse und doppelte Namen/Pfade. Fehlende
Verzeichnisse werden beim Aktualisieren nicht gelöscht. `pj remove` entfernt
nur einen Registrierungseintrag; ein vorhandenes Projekt kann beim nächsten
Scan wieder hinzukommen. Es gibt noch keine dauerhafte Ausschlussliste.

Für die vorhandene Raycast-Erweiterung „Open Project“ ist `pj raycast-sync` nicht
nötig. Dieser ältere Befehl erzeugt separate Skripte und ist nicht Bestandteil
der neuen Registrierung. Außerhalb von `newstory` angelegte Projekte benötigen
aktuell noch `pj refresh`; die Erweiterung führt den Scan nicht selbst aus.

Konfiguration für Tests oder andere Ablagen:

- `PROJECTS_CONFIG_FILE`: alternative JSON-Datei (für Unterprozesse exportieren).
- `PROJECTS_BASE_DIR`: alternatives Suchverzeichnis.
- `--config PATH`: direkte Option des Python-Helfers vor dem Unterbefehl.

Bei Änderungen wird die vorherige Datei als `projects.json.bak` gespeichert.
Dies ist eine Sicherung der unmittelbar vorherigen Version, keine Historie.
Ungültige Registrierungen werden nicht automatisch zurückgesetzt.

```bash
python3 helper_scripts/project_management/dav_project_registry.py --help
python3 -m unittest discover -s helper_scripts/tests -v
```

Die vollständige Untersuchung mit offenen Problemen und Empfehlungen steht in
[WORKFLOW_AUDIT_DE.md](../../WORKFLOW_AUDIT_DE.md).
