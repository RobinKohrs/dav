# nur gebündelte Historik, ohne Netz
test_that("Bundesland und Kraftstoffart filtern", {
  out <- statistik_neuzulassungen_zeitreihe(
    bundesland = "Wien",
    kraftstoffart = "Elektro",
    include_current_year = FALSE,
    verbose = FALSE
  )

  expect_gt(nrow(out), 0)
  expect_equal(unique(out$bundesland), "Wien")
  expect_equal(unique(out$kraftstoffart), "Elektro")
})

test_that("mehrere Bundesländer bleiben alle drin", {
  out <- statistik_pkw_neuzulassungen_zeitreihe(
    bundesland = c("Wien", "Österreich"),
    include_current_year = FALSE,
    verbose = FALSE
  )

  expect_setequal(unique(out$bundesland), c("Wien", "Österreich"))
})

# Seite und Tabelle liegen lokal, ohne Netz
test_that("Jahr kommt aus dem Titel der Tabelle, nicht vom heutigen Datum", {
  tabelle <- tempfile(fileext = ".ods")
  readODS::write_ods(
    data.frame(
      a = c(
        "Kfz-Neuzulassungen nach Bundesland und Kraftstoffart Jänner 2025",
        "Bundesland / Kraftfahrzeug", "Österreich", "Personenkraftwagen Klasse M1"
      ),
      b = c(NA, "Elektro", "12", "10")
    ),
    tabelle, sheet = "Jänner", col_names = FALSE
  )
  seite <- tempfile(fileext = ".html")
  writeLines('<a href="/fileadmin/pages/77/DE3_Test.ods">', seite)

  local_mocked_bindings(
    GET = function(url, ziel, ...) {
      file.copy(tabelle, ziel$output$path, overwrite = TRUE)
      structure(list(status_code = 200L), class = "response")
    },
    .package = "httr"
  )

  out <- statistik_neuzulassungen_zeitreihe(page_url = seite, verbose = FALSE)

  # 2025 aus der Tabelle ersetzt 2025 aus der Historik, davor bleibt alles
  expect_equal(max(out$year), 2025)
  expect_equal(out$anzahl[out$year == 2025], 10)
  expect_equal(sort(unique(out$year)), 2006:2025)
})
