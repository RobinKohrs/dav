# davR

[Prüfbericht und Empfehlungen zum Arbeitsablauf](WORKFLOW_AUDIT_DE.md) · [Projektverwaltung bedienen](helper_scripts/project_management/README.md)

## Tabelle ansehen: `dav_tabelle()`

```r
tab <- dav_tabelle(starwars)   # im Browser, mit ansicht = "viewer" im RStudio-Viewer
dav_tabelle_zeilen(tab)        # die Zeilen, die gerade zu sehen sind, in dieser Reihenfolge
dav_tabelle_stopp()            # alle offenen Tabellen beenden
```

Suchen (auch unscharf), `spalte:wert`, Vergleiche wie `einwohner>5.000` oder `datum>=2023-06`, Sortieren per Klick, Werte einer Textspalte abhaken (Trichter im Spaltenkopf). Im Modus „KI fragen“ übersetzt Claude Code eine Frage wie „nur Menschen, größer als 1,80 m“ in einen Filter für `dplyr::filter()`, eine Frage wie „wie viele je Spezies, die meisten zuerst“ in eine Auswertung mit `group_by()` und `summarise()`. R rechnet über alle Zeilen, das Ergebnis steht als kleine Tabelle über den Daten und lässt sich als Tabelle oder als R-Code kopieren. Dafür muss `claude` installiert und angemeldet sein, ein API-Schlüssel ist nicht nötig. An Claude gehen nur Spaltennamen, Typen und einige Beispielwerte; mit `beispielwerte = FALSE` auch die nicht. Woher die Angaben zur CLI, zu `summarise()` und zur Sperre gegen Dateipfade in Zeitzonen stammen: [Quellen](QUELLEN.md).

Suche, Wertefilter und KI-Ergebnis im Browser haben eigene Tests: `node tests/js/test_suche.mjs`, `test_werte.mjs` und `test_auswertung.mjs` (brauchen nur Node, keine Pakete).

### Dateien direkt öffnen, auch im Terminal

```r
dav_tabelle_datei("bericht.xlsx", blatt = "Gemeinden")   # CSV, TSV, TXT, xlsx, xlsm, xls, ods, fods
dav_tabelle_befehl_einrichten()                         # einmal: legt ~/.local/bin/dav-tabelle an
```

```bash
dav-tabelle daten.csv
dav-tabelle bericht.xlsx --blatt Gemeinden --ueberspringen 2
dav-tabelle --hilfe
```

Trennzeichen, Dezimalkomma und Kodierung erkennt `dav_tabelle_datei()` selbst. „R-Code kopieren“ beginnt mit dem Aufruf, der die Datei gelesen hat. Beenden mit Strg+C. Woher die Angaben zum Lesen stammen: [Quellen](QUELLEN.md) Q12–Q16.

### Amtliche Tabellen mit vielen Blättern

Statistikämter legen oft dutzende Tabellen in eine Datei, jede mit Titel, mehrzeiligem Kopf, Fußnoten und Zeichen wie „-“ oder „X“. `dav_tabelle_datei()` öffnet das erste Blatt, auf dem eine Tabelle steht, und erkennt Titel, Kopf, Daten und Fußnoten selbst. Ein Klick auf den Titel öffnet die Liste aller Blätter, jedes Blatt hat eine eigene Adresse (`?blatt=FZ+8.3`). Die Fußnoten stehen unter „Hinweise“.

```r
dav_blaetter("fz8_202611.xlsx")                      # welche Blätter, mit Titel und ob eine Tabelle darauf steht
fz83 <- dav_blatt_lesen("fz8_202611.xlsx", blatt = "FZ 8.3")
attr(fz83, "hinweise")                               # Fußnoten und Quelle
dplyr::filter(fz83, zeilenart == "Einzelwert")       # ohne Summen, darunter-Zeilen und Mittelwerte
```

Mehrzeilige Köpfe werden zu einem Namen („November 2026 · Anzahl“), leere Zellen links bekommen den Wert von oben, „-“ wird 0, „.“, „/“ und „X“ werden `NA` ([Quellen](QUELLEN.md) Q19). Die Spalte `zeilenart` kennzeichnet Summen, darunter-Zeilen und Mittelwerte an ihrer Beschriftung (Q20); wer summiert, nimmt nur „Einzelwert“. Mit `--roh` im Terminal oder `erkennen = FALSE` liest `dav_tabelle_datei()` ein Blatt, wie es ist.

Created: 2025-12-04
Location: 

## Structure
- data/: Input and output data
  - csv/
  - excel/
  - geodata/
    - vector/
    - raster/
- graphic_output/: Charts and maps
- docs/: Documentation and Quarto files
- scripts/: General scripts
- R/: R scripts
- qgis/: QGIS files
