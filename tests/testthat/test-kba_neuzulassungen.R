lies <- function(type, monat, ...) {
  kba_neuzulassungen(type, file = kba_datei(paste0("fz28_", monat)), verbose = FALSE, ...)
}


test_that("Gas und Wasserstoff 2021, 2022 und 2026 wie in der Excel-Datei", {
  # erste Zeile von FZ 28.2: "Jahr 2021 insgesamt" usw.
  jahr <- function(monat) lies("pkw_monate", monat, zeitraum = "jahr_bisher")[1, ]

  expect_equal(jahr("2021_03")$gas_n, 2507L)
  expect_equal(jahr("2022_12")$gas_n, 16852L)
  expect_equal(jahr("2026_11")$gas_n, 14884L)

  # "-" heißt keine
  expect_equal(jahr("2021_03")$wasserstoff_n, 0L)
  expect_equal(jahr("2022_12")$wasserstoff_n, 0L)
  expect_equal(jahr("2026_11")$wasserstoff_n, 0L)

  # FZ 28.1 zählt alle Kraftfahrzeuge, "Januar - November 2026"
  kfz <- lies("kfz_fahrzeugarten", "2026_11", zeitraum = "jahr_bisher")
  gesamt <- kfz[kfz$insgesamt_n == 3294677L, ]
  expect_equal(gesamt$gas_n, 16382L)
  expect_equal(gesamt$wasserstoff_n, 12L)
})

test_that("Elektro, Hybrid, Gas und Wasserstoff ergeben alle alternativen Antriebe", {
  for (monat in c("2021_03", "2022_12", "2026_11")) {
    for (type in c("kfz_fahrzeugarten", "pkw_monate")) {
      x <- lies(type, monat, zeitraum = "alle")
      expect_equal(x$elektro_gesamt_n + x$hybrid_ohne_phev_n + x$gas_n + x$wasserstoff_n, x$alternativ_n)
      expect_equal(x$bev_n + x$brennstoffzelle_n + x$phev_n, x$elektro_gesamt_n)
    }
  }
})

test_that("Fehlt eine Spalte im Blatt, bleiben ihre Werte leer", {
  # so im April 2023 auf dem Blatt nach Marken
  raw <- tibble::tibble(
    a = c("Marke", "VW"), b = c("Anzahl\r\ninsgesamt", "50512"), c = c("Gas\r\ninsgesamt", "17")
  )

  expect_equal(davR:::.kba_fz28_spalte(raw, raw[2, ], "Gas insgesamt"), 17L)
  expect_equal(davR:::.kba_fz28_spalte(raw, raw[2, ], "Wasserstoff"), NA_integer_)
})

test_that("Monatswerte und Jahreswerte aller Fahrzeugarten bleiben getrennt", {
  monat <- lies("kfz_fahrzeugarten", "2026_11")
  jahr <- lies("kfz_fahrzeugarten", "2026_11", zeitraum = "jahr_bisher")

  arten <- c(
    "Kraftr\u00e4der", "Personenkraftwagen", "Kraftomnibusse", "Lastkraftwagen",
    "Zugmaschinen insgesamt", "darunter Sattelzugmaschinen", "Sonstige Kfz"
  )
  expect_equal(monat$fahrzeugart, c("November 2026", arten))
  expect_equal(jahr$fahrzeugart, c("Januar - November 2026", arten))

  zugmaschinen <- function(x) x$insgesamt_n[x$fahrzeugart == "Zugmaschinen insgesamt"]
  expect_equal(zugmaschinen(monat), 5735L)
  expect_equal(zugmaschinen(jahr), 70928L)

  # die Summenzeilen sind als solche zu erkennen
  expect_equal(monat$entity_ebene, c("berichtsmonat", rep("sonstige", 7)))
  expect_equal(jahr$entity_ebene, c("jahr_gesamt", rep("sonstige", 7)))
})

