# Quellen

**davR** · woher jede Angabe im Code stammt, zum Nachprüfen  
Stand 25. 12. 2026 · für `dav_tabelle()`, `dav_tabelle_datei()` (Befehl `dav-tabelle`), `dav_blatt_lesen()`, `acea_neuzulassungen()`, `statistik_neuzulassungen_zeitreihe()`, `kba_neuzulassungen()` und `kba_bestand()`; ein SKRIPTE.md gibt es in diesem Paket nicht

> ✅ **belegt** steht so in der Quelle &nbsp;·&nbsp; 🔶 **abgeleitet** aus der Quelle geschlossen &nbsp;·&nbsp; ⚠️ **Annahme** eigene Entscheidung &nbsp;·&nbsp; ⏳ **ungeprüft** noch ohne Beleg

| | Angabe | Quelle | |
|:--|:--|:--|:-:|
| [Q1](#q1) | `-p`: Claude Code ohne Dialog, Antwort und Ende | `claude --help`, Version 2.1.332 | ✅ |
| [Q2](#q2) | `--safe-mode`: ohne CLAUDE.md, Skills, Plugins, Hooks, MCP | `claude --help` | ✅ |
| [Q3](#q3) | `--tools ""`: keine Werkzeuge | `claude --help` | ✅ |
| [Q4](#q4) | `--model claude-opus-5-5` | `claude --help` und echte Antwort | ✅ |
| [Q5](#q5) | `--effort low` | `claude --help` | ✅ |
| [Q6](#q6) | `--output-format json` und `--json-schema` | `claude --help` | ✅ |
| [Q7](#q7) | Antwortfelder `structured_output`, `is_error`, `result`, `total_cost_usd` | echte Antwort der CLI | 🔶 |
| [Q8](#q8) | `--no-session-persistence` | `claude --help` | ✅ |
| [Q9](#q9) | `--system-prompt` | `claude --help` | ✅ |
| [Q10](#q10) | Eine Zeitzone kann ein Dateipfad sein, darum sperrt der KI-Filter Pfade | R-Hilfe `?timezones` (R 4.4.2) | 🔶 |
| [Q11](#q11) | lubridate öffnet bei `tz = "file:…"` die Datei dahinter | Quelltext von cctz in timechange | 🔶 |
| [Q12](#q12) | readxl rät den Spaltentyp aus 1000 Zeilen, höchstens aus 21.474.836 | Hilfe und Quelltext von readxl 1.4.5 | ✅ |
| [Q13](#q13) | readr rät aus 1000 Zeilen und legt Werte, die nicht passen, in `problems()` ab | Hilfe von readr 2.2.0 | 🔶 |
| [Q14](#q14) | readODS rät den Typ mit `readr::type_convert()` | Hilfe von readODS 2.3.2 | 🔶 |
| [Q15](#q15) | Semikolon heißt Komma als Dezimalzeichen | Hilfe von readr 2.2.0 (`read_csv2()`) | 🔶 |
| [Q16](#q16) | Kein gültiges UTF-8 heißt Windows-1252 | eigene Entscheidung | ⚠️ |
| [Q17](#q17) | `summarise()` gibt eine Zeile je Gruppe, mehr ist seit dplyr 1.2 ein Fehler mit „must be size 1“ | Hilfe, NEWS und echte Fehlermeldung von dplyr 1.2.0 | 🔶 |
| [Q18](#q18) | `%in%` findet `NA` nur, wenn `NA` in der Liste steht, und gibt nie `NA` zurück | R-Hilfe `?match` (R 4.4.2) | ✅ |
| [Q19](#q19) | „-“ heißt nichts vorhanden und wird 0; „.“, „/“ und „X“ werden `NA`; Werte in Klammern oder mit r/p gelten | Zeichenerklärung des KBA in FZ 8, November 2026 | 🔶 |
| [Q20](#q20) | `zeilenart`: insgesamt/zusammen ist eine Summe, darunter ein Teil der Zeile darüber | Aufbau der Tabellen in FZ 8 | ⚠️ |
| [Q21](#q21) | ACEA-Antriebe: HEV mit Mildhybriden, Sonstige mit Brennstoffzelle, Gas und E85 | ACEA-Pressemitteilung Oktober 2026, Fußnoten | ✅ |
| [Q22](#q22) | Anzahl ohne Vorzeichen und Punkt, rechtsbündig unter der Jahreszahl; Veränderung mit Vorzeichen oder Punkt | Aufbau der ACEA-Tabellen | 🔶 |
| [Q23](#q23) | Strich, leere Zelle und „########“ werden `NA` | ACEA-Pressemitteilungen Oktober 2026, Februar 2025, November 2023 | ⚠️ |
| [Q24](#q24) | Zahlen des laufenden Jahres sind vorläufig; Datenbasis nationale Verbände, ACEA-Mitglieder, Mobility Global | ACEA-Pressemitteilung Oktober 2026, Seite 1 | ✅ |
| [Q25](#q25) | PDF über die Medienliste finden, je Monat die zuletzt hochgeladene; keine Excel-Dateien seit 2023; kein Juli 2026 | ACEA-Website, WordPress-Schnittstelle | 🔶 |
| [Q26](#q26) | `gruppe` und `ebene` aus der Reihenfolge der Länder | Aufbau der ACEA-Tabellen | 🔶 |
| [Q27](#q27) | Das Jahr der Zahlen steht am Ende des Titels jedes Monatsblatts | Statistik Austria, Kfz-Neuzulassungen nach Bundesland und Kraftstoffart | 🔶 |
| [Q28](#q28) | FZ 28: Gas und Wasserstoff stehen seit Januar 2022 drei Spalten weiter rechts | KBA, FZ 28 Dezember 2021 und Januar 2022 | 🔶 |
| [Q29](#q29) | FZ 28: Halter und Marken stehen seit Januar 2024 eine Blattnummer weiter vorn | KBA, FZ 28 Dezember 2023 und Januar 2024 | 🔶 |
| [Q30](#q30) | Anteile bei Marken und Haltern: an allen Pkw dieses Antriebs, nicht an den Pkw der Marke | KBA, FZ 28 November 2026, FZ 27 Oktober 2026 | 🔶 |
| [Q31](#q31) | FZ 27: Segmente und Marken stehen seit Januar 2024 eine Blattnummer weiter vorn | KBA, FZ 27 Oktober 2023 und Januar 2024 | 🔶 |
| [Q32](#q32) | FZ 27: Kraftstoffe nach Bundesland, Emissionsklassen und Fahrzeugalter stehen seit Juli 2021 eine Blattnummer weiter vorn | KBA, FZ 27 April und Juli 2021 | 🔶 |
| [Q33](#q33) | FZ 27: Namen der Emissionsklassen aus der Kopfzeile; „darunter“ gehört zu Euro 6, Elektroautos stehen unter „Sonstige“ | KBA, FZ 27 Juli 2019 bis Oktober 2026 | 🔶 |
| [Q34](#q34) | FZ 27: Kraftstoffarten hießen bis Oktober 2020 zum Teil anders, „Elektro“ statt „Elektro (BEV)“ | KBA, FZ 27 Juli 2019 bis Oktober 2026 | 🔶 |
| [Q35](#q35) | FZ 27: Unter der ältesten Altersklasse stehen ohne Beschriftung die Summen über alle Alter | KBA, FZ 27 Juli 2019 und Oktober 2026 | 🔶 |

Schnappschüsse liegen in [`quellen/`](quellen/). Der Dateiname beginnt mit dem Abrufdatum, so bleibt nachvollziehbar, was damals dort stand.

---

<a id="q1"></a>
<details>
<summary><b>Q1 · -p: ohne Dialog</b> &nbsp;·&nbsp; ✅ belegt</summary>
<br>

> „-p, --print   Print response and exit (useful for pipes).“

| | |
|:--|:--|
| **Fundstelle** | `claude --help` (Claude Code 2.1.332) |
| **Schnappschuss** | [`quellen/2026-12-07_claude-cli_hilfe.txt`](quellen/2026-12-07_claude-cli_hilfe.txt), Zeile 170 |
| **Abgerufen** | 7. 12. 2026 |
| **Im Code** | [`R/dav_tabelle_ki.R:498`](R/dav_tabelle_ki.R#L498) |
| **Was wir daraus machen** | Die Frage geht über stdin an `claude -p`, die Antwort landet in einer temporären Datei. |
| **Achtung** | Die Hilfe sagt auch, dass mit `-p` der Dialog „workspace trust“ übersprungen wird. Darum läuft der Prozess in `tempdir()` und ohne Werkzeuge (Q3). |

</details>

<a id="q2"></a>
<details>
<summary><b>Q2 · --safe-mode</b> &nbsp;·&nbsp; ✅ belegt</summary>
<br>

> „--safe-mode   Start with all customizations (CLAUDE.md, skills, installed plugins, hooks, MCP servers, custom commands and agents, output styles, workflows, custom themes, keybindings, and more) disabled“

| | |
|:--|:--|
| **Fundstelle** | `claude --help` (Claude Code 2.1.332) |
| **Schnappschuss** | [`quellen/2026-12-07_claude-cli_hilfe.txt`](quellen/2026-12-07_claude-cli_hilfe.txt), Zeilen 213–217 |
| **Abgerufen** | 7. 12. 2026 |
| **Im Code** | [`R/dav_tabelle_ki.R:498`](R/dav_tabelle_ki.R#L498) |
| **Was wir daraus machen** | Eigene Einstellungen, Hooks und MCP-Server laufen beim KI-Filter nicht mit. Das macht die Antwort vorhersehbar und schneller. |
| **Achtung** | Laut Hilfe gelten Einstellungen, die eine Organisation verwaltet, weiter. |

</details>

<a id="q3"></a>
<details>
<summary><b>Q3 · --tools ""</b> &nbsp;·&nbsp; ✅ belegt</summary>
<br>

> „--tools <tools...>   Built-in tools to make available: "" for none“

| | |
|:--|:--|
| **Fundstelle** | `claude --help` (Claude Code 2.1.332) |
| **Schnappschuss** | [`quellen/2026-12-07_claude-cli_hilfe.txt`](quellen/2026-12-07_claude-cli_hilfe.txt), Zeile 256 |
| **Abgerufen** | 7. 12. 2026 |
| **Im Code** | [`R/dav_tabelle_ki.R:498`](R/dav_tabelle_ki.R#L498) |
| **Was wir daraus machen** | Claude kann weder Dateien lesen noch Befehle ausführen, es schreibt nur einen Ausdruck. Den prüft R selbst gegen eine Liste erlaubter Funktionen, bevor es ihn auswertet. |

</details>

<a id="q4"></a>
<details>
<summary><b>Q4 · --model claude-opus-5-5</b> &nbsp;·&nbsp; ✅ belegt</summary>
<br>

> „--model <model>   Model for the current session. Use an alias for the latest model (e.g. 'fable', 'opus', or 'sonnet') or a model's full name.“

| | |
|:--|:--|
| **Fundstelle** | `claude --help` (Claude Code 2.1.332); der volle Name steht in der echten Antwort unter `modelUsage` |
| **Schnappschuss** | [`quellen/2026-12-07_claude-cli_hilfe.txt`](quellen/2026-12-07_claude-cli_hilfe.txt), Zeile 134; [`quellen/2026-12-07_claude-cli_antwort-json.json`](quellen/2026-12-07_claude-cli_antwort-json.json), Zeile 41 |
| **Abgerufen** | 7. 12. 2026 |
| **Im Code** | [`R/dav_tabelle.R:80`](R/dav_tabelle.R#L80) (Vorgabe), [`R/dav_tabelle_ki.R:498`](R/dav_tabelle_ki.R#L498) |
| **Was wir daraus machen** | ⚠️ Vorgabe ist der volle Name `claude-opus-5-5` statt des Alias `opus`. So ändert sich das Modell nicht still, wenn ein neues erscheint. Mit `dav_tabelle(modell = "sonnet")` geht jedes andere. |

</details>

<a id="q5"></a>
<details>
<summary><b>Q5 · --effort low</b> &nbsp;·&nbsp; ✅ belegt</summary>
<br>

> „--effort <level>   Effort level for the current session (low, medium, high, xhigh, max)“

| | |
|:--|:--|
| **Fundstelle** | `claude --help` (Claude Code 2.1.332) |
| **Schnappschuss** | [`quellen/2026-12-07_claude-cli_hilfe.txt`](quellen/2026-12-07_claude-cli_hilfe.txt), Zeilen 85–86 |
| **Abgerufen** | 7. 12. 2026 |
| **Im Code** | [`R/dav_tabelle_ki.R:498`](R/dav_tabelle_ki.R#L498) |
| **Was wir daraus machen** | ⚠️ Eine Frage wie „nur Graz, über 5000 Einwohner“ in einen Filter zu übersetzen, ist kurz. `low` hält die Antwortzeit unten. |

</details>

<a id="q6"></a>
<details>
<summary><b>Q6 · --output-format json und --json-schema</b> &nbsp;·&nbsp; ✅ belegt</summary>
<br>

> „--json-schema <schema>   JSON Schema for structured output validation (only works with --print).“

| | |
|:--|:--|
| **Fundstelle** | `claude --help` (Claude Code 2.1.332) |
| **Schnappschuss** | [`quellen/2026-12-07_claude-cli_hilfe.txt`](quellen/2026-12-07_claude-cli_hilfe.txt), Zeilen 126–127 (`--json-schema`) und 145–149 (`--output-format`: „"json" (single result)“) |
| **Abgerufen** | 7. 12. 2026 |
| **Im Code** | [`R/dav_tabelle_ki.R:499`](R/dav_tabelle_ki.R#L499) |
| **Was wir daraus machen** | Claude muss mit genau zwei Feldern antworten, `expr` (der Ausdruck für `dplyr::filter()`) und `erklaerung` (ein Satz für die Karte in der Tabelle). |

</details>

<a id="q7"></a>
<details>
<summary><b>Q7 · Antwortfelder structured_output, is_error, result, total_cost_usd</b> &nbsp;·&nbsp; 🔶 abgeleitet</summary>
<br>

> `"is_error": false`, `"structured_output": { "expr": "year >= 2020", "erklaerung": "Test" }`, `"total_cost_usd": 0.012908`

| | |
|:--|:--|
| **Fundstelle** | Echte Antwort von `claude -p --output-format json --json-schema …` auf eine Testfrage. Die Hilfe nennt die Feldnamen nicht. |
| **Schnappschuss** | [`quellen/2026-12-07_claude-cli_antwort-json.json`](quellen/2026-12-07_claude-cli_antwort-json.json), Zeilen 5, 87, 91, 92–95; `session_id` ist im Schnappschuss durch „…“ ersetzt |
| **Abgerufen** | 7. 12. 2026 |
| **Im Code** | [`R/dav_tabelle_ki.R:568`](R/dav_tabelle_ki.R#L568) bis 582 |
| **Was wir daraus machen** | Ist `is_error` wahr oder fehlt `structured_output`, meldet die Tabelle den Text aus `result` als Fehler. Sonst gelten `expr` und `erklaerung`, `total_cost_usd` steht im Ergebnis. |
| **Achtung** | Die Felder stehen nur in der beobachteten Antwort, nicht in der Hilfe. Benennt eine neue Version der CLI sie um, meldet die Tabelle „keine Antwort im erwarteten Format“. |

</details>

<a id="q8"></a>
<details>
<summary><b>Q8 · --no-session-persistence</b> &nbsp;·&nbsp; ✅ belegt</summary>
<br>

> „--no-session-persistence   Don't save sessions to disk; they can't be resumed (only works with --print)“

| | |
|:--|:--|
| **Fundstelle** | `claude --help` (Claude Code 2.1.332) |
| **Schnappschuss** | [`quellen/2026-12-07_claude-cli_hilfe.txt`](quellen/2026-12-07_claude-cli_hilfe.txt), Zeilen 143–144 |
| **Abgerufen** | 7. 12. 2026 |
| **Im Code** | [`R/dav_tabelle_ki.R:500`](R/dav_tabelle_ki.R#L500) |
| **Was wir daraus machen** | Jede Frage an die Tabelle legt keine Sitzung an. Die Liste der Sitzungen in Claude Code bleibt sauber, und Spaltennamen und Beispielwerte bleiben nicht auf der Platte. |

</details>

<a id="q9"></a>
<details>
<summary><b>Q9 · --system-prompt</b> &nbsp;·&nbsp; ✅ belegt</summary>
<br>

> „--system-prompt <prompt>   System prompt to use for the session“

| | |
|:--|:--|
| **Fundstelle** | `claude --help` (Claude Code 2.1.332) |
| **Schnappschuss** | [`quellen/2026-12-07_claude-cli_hilfe.txt`](quellen/2026-12-07_claude-cli_hilfe.txt), Zeile 233 |
| **Abgerufen** | 7. 12. 2026 |
| **Im Code** | [`R/dav_tabelle_ki.R:500`](R/dav_tabelle_ki.R#L500) |
| **Was wir daraus machen** | Der Systemprompt ([`dav_tabelle_ki_system()`](R/dav_tabelle_ki.R)) legt die erlaubten Funktionen fest und dass nur ein Ausdruck zurückkommt. Die Frage und die Spaltenbeschreibung gehen über stdin. |

</details>

<a id="q10"></a>
<details>
<summary><b>Q10 · Zeitzone als Dateipfad</b> &nbsp;·&nbsp; 🔶 abgeleitet</summary>
<br>

> „an optional colon prepended to the path to a file giving complied zone information“

| | |
|:--|:--|
| **Fundstelle** | R-Hilfe `?timezones`, Abschnitt Details (R 4.4.2) |
| **Schnappschuss** | [`quellen/2026-12-07_r-hilfe_timezones.txt`](quellen/2026-12-07_r-hilfe_timezones.txt), Zeile 118–119 |
| **Abgerufen** | 7. 12. 2026 |
| **Im Code** | [`R/dav_tabelle_ki.R:1024`](R/dav_tabelle_ki.R#L1024) bis 1055 |
| **Was wir daraus machen** | Belegt ist nur, dass eine Zone auch ein Pfad zu einer Datei sein kann. Abgeleitet: Ein Ausdruck aus dem KI-Filter könnte so eine beliebige Datei öffnen lassen. Die Prüfung in Runde 5 hat gezeigt, dass `/dev/stdin` R dabei ohne Frist anhält. Darum lehnen die Hüllen um `format()`, `as.POSIXct()`, `as.Date()`, `ymd()`, `dmy()`, `ymd_hms()`, `month()`, `wday()`, `str_to_lower()` und `str_to_upper()` jedes Argument neben den Daten ab, das mit `/` oder `\\` beginnt (auch nach `:`), mit `file:` beginnt (Q11) oder `..` enthält. ⚠️ Annahme: Bei Gebietsschemas (`locale`) gilt dieselbe Gefahr, die Sperre ist dort vorsorglich. |
| **Achtung** | Selten trifft die Sperre auch ein Format, etwa `format(datum, "/%Y")`. Der KI-Filter meldet das, und der zweite Versuch kann den Ausdruck anders schreiben. |

</details>

<a id="q11"></a>
<details>
<summary><b>Q11 · file: vor der Zeitzone</b> &nbsp;·&nbsp; 🔶 abgeleitet</summary>
<br>

> „Use of the "file:" prefix is intended for testing purposes only.“

| | |
|:--|:--|
| **Fundstelle** | Quelltext von cctz im R-Paket timechange, auf dem lubridate aufbaut: [`src/cctz/src/time_zone_info.cc`](https://github.com/vspinu/timechange/blob/master/src/cctz/src/time_zone_info.cc), Funktion `FileZoneInfoSource::Open` (Stand master; installiert ist timechange 0.4.0 mit lubridate 1.9.5) |
| **Schnappschuss** | [`quellen/2026-12-07_timechange-cctz_zeitzonen-datei.txt`](quellen/2026-12-07_timechange-cctz_zeitzonen-datei.txt), Zeilen 662–690 |
| **Abgerufen** | 7. 12. 2026 |
| **Im Code** | [`R/dav_tabelle_ki.R:1025`](R/dav_tabelle_ki.R#L1025) und [`R/dav_tabelle_ki.R:1050`](R/dav_tabelle_ki.R#L1050) |
| **Was wir daraus machen** | Belegt ist der Kommentar. Abgeleitet aus dem Code darunter: cctz schneidet `file:` ab, und beginnt der Rest mit `/`, öffnet es genau diesen Pfad (Zeilen 665–687). Die sechste Prüfrunde hat das bestätigt: `ymd()`, `dmy()` und `ymd_hms()` mit `tz = "file:/dev/stdin"` hielten R an, bis stdin zu war. Darum lehnt die Pfadsperre aus Q10 auch Werte ab, die mit `file:` beginnen, gleich in welcher Schreibweise und mit Leerzeichen davor. |

</details>

<a id="q12"></a>
<details>
<summary><b>Q12 · readxl: Typ aus 1000 Zeilen</b> &nbsp;·&nbsp; ✅ belegt</summary>
<br>

> „guess_max: Maximum number of data rows to use for guessing column types.“

| | |
|:--|:--|
| **Fundstelle** | Hilfe `?readxl::read_excel` (readxl 1.4.5), Vorgabe `guess_max = min(1000, n_max)`; Quelltext von `readxl:::check_guess_max()` mit `max_limit = .Machine$integer.max %/% 100` |
| **Schnappschuss** | [`quellen/2026-12-09_readxl_read-excel.txt`](quellen/2026-12-09_readxl_read-excel.txt), Zeilen 26 und 109–110; [`quellen/2026-12-09_readxl_guess-max-quelltext.txt`](quellen/2026-12-09_readxl_guess-max-quelltext.txt), Zeilen 3–11 |
| **Abgerufen** | 9. 12. 2026 (installierte Hilfe) |
| **Im Code** | [`R/dav_tabelle_datei.R:134`](R/dav_tabelle_datei.R#L134) |
| **Was wir daraus machen** | `guess_max = 21474836L`, die Grenze, die readxl selbst noch annimmt; größere Werte setzt es mit einer Warnung darauf zurück. Ausprobiert: Eine Spalte mit 1.500 Zahlen und darunter 500 Zellen „k. A.“ ergab mit der Vorgabe 500 NA, mit der Grenze keinen. Bei 100.000 Zeilen dauert das Lesen 0,4 s. |

</details>

<a id="q13"></a>
<details>
<summary><b>Q13 · readr: Typ aus 1000 Zeilen, Fehler in problems()</b> &nbsp;·&nbsp; 🔶 abgeleitet</summary>
<br>

> „guess_max: Maximum number of lines to use for guessing column types. Will never use more than the number of lines read.“

| | |
|:--|:--|
| **Fundstelle** | Hilfe `?readr::read_delim` (readr 2.2.0), Vorgabe `guess_max = min(1000, n_max)`; Hilfe `?readr::problems`: Probleme beim Lesen stehen „in the ‘problems’ attribute of the output“ |
| **Schnappschuss** | [`quellen/2026-12-09_readr_read-delim.txt`](quellen/2026-12-09_readr_read-delim.txt), Zeilen 33 und 238–241; [`quellen/2026-12-09_readr_problems.txt`](quellen/2026-12-09_readr_problems.txt), Zeilen 7–14 |
| **Abgerufen** | 9. 12. 2026 (installierte Hilfe) |
| **Im Code** | [`R/dav_tabelle_datei.R:154`](R/dav_tabelle_datei.R#L154) |
| **Was wir daraus machen** | Erst mit der Vorgabe lesen, das ist schnell (1 Mio. Zeilen in 0,4 s). Meldet `problems()` Werte, die nicht zum Typ passen, noch einmal mit `guess_max = Inf`, also allen Zeilen (3,4 s). Abgeleitet aus „never more than the number of lines read“: `Inf` heißt alle Zeilen. Ausprobiert: Text ab Zeile 123.457 von 1 Mio. ergab mit der Vorgabe 4 NA und 4 Probleme, mit `Inf` keine. Zeilen mit falscher Spaltenzahl lösen keinen zweiten Versuch aus, die meldet das Lesen nur. |

</details>

<a id="q14"></a>
<details>
<summary><b>Q14 · readODS rät mit type_convert()</b> &nbsp;·&nbsp; 🔶 abgeleitet</summary>
<br>

> „col_types: Either NULL to guess from the spreadsheet or refer to ‘readr::type_convert()’ to specify cols specification.“

| | |
|:--|:--|
| **Fundstelle** | Hilfe `?readODS::read_ods` (readODS 2.3.2) |
| **Schnappschuss** | [`quellen/2026-12-09_readods_read-ods.txt`](quellen/2026-12-09_readods_read-ods.txt), Zeilen 62–63 |
| **Abgerufen** | 9. 12. 2026 (installierte Hilfe) |
| **Im Code** | [`R/dav_tabelle_datei.R:136`](R/dav_tabelle_datei.R#L136) |
| **Was wir daraus machen** | Nichts einstellen. Dass readODS aus allen Zeilen rät, steht so nicht in der Hilfe; der Test mit 1.200 Zahlenzellen und darunter „k. A.“ zeigt es ([`tests/testthat/test-dav_tabelle_datei.R`](tests/testthat/test-dav_tabelle_datei.R)). |

</details>

<a id="q15"></a>
<details>
<summary><b>Q15 · Semikolon heißt Dezimalkomma</b> &nbsp;·&nbsp; 🔶 abgeleitet</summary>
<br>

> „‘read_csv2()’ uses ; for the field separator and , for the decimal point. This format is common in some European countries.“

| | |
|:--|:--|
| **Fundstelle** | Hilfe `?readr::read_delim` (readr 2.2.0), Abschnitt Description |
| **Schnappschuss** | [`quellen/2026-12-09_readr_read-delim.txt`](quellen/2026-12-09_readr_read-delim.txt), Zeilen 10–12 |
| **Abgerufen** | 9. 12. 2026 (installierte Hilfe) |
| **Im Code** | [`R/dav_tabelle_datei.R:249`](R/dav_tabelle_datei.R#L249) und [`R/dav_tabelle_datei.R:305`](R/dav_tabelle_datei.R#L305) |
| **Was wir daraus machen** | Erkennt die Funktion das Semikolon als Trennzeichen und zeigen die ersten 200 Zeilen nichts anderes, gilt das Komma als Dezimalzeichen und der Punkt als Tausendertrenner. Den Punkt nennt das Zitat nicht; readr verlangt, dass sich die beiden Zeichen unterscheiden. Kommen nur Zahlen wie `3.5` vor, bleibt der Punkt. |
| **Achtung** | Mischt eine Datei mit Semikolon `3,5` und `12.5`, liest readr `12.5` als 125, weil der Punkt dann als Tausendertrenner gilt. Solche Dateien sind selten; „R-Code kopieren“ zeigt, wie gelesen wurde. |

</details>

<a id="q16"></a>
<details>
<summary><b>Q16 · Kein UTF-8 heißt Windows-1252</b> &nbsp;·&nbsp; ⚠️ Annahme</summary>
<br>

| | |
|:--|:--|
| **Fundstelle** | keine, eigene Entscheidung |
| **Im Code** | [`R/dav_tabelle_datei.R:273`](R/dav_tabelle_datei.R#L273) |
| **Was wir daraus machen** | Die ersten 10 MB der Datei werden geprüft. Sind sie kein gültiges UTF-8, liest readr sie als Windows-1252, so schreibt Excel unter Windows CSV. Beginnt die Datei mit der Markierung für UTF-16, gilt UTF-16. Eine Datei in einer anderen Kodierung (etwa Mac Roman) zeigt dann falsche Umlaute; die Kodierung steht im kopierten R-Code und lässt sich dort ändern. |

</details>

<a id="q17"></a>
<details>
<summary><b>Q17 · summarise() gibt eine Zeile je Gruppe</b> &nbsp;·&nbsp; 🔶 abgeleitet</summary>
<br>

> „‘summarise()’ creates a new data frame. It returns one row for each combination of grouping variables; if there are no grouping variables, the output will have a single row summarising all observations in the input.“

| | |
|:--|:--|
| **Fundstelle** | Hilfe `?dplyr::summarise` (dplyr 1.2.0), Abschnitt Description; NEWS.md von dplyr 1.2.0, Zeile 131 und 156: Mehr oder weniger als eine Zeile je Gruppe ist seit 1.2.0 „defunct and throw an error“, in 1.1.0 nur „deprecated“ |
| **Schnappschuss** | [`quellen/2026-12-09_dplyr_summarise.txt`](quellen/2026-12-09_dplyr_summarise.txt), Zeilen 7–10 (Hilfe), 150–163 (echte Fehlermeldung), 170–180 (NEWS) |
| **Abgerufen** | 9. 12. 2026 (installierte Hilfe und NEWS, Fehlermeldung in R 4.4.2 erzeugt) |
| **Im Code** | [`R/dav_tabelle_ki.R:874`](R/dav_tabelle_ki.R#L874) und [`R/dav_tabelle_ki.R:903`](R/dav_tabelle_ki.R#L903) |
| **Was wir daraus machen** | Nach der Auswertung muss die Ergebnistabelle so viele Zeilen haben wie es Gruppen gibt, sonst bricht sie mit einer verständlichen Meldung ab; das fängt auch dplyr 1.1 ab, das nur warnt. Enthält dplyrs Fehler „must be size 1“, wird daraus „… ergibt je Gruppe mehr als einen Wert“. Der Wortlaut stammt aus der echten Meldung, nicht aus der Hilfe; ändert dplyr ihn, kommt die englische Meldung ungekürzt an. |

</details>

<a id="q18"></a>
<details>
<summary><b>Q18 · %in% und NA</b> &nbsp;·&nbsp; ✅ belegt</summary>
<br>

> „For all types, ‘NA’ matches ‘NA’ and no other value.“ … „That ‘%in%’ never returns ‘NA’ makes it particularly useful in ‘if’ conditions.“

| | |
|:--|:--|
| **Fundstelle** | Hilfe `?match` (R 4.4.2), Abschnitt Details |
| **Schnappschuss** | [`quellen/2026-12-09_r-hilfe_match.txt`](quellen/2026-12-09_r-hilfe_match.txt), Zeilen 36–37 (Definition von `%in%`), 50 (NA), 61–62 (nie NA) |
| **Abgerufen** | 9. 12. 2026 (installierte Hilfe) |
| **Im Code** | [`R/dav_tabelle_ki.R:632`](R/dav_tabelle_ki.R#L632) |
| **Was wir daraus machen** | Der Wertefilter geht als `spalte %in% c(…)` an R und in den kopierten Code. Ist „NA“ angehakt, steht `NA` in der Liste. `!spalte %in% c(…)` ohne `NA` in der Liste behält die Zeilen mit fehlendem Wert, weil `%in%` dort `FALSE` ergibt und nicht `NA`; so verhält sich auch die Tabelle im Browser. `dplyr::filter()` verliert darum keine Zeilen durch `NA`. |

</details>

<a id="q19"></a>
<details>
<summary><b>Q19 · Zeichen statt Zahlen</b> &nbsp;·&nbsp; 🔶 abgeleitet</summary>
<br>

> „-“ „nichts vorhanden oder keine Veränderung“ · „.“ „Zahlenwert unbekannt oder geheim zu halten“ · „/“ „Wert nicht sicher genug“ · „()“ „Aussagewert eingeschränkt“ · „X“ „Aussage nicht sinnvoll oder Werte nicht vergleichbar“ · „r“ „berichtigte Zahl“ · „p“ „vorläufige Zahl“

| | |
|:--|:--|
| **Fundstelle** | Kraftfahrt-Bundesamt, FZ 8 Monatsergebnisse November 2026, Datei `fz8_202611.xlsx`, Blatt „Inhaltsverzeichnis“, Abschnitt „Zeichenerklärung“; [Produktseite FZ 8](https://www.kba.de/DE/Statistik/Produktkatalog/produkte/Fahrzeuge/fz8) |
| **Schnappschuss** | [`quellen/2026-12-15_kba_fz8-zeichenerklaerung.txt`](quellen/2026-12-15_kba_fz8-zeichenerklaerung.txt), Zeilen 9–15, Rundung Zeile 18 |
| **Abgerufen** | Datei heruntergeladen am 14. 12. 2026, abgeschrieben am 15. 12. 2026 |
| **Im Code** | [`R/dav_blatt.R:79`](R/dav_blatt.R#L79) (Zeichen), [`R/dav_blatt.R:153`](R/dav_blatt.R#L153) (Klammern, r, p) |
| **Was wir daraus machen** | „-“ wird 0, weil nichts vorhanden ist (bei einer Veränderung: keine, also auch 0). „.“, „/“ und „X“ werden `NA`. „(12)“, „12 r“ und „12 p“ werden 12: Die Zeichen sagen etwas über die Güte, der Wert gilt. Eine Spalte wird nur dann Zahl, wenn außer Zahlen nur solche Zeichen in ihr stehen; die Hinweise im Browser zählen, wie oft welches Zeichen gelesen wurde. |
| **Annahme** | „–“ und „—“ wie „-“, „x“ wie „X“, „…“ und „...“ wie „.“ stehen nicht in der Zeichenerklärung des KBA; andere Ämter schreiben sie so. |

</details>

<a id="q20"></a>
<details>
<summary><b>Q20 · zeilenart: Summe, darunter, Mittelwert</b> &nbsp;·&nbsp; ⚠️ Annahme</summary>
<br>

> „Aufgrund von Rundungen können die Gesamtwerte von der Summe der einzelnen Werte abweichen.“

| | |
|:--|:--|
| **Fundstelle** | Zeichenerklärung wie Q19, Zeile 18 des Schnappschusses; dazu die Beschriftungen in den Blättern FZ 8.3, FZ 8.4 und FZ 8.15 |
| **Schnappschuss** | [`quellen/2026-12-15_kba_fz8-zeichenerklaerung.txt`](quellen/2026-12-15_kba_fz8-zeichenerklaerung.txt), Zeile 18 |
| **Abgerufen** | wie Q19 |
| **Im Code** | [`R/dav_blatt.R:331`](R/dav_blatt.R#L331) |
| **Was wir daraus machen** | Eine Zeile, deren Beschriftung „insgesamt“, „zusammen“, „gesamt“, „Summe“ oder „total“ enthält, ist eine Summe; eine, die mit „darunter“ beginnt, ein Teil der Zeile darüber; „Durchschnitt“, „Mittelwert“ oder „Median“ ein Mittelwert. Nachgerechnet in FZ 8.15, Baden-Württemberg: „Krafträder insgesamt“ 1.017 = dreirädrige 6 + leichte vierrädrige 22 + zweirädrige zusammen 989; „Personenkraftwagen insgesamt“ 37.693, „darunter Wohnmobile“ 518. |
| **Achtung** | Erkannt wird an den Wörtern, nicht an den Zahlen. „Kraftfahrzeuganhänger insgesamt“ in FZ 8.15 ist eine eigene Fahrzeugart, keine Summe der Zeilen darüber, und heißt trotzdem „Summe“. Zeilen wie „Deutschland“ ohne eines der Wörter bleiben „Einzelwert“. |

</details>

<a id="q21"></a>
<details>
<summary><b>Q21 · ACEA: Antriebe</b> &nbsp;·&nbsp; ✅ belegt</summary>
<br>

> „BATTERY ELECTRIC · PLUG-IN HYBRID · HYBRID ELECTRIC¹ · OTHERS² · PETROL · DIESEL · TOTAL“ … „¹ Includes full and mild hybrids“ · „² Includes fuel-cell electric vehicles, natural gas vehicles, LPG, E85/ethanol, and other fuels“

| | |
|:--|:--|
| **Fundstelle** | ACEA, Pressemitteilung „New car registrations: +5.4% in October 2026 year-to-date“, 24. 11. 2026, Seiten 3 und 4: [PDF](https://www.acea.auto/files/Press_release_car_registrations_October_2026.pdf) |
| **Schnappschuss** | [`quellen/2026-12-16_acea_pressemitteilungen-auszug.txt`](quellen/2026-12-16_acea_pressemitteilungen-auszug.txt), Zeile 18 (Spaltenköpfe), Zeilen 27–28 (Fußnoten) |
| **Abgerufen** | 16. 12. 2026 |
| **Im Code** | [`R/acea_neuzulassungen.R:8`](R/acea_neuzulassungen.R#L8) |
| **Was wir daraus machen** | Die Spaltenköpfe werden ohne Fußnotenziffer zu `BEV`, `PHEV`, `HEV`, `Sonstige`, `Benzin`, `Diesel`, `Insgesamt`. `HEV` sind Voll- und Mildhybride zusammen; wer „Elektroautos“ zählt, nimmt `BEV` oder `BEV` + `PHEV`, nie `HEV`. |

</details>

<a id="q22"></a>
<details>
<summary><b>Q22 · ACEA: Anzahl und Veränderung</b> &nbsp;·&nbsp; 🔶 abgeleitet</summary>
<br>

> „October  October  % change“ · „2026  2025  26/25“ · „Sweden … 30  29  3.4“

| | |
|:--|:--|
| **Fundstelle** | wie Q21, Seiten 3 und 4 |
| **Schnappschuss** | [`quellen/2026-12-16_acea_pressemitteilungen-auszug.txt`](quellen/2026-12-16_acea_pressemitteilungen-auszug.txt), Zeilen 19–20 (Kopf), Zeile 22 (Schweden, Veränderung ohne Vorzeichen), Zeile 41 (Zahlen nur durch ein Leerzeichen getrennt) |
| **Abgerufen** | 16. 12. 2026 |
| **Im Code** | [`R/acea_neuzulassungen.R:27`](R/acea_neuzulassungen.R#L27) (Anzahl), [`R/acea_neuzulassungen.R:242`](R/acea_neuzulassungen.R#L242) (Spalte) |
| **Was wir daraus machen** | Je Antrieb stehen drei Spalten: Berichtsjahr, Vorjahr, Veränderung in Prozent. Eine Anzahl hat nur Ziffern und Tausenderkommas („2,211,071“); eine Veränderung hat ein Vorzeichen oder einen Punkt („+63.3“, „3.4“) und wird nicht gelesen. Jede Anzahl gehört zu der Jahreszahl im Kopf, unter der sie rechtsbündig endet; so verschiebt eine leere Zelle nichts. Geprüft an allen 73 Tabellen von September 2023 bis Oktober 2026 (Jänner 2024 hat nur die Monatstabelle): Keine Zahl lag mehr als 5 Zeichen neben ihrer Spalte, die Spalten liegen rund 10 Zeichen auseinander. |

</details>

<a id="q23"></a>
<details>
<summary><b>Q23 · ACEA: Strich, leere Zelle, ########</b> &nbsp;·&nbsp; ⚠️ Annahme</summary>
<br>

> „Latvia  423  126  +235.7  382  244  +56.6  ꟷ  ꟷ  79  42 …“ · „Romania  724  1,109  -34.7  ⟨leer⟩  5,510 …“ · „EU + EFTA + UK … 11,799,842 ########“

| | |
|:--|:--|
| **Fundstelle** | wie Q21 (Lettland); ACEA, [Februar 2025](https://www.acea.auto/files/Press_release_car_registrations_February_2025.pdf), Seite 3 (Rumänien); ACEA, [November 2023](https://www.acea.auto/files/Press_release_car_registrations_November_2023.pdf), Seite 5 |
| **Schnappschuss** | [`quellen/2026-12-16_acea_pressemitteilungen-auszug.txt`](quellen/2026-12-16_acea_pressemitteilungen-auszug.txt), Zeilen 21 und 34 (Lettland), 50 (Rumänien), 56 (########) |
| **Abgerufen** | 16. 12. 2026 |
| **Im Code** | [`R/acea_neuzulassungen.R:30`](R/acea_neuzulassungen.R#L30), [`R/acea_neuzulassungen.R:242`](R/acea_neuzulassungen.R#L242) |
| **Was wir daraus machen** | Ein Strich (in der PDF das Zeichen U+A7F7, dazu „-“, „–“, „—“), eine leere Zelle und „########“ werden `NA`, nicht 0. Eine Zeichenerklärung gibt es in der PDF nicht. Für Lettland im Oktober 2026 ergeben die übrigen Antriebe genau „Insgesamt“ (423 + 382 + 79 + 840 + 139 = 1.863): Hybride sind dort nicht eigens ausgewiesen, nicht null. „########“ ist ein übergelaufenes Excel-Feld. |
| **Achtung** | Rumänien PHEV steht 2026 bis September als Strich, im Oktober als „0“. |

</details>

<a id="q24"></a>
<details>
<summary><b>Q24 · ACEA: vorläufige Zahlen und Datenbasis</b> &nbsp;·&nbsp; ✅ belegt</summary>
<br>

> „Data source: the European Automobile Manufacturers' Association (ACEA), based on aggregated data provided by national automobile associations, ACEA members, and Mobility Global. The current year data contain provisional figures and may therefore be subject to future revision.“

| | |
|:--|:--|
| **Fundstelle** | wie Q21, Seite 1 |
| **Schnappschuss** | [`quellen/2026-12-16_acea_pressemitteilungen-auszug.txt`](quellen/2026-12-16_acea_pressemitteilungen-auszug.txt), Zeilen 9–11; Weitergabe Zeilen 12–14 |
| **Abgerufen** | 16. 12. 2026 |
| **Im Code** | [`R/acea_neuzulassungen.R:49`](R/acea_neuzulassungen.R#L49) (Doku), [`R/acea_neuzulassungen.R:83`](R/acea_neuzulassungen.R#L83) (`@source`) |
| **Was wir daraus machen** | Die Doku sagt, dass Zahlen des laufenden Jahres vorläufig sind und spätere Pressemitteilungen sie berichtigen können. Die Spalte `quelle` nennt die PDF, aus der jede Zahl stammt. |
| **Achtung** | „Reproduction of the content of this document is not permitted without the prior written consent of ACEA“, Zitieren mit Quellenangabe ist erlaubt. Darum liegt keine ganze PDF im Paket, der Test liest einen kurzen Auszug ([`tests/testthat/fixtures/`](tests/testthat/fixtures/)). |

</details>

<a id="q25"></a>
<details>
<summary><b>Q25 · ACEA: die PDF finden</b> &nbsp;·&nbsp; 🔶 abgeleitet</summary>
<br>

> `https://www.acea.auto/files/Press_release_car_registrations_December_2025-1.pdf` (26. 1. 2026, 16:42) und `…_December_2025.pdf` (26. 1. 2026, 15:46) · `…_January_2025_rev.pdf` (28. 2. 2025) und `…_January_2025.pdf` (24. 2. 2025) · jüngste Excel-Datei: `20230201_PRPC-fuel_Q4-2022_FINAL.xlsx` (31. 1. 2023)

| | |
|:--|:--|
| **Fundstelle** | WordPress-Schnittstelle der ACEA-Website: [Medienliste, PDFs 2026](https://www.acea.auto/wp-json/wp/v2/media?search=car_registrations%202026&mime_type=application/pdf&per_page=100&_fields=source_url,date), [Excel-Dateien](https://www.acea.auto/wp-json/wp/v2/media?mime_type=application/vnd.openxmlformats-officedocument.spreadsheetml.sheet&per_page=5&_fields=source_url,date), [Pressemitteilungen](https://www.acea.auto/wp-json/wp/v2/pr-pc?per_page=12&_fields=date,title,link) |
| **Schnappschuss** | [`quellen/2026-12-16_acea_medienliste-pdf-2026.json`](quellen/2026-12-16_acea_medienliste-pdf-2026.json); [`quellen/2026-12-16_acea_medienliste-pdf-2025.json`](quellen/2026-12-16_acea_medienliste-pdf-2025.json), Zeilen 3–8 (Dezember 2025), 51–56 (Jänner 2025); [`quellen/2026-12-16_acea_medienliste-xlsx.json`](quellen/2026-12-16_acea_medienliste-xlsx.json), Zeilen 3–4; [`quellen/2026-12-16_acea_pressemitteilungen-liste.json`](quellen/2026-12-16_acea_pressemitteilungen-liste.json), Zeilen 17 und 24 |
| **Abgerufen** | 16. 12. 2026 |
| **Im Code** | [`R/acea_neuzulassungen.R:138`](R/acea_neuzulassungen.R#L138), Dateiname [`:156`](R/acea_neuzulassungen.R#L156), jüngste Fassung [`:170`](R/acea_neuzulassungen.R#L170) |
| **Was wir daraus machen** | Die Funktion sucht in der Medienliste nach „car_registrations“ und dem Jahr, liest den Monat aus dem Dateinamen (`_October_2026`, `-April_2024`, `_full_year_2023` für Dezember) und nimmt je Monat die zuletzt hochgeladene Datei; `-1` und `_rev` sind spätere Fassungen. Excel-Dateien gibt es seit Februar 2023 nicht mehr. Nach der Pressemitteilung zum ersten Halbjahr (23. 7. 2026) folgte die zu August (24. 9. 2026); Juli 2026 hat keine eigene. Ältere PDFs als September 2023 heißen anders und werden nicht gefunden. |

</details>

<a id="q26"></a>
<details>
<summary><b>Q26 · ACEA: Gruppe und Ebene</b> &nbsp;·&nbsp; 🔶 abgeleitet</summary>
<br>

> „… Sweden · EUROPEAN UNION · Iceland · Norway · Switzerland · EFTA · United Kingdom · EU + EFTA + UK“

| | |
|:--|:--|
| **Fundstelle** | wie Q21, Seiten 3 und 4 |
| **Schnappschuss** | [`quellen/2026-12-16_acea_pressemitteilungen-auszug.txt`](quellen/2026-12-16_acea_pressemitteilungen-auszug.txt), Zeilen 35–41 |
| **Abgerufen** | 16. 12. 2026 |
| **Im Code** | [`R/acea_neuzulassungen.R:18`](R/acea_neuzulassungen.R#L18), [`R/acea_neuzulassungen.R:228`](R/acea_neuzulassungen.R#L228) |
| **Was wir daraus machen** | Länder bis einschließlich „EUROPEAN UNION“ sind `gruppe = "EU"`, danach bis „EFTA“ `"EFTA"`, „United Kingdom“ ist `"UK"`. „EUROPEAN UNION“, „EFTA“ und „EU + EFTA + UK“ sind `ebene = "summe"`. Nachgerechnet für alle Monate von September 2023 bis Oktober 2026: Die Länder ergeben je Antrieb genau die Summe von EU und EFTA, bis auf „Insgesamt“ November 2023 (885.580 gegen 885.581 im Monat, ACEA selbst). |

</details>

<a id="q27"></a>
<details>
<summary><b>Q27 · Jahr im Titel des Monatsblatts</b> &nbsp;·&nbsp; 🔶 abgeleitet</summary>
<br>

> „Kfz-Neuzulassungen nach Bundesland und Kraftstoffart bzw. Energiequelle Jänner 2026“

| | |
|:--|:--|
| **Fundstelle** | Statistik Austria, [Tabelle Jänner bis November 2026](https://www.statistik.at/fileadmin/pages/77/DE3_NeuzulassungenKraftfahrzeugeBundeslandKraftstoffartEnergiequelleJaennerBisNovember2026.ods), Blatt „Jänner“, Zelle A1; verlinkt auf der [Seite Kfz-Neuzulassungen](https://www.statistik.at/statistiken/tourismus-und-verkehr/fahrzeuge/kfz-neuzulassungen) |
| **Schnappschuss** | [`quellen/2026-12-23_statistik-austria_titel-monatsblaetter.txt`](quellen/2026-12-23_statistik-austria_titel-monatsblaetter.txt), Zeile 20 |
| **Abgerufen** | 23. 12. 2026 |
| **Im Code** | [`R/statistik_kraftstoff_timeseries.R:194`](R/statistik_kraftstoff_timeseries.R#L194) |
| **Was wir daraus machen** | Die vier Ziffern am Ende des Titels sind das Jahr der Zahlen. So endet der Titel in allen 23 Monatsblättern der Tabellen für 2025 und 2026. |
| **Achtung** | Gelesen wird nur die Tabelle mit „DE3_“ im Dateinamen. Die Tabelle für 2025 steht auf der Seite ohne „DE3_“. Wird die für 2026 genauso umbenannt, fehlt dieses Jahr in der Reihe, bis es in `data_austria_pkw_kraftstoff_hist` steht. |

</details>

<a id="q28"></a>
<details>
<summary><b>Q28 · FZ 28: Spalten an der Überschrift finden</b> &nbsp;·&nbsp; 🔶 abgeleitet</summary>
<br>

> Dezember 2021: „Gas insgesamt“ in Spalte N, „Wasserstoff“ in Spalte O · Januar 2022: „darunter Voll-Hybrid“ in den Spalten L, N und P, „Gas insgesamt“ in Spalte Q, „Wasserstoff“ in Spalte R

| | |
|:--|:--|
| **Fundstelle** | Kraftfahrt-Bundesamt, FZ 28 Monatsergebnisse, Dateien `fz28_2021_12.xlsx` und `fz28_2022_01.xlsx`, Blatt „FZ 28.2“, Zeilen 8 bis 12; [Produktseite FZ 28](https://www.kba.de/DE/Statistik/Produktkatalog/produkte/Fahrzeuge/fz28) |
| **Schnappschuss** | [`quellen/2026-12-24_kba_fz28-spalten-und-blaetter.txt`](quellen/2026-12-24_kba_fz28-spalten-und-blaetter.txt), Zeilen 7–22 (Dezember 2021), 24–42 (Januar 2022) |
| **Abgerufen** | Dateien heruntergeladen am 25. 6. 2026, abgeschrieben am 24. 12. 2026 |
| **Im Code** | [`R/kba_neuzulassungen.R:143`](R/kba_neuzulassungen.R#L143) |
| **Was wir daraus machen** | Die Funktion sucht BEV, Brennstoffzelle, Plug-in-Hybrid, Hybrid, Gas und Wasserstoff an ihrer Überschrift, nicht an der Nummer der Spalte. Nur die Spalten 2 bis 6 (insgesamt, alternative Antriebe, Elektro-Antriebe) liest sie nach Nummer, dort heißen mehrere Spalten gleich. |
| **Nachgerechnet** | 24. 12. 2026, 67 Tabellen von Januar 2021 bis November 2026 (ohne Juni bis September 2026): In jeder Zeile ergeben Elektro, Hybrid, Gas und Wasserstoff genau die Zahl der alternativen Antriebe. |
| **Achtung** | Im April 2023 fehlt auf dem Blatt nach Marken die Spalte „Wasserstoff“. In FZ 28.2 sind seit der Tabelle Juni 2025 die Wasserstoff-Zellen von Juni bis Oktober 2024 leer. Beides wird `NA`. |

</details>

<a id="q29"></a>
<details>
<summary><b>Q29 · FZ 28: Blätter für Halter und Marken</b> &nbsp;·&nbsp; 🔶 abgeleitet</summary>
<br>

> Dezember 2023: „FZ 28.3“ „… mit alternativen Antriebsarten und Marken (Top 15) (Diagramme)“, „FZ 28.4“ „… nach ausgewählten Haltergruppen …“, „FZ 28.5“ „… im Dezember 2023 nach Marken …“, „FZ 28.6“ „… von Januar bis Dezember 2023 nach Marken …“ · Januar 2024: „FZ 28.3“ „… nach ausgewählten Haltergruppen …“, „FZ 28.4“ „… im Januar 2024 nach Marken …“, „FZ 28.5“ „… im Januar 2024 gegenüber dem Januar 2023 nach Marken …“

| | |
|:--|:--|
| **Fundstelle** | Kraftfahrt-Bundesamt, FZ 28 Monatsergebnisse, Dateien `fz28_2023_12.xlsx` und `fz28_2024_01.xlsx`, Blatt „Inhaltsverzeichnis“, Zeilen 10 bis 13; [Produktseite FZ 28](https://www.kba.de/DE/Statistik/Produktkatalog/produkte/Fahrzeuge/fz28) |
| **Schnappschuss** | [`quellen/2026-12-24_kba_fz28-spalten-und-blaetter.txt`](quellen/2026-12-24_kba_fz28-spalten-und-blaetter.txt), Zeilen 80–100 (Inhaltsverzeichnisse), 44–78 (Spaltenköpfe der Jahrestabelle), 115–119 (MG Roewe) |
| **Abgerufen** | Dateien heruntergeladen am 25. 6. 2026, abgeschrieben am 24. 12. 2026 |
| **Im Code** | [`R/kba_neuzulassungen.R:41`](R/kba_neuzulassungen.R#L41) (Blätter), [`R/kba_neuzulassungen.R:278`](R/kba_neuzulassungen.R#L278) (Jahrestabelle) |
| **Was wir daraus machen** | Steht im Titel von FZ 28.3 das Wort „Diagramm“, gelten die alten Nummern. Die Jahrestabelle nach Marken besteht aus zwei gleich gebauten Blöcken nebeneinander: Januar bis Berichtsmonat, dann derselbe Zeitraum im Vorjahr. Das Jahr kommt aus der Überschrift des Blocks. |
| **Nachgerechnet** | 24. 12. 2026, 67 Tabellen von Januar 2021 bis November 2026 (ohne Juni bis September 2026): Alle Zellen der Jahrestabelle stimmen, und ihre Summenzeile ist gleich „Jahr … insgesamt“ in FZ 28.2. Marken und Haltergruppen ergeben die Summe des Monats. |
| **Achtung** | Im Dezember 2021 steht bei MG Roewe „X“ statt der Zahlen für 2021, das wird `NA`. Laut Fußnote waren es im ganzen Jahr 3.239, davon 1.924 unter „Sonstige“. „Jahr … insgesamt“ in FZ 28.2 reicht nur beim laufenden Jahr bis zum Berichtsmonat, bei früheren Jahren ist es das volle Jahr (alle 550 Jahreszeilen nachgerechnet). Die Summenzeile heißt mal „Insgesamt“, mal „INSGESAMT“, im Februar 2022 „Insgeamt“; in den Daten immer „INSGESAMT“. |

</details>

<a id="q30"></a>
<details>
<summary><b>Q30 · Anteile bei Marken und Haltern</b> &nbsp;·&nbsp; 🔶 abgeleitet</summary>
<br>

> „Elektro (BEV)“ „Anzahl“ „Anteil in %“ · VW „492111“ … „100778“ „12.6“ · INSGESAMT „2737999“ … „797619“ „100“

| | |
|:--|:--|
| **Fundstelle** | Kraftfahrt-Bundesamt, FZ 28 November 2026, Datei `fz28_2026_11.xlsx`, Blatt „FZ 28.5“, Zeilen 80 und 84, Blatt „FZ 28.3“, Zeilen 14 bis 26; FZ 27 Oktober 2026, Datei `fz27_202610.xlsx`, Blatt „FZ 27.11“, Zeilen 98 und 103 |
| **Schnappschuss** | [`quellen/2026-12-24_kba_fz28-spalten-und-blaetter.txt`](quellen/2026-12-24_kba_fz28-spalten-und-blaetter.txt), Zeilen 102–113; [`quellen/2026-12-24_kba_fz27-blaetter.txt`](quellen/2026-12-24_kba_fz27-blaetter.txt), Zeilen 61–63 |
| **Abgerufen** | FZ 28 heruntergeladen am 23. 12. 2026, FZ 27 am 9. 12. 2026, abgeschrieben am 24. 12. 2026 |
| **Im Code** | [`R/kba_neuzulassungen.R:240`](R/kba_neuzulassungen.R#L240), [`R/kba_neuzulassungen.R:262`](R/kba_neuzulassungen.R#L262), [`R/kba_neuzulassungen.R:278`](R/kba_neuzulassungen.R#L278), [`R/kba_bestand.R:283`](R/kba_bestand.R#L283) |
| **Was wir daraus machen** | Im Kopf steht nur „Anteil in %“. 100.778 von 797.619 BEV sind 12,6 Prozent, 100.778 von 492.111 VW wären 20,5. Der Anteil ist also der von VW an allen neuen BEV. Diese Spalten heißen `anteil_an_…_pct`. In den Tabellen nach Bundesland, Monat, Fahrzeugart und Segment ist der Nenner die Zeile selbst, dort bleibt es bei `alternativ_pct` und `elektro_gesamt_pct`. |
| **Nachgerechnet** | 24. 12. 2026, alle Tabellen: Abweichung höchstens 0,05 Prozentpunkte. Ausnahmen sind April 2023 und Februar 2024, dort hat das KBA auf ganze Prozent gerundet. |

</details>

<a id="q31"></a>
<details>
<summary><b>Q31 · FZ 27: Blätter für Segmente und Marken</b> &nbsp;·&nbsp; 🔶 abgeleitet</summary>
<br>

> 1. Oktober 2023: „FZ 27.10“ „… mit alternativen Antriebsarten und Marken (Top 15) (Diagramme)“, „FZ 27.11“ „… nach Segmenten …“, „FZ 27.12“ „… nach Marken sowie nach ausgewählten Kraftstoffarten …“ · 1. Januar 2024: „FZ 27.10“ „… nach Segmenten …“, „FZ 27.11“ „… nach Marken sowie nach ausgewählten Kraftstoffarten …“

| | |
|:--|:--|
| **Fundstelle** | Kraftfahrt-Bundesamt, FZ 27 Vierteljahresergebnisse, Dateien `fz27_202310.xlsx` und `fz27_202401.xlsx`, Blatt „Inhaltsverzeichnis“, Zeilen 17 bis 19; [Übersicht FZ 27](https://www.kba.de/DE/Statistik/Produktkatalog/produkte/Fahrzeuge/fz27_b_uebersicht.html) |
| **Schnappschuss** | [`quellen/2026-12-24_kba_fz27-blaetter.txt`](quellen/2026-12-24_kba_fz27-blaetter.txt), Zeilen 6–42 (Inhaltsverzeichnisse), 44–59 (Spaltenkopf nach Marken) |
| **Abgerufen** | Dateien heruntergeladen am 29. 7. 2026, abgeschrieben am 24. 12. 2026 |
| **Im Code** | [`R/kba_bestand.R:79`](R/kba_bestand.R#L79) |
| **Was wir daraus machen** | Steht im Titel von FZ 27.10 das Wort „Diagramm“, gelten die alten Nummern. |
| **Nachgerechnet** | 24. 12. 2026, 22 Tabellen von Juli 2021 bis Oktober 2026: Marken und Segmente ergeben jeweils die Summe. Gas und Wasserstoff stehen auf den Blättern nach Quartal, Segment und Marke immer in den Spalten N und O, auf dem Blatt nach Zulassungsbezirk Gas in Spalte O, so wie `kba_bestand()` sie liest. |

</details>

<a id="q32"></a>
<details>
<summary><b>Q32 · FZ 27: Blätter für Kraftstoffe, Emissionsklassen und Fahrzeugalter</b> &nbsp;·&nbsp; 🔶 abgeleitet</summary>
<br>

> 1. April 2021: „FZ 27.3“ „… nach Bundesländern, Kraftstoffarten und Fahrzeugklassen“, „FZ 27.4“ „… nach Bundesländern, Emissionsgruppen und Fahrzeugklassen“, „FZ 27.5“ „… nach Bundesländern, Kraftstoffarten und Emissionsgruppen“, „FZ 27.8“ „… nach Fahrzeugalter, Kraftstoffarten und Fahrzeugklassen“ · 1. Juli 2021: „FZ 27.2“ „… nach Bundesländern, Kraftstoffarten und Fahrzeugklassen“, „FZ 27.3“ „… nach Bundesländern, Emissionsgruppen und Fahrzeugklassen“, „FZ 27.4“ „… nach Bundesländern, Kraftstoffarten und Emissionsgruppen“, „FZ 27.7“ „… nach Fahrzeugalter, Kraftstoffarten und Fahrzeugklassen“

| | |
|:--|:--|
| **Fundstelle** | Kraftfahrt-Bundesamt, FZ 27 Vierteljahresergebnisse, Dateien `fz27_202104.xlsx` und `fz27_202107.xlsx`, Blätter „FZ 27.1“ bis „FZ 27.8“, jeweils Zelle B6; [Übersicht FZ 27](https://www.kba.de/DE/Statistik/Produktkatalog/produkte/Fahrzeuge/fz27_b_uebersicht.html) |
| **Schnappschuss** | [`quellen/2026-12-24_kba_fz27-emissionsklassen.txt`](quellen/2026-12-24_kba_fz27-emissionsklassen.txt), Zeilen 6–14 (April 2021), 16–24 (Juli 2021); [`quellen/2026-12-25_kba_fz27-alter-kraftstoff.txt`](quellen/2026-12-25_kba_fz27-alter-kraftstoff.txt), Zeilen 6–64 (Spaltenköpfe nach Kraftstoff und Alter) |
| **Abgerufen** | Dateien heruntergeladen am 29. 7. 2026, abgeschrieben am 24. und 25. 12. 2026 |
| **Im Code** | [`R/kba_bestand.R:86`](R/kba_bestand.R#L86) (alte Nummern), [`R/kba_bestand.R:146`](R/kba_bestand.R#L146) (Auswahl), [`R/kba_bestand.R:58`](R/kba_bestand.R#L58) (Halter und Nutzfahrzeuge) |
| **Was wir daraus machen** | Das alte Blatt FZ 27.2 „… nach Bundesländern und Kraftstoffarten“ gibt es seit Juli 2021 nicht mehr, die folgenden rückten eine Nummer nach vorn. Steht im Kopf von FZ 27.3 kein „Emissionsgruppe“, gelten für `bundesland_kraftstoff`, `kfz_emissionen`, `pkw_emissionen` und `kfz_alter` die alten Nummern. Die Spalten sind auf den Blättern nach Kraftstoff und Alter davor und danach dieselben. |
| **Nachgerechnet** | 24. und 25. 12. 2026, 32 Tabellen von Januar 2019 bis Oktober 2026: „Emissionsgruppe“ steht im Kopf von FZ 27.3 genau in den 22 Tabellen ab Juli 2021. Ein zweites Programm findet die vier Blätter über ihren Titel und kommt in jeder Tabelle auf dieselben Nummern. |

</details>

<a id="q33"></a>
<details>
<summary><b>Q33 · FZ 27: Namen der Emissionsklassen</b> &nbsp;·&nbsp; 🔶 abgeleitet</summary>
<br>

> 1. Oktober 2023: „Euro 6 insgesamt“ in Spalte I, „darunter Euro 6d-temp“ in J, „darunter Euro 6d“ in K, „Sonstige“ in L · 1. Januar 2024: „darunter Euro 6e“ in L, „Sonstige“ in M · 1. Oktober 2026: „darunter Euro 6e“ in L, „Euro 7“ in M, „Sonstige“ in N

| | |
|:--|:--|
| **Fundstelle** | Kraftfahrt-Bundesamt, FZ 27 Vierteljahresergebnisse, Dateien `fz27_202310.xlsx`, `fz27_202401.xlsx` und `fz27_202610.xlsx`, Blatt „FZ 27.4“, Zeile 8 (Pkw); `fz27_202610.xlsx`, Blatt „FZ 27.3“, Zeile 8 (alle Kfz); [Übersicht FZ 27](https://www.kba.de/DE/Statistik/Produktkatalog/produkte/Fahrzeuge/fz27_b_uebersicht.html) |
| **Schnappschuss** | [`quellen/2026-12-24_kba_fz27-emissionsklassen.txt`](quellen/2026-12-24_kba_fz27-emissionsklassen.txt), Zeilen 26–83 (Spaltenköpfe), 85–127 (Zeilen) |
| **Abgerufen** | Dateien heruntergeladen am 29. 7. 2026, Oktober 2026 am 9. 12. 2026, abgeschrieben am 24. 12. 2026 |
| **Im Code** | [`R/kba_bestand.R:424`](R/kba_bestand.R#L424) (Klassen der Pkw), [`R/kba_bestand.R:452`](R/kba_bestand.R#L452) (alle Kfz) |
| **Was wir daraus machen** | Bei den Pkw stehen die Klassen in Spalten, ihre Namen kommen aus der Kopfzeile. Die Klassen mit „darunter“ sind Teile von „Euro 6 insgesamt“. Auf dem Blatt für alle Kfz stehen zehn Spalten mit Fahrzeugarten, Anhänger sind nicht dabei. |
| **Nachgerechnet** | 24. 12. 2026, 32 Tabellen von Januar 2019 bis Oktober 2026: Alle 92.106 Werte sind gleich denen, die ein zweites Programm aus den Excel-Dateien liest. Ohne die Klassen mit „darunter“ ergibt jede Zeile ihre Summe, die Länder ergeben Deutschland, und auf beiden Blättern stehen in jeder Klasse gleich viele Pkw. |
| **Achtung** | Elektroautos stehen unter „Sonstige“, seit April 2022 alle, davor alle bis auf höchstens 304. Im Oktober 2026 sind sie 2.563.934 der 3.681.080 Pkw in dieser Klasse. |

</details>

<a id="q34"></a>
<details>
<summary><b>Q34 · FZ 27: Namen der Kraftstoffarten</b> &nbsp;·&nbsp; 🔶 abgeleitet</summary>
<br>

> 1. Juli 2019: „Gas“, „Elektro“, „darunter Plug-In“ · 1. Januar 2020: „Gas insgesamt“, „Elektro“, „darunter Plug-in“ · 1. Oktober 2026: „Gas insgesamt“, „Elektro (BEV)“, „darunter Plug-in“

| | |
|:--|:--|
| **Fundstelle** | Kraftfahrt-Bundesamt, FZ 27 Vierteljahresergebnisse, Dateien `fz27_201907_xlsx.xlsx`, `fz27_201910_xlsx.xlsx` und `fz27_202001_xlsx.xlsx`, Blatt „FZ 27.3“, Zeilen 9 bis 16; `fz27_202610.xlsx`, Blatt „FZ 27.2“, Zeilen 9 bis 16; `fz27_202107.xlsx`, Blatt „FZ 27.9“, Zeilen 16 bis 23 (Elektroautos nach Quartalen); [Übersicht FZ 27](https://www.kba.de/DE/Statistik/Produktkatalog/produkte/Fahrzeuge/fz27_b_uebersicht.html) |
| **Schnappschuss** | [`quellen/2026-12-25_kba_fz27-alter-kraftstoff.txt`](quellen/2026-12-25_kba_fz27-alter-kraftstoff.txt), Zeilen 81–119, 194–202 (Nordrhein-Westfalen am 1. April 2021); [`quellen/2026-12-24_kba_fz27-emissionsklassen.txt`](quellen/2026-12-24_kba_fz27-emissionsklassen.txt), Zeilen 135–143 (Elektroautos nach Quartalen) |
| **Abgerufen** | Dateien heruntergeladen am 29. 7. 2026, Oktober 2026 am 9. 12. 2026, abgeschrieben am 24. und 25. 12. 2026 |
| **Im Code** | [`R/kba_bestand.R:126`](R/kba_bestand.R#L126) (alte Namen), [`R/kba_bestand.R:53`](R/kba_bestand.R#L53) (heutige Namen) |
| **Was wir daraus machen** | In den Daten stehen immer die heutigen Namen: „Elektro“ wird „Elektro (BEV)“, „Gas“ wird „Gas insgesamt“, „darunter Plug-In“ wird „darunter Plug-in“. |
| **Nachgerechnet** | 25. 12. 2026, 32 Tabellen von Januar 2019 bis Oktober 2026: „Elektro“ steht in den acht Tabellen bis Oktober 2020, „Gas“ und „darunter Plug-In“ nur im Juli und Oktober 2019 auf dem Blatt nach Bundesland. Alle 40.320 Werte dieses Blatts sind gleich denen, die ein zweites Programm aus den Excel-Dateien liest. Die Pkw sind je Land und Kraftstoffart dieselben wie auf den Blättern nach Haltergruppen und nach Emissionsklassen. „Elektro“ ist an allen acht Stichtagen gleich „Elektro (BEV)“ in der Quartalsreihe, am 1. Oktober 2020 zum Beispiel 221.968. |
| **Achtung** | Am 1. April 2021 stehen beim KBA in Nordrhein-Westfalen unter „Kraftfahrzeuge insgesamt“ zwei Benziner weniger und zwei Diesel mehr, als die Fahrzeugarten ergeben. Der Code übernimmt das so. |

</details>

<a id="q35"></a>
<details>
<summary><b>Q35 · FZ 27: Fahrzeugalter</b> &nbsp;·&nbsp; 🔶 abgeleitet</summary>
<br>

> „30 Jahre und mehr zusammen“, darunter ohne Alter „Benzin“ bis „Sonstige“, dann „Insgesamt“ · Hinweis unter der Tabelle: „… beinhalten alle Fahrzeuge einschließlich fehlender/unplausibler Angaben zum Alter des Fahrzeugs.“

| | |
|:--|:--|
| **Fundstelle** | Kraftfahrt-Bundesamt, FZ 27 Vierteljahresergebnisse, Dateien `fz27_201907_xlsx.xlsx`, Blatt „FZ 27.8“, und `fz27_202610.xlsx`, Blatt „FZ 27.7“, jeweils Zeilen 9 bis 72, Hinweis in Zeile 76 und 75; [Übersicht FZ 27](https://www.kba.de/DE/Statistik/Produktkatalog/produkte/Fahrzeuge/fz27_b_uebersicht.html) |
| **Schnappschuss** | [`quellen/2026-12-25_kba_fz27-alter-kraftstoff.txt`](quellen/2026-12-25_kba_fz27-alter-kraftstoff.txt), Zeilen 121–175 (Zeilen), 177–192 (Hinweise) |
| **Abgerufen** | Dateien heruntergeladen am 29. 7. 2026, Oktober 2026 am 9. 12. 2026, abgeschrieben am 25. 12. 2026 |
| **Im Code** | [`R/kba_bestand.R:492`](R/kba_bestand.R#L492) |
| **Was wir daraus machen** | Nur die erste Zeile jeder Altersklasse nennt das Alter, der Code trägt es in die folgenden ein. Die Zeilen „zusammen“ und „Insgesamt“ fallen weg, ebenso die sieben Zeilen ohne Alter unter „30 Jahre und mehr zusammen“. Das sind die Summen über alle Altersklassen. |
| **Nachgerechnet** | 25. 12. 2026, 32 Tabellen von Januar 2019 bis Oktober 2026: Alle 15.680 Werte sind gleich denen, die ein zweites Programm aus den Excel-Dateien liest. Die sieben Zeilen ohne Alter sind gleich den Zahlen für Deutschland auf dem Blatt nach Bundesland und Kraftstoffart. |
| **Achtung** | Fahrzeuge ohne plausibles Alter stehen nur in den Summen über alle Alter und fehlen in den Daten: 56 bis 58 je Tabelle von 2019, eines in jeder seit Januar 2020. In der Tabelle vom Januar 2020 steht in Zelle A1 ein Leerzeichen, darum liest readxl eine Zeile und eine Spalte mehr. Der Code lässt sie weg. |

</details>
