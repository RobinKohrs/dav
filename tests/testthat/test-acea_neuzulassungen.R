# Auszug aus der ACEA-Pressemitteilung Oktober 2026, Text wie pdftools::pdf_text():
# Seite 3 (Oktober) und Seite 4 (Jänner bis Oktober), je neun Länder und Summen
acea_seiten <- function() {
  dateien <- test_path("fixtures", paste0("acea_oktober_2026_seite", 3:4, ".txt"))
  vapply(dateien, function(d) paste(readLines(d, encoding = "UTF-8"), collapse = "\n"), character(1))
}

eine_zahl <- function(tabelle, land, zeitraum, jahr, antrieb) {
  tabelle$anzahl[tabelle$land == land & tabelle$zeitraum == zeitraum &
    tabelle$jahr == jahr & tabelle$antrieb == antrieb]
}


test_that("EU Jänner bis Oktober 2026 wie in der Pressemitteilung", {
  okt <- davR:::.acea_lesen(acea_seiten())

  bev <- eine_zahl(okt, "EUROPEAN UNION", "jahr_bisher", 2026, "BEV")
  gesamt <- eine_zahl(okt, "EUROPEAN UNION", "jahr_bisher", 2026, "Insgesamt")

  expect_equal(bev, 2211071L)
  expect_equal(gesamt, 9455704L)
  expect_equal(round(100 * bev / gesamt, 1), 23.4)
})

test_that("Monat, Berichtsjahr und Vorjahr kommen aus dem Tabellenkopf", {
  okt <- davR:::.acea_lesen(acea_seiten(), quelle = "beispiel.pdf")

  expect_equal(unique(okt$monat), 10L)
  expect_setequal(okt$jahr, c(2026L, 2025L))
  expect_setequal(okt$zeitraum, c("monat", "jahr_bisher"))
  expect_equal(unique(okt$quelle), "beispiel.pdf")

  expect_equal(eine_zahl(okt, "Austria", "monat", 2026, "BEV"), 8434L)
  expect_equal(eine_zahl(okt, "Austria", "monat", 2025, "BEV"), 5165L)
  expect_equal(eine_zahl(okt, "Austria", "jahr_bisher", 2026, "Insgesamt"), 265282L)
})

test_that("jedes Land hat sieben Antriebe in zwei Jahren und zwei Zeiträumen", {
  okt <- davR:::.acea_lesen(acea_seiten())

  expect_equal(nrow(okt), 9 * 7 * 2 * 2)
  expect_equal(as.vector(table(okt$land)), rep(28L, 9))
  expect_setequal(okt$antrieb, c("BEV", "PHEV", "HEV", "Sonstige", "Benzin", "Diesel", "Insgesamt"))
})

test_that("Strich wird NA, leere und vorzeichenlose Veränderungen verschieben nichts", {
  okt <- davR:::.acea_lesen(acea_seiten())

  # Lettland weist Hybride nicht aus
  expect_true(is.na(eine_zahl(okt, "Latvia", "monat", 2026, "HEV")))
  expect_equal(eine_zahl(okt, "Latvia", "monat", 2026, "Sonstige"), 79L)

  # Bulgarien: 0 und 0, Veränderung leer
  expect_equal(eine_zahl(okt, "Bulgaria", "monat", 2026, "Sonstige"), 0L)
  expect_equal(eine_zahl(okt, "Bulgaria", "monat", 2026, "Benzin"), 3496L)

  # Schweden: Veränderung "3.4" ohne Vorzeichen
  expect_equal(eine_zahl(okt, "Sweden", "monat", 2025, "Sonstige"), 29L)
  expect_equal(eine_zahl(okt, "Sweden", "monat", 2026, "Benzin"), 4037L)

  # Zahlen nur durch ein Leerzeichen getrennt
  expect_equal(eine_zahl(okt, "EU + EFTA + UK", "jahr_bisher", 2025, "Insgesamt"), 11019441L)
})

test_that("leere Zelle und ######## werden NA, die Zahlen daneben bleiben in ihrer Spalte", {
  seite <- acea_seiten()[1]
  # wie Rumänien im Februar 2025 (PHEV leer) und November 2023 (######## statt Zahl)
  phev <- "3,420      2,695      +26.9"
  seite <- sub(phev, strrep(" ", nchar(phev)), seite, fixed = TRUE)
  seite <- sub("1,896       2,702", "1,896       #####", seite, fixed = TRUE)
  okt <- davR:::.acea_lesen(seite)

  expect_true(is.na(eine_zahl(okt, "Austria", "monat", 2026, "PHEV")))
  expect_true(is.na(eine_zahl(okt, "Austria", "monat", 2025, "Diesel")))
  expect_equal(eine_zahl(okt, "Austria", "monat", 2026, "HEV"), 6380L)
  expect_equal(eine_zahl(okt, "Austria", "monat", 2026, "Diesel"), 1896L)
  expect_equal(eine_zahl(okt, "Austria", "monat", 2025, "Insgesamt"), 24479L)
})

test_that("Länder und Summen bekommen Gruppe und Ebene", {
  okt <- davR:::.acea_lesen(acea_seiten())
  laender <- unique(okt[c("land", "gruppe", "ebene")])

  erwartet <- data.frame(
    land   = c("Austria", "Bulgaria", "Latvia", "Sweden", "EUROPEAN UNION",
               "Norway", "EFTA", "United Kingdom", "EU + EFTA + UK"),
    gruppe = c("EU", "EU", "EU", "EU", "EU", "EFTA", "EFTA", "UK", "EU + EFTA + UK"),
    ebene  = c("land", "land", "land", "land", "summe", "land", "summe", "land", "summe")
  )
  expect_equal(as.data.frame(laender), erwartet)
})
