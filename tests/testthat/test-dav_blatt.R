# Eine Datei wie eine Monatsstatistik: Deckblatt, amtliche Tabellen, eine einfache Tabelle
amtsdatei <- function() {
  skip_if_not_installed("openxlsx")
  wb <- openxlsx::createWorkbook()
  blatt <- function(name, zeilen) {
    openxlsx::addWorksheet(wb, name)
    for (r in seq_along(zeilen)) {
      for (j in seq_along(zeilen[[r]])) {
        wert <- zeilen[[r]][[j]]
        if (!is.na(wert)) openxlsx::writeData(wb, name, wert, startCol = j, startRow = r, colNames = FALSE)
      }
    }
  }
  blatt("Deckblatt", list(list("Teststatistik"), list(NA), list("Monatsergebnisse")))
  blatt("Tab 1", list(
    list("zurück zum Inhaltsverzeichnis"),
    list(NA),
    list("Teststatistik"),
    list("Tab 1 Neuzulassungen nach Segmenten im Testmonat"),
    list("in Stück"),
    list(NA),
    list("Segment", "Modell", "Insgesamt", NA, "Darunter Elektro"),
    list(NA, NA, "Anzahl", "Anteil in %", "Anzahl"),
    list("MINIS", "Alpha", 100, 10.5, "-"),
    list(NA, "Beta", "1.234", "X", 4),
    list("MINIS ZUSAMMEN", NA, 1334, 10.5, 4),
    list("KLEINWAGEN", "Gamma", 50, 5, "-"),
    list("Durchschnittlicher Wert", NA, 70, ".", NA),
    list("darunter Plug-in", NA, "12 p", NA, 2),
    list("Insgesamt", NA, 1396, 100, 6),
    list(NA),
    list("Hinweis:"),
    list("Anteil: auf eine Stelle"),
    list("gerundet."),
    list("© Testamt")
  ))
  blatt("Jahre", list(
    list("Bevölkerung nach Städten und Jahren in Tausend"),
    list(NA),
    list(NA, 2020, 2021),
    list("Wien", 1900, 1950),
    list("Graz", 290, 295)
  ))
  blatt("Umbruch", list(
    list("Neuzulassungen nach Fahrzeugarten im Testmonat"),
    list(NA),
    list("Land", "Personen-kraftwagen", "Plug-in", "Ein- und Ausfuhr"),
    list("Wien", 1, 2, 3),
    list("Graz", 4, 5, 6)
  ))
  openxlsx::addWorksheet(wb, "Einfach")
  openxlsx::writeData(wb, "Einfach", data.frame(ort = c("Wien", "Graz", "Linz"), wert = c(1.5, 2, 3)))
  pfad <- withr::local_tempfile(fileext = ".xlsx", .local_envir = parent.frame())
  openxlsx::saveWorkbook(wb, pfad)
  pfad
}


test_that("dav_blaetter() nennt jedes Blatt mit Titel und Art", {
  pfad <- amtsdatei()
  b <- dav_blaetter(pfad)
  expect_equal(b$blatt, c("Deckblatt", "Tab 1", "Jahre", "Umbruch", "Einfach"))
  expect_equal(b$tabelle, c("keine", "amtlich", "amtlich", "amtlich", "einfach"))
  expect_equal(b$titel[2], "Tab 1 Neuzulassungen nach Segmenten im Testmonat")
  expect_true(is.na(b$titel[5]))
})

