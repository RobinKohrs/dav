lesen <- function(...) suppressMessages(dav_tabelle_datei_lesen(...))

# readr hängt einen Zeiger auf seine Probleme an, der bei jedem Lesen neu ist
ohne_zeiger <- function(x) {
  attr(x, "problems") <- NULL
  x
}

test_that("CSV mit Komma, Semikolon und Tab wird erkannt", {
  ordner <- withr::local_tempdir()
  komma <- file.path(ordner, "komma.csv")
  writeLines(c("gemeinde,einwohner,anteil", "Graz,301000,0.5", "\"Linz, Stadt\",210000,1.25"), komma)
  g <- lesen(komma)
  expect_equal(g$daten$gemeinde, c("Graz", "Linz, Stadt"))
  expect_equal(g$daten$anteil, c(0.5, 1.25))
  expect_match(g$code, "^readr::read_delim\\(file = .*delim = \",\"")
  expect_equal(g$titel, "komma.csv")

  # Excel unter Windows: Semikolon, Dezimalkomma, Windows-1252, CRLF
  semikolon <- file.path(ordner, "semikolon.csv")
  text <- paste0(c("Gemeinde;Einwohner;Anteil", "Wörgl;14.200;3,5", "Völs;6.900;12,25", ""), collapse = "\r\n")
  writeBin(iconv(text, "UTF-8", "windows-1252", toRaw = TRUE)[[1]], semikolon)
  g <- lesen(semikolon)
  expect_equal(g$daten$Gemeinde, c("Wörgl", "Völs"))
  expect_equal(g$daten$Einwohner, c(14200, 6900))
  expect_equal(g$daten$Anteil, c(3.5, 12.25))
  expect_match(g$code, "encoding = \"windows-1252\"", fixed = TRUE)

  tab <- file.path(ordner, "tab.tsv")
  writeLines(c("a\tb", "1.5\tx", "2.25\ty"), tab)
  g <- lesen(tab)
  expect_equal(g$daten$a, c(1.5, 2.25))
  expect_false(grepl("locale", g$code))
})

test_that("Der Code zum Kopieren liest dieselben Daten", {
  ordner <- withr::local_tempdir()
  datei <- file.path(ordner, "daten.csv")
  writeBin(iconv("Ort;Wert\nSchärding;1,5\n", "UTF-8", "windows-1252", toRaw = TRUE)[[1]], datei)
  g <- lesen(datei)
  expect_identical(ohne_zeiger(eval(parse(text = g$code))), ohne_zeiger(g$daten))
})

test_that("ueberspringen lässt Titelzeilen weg", {
  ordner <- withr::local_tempdir()
  datei <- file.path(ordner, "titel.txt")
  writeLines(c("Bevölkerung 2025", "Quelle: Statistik Austria", "ort;n", "Wien;2,5"), datei)
  g <- lesen(datei, ueberspringen = 2)
  expect_named(g$daten, c("ort", "n"))
  expect_equal(g$daten$n, 2.5)
  expect_match(g$code, "skip = 2L", fixed = TRUE)
  expect_error(lesen(datei, ueberspringen = -1), "ab 0")
})

test_that("Text weit unten in einer Zahlenspalte geht nicht verloren", {
  ordner <- withr::local_tempdir()
  werte <- as.character(1:100000)
  werte[99990:99993] <- "k. A."
  datei <- file.path(ordner, "spaet.csv")
  writeLines(c("id,wert", paste(seq_along(werte), werte, sep = ",")), datei)
  expect_message(g <- dav_tabelle_datei_lesen(datei), "4 Werte passen nicht.*noch einmal")
  expect_type(g$daten$wert, "character")
  expect_false(anyNA(g$daten$wert))
  expect_match(g$code, "guess_max = Inf", fixed = TRUE)
  expect_identical(ohne_zeiger(eval(parse(text = g$code))), ohne_zeiger(g$daten))

  # Passt alles, bleibt es beim ersten, schnellen Lesen
  sauber <- file.path(ordner, "sauber.csv")
  writeLines(c("id,wert", paste(1:5000, 1:5000, sep = ",")), sauber)
  expect_false(grepl("guess_max", lesen(sauber)$code))

  # Eine Zeile mit zu vielen Feldern löst keinen zweiten Versuch aus
  krumm <- file.path(ordner, "krumm.csv")
  writeLines(c("a,b", "1,2", "3,4,5"), krumm)
  expect_message(g <- dav_tabelle_datei_lesen(krumm), "readr meldet 1 Stellen")
  expect_false(grepl("guess_max", g$code))

  skip_if_not_installed("openxlsx")
  xlsx <- file.path(ordner, "spaet.xlsx")
  wb <- openxlsx::createWorkbook()
  openxlsx::addWorksheet(wb, "Daten")
  openxlsx::writeData(wb, "Daten", data.frame(wert = 1:1500))
  openxlsx::writeData(wb, "Daten", data.frame(wert = rep("k. A.", 500)), startRow = 1502, colNames = FALSE)
  openxlsx::saveWorkbook(wb, xlsx)
  g <- lesen(xlsx)
  expect_type(g$daten$wert, "character")
  expect_equal(sum(is.na(g$daten$wert)), 0)
  expect_equal(nrow(g$daten), 2000)
})

