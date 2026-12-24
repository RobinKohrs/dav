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
