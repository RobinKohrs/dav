# Prüfung deiner Arbeitswerkzeuge für den Datenjournalismus

Stand: 28. September 2026. Projekt: `davR`, einschließlich der tatsächlich verwendeten Shell-Konfiguration und der lokalen Raycast-Erweiterung „Open Project“.

## Meine Empfehlung

**Behalte die hilfreichen Abkürzungen, aber gib jeder Aufgabe genau eine technische Umsetzung.** Raycast und Terminal dürfen dieselbe Funktion anbieten. Sie müssen dafür dieselben Regeln, dieselben Projektdaten und dieselbe Fehlerbehandlung verwenden.

Dein größtes Problem ist derzeit nicht die Anzahl der Befehle. Es ist, dass ähnlich klingende Befehle unterschiedliche Dinge wissen und tun. Du musst dadurch im Kopf behalten, welcher Einstieg gerade funktioniert. Dazu kommen Erfolgsmeldungen, die nicht zuverlässig belegen, dass eine Aktion erfolgreich war.

Ich würde zuerst die tägliche Projektarbeit stabilisieren: anlegen, finden, öffnen und Notizen erreichen. Danach kommen Sicherung und Dateioperationen, dann die meistgenutzten R-Funktionen. Ein vollständiges Neuschreiben aller Werkzeuge würde ich vermeiden: Es wäre viel Arbeit und würde bestehende Analysen unnötig gefährden.

## Umfang und Aussagekraft

Untersucht wurden die Struktur und Funktionsdefinitionen in 89 R-Dateien mit rund 25.500 Zeilen, 122 NAMESPACE-Exports, 20 Shell-Dateien sowie `newstory`, die Python-Helfer im Projekt, Paketmetadaten und der vorhandene GitHub-Workflow. Dazu kamen gezielte Detailprüfungen der Projektverwaltung, Dateiverarbeitung, Sicherung, Vorlagen und ausgewählter R-Helfer.

Außerhalb des Repositorys habe ich die relevanten Shell-Einstiege, die Projektregistrierung, die installierte Raycast-Erweiterung samt enthaltenen Quelltexten und ihre Entwicklungsquelle geprüft. Die Entwicklungsquelle liegt unter `~/vault/vault_work_ai/raycast/open-project`, die installierte Erweiterung unter `~/.config/raycast/extensions/open-project`.

Alle R-Dateien wurden geparst und in eine frische Umgebung geladen. Konkrete Fehler wurden mit kleinen, lokalen Beispielen reproduziert. Die Netzwerkschnittstellen und sämtliche fachlichen Ergebnisse der Datenfunktionen wurden **nicht** vollständig geprüft. Dieser Bericht ist deshalb keine Zertifizierung des gesamten Pakets.

Der Arbeitsstand enthielt schon vor meiner Arbeit zahlreiche Änderungen. Ich habe diese nicht zurückgesetzt, gesammelt committed oder durch eine allgemeine Bereinigung verändert.

## Warum Raycast „Lobau“ nicht fand

Der Projektordner existiert:

```text
/Users/rk/projects/dst/2026/08/2026-08-lobau
```

Darin liegen sowohl `lobau.Rproj` als auch `lobau.qgs`.

Die installierte Raycast-Erweiterung durchsucht jedoch nicht die Projektordner. Ihre Funktion `loadProjects()` liest ausschließlich `~/.config/dav/projects.json`. Vor der Reparatur enthielt diese Datei 23 Einträge, davon sieben mit nicht mehr vorhandenen Verzeichnissen. Lobau fehlte vollständig. Auch die Raycast-Einstellungen bestätigten, dass keine abweichende Konfigurationsdatei ausgewählt ist.

Mehrere Fehler verstärkten sich gegenseitig:

1. **Die Registrierung war veraltet.** Ein vorhandener Ordner wird dadurch nicht automatisch zu einem sichtbaren Raycast-Projekt.
2. **Der alte Scanner passte nicht zu deiner Ordnerstruktur.** Er suchte nur bis Tiefe drei, obwohl Geschichten häufig unter Redaktion/Jahr/Monat/Projekt liegen. Außerdem kombinierte er `-type d` mit Dateiendungen wie `.Rproj` und `.qgs`. Diese Dateimarker konnte er so gar nicht finden. Die Ausgabe war zusätzlich zeilengetrennt, während die nächste Verarbeitung Nullzeichen als Trenner erwartete.
3. **„New Story“ registrierte beim Raycast-Aufruf nicht.** Raycast startet einen Symlink in `~/Documents/raycast_shell_command`. Das Skript suchte den benachbarten Projektmanager relativ zu diesem Symlink, fand ihn nicht und übersprang die Registrierung. Der Aufruf meldete trotzdem Erfolg. Das habe ich in einem temporären Testverzeichnis reproduziert.
4. **Der direkte Aufruf hatte einen anderen Fehler.** `newstory` aktiviert `set -u`; der eingebundene Projektmanager griff auf die unter Bash nicht gesetzte Variable `ZSH_VERSION` zu. Reproduzierbares Ergebnis: Abbruch mit `ZSH_VERSION: unbound variable`, nachdem bereits Dateien angelegt worden waren.

