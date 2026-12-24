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
