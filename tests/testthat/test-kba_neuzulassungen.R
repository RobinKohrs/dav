# Auszüge aus drei Tabellen FZ 28: je Blatt der Kopf und einige Zeilen, Zellen wie in der Excel-Datei
# © Kraftfahrt-Bundesamt, Flensburg, Datenlizenz Deutschland - Namensnennung - Version 2.0
# https://www.govdata.de/dl-de/by-2-0
fz28_datei <- function(monat, name = paste0("fz28_", monat, ".xlsx"), env = parent.frame()) {
  skip_if_not_installed("openxlsx")

  zellen <- utils::read.csv(
    test_path("fixtures", paste0("kba_fz28_", monat, ".csv")),
    colClasses = "character", na.strings = "", encoding = "UTF-8"
  )
  datei <- file.path(withr::local_tempdir(.local_envir = env), name)
  openxlsx::write.xlsx(split(zellen[-1], zellen$blatt), datei, colNames = FALSE)
  datei
}

lies <- function(type, monat, ...) {
  kba_neuzulassungen(type, file = fz28_datei(monat), verbose = FALSE, ...)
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