Eine einzelne manuelle Ergänzung von Lobau hätte somit nur das sichtbare Symptom beseitigt.

## Was bereits repariert ist

Die Projektregistrierung hat jetzt eine gemeinsame Umsetzung in `helper_scripts/project_management/dav_project_registry.py`. Sie verwendet ausschließlich die Python-Standardbibliothek. Shell-Skripte bleiben als Einstiege erhalten; die fehleranfällige Arbeit mit JSON, Pfaden und gleichzeitigen Schreibzugriffen liegt an einer Stelle.

Umgesetzt sind:

- Erkennung von R-, QGIS-, Git- und datierten Story-Projekten, einschließlich unterschiedlicher historischer Ablagestrukturen.
- Unterstützung von `.qgs` und `.qgz`, auch im Unterordner `qgis/`.
- Begrenzte Suche mit standardmäßig sieben Ebenen; Abbruch der Suche innerhalb erkannter Projekte. Versteckte Verzeichnisse, typische Daten-/Abhängigkeitsordner und Verzeichnis-Symlinks werden nicht rekursiv durchsucht.
- Abgleich anhand des normalisierten vollständigen Pfads. Wiederholtes Registrieren erzeugt keinen zweiten Eintrag. Gleiche Projektnamen erhalten unterscheidbare Bezeichnungen.
- Sperre gegen konkurrierende Schreibzugriffe, Schreiben über eine temporäre Datei und anschließender atomarer Austausch. Vor einer Änderung wird die vorherige Registrierung als `projects.json.bak` gesichert.
- Fehlerhafte JSON-Dateien werden nicht mehr stillschweigend durch eine leere Projektliste ersetzt.
- Vorhandene Zusatzfelder und individuell vergebene Namen bleiben erhalten.
- Neue Befehle `pj refresh` und `pj doctor`. Der bisherige Scanner verwendet dieselbe Implementierung.
- Korrekte Auflösung des `newstory`-Symlinks und direkte Nutzung der Registrierung. Registrierungsfehler werden sichtbar gemeldet.
- Das Einlesen des Projektmanagers erzeugt keine Konfigurationsdateien mehr. Gewöhnliche Befehle starten auch keinen automatischen Dialog zum Ändern der Shell-Konfiguration.

**Die echte Registrierung wurde aktualisiert: 107 zusätzliche Projekte, insgesamt 130 Einträge.** Lobau ist mit dem korrekten Ordner und beiden Projektdateien enthalten. Die sieben alten, nicht mehr vorhandenen Pfade wurden erhalten und werden von `pj doctor` gemeldet. Ein fehlender Pfad kann beispielsweise auch ein nicht eingebundenes Laufwerk bedeuten und ist kein ausreichender Grund zum Löschen.

Die Datengrundlage für Raycast ist damit repariert. Die installierte Erweiterung liest weiterhin diese Datei. Ein vollständiger visueller Endtest der Ergebnisliste war wegen Fehlern der UI-Steuerung nicht möglich; ich habe daher nicht behauptet, die Anzeige oder das Öffnen aller Anwendungen erfolgreich getestet zu haben.

### Bedienung ab jetzt

In einer neuen Shell beziehungsweise nach erneutem Einlesen des Projektmanagers:

```bash
pj refresh                     # vorhandene Projekte registrieren
pj refresh --dry-run           # Änderungen ansehen, nichts schreiben
pj doctor                      # fehlende Pfade und doppelte Identitäten melden
pj open lobau cd                # in den Lobau-Ordner wechseln
pj open lobau r                 # RStudio-Einstieg
pj open lobau qgis              # QGIS-Einstieg
newstory dst "Neue Geschichte"  # anlegen und registrieren
```

