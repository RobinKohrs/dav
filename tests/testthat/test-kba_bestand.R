test_that("Marken und Segmente kommen vor und nach 2024 vom richtigen Blatt", {
  # bis Oktober 2023 lag auf FZ 27.10 ein Diagramm
  alt <- kba_bestand("pkw_marken", file = kba_datei("fz27_2022_07"), verbose = FALSE)
  neu <- kba_bestand("pkw_marken", file = kba_datei("fz27_2026_10"), verbose = FALSE)

  marken <- c("AUDI", "SONSTIGE", "TESLA", "VW")
  expect_equal(alt$marke, marken)
  expect_equal(neu$marke, marken)
  expect_equal(alt$pkw_insgesamt[alt$marke == "VW"], 10184797L)
  expect_equal(neu$pkw_insgesamt[neu$marke == "VW"], 10290218L)

  alt <- kba_bestand("pkw_segmente", file = kba_datei("fz27_2022_07"), verbose = FALSE)
  neu <- kba_bestand("pkw_segmente", file = kba_datei("fz27_2026_10"), verbose = FALSE)
  expect_equal(alt$segment, neu$segment)
  expect_equal(alt$pkw_insgesamt[alt$segment == "SUVs"], 5080818L)
  expect_equal(neu$pkw_insgesamt[neu$segment == "SUVs"], 7738757L)
})

test_that("Eine Fußnote unter der Tabelle ist keine Marke", {
  # so im Oktober 2025 und im Januar 2026
  raw <- suppressMessages(readxl::read_excel(
    kba_datei("fz27_2026_10"), sheet = "FZ 27.11", col_names = FALSE, col_types = "text"
  ))
  raw[nrow(raw) + 1, 1] <- "Die Marke SSANGYONG wurde zum 1. April 2025 in KGM umbenannt."

  expect_equal(davR:::.kba_parse_pkw_marken(raw)$marke, c("AUDI", "SONSTIGE", "TESLA", "VW"))
})

test_that("Gas und Wasserstoff im Bestand wie in der Excel-Datei", {
  # die Segmente ergeben die Zeile "1. Oktober 2026"
  x <- kba_bestand("pkw_segmente", file = kba_datei("fz27_2026_10"), verbose = FALSE)
  expect_equal(sum(x$gas_n), 342626L)
  expect_equal(sum(x$wasserstoff_n), 9L)

  vw <- kba_bestand("pkw_marken", file = kba_datei("fz27_2022_07"), verbose = FALSE)
  vw <- vw[vw$marke == "VW", ]
  expect_equal(vw$gas_n, 73903L)
  expect_equal(vw$wasserstoff_n, 1L)
})

test_that("Ein Ordner mit alten und neuen Bestandstabellen ergibt eine Reihe", {
  ordner <- withr::local_tempdir()
  file.copy(c(kba_datei("fz27_2022_07"), kba_datei("fz27_2026_10")), ordner)

  x <- kba_bestand("pkw_marken", dir = ordner, verbose = FALSE)
  tesla <- x[x$marke == "TESLA", ]
  expect_equal(tesla$stichtag, as.Date(c("2022-07-01", "2026-10-01")))
  expect_equal(tesla$bev_n, c(76690L, 236665L))
})

test_that("Emissionsklassen der Pkw stimmen in alten und neuen Tabellen", {
  # 2019 eine Blattnummer weiter hinten, seit 2024 kommen Klassen vor "Sonstige" dazu
  diesel <- function(tabelle) {
    x <- kba_bestand("pkw_emissionen", file = kba_datei(tabelle), verbose = FALSE)
    x <- x[x$bundesland == "Baden-Württemberg" & x$kraftstoffart == "Diesel", ]
    stats::setNames(x$anzahl, x$emissionsklasse)
  }

  expect_equal(diesel("fz27_2019_07"), c(
    "Euro 1" = 9010L, "Euro 2" = 78080L, "Euro 3" = 210495L, "Euro 4" = 380916L,
    "Euro 5" = 752423L, "Euro 6 insgesamt" = 765085L, "Sonstige" = 20916L,
    "darunter Euro 6d" = 1562L, "darunter Euro 6d-temp" = 96489L
  ))
  expect_equal(diesel("fz27_2022_07"), c(
    "Euro 1" = 7305L, "Euro 2" = 57174L, "Euro 3" = 149179L, "Euro 4" = 267468L,
    "Euro 5" = 636002L, "Euro 6 insgesamt" = 939084L, "Sonstige" = 23333L,
    "darunter Euro 6d" = 128298L, "darunter Euro 6d-temp" = 236246L
  ))
  expect_equal(diesel("fz27_2026_10"), c(
    "Euro 1" = 5609L, "Euro 2" = 41072L, "Euro 3" = 100346L, "Euro 4" = 168130L,
    "Euro 5" = 492917L, "Euro 6 insgesamt" = 1006667L, "Euro 7" = 0L, "Sonstige" = 25219L,
    "darunter Euro 6d" = 210705L, "darunter Euro 6d-temp" = 185762L, "darunter Euro 6e" = 109944L
  ))
})

