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

test_that("Kraftstoffe nach Bundesland stimmen in alten und neuen Tabellen", {
  # im Juli 2019 heißen die Zeilen "Gas", "Elektro" und "darunter Plug-In"
  pkw <- function(tabelle) {
    x <- kba_bestand("bundesland_kraftstoff", file = kba_datei(tabelle), verbose = FALSE)
    x <- x[x$bundesland == "Baden-Württemberg" & x$fahrzeugart == "Personenkraftwagen", ]
    stats::setNames(x$anzahl, x$kraftstoffart)
  }

  expect_equal(pkw("fz27_2019_07"), c(
    "Benzin" = 4360833L, "Diesel" = 2216925L, "Elektro (BEV)" = 20633L,
    "Gas insgesamt" = 45469L, "Hybrid insgesamt" = 66444L, "Sonstige" = 1317L,
    "darunter Plug-in" = 14998L
  ))
  expect_equal(pkw("fz27_2026_10"), c(
    "Benzin" = 4021986L, "Diesel" = 1839960L, "Elektro (BEV)" = 395971L,
    "Gas insgesamt" = 37125L, "Hybrid insgesamt" = 719752L, "Sonstige" = 1217L,
    "darunter Plug-in" = 199272L
  ))
})

test_that("Zeitreihen nach Bundesland reichen vor Juli 2021 zurück", {
  ordner <- withr::local_tempdir()
  file.copy(c(kba_datei("fz27_2019_07"), kba_datei("fz27_2026_10")), ordner)

  bev <- kba_bev_bestand("bundesland", dir = ordner, verbose = FALSE)
  bev <- bev[bev$geo_name == "Deutschland", ]
  expect_equal(bev$stichtag, as.Date(c("2019-07-01", "2026-10-01")))
  expect_equal(bev$bev_bestand, c(110295L, 2563934L))

  gas <- kba_zeitreihe("bundesland", "gas", dir = ordner, verbose = FALSE)
  expect_equal(gas$bestand[gas$geo_name == "Deutschland"], c(466609L, 342626L))

  mix <- kba_antriebsmix(bundesland = "Deutschland", dir = ordner, verbose = FALSE)
  expect_equal(mix$anzahl[mix$kraftstoffart == "darunter Plug-in"], c(79592L, 1272412L))
})

test_that("Fahrzeugalter steht je Altersklasse und Kraftstoffart", {
  pkw <- function(tabelle, klasse) {
    x <- kba_bestand("kfz_alter", file = kba_datei(tabelle), verbose = FALSE)
    x <- x[x$altersklasse == klasse & x$fahrzeugart == "Personenkraftwagen", ]
    stats::setNames(x$anzahl, x$kraftstoffart)
  }

  expect_equal(pkw("fz27_2019_07", "unter 5 Jahre"), c(
    "Benzin" = 9042719L, "Diesel" = 5817047L, "Elektro (BEV)" = 98047L,
    "Gas insgesamt" = 59754L, "Hybrid insgesamt" = 345943L, "Sonstige" = 684L,
    "darunter Plug-in" = 76671L
  ))
  expect_equal(pkw("fz27_2026_10", "unter 5 Jahre"), c(
    "Benzin" = 3916076L, "Diesel" = 1901370L, "Elektro (BEV)" = 2196918L,
    "Gas insgesamt" = 74024L, "Hybrid insgesamt" = 3884679L, "Sonstige" = 1437L,
    "darunter Plug-in" = 994014L
  ))
  # direkt unter dieser Klasse stehen die Summen über alle Alter
  expect_equal(pkw("fz27_2026_10", "30 Jahre und mehr"), c(
    "Benzin" = 1437006L, "Diesel" = 189045L, "Elektro (BEV)" = 750L,
    "Gas insgesamt" = 12277L, "Hybrid insgesamt" = 92L, "Sonstige" = 475L,
    "darunter Plug-in" = 4L
  ))
})

test_that("Die Altersklassen ergeben zusammen den Bestand", {
  bestand <- function(tabelle) {
    x <- kba_bestand("kfz_alter", file = kba_datei(tabelle), verbose = FALSE)
    x <- x[x$kraftstoffart != "darunter Plug-in", ]
    c(
      pkw = sum(x$anzahl[x$fahrzeugart == "Personenkraftwagen"]),
      kfz = sum(x$anzahl[x$fahrzeugart == "Kraftfahrzeuge insgesamt"])
    )
  }

  # Fahrzeuge ohne plausibles Alter stehen nur in "Insgesamt"
  expect_equal(bestand("fz27_2019_07"), c(pkw = 47601286L - 21L, kfz = 58059776L - 57L))
  expect_equal(bestand("fz27_2026_10"), c(pkw = 49703498L, kfz = 61746628L - 1L))
})

test_that("Eine leere Zeile und Spalte davor verschieben das Fahrzeugalter nicht", {
  # so im Januar 2020
  raw <- suppressMessages(readxl::read_excel(
    kba_datei("fz27_2019_07"), sheet = "FZ 27.8", col_names = FALSE, col_types = "text"
  ))
  versetzt <- raw |>
    tibble::add_row(.before = 1) |>
    tibble::add_column(leer = NA_character_, .before = 1)

  expect_equal(davR:::.kba_parse_kfz_alter(versetzt), davR:::.kba_parse_kfz_alter(raw))
})