Für die bestehende Raycast-Erweiterung ist **kein `pj raycast-sync` erforderlich**. Dieser ältere Befehl erzeugt zusätzliche Skriptbefehle pro Projekt und gehört zu einem anderen Öffnungsweg.

Die Reparatur hat klare Grenzen: Manuell außerhalb von `newstory` angelegte Projekte erscheinen erst nach `pj refresh`. Die Raycast-Erweiterung aktualisiert den Index noch nicht selbst. Es gibt noch keinen gemeinsamen Ausschluss-/Archivierungsmechanismus; ein entfernter Registrierungseintrag kann beim nächsten Scan wiedergefunden werden. Mehrere passende Projektdateien werden nach einer festen Reihenfolge ausgewählt, sofern keine gültige Datei ausdrücklich eingetragen ist. Diese Regeln stehen jetzt fest, sind aber noch nicht das vollständige Zielsystem.

## Welche Überschneidungen sinnvoll sind – und welche nicht

| Aufgabe | Heutige Einstiege | Empfohlene Richtung |
|---|---|---|
| Geschichte anlegen | `newstory`, `newdst`, `newndr`, `createdp`, `cdp`, alter Projektcreator | `newstory` als einzige Umsetzung. `newdst`/`newndr` dürfen kurze Aliase bleiben. Optionen für R, QGIS und Artikelvorlagen dort ergänzen. |
| Projekt suchen/öffnen | Raycast-Erweiterung, `pj`, `p`, `dst`, `ndr`, generierte Raycast-Skripte, `or` | Eine gemeinsame Projektliste und Öffnungslogik. Raycast als Alltagseinstieg, `pj` fürs Terminal. Die übrigen Einstiege werden dünne Weiterleitungen oder werden nach einer Übergangszeit entfernt. |
| Quarto-/Artikelgerüst | alter Projektcreator, `dav_makeQuartoDir.sh`, `dav_create_article_dst()` | Gemeinsame Vorlagendateien. „Projekt anlegen“ und „Artikel zum Projekt hinzufügen“ bleiben klar getrennte Aufgaben. |
| HTML-Bausteine | Shell-Generatoren und `html_create_*` in R | Inhalte in R erzeugen, Darstellung einmal als Vorlage pflegen. Shell/Raycast dürfen Eingaben sammeln und diese Umsetzung aufrufen. |
| Große Dateien | `dav_smart_git_add.sh`, `dav_gitignore_large_files.sh`, rudimentärer R-Einstieg | Ein ausdrücklicher Prüfbefehl. Verschieben, Ignorieren und Historienbereinigung getrennt ausführen. `git add` soll keine Dateien verschieben. |
| E-Mail-Import | Wrapper, Watcher, Python-Konverter | Den Python-Konverter als Kern behalten; Wrapper und Watcher verwenden dieselben Rückgabewerte und Regeln. |
| GeoSphere-Datensätze suchen | `geosphere_get_datasets()`, `geosphere_find_datasets()` | Das ist bereits ein echter Alias auf dieselbe Funktion und grundsätzlich unproblematisch. Einen Namen in der Dokumentation empfehlen. |
| LAEA-Projektionen | zwei R-Dateien definieren `geo_create_clipped_laea()` | Eine Definition behalten. Hier sind nicht zwei Oberflächen vorhanden, sondern derselbe Funktionsname wird zweimal definiert. |

Nicht alles mit ähnlichem Namen sollte zusammengelegt werden: `html_create_image_slider()` vergleicht zwei Bilder, `html_create_image_swiper()` zeigt eine Bildfolge. `ff()` durchsucht Tabellen, `dav_find_in_list()` verschachtelte Listen. Diese Aufgaben unterscheiden sich. Hilfreicher als eine künstliche Universalfunktion sind klare Beschreibungen und wenige Beispiele.

## Die wichtigsten noch offenen Zuverlässigkeitsprobleme

### Priorität 1: Fehler, die Arbeitsstände oder Sicherungen betreffen

**Backup wiederholt einen fehlgeschlagenen Push nicht zuverlässig.** In `helper_scripts/dav_vault_backup.sh` beendet ein leerer Staging-Bereich das Skript vor dem Push. Wenn gestern ein Commit angelegt wurde, dessen Push scheiterte, und heute keine Dateien verändert wurden, wird der ausstehende Commit nicht erneut übertragen. Außerdem wird der Erfolg von `git add` und `git commit` nicht konsequent geprüft. Empfehlung: lokale Änderungen bei Bedarf committen, ausstehende Übertragungen unabhängig davon prüfen und Fehler als Fehler zurückgeben. Den Wiederholungsfall mit einem lokalen Git-Remote testen, ohne echte Daten zu versenden.