test_that("Elektroautos stehen in jeder Tabelle unter Sonstige", {
  # 2019 heißt die Zeile "Elektro", später "Elektro (BEV)"
  ordner <- withr::local_tempdir()
  file.copy(c(kba_datei("fz27_2019_07"), kba_datei("fz27_2022_07"), kba_datei("fz27_2026_10")), ordner)

  x <- kba_emissionsklassen("Baden-Württemberg", dir = ordner, verbose = FALSE)
  x <- x[x$kraftstoffart == "Elektro (BEV)" & x$emissionsklasse == "Sonstige", ]
  expect_equal(x$stichtag, as.Date(c("2019-07-01", "2022-07-01", "2026-10-01")))
  expect_equal(x$anzahl, c(20628L, 127507L, 395971L))
})

test_that("Emissionsklassen aller Kfz stimmen in alten und neuen Tabellen", {
  lkw <- function(tabelle) {
    x <- kba_bestand("kfz_emissionen", file = kba_datei(tabelle), verbose = FALSE)
    x <- x[x$bundesland == "Baden-Württemberg" & x$fahrzeugart == "Lastkraftwagen", ]
    stats::setNames(x$anzahl, x$emissionsklasse)
  }

  expect_equal(lkw("fz27_2019_07"), c(
    "Euro 1/S1" = 7430L, "Euro 2/S2" = 19713L, "Euro 3/S3" = 67290L, "Euro 4/S4" = 21330L,
    "Euro 5/S5" = 133835L, "Euro 6/S6 insgesamt" = 112077L, "Sonstige" = 23744L,
    "darunter Euro 6d" = 4L, "darunter Euro 6d-temp" = 1327L
  ))
  expect_equal(lkw("fz27_2022_07")[["Euro 6/S6 insgesamt"]], 201257L)
  expect_equal(lkw("fz27_2026_10"), c(
    "Euro 1/S1" = 4158L, "Euro 2/S2" = 9950L, "Euro 3/S3" = 34920L, "Euro 4/S4" = 11293L,
    "Euro 5/S5" = 89503L, "Euro 6/S6 insgesamt" = 293287L, "Euro 7" = 0L, "Sonstige" = 30306L,
    "darunter Euro 6d" = 70344L, "darunter Euro 6d-temp" = 37446L, "darunter Euro 6e" = 45671L
  ))
})

test_that("Ohne die Klassen mit \"darunter\" gehen die Summen auf", {
  summen <- function(tabelle) {
    datei <- kba_datei(tabelle)
    kfz <- kba_bestand("kfz_emissionen", file = datei, verbose = FALSE)
    pkw <- kba_bestand("pkw_emissionen", file = datei, verbose = FALSE)
    kfz <- kfz[kfz$bundesland == "Deutschland" & !grepl("^darunter", kfz$emissionsklasse), ]
    pkw <- pkw[pkw$bundesland == "Deutschland" & !grepl("^darunter", pkw$emissionsklasse), ]
    c(
      alle_kfz    = sum(kfz$anzahl[kfz$fahrzeugart == "Kraftfahrzeuge insgesamt"]),
      pkw_aus_kfz = sum(kfz$anzahl[kfz$fahrzeugart == "Personenkraftwagen"]),
      pkw         = sum(pkw$anzahl[pkw$kraftstoffart != "darunter Plug-in"])
    )
  }

  expect_equal(summen("fz27_2019_07"), c(alle_kfz = 58059776L, pkw_aus_kfz = 47601286L, pkw = 47601286L))
  expect_equal(summen("fz27_2022_07"), c(alle_kfz = 60019030L, pkw_aus_kfz = 48692227L, pkw = 48692227L))
  expect_equal(summen("fz27_2026_10"), c(alle_kfz = 61746628L, pkw_aus_kfz = 49703498L, pkw = 49703498L))
})

test_that("Eine leere Spalte links verschiebt die Emissionsklassen nicht", {
  # so im Juli 2019
  raw <- suppressMessages(readxl::read_excel(
    kba_datei("fz27_2019_07"), sheet = "FZ 27.5", col_names = FALSE, col_types = "text"
  ))

  expect_equal(
    davR:::.kba_parse_pkw_emissionen(tibble::add_column(raw, leer = NA_character_, .before = 1)),
    davR:::.kba_parse_pkw_emissionen(raw)
  )
})