test_that("ODS: Zahlenzellen und später Text in einer Spalte", {
  ordner <- withr::local_tempdir()
  zelle <- function(x) {
    if (is.numeric(x)) {
      sprintf('<table:table-cell office:value-type="float" office:value="%s"><text:p>%s</text:p></table:table-cell>', x, x)
    } else {
      sprintf('<table:table-cell office:value-type="string"><text:p>%s</text:p></table:table-cell>', x)
    }
  }
  zeilen <- c(zelle("wert"), vapply(1:1200, zelle, ""), zelle("k. A."))
  fods <- file.path(ordner, "spaet.fods")
  writeLines(c(
    '<?xml version="1.0" encoding="UTF-8"?>',
    paste0('<office:document xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0"',
           ' xmlns:table="urn:oasis:names:tc:opendocument:xmlns:table:1.0"',
           ' xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0"',
           ' office:version="1.2" office:mimetype="application/vnd.oasis.opendocument.spreadsheet">'),
    "<office:body><office:spreadsheet>",
    '<table:table table:name="Daten">',
    paste0("<table:table-row>", zeilen, "</table:table-row>"),
    "</table:table>",
    "</office:spreadsheet></office:body></office:document>"
  ), fods)
  g <- lesen(fods)
  expect_equal(nrow(g$daten), 1201)
  expect_false(anyNA(g$daten$wert))
  expect_equal(g$daten$wert[1201], "k. A.")
})

test_that("Blätter in Excel und ODS: Name, Nummer, Schreibweise", {
  ordner <- withr::local_tempdir()
  ods <- file.path(ordner, "zwei.ods")
  readODS::write_ods(data.frame(ort = c("Wien", "Graz")), ods, sheet = "Orte")
  readODS::write_ods(data.frame(x = 1:3), ods, sheet = "Zahlen", append = TRUE)
  expect_equal(lesen(ods)$daten$ort, c("Wien", "Graz"))
  expect_equal(lesen(ods, 2)$daten$x, 1:3)
  expect_equal(lesen(ods, "2")$titel, "zwei.ods · Zahlen")
  expect_equal(lesen(ods, "zahlen")$daten$x, 1:3)
  expect_match(lesen(ods, "Zahlen")$code, "sheet = \"Zahlen\"", fixed = TRUE)
  expect_error(lesen(ods, "Gemeinden"), "Es gibt: Orte, Zahlen")
  expect_error(lesen(ods, 3), "kein Blatt")

  # Ein Blatt namens "2" geht vor dem zweiten Blatt
  expect_equal(dav_tabelle_datei_blatt("2", c("1", "2", "x"), "d"), "2")
  expect_equal(dav_tabelle_datei_blatt("3", c("1", "2", "x"), "d"), "x")
})

test_that("Fehlende Datei, Ordner und unbekanntes Format", {
  ordner <- withr::local_tempdir()
  expect_error(lesen(file.path(ordner, "gibt-es-nicht.csv")), "keine CSV-, Excel- oder ODS-Datei")
  writeLines("a", file.path(ordner, "da.csv"))
  writeLines("a", file.path(ordner, "notiz.md"))
  fehler <- tryCatch(lesen(file.path(ordner, "daten.csv")), error = conditionMessage)
  expect_match(fehler, "Datei nicht gefunden: daten.csv", fixed = TRUE)
  expect_match(fehler, "Dort liegen:\n  da.csv$")
  expect_error(lesen(file.path(ordner, "fehlt", "x.csv")), "den Ordner gibt es nicht")
  expect_error(lesen(ordner), "Ordner")
  json <- file.path(ordner, "daten.json")
  writeLines("{}", json)
  expect_error(lesen(json), "„.json“")
})

test_that("Trennzeichen und Dezimalzeichen aus den ersten Zeilen", {
  expect_equal(dav_tabelle_datei_trenner(c("a;b;c", "1,5;2,5;3")), ";")
  expect_equal(dav_tabelle_datei_trenner(c("a,b", "\"x;y\",2")), ",")
  expect_equal(dav_tabelle_datei_trenner(c("a|b", "1|2")), "|")
  expect_equal(dav_tabelle_datei_trenner(c("nur eine spalte", "wert")), ",")
  expect_equal(dav_tabelle_datei_trenner(character()), ",")

  expect_equal(dav_tabelle_datei_dezimal(c("a\tb", "1,5\t2"), "\t"), ",")
  expect_equal(dav_tabelle_datei_dezimal(c("a\tb", "1.234,5\t2"), "\t"), ",")
  expect_equal(dav_tabelle_datei_dezimal(c("a;b", "1.5;2"), ";"), ".")
  # 1.234 kann ein Tausendertrenner sein und entscheidet nichts
  expect_equal(dav_tabelle_datei_dezimal(c("a;b", "1.234;2"), ";"), ",")
  expect_equal(dav_tabelle_datei_dezimal(c("a\tb", "1.234\t2"), "\t"), ".")
})