test_that("dav_blatt_lesen() setzt Kopf, Zahlen, Gliederung und Zeilenart zusammen", {
  pfad <- amtsdatei()
  x <- dav_blatt_lesen(pfad)

  # Ohne blatt das erste mit einer amtlichen Tabelle, nicht das Deckblatt
  expect_equal(attr(x, "titel"), "Tab 1 Neuzulassungen nach Segmenten im Testmonat")
  expect_equal(names(x), c("Segment", "Modell", "Insgesamt · Anzahl", "Insgesamt · Anteil in %",
                           "Darunter Elektro · Anzahl", "zeilenart"))
  expect_equal(nrow(x), 7L)

  # „-“ ist 0, „X“ und „.“ fehlen, 1.234 als Text ist eintausendzweihundertvierunddreißig, „12 p“ ist 12
  expect_equal(x[["Insgesamt · Anzahl"]], c(100, 1234, 1334, 50, 70, 12, 1396))
  expect_equal(x[["Insgesamt · Anteil in %"]], c(10.5, NA, 10.5, 5, NA, NA, 100))
  expect_equal(x[["Darunter Elektro · Anzahl"]], c(0, 4, 4, 0, NA, 2, 6))

  # „MINIS“ gilt auch für Beta, aber nicht für die Summen- und Mittelwertzeilen ohne Modell
  expect_equal(x$Segment, c("MINIS", "MINIS", "MINIS ZUSAMMEN", "KLEINWAGEN", "Durchschnittlicher Wert",
                            "darunter Plug-in", "Insgesamt"))
  expect_equal(x$Modell, c("Alpha", "Beta", NA, "Gamma", NA, NA, NA))
  expect_equal(x$zeilenart, c("Einzelwert", "Einzelwert", "Summe", "Einzelwert", "Mittelwert", "darunter", "Summe"))

  # Zwischen Titel und Kopf, die Fußnoten (umbrochene Zeile angehängt) und die Quelle
  expect_equal(attr(x, "hinweise"), c("in Stück", "Anteil: auf eine Stelle gerundet.", "© Testamt"))
  zeichen <- attr(x, "zeichen")
  expect_equal(zeichen[["-"]], 2L)
  expect_equal(zeichen[["X"]], 1L)
  expect_equal(zeichen[["."]], 1L)
})

test_that("Jahre im Kopf sind Spaltennamen, keine Daten", {
  pfad <- amtsdatei()
  x <- dav_blatt_lesen(pfad, "Jahre")
  expect_equal(names(x), c("Spalte 1", "2020", "2021"))
  expect_equal(x[["2020"]], c(1900, 290))
  expect_false("zeilenart" %in% names(x))
})

test_that("Am Zeilenende getrennte Wörter werden zusammengesetzt, echte Bindestriche bleiben", {
  pfad <- amtsdatei()
  expect_equal(names(dav_blatt_lesen(pfad, "Umbruch")), c("Land", "Personenkraftwagen", "Plug-in", "Ein- und Ausfuhr"))
})

test_that("Eine einfache Tabelle liest dav_blatt_lesen() wie readxl", {
  pfad <- amtsdatei()
  expect_identical(dav_blatt_lesen(pfad, "Einfach"), readxl::read_excel(pfad, sheet = "Einfach"))
  expect_identical(dav_blatt_lesen(pfad, 5), readxl::read_excel(pfad, sheet = "Einfach"))
  expect_error(dav_blatt_lesen(pfad, "Gibts nicht"), "kein Blatt")
})

test_that("Text, der eine Zahl ist, liest Excel deutsch und ODS in Maschinenform", {
  zahl <- davR:::dav_blatt_zahl
  expect_equal(zahl(c("1.234", "1.234,5", "4,4", "4.4", "(12)", "7 r", "abc", "p"), "excel"),
               c(1234, 1234.5, 4.4, 4.4, 12, 7, NA, NA))
  expect_equal(zahl(c("1.234", "1234", "0.1", "4,4"), "ods"), c(1.234, 1234, 0.1, 4.4))
})

test_that("dav_tabelle_datei_lesen() gibt reproduzierbaren Code für erkannte Blätter", {
  pfad <- amtsdatei()
  g <- suppressMessages(davR:::dav_tabelle_datei_lesen(pfad))
  expect_equal(g$blatt, "Tab 1")
  expect_equal(g$code, sprintf('davR::dav_blatt_lesen("%s", blatt = "Tab 1")', normalizePath(pfad)))
  expect_equal(g$titel, "Tab 1 Neuzulassungen nach Segmenten im Testmonat")
  expect_match(g$notizen$zeilenart, "2 Summen, 1 darunter-Zeilen, 1 Mittelwerte")
  expect_equal(nrow(g$blaetter), 5L)
  # Der kopierte Code liefert genau die Tabelle aus dem Browser
  expect_identical(eval(parse(text = g$code)), g$daten)

  # Ein einfaches Blatt liest readxl; mit ueberspringen oder erkennen = FALSE ist die Erkennung aus
  expect_match(suppressMessages(g$lesen("Einfach"))$code, "^readxl::read_excel")
  roh <- suppressMessages(davR:::dav_tabelle_datei_lesen(pfad, erkennen = FALSE))
  expect_match(roh$code, "^readxl::read_excel")
  expect_equal(roh$blatt, "Deckblatt")
  expect_null(roh$blaetter)
  uebersprungen <- suppressMessages(davR:::dav_tabelle_datei_lesen(pfad, blatt = "Tab 1", ueberspringen = 6))
  expect_match(uebersprungen$code, "skip = 6")

  expect_false(davR:::dav_tabelle_befehl_lesen(c("a.xlsx", "--roh"))$erkennen)
  expect_true(davR:::dav_tabelle_befehl_lesen("a.xlsx")$erkennen)
})