**„Smart Git Add“ verändert mehr, als der Name verspricht.** Das Skript kann Dateien nach iCloud verschieben. Seine Dateiauswahl bildet Git-Optionen und verschachtelte Verzeichnisse nicht zuverlässig ab; übergebene Verzeichnisse werden ohne Größenprüfung weitergereicht. Hinzu kommt eine konkrete Vermischung von Ausgaben: `create_icloud_path()` schreibt sowohl eine Statusmeldung als auch den Pfad auf stdout; der Aufrufer übernimmt beides als Pfadvariable. Empfehlung: diesen Helfer nicht als Ersatz für `git add` einsetzen. Daten verschieben ist eine eigene, ausdrücklich benannte Aktion.

**Die Historienbereinigung ist fehleranfällig.** `dav_gitignore_large_files.sh` baut einen Shell-Befehl zusammen und führt ihn mit `eval` aus. Die Dateiliste wird in einer Pipeline-Schleife ergänzt; deren Variablenänderungen gelangen unter Bash nicht in die äußere Variable. Das ist keine verlässliche Grundlage für eine Historienänderung. Ich habe die Bereinigung nicht ausgeführt.

**Der Inbox-Watcher hat eine nicht atomare Sperre.** Zwischen Prüfung und `touch` der Sperrdatei können zwei Prozesse gleichzeitig weiterlaufen. Ein harter Abbruch kann außerdem eine alte Sperre hinterlassen. Gleichnamige Dateien im `.done`-Verzeichnis haben keine ausdrückliche Kollisionsbehandlung. Empfehlung: echte Prozesssperre, eindeutige Importidentität und Wiederholungstests. Erfolg anhand strukturierter Ergebnisse statt gezählter Pfeilzeichen in Konsolentexten feststellen.

**Der alte Projektcreator wird per `source` gestartet, endet aber mit `exit 0`.** Der Alias `cdp` kann damit die aufrufende Shell beenden; globale Variablen und Traps greifen ebenfalls in die Shell ein. `dav_makeQuartoDir.sh` löscht bei bestätigtem „Überschreiben“ den ganzen vorhandenen Zielordner, noch bevor alle neuen Angaben abgeschlossen sind. Empfehlung: Creator als eigene Prozesse starten und neue Vorlagen nur gezielt in bestehende Projekte ergänzen.

### Priorität 2: R-Helfer und Arbeitsumgebung

Drei Fehler sind lokal reproduziert:

```r
geosphere_list_params("klima-v2-1h")
# could not find function "geosphere_get_metadata"

dav_compare(c("a", "b"))
# dim(X) must have a positive length

dav_find_in_list(list(x = c("Gaza", "Vienna")), "Gaza")
# 'length = 2' in coercion to 'logical(1)'
```

Die erste Funktion ruft einen im Paket nicht vorhandenen Helfer auf. Die zweite verliert bei einer einzelnen Vergleichsspalte die benötigte Dimension. Die dritte behandelt mehrwertige Listeneinträge wie einzelne logische Werte. Hier reichen kleine, gezielte Reparaturen mit Tests für leere Eingaben, einen Wert, mehrere Werte und fehlende Werte.

**Die Paketabhängigkeiten sind nicht konsistent deklariert.** `NAMESPACE` importiert aus `digest`, `ggplot2` und `methods`; `DESCRIPTION` führt sie nicht entsprechend unter Imports/Depends. `ggplot2` steht nur unter Suggests. Weitere überprüfungsbedürftige Verwendungen sind `htmlwidgets::` und die optionale Übersetzung mit `polyglotr::`. Eine Paketprüfung wurde nicht fehlerfrei abgeschlossen. Allein das erfolgreiche Laden in deiner umfangreich eingerichteten R-Umgebung ist deshalb kein ausreichender Installationstest.

**Die globale `.Rprofile` kann R bereits beim Start abbrechen lassen.** Die QGIS-Erkennung geht davon aus, dass das Auslesen einer Versionsnummer mindestens eine Zeile liefert. Für eine vorhandene QGIS-Installation lieferte der Aufruf nichts; `ver[[1]]` brach daraufhin ab. Das trat während der Prüfung tatsächlich auf. Empfehlung: fehlende oder ungültige Versionsinformationen überspringen und optionale QGIS-Erkennung niemals den Start von R verhindern lassen.