test_that("Kodierung: UTF-8, Windows-1252, UTF-16 mit BOM", {
  ordner <- withr::local_tempdir()
  utf8 <- file.path(ordner, "utf8.csv")
  writeLines("Ort\nWörgl", utf8, useBytes = TRUE)
  expect_equal(dav_tabelle_datei_kodierung(utf8), "UTF-8")

  ansi <- file.path(ordner, "ansi.csv")
  writeBin(iconv("Ort\nWörgl\n", "UTF-8", "windows-1252", toRaw = TRUE)[[1]], ansi)
  expect_equal(dav_tabelle_datei_kodierung(ansi), "windows-1252")

  # Ein Umlaut genau an der Grenze des gelesenen Stücks ist kein Fehler
  grenze <- file.path(ordner, "grenze.csv")
  writeBin(c(charToRaw("abc"), as.raw(c(0xc3, 0xb6))), grenze)
  expect_equal(dav_tabelle_datei_kodierung(grenze, bytes = 4), "UTF-8")

  u16 <- file.path(ordner, "u16.txt")
  writeBin(c(as.raw(c(0xff, 0xfe)), iconv("name\twert\nMünchen\t1,5\n", "UTF-8", "UTF-16LE", toRaw = TRUE)[[1]]), u16)
  g <- lesen(u16)
  expect_equal(g$daten$name, "München")
  expect_equal(g$daten$wert, 1.5)
})

test_that("Optionen der Kommandozeile", {
  a <- dav_tabelle_befehl_lesen(c("daten.xlsx", "--blatt", "Gemeinden", "-s", "2", "--ohne-ki", "--port=8123"))
  expect_equal(a$pfad, "daten.xlsx")
  expect_equal(a$blatt, "Gemeinden")
  expect_equal(a$ueberspringen, 2L)
  expect_false(a$ki)
  expect_equal(a$port, 8123L)
  expect_equal(dav_tabelle_befehl_lesen(c("-b", "2", "x.ods"))$blatt, "2")
  expect_equal(dav_tabelle_befehl_lesen(c("--blatt=Mit Leerzeichen", "x.ods"))$blatt, "Mit Leerzeichen")
  expect_true(dav_tabelle_befehl_lesen("--hilfe")$hilfe)
  expect_true(dav_tabelle_befehl_lesen("-h")$hilfe)

  expect_error(dav_tabelle_befehl_lesen(character()), "Welche Datei")
  expect_error(dav_tabelle_befehl_lesen(c("a.csv", "b.csv")), "nur eine Datei")
  expect_error(dav_tabelle_befehl_lesen(c("a.csv", "--blatt")), "braucht einen Wert")
  expect_error(dav_tabelle_befehl_lesen(c("a.csv", "-s", "zwei")), "ganze Zahl")
  expect_error(dav_tabelle_befehl_lesen(c("a.csv", "--farbe")), "Unbekannte Option --farbe")

  # Fehler enden mit einer Zeile, nicht mit einem R-Fehler
  expect_message(dav_tabelle_befehl(c("gibt-es-nicht.csv"), ende = FALSE), "dav-tabelle: Datei nicht gefunden")
  expect_message(dav_tabelle_befehl(c("--farbe"), ende = FALSE), "Hilfe: dav-tabelle --hilfe")
  expect_output(dav_tabelle_befehl("--hilfe", ende = FALSE), "--ueberspringen")
})

test_that("dav_tabelle_befehl_einrichten legt ein ausführbares Skript an", {
  ordner <- withr::local_tempdir()
  ziel <- suppressMessages(dav_tabelle_befehl_einrichten(ordner))
  expect_equal(basename(ziel), "dav-tabelle")
  inhalt <- readLines(ziel)
  expect_equal(inhalt[1], "#!/bin/sh")
  expect_match(inhalt[3], "Rscript' -e 'davR:::dav_tabelle_befehl()' \"$@\"", fixed = TRUE)
  expect_equal(as.character(file.mode(ziel)), "755")

  # Noch einmal geht, ein fremdes Programm gleichen Namens bleibt
  expect_no_error(suppressMessages(dav_tabelle_befehl_einrichten(ordner)))
  writeLines(c("#!/bin/sh", "echo fremd"), ziel)
  expect_error(suppressMessages(dav_tabelle_befehl_einrichten(ordner)), "stammt nicht von davR")
  expect_equal(readLines(ziel)[2], "echo fremd")
  suppressMessages(dav_tabelle_befehl_einrichten(ordner, ueberschreiben = TRUE))
  expect_match(readLines(ziel)[2], "aus davR", fixed = TRUE)
})