test_that("Monate in FZ 28.2 tragen ihr Jahr", {
  monate <- lies("pkw_monate", "2026_11")

  expect_equal(nrow(monate), 13)
  expect_equal(monate$insgesamt_n[monate$monat == "November" & monate$jahr == 2026], 261709L)
  expect_equal(monate$insgesamt_n[monate$monat == "November" & monate$jahr == 2025], 250671L)

  jahre <- lies("pkw_monate", "2026_11", zeitraum = "jahr_bisher")
  expect_equal(jahre$jahr, c(2026L, 2025L))
  expect_equal(jahre$insgesamt_n[1], sum(monate$insgesamt_n[monate$jahr == 2026]))
})

test_that("Januartabellen haben keinen Jahresblock und halten einen Ordner nicht auf", {
  # "Januar -            2026" steht da, die Zeilen darunter sind leer
  zeilen <- c("November 2026" = "Januar 2026", "Januar - November 2026" = "Januar -            2026")
  raw <- suppressMessages(readxl::read_excel(
    kba_datei("fz28_2026_11"), sheet = "FZ 28.1", col_names = FALSE, col_types = "text"
  ))
  jahresblock <- seq(which(raw[[1]] == "Januar - November 2026"), nrow(raw))
  raw[jahresblock, -1] <- NA
  raw[[1]] <- dplyr::coalesce(unname(zeilen[raw[[1]]]), raw[[1]])

  leer <- davR:::.kba_parse_fz28_kfz_fahrzeugarten(raw, as.Date("2026-01-01"), "jahr_bisher")
  monat <- davR:::.kba_parse_fz28_kfz_fahrzeugarten(raw, as.Date("2026-01-01"), "monat")
  expect_equal(nrow(leer), 0)
  expect_equal(names(leer), names(monat))
  expect_equal(nrow(monat), 8)
})

test_that("Marken und Halter kommen vor und nach 2024 vom richtigen Blatt", {
  # bis 2023 stand alles nach FZ 28.2 eine Nummer weiter hinten
  vw <- function(monat) {
    x <- lies("pkw_marken", monat)
    x[x$marke == "VW", ]
  }
  expect_equal(vw("2021_03")$insgesamt_n, 56550L)
  expect_equal(vw("2022_12")$insgesamt_n, 50512L)
  expect_equal(vw("2026_11")$insgesamt_n, 49336L)
  expect_equal(vw("2026_11")$bev_n, 12871L)

  privat <- function(monat) {
    x <- lies("pkw_halter", monat)
    x[grepl("^Private", x$haltergruppe), ]
  }
  expect_equal(privat("2021_03")$insgesamt_n, 100904L)
  expect_equal(privat("2022_12")$insgesamt_n, 109253L)
  expect_equal(privat("2026_11")$insgesamt_n, 105956L)
})

test_that("pkw_marken_jahr liefert alle Marken für beide Jahre", {
  x <- lies("pkw_marken_jahr", "2026_11")

  marken <- c("AUDI", "TESLA", "VW", "ZEEKR", "SONSTIGE", "INSGESAMT")
  expect_equal(x$marke, rep(marken, 2))
  expect_equal(x$jahr, rep(c(2026L, 2025L), each = 6))
  expect_equal(unique(x$zeitraum), "jahr_bisher")

  vw <- x[x$marke == "VW", ]
  expect_equal(vw$insgesamt_n, c(492111L, 516756L))
  expect_equal(vw$alternativ_n, c(259842L, 196062L))
  expect_equal(vw$elektro_gesamt_n, c(151417L, 142133L))
  expect_equal(vw$bev_n, c(100778L, 94599L))

  # "-" im Vorjahr: noch keine zugelassen
  expect_equal(x$insgesamt_n[x$marke == "ZEEKR"], c(617L, 0L))

  # auch von FZ 28.6 aus der Zeit davor
  alt <- lies("pkw_marken_jahr", "2021_03")
  expect_equal(alt$jahr[alt$marke == "VW"], c(2021L, 2020L))
  expect_equal(alt$bev_n[alt$marke == "VW"], c(16220L, 6321L))
})