**Pfad- und Cache-Regeln sind uneinheitlich.** Beispielsweise verwenden Einkommens- und Bevölkerungsrasterfunktionen standardmäßig Pfade unter `/Volumes/rr`. `sys_make_path()` errät anhand eines Punkts im letzten Pfadbestandteil, ob eine Datei oder ein Verzeichnis gemeint ist. Ein Ordner namens `analyse.v2` wird dadurch anders behandelt als ein Ordner ohne Punkt. Empfehlung: ein konfigurierbarer Cache-Ort und getrennte, ausdrücklich benannte Operationen zum Anlegen eines Verzeichnisses beziehungsweise eines Dateielternverzeichnisses.

**Datenzugriff braucht ein gemeinsames Verhalten bei Fehlern.** Einige neuere Downloader besitzen bereits Timeouts, Wiederholungen und temporäre Dateien. Andere Helfer greifen direkt per `read_csv(url)` oder einfachen GET-Anfragen zu. Für journalistische Arbeit sollten Abrufdatum, Quelle, Datenstand, verwendete Parameter und die Verwendung eines alten Cache-Ergebnisses nachvollziehbar sein. Ein Netzfehler darf weder unbemerkt zu „keine Daten“ werden noch als frisch aktualisiertes Ergebnis erscheinen. Fachliche Regeln pro Datenquelle müssen dabei erhalten bleiben.

### Priorität 3: Weniger Entscheidungen im Alltag

**Vorlagen liegen als große Zeichenketten in mehreren Sprachen.** Das erschwert Änderungen und führt zu unterschiedlicher Behandlung von Anführungszeichen, HTML und YAML. Bei `dav_create_article_dst()` wird etwa der Titel direkt in YAML und HTML eingesetzt. Empfehlung: Vorlagen auslagern und Inhalte passend zum Ausgabeformat maskieren; Änderungen mit normalen journalistischen Texten einschließlich Zitaten testen.

**Die Navigation enthält überholte Annahmen.** Das Shell-Kürzel `p` sucht nur in `dst` und `ndr` und setzt eine bestimmte Tiefe voraus. Andere Helfer erwarten einen früheren DAV-Ordner samt `wiki/`; die Bash-Konfiguration enthält noch Pfade unter `/Volumes/RobinsDisk`. Das erklärt, warum dieselbe Absicht je nach Einstieg andere Ergebnisse liefert.

**Die Dokumentation hilft derzeit kaum bei der Auswahl.** Die bisherige README beschreibt eine generische Projektstruktur; Paketbeschreibung, Autor und Lizenz enthalten Platzhalter. Vor der Reparatur gab es kein Testverzeichnis, und der GitHub-Workflow baut hauptsächlich die Dokumentationswebsite. Außerdem sind 79 Dateien aus R-History/Workspace-/IDE-Zustand im Git-Index erfasst. Eine `.gitignore` entfernt bereits erfasste Dateien nicht. Empfehlung: eine kurze Aufgabenübersicht, echte Paketmetadaten und eine gesonderte, bewusst geprüfte Bereinigung dieser Dateien.

## So würde ich das Zielsystem aufbauen

**Eine Projektverwaltung mit zwei Oberflächen.** Die gemeinsame Umsetzung erkennt und registriert Projekte, löst Namen eindeutig auf und liefert strukturierte Daten. Raycast zeigt dieselben Projekte wie das Terminal. Ein neuer Alias darf keine eigene Suchlogik mitbringen.

**Wenige Entscheidungen beim Öffnen.** Raycast sucht Projekte direkt. Enter öffnet ein gespeichertes bevorzugtes Programm; eine zusätzliche Aktion zeigt die übrigen Programme. „Bereits geöffnet“ ist eine hilfreiche Zusatzinformation, darf aber das Finden der Projekte nicht blockieren. Die aktuelle Erweiterung sammelt Prozess-, `lsof`- und iTerm-Informationen synchron vor dem Anzeigen der Liste. Diese Erkennung sollte zeitlich begrenzt im Hintergrund erfolgen. Unbekannter Öffnungsstatus ist kein Grund, ein Projekt nicht anzuzeigen.

**Ein Projekt ist mehr als sein derzeitiger Ordnername.** Kurzfristig genügt der vollständige Pfad als Identität. Für dauerhafte Titel, bevorzugte Anwendung, Notizverknüpfung und Archivstatus würde ich später eine kleine Projekt-Metadatendatei mit stabiler ID ergänzen. Beim Verschieben bleibt diese Identität erhalten. Keine Datenbank und kein ständig laufender eigener Dienst sind dafür nötig.