test_that("Das Blatt aus der Adresse lesen", {
  blatt <- davR:::dav_tabelle_anfrage_blatt
  expect_equal(blatt("?blatt=FZ+8.3"), "FZ 8.3")
  expect_equal(blatt("?x=1&blatt=Gr%C3%BCn%2B"), "Grün+")
  expect_null(blatt(NULL))
  expect_null(blatt("?x=1"))
})

test_that("Jede Anfrage mit einem anderen Blatt liest dieses Blatt", {
  pfad <- amtsdatei()
  local_mocked_bindings(dav_tabelle_server_starten = function(tab, port) list(server = NULL, url = "http://127.0.0.1:1/x/"))
  withr::local_options(davR.tabelle_warten = FALSE)
  register <- davR:::.dav_tabellen
  alte_letzte <- if (exists(".letzte", envir = register)) get(".letzte", envir = register)
  withr::defer(if (is.null(alte_letzte)) suppressWarnings(rm(".letzte", envir = register)) else
    assign(".letzte", alte_letzte, envir = register))
  tabelle <- suppressMessages(dav_tabelle_datei(pfad, ki = FALSE))
  withr::defer(dav_tabelle_stopp(tabelle))
  tab <- davR:::dav_tabelle_holen(tabelle)

  anfrage <- function(datei, abfrage = "", methode = "GET", art = NULL, body = raw()) {
    a <- list(PATH_INFO = paste0("/x/", datei), REQUEST_METHOD = methode, QUERY_STRING = abfrage,
              rook.input = list(read = function() body))
    a$CONTENT_TYPE <- art
    suppressMessages(davR:::dav_tabelle_anfrage(a, tab, system.file("dav_tabelle", package = "davR"), "/x/"))
  }
  json <- function(antwort) jsonlite::fromJSON(rawToChar(antwort$body))

  kopf <- json(anfrage("daten.json"))
  expect_equal(kopf$blatt, "Tab 1")
  expect_equal(kopf$blaetter$blatt, c("Deckblatt", "Tab 1", "Jahre", "Umbruch", "Einfach"))
  expect_equal(kopf$notizen$hinweise, c("in Stück", "Anteil: auf eine Stelle gerundet.", "© Testamt"))

  # Ein anderes Blatt in der Adresse: R liest es, Code und Titel wechseln mit
  kopf <- json(anfrage("daten.json", "?blatt=Einfach"))
  expect_equal(tab$blatt, "Einfach")
  expect_equal(kopf$titel, paste(basename(pfad), "· Einfach"))
  expect_match(tab$objekt, "^readxl::read_excel")
  expect_equal(nrow(tab$original), 3L)

  # Abbrechen wechselt nichts, eine Ansicht aus einem anderen Blatt schon
  anfrage("ki_abbrechen", "?blatt=Tab+1", "POST", "application/json", charToRaw("{}"))
  expect_equal(tab$blatt, "Einfach")
  kopf_stand <- charToRaw('{"suche":"","ki":null,"sortierung":"","alle":true}')
  body <- c(writeBin(length(kopf_stand), raw(), size = 4L, endian = "little"), kopf_stand,
            raw((4L - (4L + length(kopf_stand)) %% 4L) %% 4L))
  expect_equal(anfrage("stand", "?blatt=Tab+1", "POST", "application/octet-stream", body)$status, 200L)
  expect_equal(tab$blatt, "Tab 1")
  expect_equal(names(suppressMessages(dav_tabelle_zeilen(tabelle)))[1:2], c("Segment", "Modell"))

  falsch <- tryCatch(anfrage("daten.json", "?blatt=Gibts+nicht"), error = function(e) e)
  expect_s3_class(falsch, "error")
  expect_match(conditionMessage(falsch), "gibt es in dieser Datei nicht")
  expect_equal(tab$blatt, "Tab 1")
})
