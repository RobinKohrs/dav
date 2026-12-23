# Quellen

**davR** · woher jede Angabe im Code stammt, zum Nachprüfen  
Stand 23. 12. 2026 · für `dav_tabelle()`, `dav_tabelle_datei()` (Befehl `dav-tabelle`), `dav_blatt_lesen()` und `statistik_neuzulassungen_zeitreihe()`; ein SKRIPTE.md gibt es in diesem Paket nicht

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
| [Q27](#q27) | Das Jahr der Zahlen steht am Ende des Titels jedes Monatsblatts | Statistik Austria, Kfz-Neuzulassungen nach Bundesland und Kraftstoffart | 🔶 |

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