test_that("Die Summenzeile der Marken heißt in jeder Tabelle INSGESAMT", {
  # in der Excel-Datei auch "Insgesamt" und einmal "Insgeamt"
  for (monat in c("2021_03", "2022_12", "2026_11")) {
    for (type in c("pkw_marken", "pkw_marken_jahr")) {
      x <- lies(type, monat)
      expect_equal(unique(x$marke[grepl("^insge", x$marke, ignore.case = TRUE)]), "INSGESAMT")
    }
  }
  expect_equal(davR:::.kba_fz28_marke(c("Insgeamt", "VW", NA)), c("INSGESAMT", "VW", NA))
})

test_that("Eine Marke mit X statt einer Zahl bleibt in der Jahrestabelle", {
  # so MG Roewe im Dezember 2021
  raw <- suppressMessages(readxl::read_excel(
    kba_datei("fz28_2026_11"), sheet = "FZ 28.5", col_names = FALSE, col_types = "text"
  ))
  raw[which(raw[[1]] == "TESLA"), 2:8] <- "X"

  x <- davR:::.kba_parse_fz28_pkw_marken_jahr(raw, as.Date("2026-11-01"))
  tesla <- x[x$marke == "TESLA", ]
  expect_equal(tesla$jahr, c(2026L, 2025L))
  expect_equal(tesla$insgesamt_n, c(NA, 17358L))
  expect_equal(tesla$bev_n, c(NA, 17358L))
})

test_that("Anteile bei Marken und Haltern beziehen sich auf alle Pkw des Antriebs", {
  x <- lies("pkw_marken_jahr", "2026_11")
  gesamt <- x[x$marke == "INSGESAMT", ]
  vw <- x[x$marke == "VW", ]
  expect_equal(vw$anteil_an_alternativ_pct, round(100 * vw$alternativ_n / gesamt$alternativ_n, 1))
  expect_equal(vw$anteil_an_elektro_gesamt_pct, round(100 * vw$elektro_gesamt_n / gesamt$elektro_gesamt_n, 1))
  expect_equal(vw$anteil_an_bev_pct, round(100 * vw$bev_n / gesamt$bev_n, 1))

  halter <- lies("pkw_halter", "2026_11")
  expect_equal(halter$anteil_an_alternativ_pct, round(100 * halter$alternativ_n / halter$alternativ_n[1], 1))
})

test_that("Ohne Werte für den Zeitraum nennt die Meldung Blatt und Zeitraum", {
  # FZ 28.4 zeigt nur den Berichtsmonat
  expect_error(
    lies("pkw_marken", "2026_11", zeitraum = "jahr_bisher"),
    '"FZ 28.4" hat keine Werte'
  )
})

test_that("Der Berichtsmonat steht notfalls im Titel", {
  # beim direkten Laden heißt die Datei nicht fz28_JJJJ_MM.xlsx
  ohne_monat <- kba_datei("fz28_2021_03", name = "tabelle.xlsx")
  for (type in c("pkw_monate", "pkw_marken", "pkw_marken_jahr")) {
    x <- kba_neuzulassungen(type, file = ohne_monat, verbose = FALSE)
    expect_equal(unique(x$berichtsmonat), as.Date("2021-03-01"))
  }
})

test_that("Ein Ordner mit alten und neuen Tabellen ergibt eine Reihe", {
  ordner <- withr::local_tempdir()
  file.copy(c(kba_datei("fz28_2022_12"), kba_datei("fz28_2026_11")), ordner)
  # eine kaputte Datei wird übersprungen
  writeLines("kein Excel", file.path(ordner, "fz28_2026_12.xlsx"))

  x <- kba_neuzulassungen("pkw_marken_jahr", dir = ordner, verbose = FALSE)
  vw <- x[x$marke == "VW", ]
  expect_equal(vw$jahr, c(2022L, 2021L, 2026L, 2025L))
  expect_equal(vw$insgesamt_n, c(480967L, 489962L, 492111L, 516756L))
})
