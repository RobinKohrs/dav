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