**Eine klare Rollenverteilung.** R übernimmt Datenimport, Aufbereitung und analytische Ergebnisse. Die gemeinsame Projektverwaltung übernimmt Dateisystem und Registrierung. Shell und Raycast starten diese Funktionen. Vorlagen liefern Darstellung. Es müssen nicht alle Aufgaben in dieselbe Sprache wandern; entscheidend ist, dass dieselbe Regel nicht mehrfach unabhängig implementiert wird.

**Alte Namen schrittweise ablösen.** Zunächst alte Befehle auf die gemeinsame Umsetzung umstellen. Dann nur noch den bevorzugten Einstieg dokumentieren. Erst später alte Namen entfernen. Vorhandene Artikel und Analyse-Skripte sollten dadurch weiterhin funktionieren.

## Konkrete Reihenfolge für die nächsten Arbeiten

| Schritt | Ergebnis | Abnahmekriterium |
|---|---|---|
| 1 – umgesetzt | Registrierung und `newstory` repariert; Lobau ergänzt | 18 Regressionstests bestehen; reale Registrierung enthält korrekte Pfade. |
| 2 – nächster Ausbau | Raycast aktualisiert den Index automatisch; Terminal und Raycast verwenden dieselben Regeln | Außerhalb von `newstory` angelegtes Projekt erscheint ohne manuelles Registrieren; kaputte Statusabfrage blockiert die Liste nicht. |
| 3 | Öffnen und Erstellen vereinheitlichen; bevorzugte App und Notizverknüpfung festlegen | Neue Geschichte mit Umlauttitel lässt sich über beide Einstiege finden und gezielt öffnen; Abbruch erzeugt keine falsche Erfolgsmeldung. |
| 4 | Backup, Inbox und Dateioperationen absichern | Fehlgeschlagener Push wird erneut versucht; paralleler Import erzeugt keine Doppelverarbeitung; Prüfbefehle verschieben keine Dateien. |
| 5 | R-Paketbasis und häufig genutzte Helfer stabilisieren | Paketprüfung in sauberer Umgebung; reproduzierte R-Fehler behoben; Tests für Datenform, Fehler und Cache-Verhalten der wichtigsten Quellen. |
| 6 | Vorlagen, Dokumentation und Altlasten aufräumen | Pro Aufgabe ein dokumentierter Einstieg; gemeinsame Vorlagen; alte Befehle sind Weiterleitungen oder bewusst archiviert. |

## Prüfung der umgesetzten Reparatur

Die Tests laufen vollständig lokal in temporären Verzeichnissen:

```bash
python3 -m unittest discover -s helper_scripts/tests -v
```

**Ergebnis: 18 Tests erfolgreich.** Geprüft wurden unter anderem Lobaus Verzeichnistiefe, alte NDR-Strukturen, verschachtelte persönliche Projekte, Notizprojekte, `.qgz`, ausgeschlossene Datenordner, Symlink-Schleifen, Umlaute und Sonderzeichen, doppelte Namen, wiederholte Aufrufe, beschädigte Registrierung, ausbleibende Schreibzugriffe im Dry-run, zwölf konkurrierende Registrierungen, Sicherung der vorherigen Datei und Erhalt der Originaldatei bei einem fehlgeschlagenen Austausch. Dazu kommen Bash/zsh sowie direkte und symlinkbasierte `newstory`-Aufrufe.

Die geänderten Shell-Dateien bestehen die Syntaxprüfung. Lobaus Eintrag wurde nach der echten Aktualisierung nochmals ausgelesen. `pj doctor` meldet weiterhin genau die sieben erhaltenen, nicht vorhandenen Verzeichnisse.

Nicht durchgeführt wurden Datenlöschungen, Git-Historienänderungen, echte Backup-Pushes, das Entfernen alter Befehle oder eine umfassende Änderung der R-APIs. Die übrigen Befunde sind ausdrücklich offene Arbeiten. Der Bericht und die Reparatur sind nicht committed.

Technische Referenzen: [Raycasts Cache-/Aktualisierungsverhalten](https://developers.raycast.com/utilities/react-hooks/usecachedpromise), [Python-Dateioperationen](https://docs.python.org/3.13/library/os.html#os.replace) und [Abhängigkeiten in R-Paketen](https://r-pkgs.org/dependencies-in-practice.html). Die konkreten Fehler und Empfehlungen zu deinem Arbeitsablauf beruhen auf der lokalen Untersuchung.
