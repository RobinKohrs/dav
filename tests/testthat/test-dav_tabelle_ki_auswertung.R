# KI-Auswertungen: Claude beschreibt group_by() und summarise(), R rechnet in der Sandbox.
# Das echte Claude wird nie gefragt, ein kleines Shell-Skript spielt es nach.

sw <- as.data.frame(dplyr::starwars[, c("name", "species", "sex", "height", "mass")])

eintrag <- function(name, expr) list(name = name, expr = expr)
antwort <- function(gruppen = list(), werte = list(), sortieren = "", hoechstens = 0) {
  list(gruppen = gruppen, werte = werte, sortieren = sortieren, hoechstens = hoechstens)
}
lesen <- function(a, daten = sw) davR:::dav_tabelle_ki_auswertung_lesen(a, names(daten))
rechnen <- function(a, daten = sw, zeilen = NULL, ...) {
  davR:::dav_tabelle_ki_zusammenfassen(lesen(a, daten), daten, zeilen, ...)
}


# Antwort prüfen ----

test_that("Ohne gruppen und werte ist es keine Auswertung, unvollständige werden abgelehnt", {
  expect_null(lesen(antwort()))
  expect_error(lesen(antwort(gruppen = list(eintrag("art", "species")))), "mindestens einen Eintrag in werte")
  zu_viele <- lapply(1:11, function(i) eintrag(paste0("w", i), "n()"))
  expect_error(lesen(antwort(werte = zu_viele)), "höchstens 5 Gruppen und 10 Werte")
  expect_error(lesen(antwort(werte = list(eintrag("", "n()")))), "Namen mit 1 bis 40 Zeichen")
  expect_error(lesen(antwort(werte = list(eintrag(strrep("a", 41), "n()")))), "Namen mit 1 bis 40 Zeichen")
  expect_error(lesen(antwort(werte = list(eintrag("anzahl", "")))), "hat keinen Ausdruck")
  expect_error(
    lesen(antwort(gruppen = list(eintrag("x", "species")), werte = list(eintrag("x", "n()")))),
    "müssen verschieden sein"
  )
  expect_error(lesen(antwort(werte = list(eintrag("anzahl", "n()")), sortieren = "-menge")), "kein Name aus gruppen oder werte")
  expect_error(lesen(antwort(werte = list(eintrag("anzahl", "n()")), hoechstens = -1)), "ganze Zahl ab 0")
  expect_error(lesen(antwort(werte = list(eintrag("anzahl", "n()")), hoechstens = 2.5)), "ganze Zahl ab 0")
  expect_error(lesen(antwort(werte = list(eintrag("a", "n(); n()")))), "genau ein Ausdruck")
})

test_that("Ausdrücke in gruppen und werte laufen durch dieselbe Prüfung wie Filter", {
  boese <- c('system("ls")', 'Sys.getenv("HOME")', ".env$x", 'get("mass")', 'eval(quote(mass))',
             "(function(x) x)(mass)", "gibtsnicht")
  for (text in boese) {
    expect_error(lesen(antwort(werte = list(eintrag("w", text)))), "^w in werte: ")
    expect_error(lesen(antwort(gruppen = list(eintrag("g", text)), werte = list(eintrag("n", "n()")))), "^g in gruppen: ")
  }
  geprueft <- lesen(antwort(gruppen = list(eintrag("art", "species")), werte = list(eintrag("anzahl", "n()")), sortieren = "-anzahl", hoechstens = 3))
  expect_identical(geprueft$gruppen[[1]]$ausdruck, quote(species))
  expect_identical(geprueft$sortieren, "-anzahl")
  expect_identical(geprueft$hoechstens, 3L)
})


# Rechnen ----

test_that("Zählen und Mittelwert je Gruppe wie in dplyr, mit NA-Gruppe, Sortierung und Begrenzung", {
  a <- antwort(
    gruppen = list(eintrag("art", "species")),
    werte = list(eintrag("anzahl", "n()"), eintrag("groesse", "mean(height, na.rm = TRUE)")),
    sortieren = "-anzahl", hoechstens = 5
  )
  r <- rechnen(a)
  soll <- sw |>
    dplyr::group_by(art = species) |>
    dplyr::summarise(anzahl = dplyr::n(), groesse = mean(height, na.rm = TRUE), .groups = "drop") |>
    dplyr::arrange(dplyr::desc(anzahl)) |>
    dplyr::slice_head(n = 5)
  expect_equal(r$tabelle, soll)
  expect_identical(r$n_gruppen, dplyr::n_distinct(sw$species))
  expect_identical(r$n_zeilen, nrow(sw))
  # Die NA-Gruppe fällt nicht weg
  alle <- rechnen(antwort(gruppen = list(eintrag("art", "species")), werte = list(eintrag("anzahl", "n()"))))
  expect_true(anyNA(alle$tabelle$art))
  expect_identical(sum(alle$tabelle$anzahl), nrow(sw))
})

test_that("Auswertung über gefilterte Zeilen, ohne Gruppen eine Zeile", {
  zeilen <- which(sw$mass > 50)
  r <- rechnen(antwort(werte = list(eintrag("anzahl", "n()"), eintrag("anteil_mann", "round(mean(sex == \"male\", na.rm = TRUE) * 100, 1)"))),
               zeilen = zeilen)
  expect_identical(nrow(r$tabelle), 1L)
  expect_identical(r$tabelle$anzahl, length(zeilen))
  expect_equal(r$tabelle$anteil_mann, round(mean(sw$sex[zeilen] == "male", na.rm = TRUE) * 100, 1))
  expect_identical(r$n_gruppen, 1L)
})

test_that("Berechnete Gruppen wie year(datum), aufsteigend sortiert", {
  d <- data.frame(datum = as.Date(c("2023-05-01", "2024-01-02", "2024-07-09", "2023-12-31", NA)), wert = c(1, 2, 3, 4, 5))
  r <- rechnen(antwort(gruppen = list(eintrag("jahr", "year(datum)")), werte = list(eintrag("summe", "sum(wert)")), sortieren = "jahr"), d)
  expect_identical(r$tabelle$jahr, c(2023, 2024, NA))
  expect_identical(r$tabelle$summe, c(5, 5, 5))
})

test_that("Ein Wert, der die Gruppe nicht zusammenfasst, gibt einen verständlichen Fehler", {
  a <- antwort(gruppen = list(eintrag("art", "species")), werte = list(eintrag("h", "height")))
  expect_error(rechnen(a), "h ergibt je Gruppe mehr als einen Wert")
  # ohne ℹ-Zeilen und ohne dplyrs Aufrufkette
  fehler <- tryCatch(rechnen(a), error = conditionMessage)
  expect_false(grepl("ℹ|summarise|In argument", fehler))
})

test_that("Warnungen werden gesammelt, Inf geht als Text an den Browser", {
  d <- data.frame(g = c("a", "a", "b"), x = c(1, 2, NA))
  r <- rechnen(antwort(gruppen = list(eintrag("g", "g")), werte = list(eintrag("hoechster", "max(x, na.rm = TRUE)"))), d)
  expect_identical(r$tabelle$hoechster, c(2, -Inf))
  expect_length(r$warnungen, 1)
  expect_match(r$warnungen, "max")
  spalten <- davR:::dav_tabelle_ki_ergebnis_spalten(r$tabelle, "g")
  json <- as.character(jsonlite::toJSON(spalten, auto_unbox = TRUE, na = "null", null = "null", digits = NA))
  expect_identical(json, '[{"name":"g","typ":"text","gruppe":true,"werte":["a","b"]},{"name":"hoechster","typ":"zahl","gruppe":false,"werte":[2,"-Inf"]}]')
})

test_that("Ergebnisspalten: Typen, NA als null, höchstens 1000 Zeilen", {
  t <- tibble::tibble(
    g = c("a", NA), d = as.Date(c("2024-01-31", NA)), z = as.POSIXct(c("2024-01-31 08:30:00", NA), tz = "UTC"),
    l = c(TRUE, NA), x = c(1.25, NA), f = factor(c("u", NA))
  )
  spalten <- davR:::dav_tabelle_ki_ergebnis_spalten(t, c("g", "f"))
  expect_identical(vapply(spalten, `[[`, "", "typ"), c("text", "datum", "zeit", "logisch", "zahl", "text"))
  expect_identical(vapply(spalten, `[[`, NA, "gruppe"), c(TRUE, FALSE, FALSE, FALSE, FALSE, TRUE))
  json <- jsonlite::fromJSON(jsonlite::toJSON(spalten, auto_unbox = TRUE, na = "null", null = "null"), simplifyVector = FALSE)
  expect_identical(json[[2]]$werte, list("2024-01-31", NULL))
  expect_identical(json[[3]]$werte, list("2024-01-31 08:30:00", NULL))
  expect_identical(json[[4]]$werte, list("TRUE", NULL))
  expect_identical(json[[5]]$werte, list(1.25, NULL))
  gross <- data.frame(i = seq_len(1500))
  expect_length(davR:::dav_tabelle_ki_ergebnis_spalten(gross, character())[[1]]$werte, 1000)
})

test_that("Zeitgrenze gilt auch für Auswertungen und ist danach wieder aus", {
  lang <- data.frame(g = rep(c("a", "b"), 1e6), text = rep(strrep("xy", 50), 2e6))
  start <- proc.time()[["elapsed"]]
  expect_error(
    rechnen(antwort(gruppen = list(eintrag("g", "g")), werte = list(eintrag("t", "sum(grepl(\"(x|y)*z\", text))"))), lang, sekunden = 0.2),
    "länger als 0,2 Sekunden"
  )
  expect_lt(proc.time()[["elapsed"]] - start, 5)
  expect_null(davR:::.dav_tabelle_ki_lauf$frist)
  expect_identical(nrow(rechnen(antwort(werte = list(eintrag("n", "n()"))), lang)$tabelle), 1L)
})


# R-Code zum Kopieren ----

auswertung_code <- function(original, objekt, a, filter = NULL) {
  auf <- davR:::dav_tabelle_aufbereiten(original)
  geprueft <- davR:::dav_tabelle_ki_auswertung_lesen(a, names(auf$daten))
  gefiltert <- if (!is.null(filter)) davR:::dav_tabelle_ki_anwenden(filter, auf$daten)
  r <- davR:::dav_tabelle_ki_zusammenfassen(geprueft, auf$daten, gefiltert$zeilen)
  code <- davR:::dav_tabelle_ki_r_code(
    gefiltert$ausdruck, objekt, auf$zeilennamen, original = original, daten = auf$daten,
    namen_original = auf$namen_original, umgewandelt = auf$umgewandelt, auswertung = geprueft
  )
  # in einer Umgebung ohne dplyr auf dem Suchpfad
  ohne <- new.env(parent = baseenv())
  assign(objekt, original, envir = ohne)
  list(tabelle = r$tabelle, code = code, nochmal = eval(parse(text = code), envir = ohne))
}

test_that("R-Code der Auswertung läuft am Original und liefert dasselbe Ergebnis", {
  a <- antwort(
    gruppen = list(eintrag("art", "species"), eintrag("Geschlecht", "sex")),
    werte = list(eintrag("anzahl", "n()"), eintrag("mittlere masse", "round(mean(mass, na.rm = TRUE), 1)")),
    sortieren = "-anzahl", hoechstens = 4
  )
  r <- auswertung_code(dplyr::starwars, "starwars", a, filter = "height > 100")
  expect_match(r$code, "dplyr::filter(height > 100) |>", fixed = TRUE)
  expect_match(r$code, "dplyr::group_by(art = species, Geschlecht = sex) |>", fixed = TRUE)
  expect_match(r$code, "`mittlere masse` = round(mean(mass, na.rm = TRUE), 1)", fixed = TRUE)
  expect_match(r$code, "dplyr::slice_head(n = 4)", fixed = TRUE)
  expect_equal(r$nochmal, r$tabelle)
})

test_that("R-Code: Spalte mit Sonderzeichen, Gruppe gleich Spalte, ohne Filter, n() aus dplyr", {
  d <- data.frame(`Bundes land` = c("Wien", "Graz", "Wien"), wert = 1:3, check.names = FALSE)
  a <- antwort(gruppen = list(eintrag("Bundes land", "`Bundes land`")), werte = list(eintrag("anzahl", "n()"), eintrag("summe", "sum(wert)")))
  r <- auswertung_code(d, "d", a)
  expect_match(r$code, "dplyr::group_by(`Bundes land`) |>", fixed = TRUE)
  expect_match(r$code, "dplyr::n()", fixed = TRUE)
  expect_false(grepl("filter", r$code))
  expect_equal(as.data.frame(r$nochmal), as.data.frame(r$tabelle))
})

test_that("Auswertung als Text für die Anschlussfrage, auch wie der Server sie liest", {
  spec <- list(
    gruppen = list(list(name = "art", expr = "species")),
    werte = list(list(name = "anzahl", expr = "n()"), list(name = "groesse", expr = "mean(height, na.rm = TRUE)")),
    sortieren = "-anzahl", hoechstens = 3
  )
  text <- "gruppen: art = species · werte: anzahl = n(); groesse = mean(height, na.rm = TRUE) · sortieren: -anzahl · hoechstens: 3"
  expect_identical(davR:::dav_tabelle_ki_auswertung_text(spec), text)
  vom_server <- jsonlite::fromJSON(jsonlite::toJSON(spec, auto_unbox = TRUE), simplifyVector = TRUE)
  expect_s3_class(vom_server$werte, "data.frame")
  expect_identical(davR:::dav_tabelle_ki_auswertung_text(vom_server), text)
  ohne_gruppen <- jsonlite::fromJSON('{"gruppen": [], "werte": [{"name": "n", "expr": "n()"}], "sortieren": "", "hoechstens": 0}')
  expect_identical(davR:::dav_tabelle_ki_auswertung_text(ohne_gruppen), "werte: n = n()")
  expect_null(davR:::dav_tabelle_ki_auswertung_text(NULL))
  expect_null(davR:::dav_tabelle_ki_auswertung_text(list(werte = list())))
})


# Mit Claude-Attrappe ----

# Gibt die feste Antwort aus, merkt sich jeden Prompt
claude_antwort <- function(json, ordner = tempfile("claude_")) {
  dir.create(ordner)
  pfad <- file.path(ordner, "claude.sh")
  writeLines(c(
    "#!/bin/sh",
    sprintf("cat >> '%s'", file.path(ordner, "prompts.txt")),
    sprintf("echo '\n=== ENDE ===' >> '%s'", file.path(ordner, "prompts.txt")),
    "cat <<'JSON'",
    sprintf('{"structured_output": %s, "total_cost_usd": 0.01}', json),
    "JSON"
  ), pfad)
  Sys.chmod(pfad, "755")
  pfad
}
prompts <- function(claude) {
  text <- paste(readLines(file.path(dirname(claude), "prompts.txt"), warn = FALSE), collapse = "\n")
  strsplit(text, "\n=== ENDE ===", fixed = TRUE)[[1]]
}

tabelle_mit <- function(claude, daten = sw) {
  tab <- new.env(parent = emptyenv())
  tab$daten <- daten
  tab$original <- daten
  tab$objekt <- "sw"
  tab$titel <- "sw"
  tab$claude <- claude
  tab$modell <- "test"
  tab$beispielwerte <- TRUE
  tab$zeilennamen <- FALSE
  tab$ki_cache <- new.env(parent = emptyenv())
  tab
}

fertig <- function(versprechen, sekunden = 15) {
  ergebnis <- NULL
  da <- FALSE
  promises::then(versprechen, function(x) { ergebnis <<- x; da <<- TRUE }, function(e) { ergebnis <<- e; da <<- TRUE })
  ende <- Sys.time() + sekunden
  while (!da && Sys.time() < ende) later::run_now(0.05)
  ergebnis
}

test_that("Filter und Auswertung in einer Antwort: Zeilen, Ergebnis, Code, Meldungen, Zwischenspeicher", {
  skip_on_os("windows")
  claude <- claude_antwort('{"expr": "mass > 50", "gruppen": [{"name": "art", "expr": "species"}],
    "werte": [{"name": "anzahl", "expr": "n()"}], "sortieren": "-anzahl", "hoechstens": 2, "erklaerung": "Test"}')
  tab <- tabelle_mit(claude)
  meldungen <- character()
  e <- withCallingHandlers(fertig(davR:::dav_tabelle_ki_filtern(tab, "wie viele je art")), message = function(m) {
    meldungen <<- c(meldungen, conditionMessage(m))
    invokeRestart("muffleMessage")
  })
  expect_true(e$ok)
  expect_true(e$filter)
  expect_identical(as.integer(e$zeilen) + 1L, which(sw$mass > 50))
  expect_identical(e$n, sum(sw$mass > 50, na.rm = TRUE))
  expect_identical(e$auswertung$n_gruppen, dplyr::n_distinct(sw$species[which(sw$mass > 50)]))
  expect_identical(e$auswertung$n_ergebnis, 2L)
  expect_identical(e$auswertung$spalten[[1]]$werte, I(list("Human", "Droid")))
  expect_identical(e$auswertung$werte, list(list(name = "anzahl", expr = "n()")))
  expect_match(e$code, "dplyr::arrange(dplyr::desc(anzahl))", fixed = TRUE)
  expect_match(meldungen, "^KI-Filter mass > 50", all = FALSE)
  expect_match(meldungen, "^KI-Auswertung gruppen: art = species .*: 25 Gruppen aus 46 von 87 Zeilen, 2 gezeigt", all = FALSE)

  expect_message(nochmal <- fertig(davR:::dav_tabelle_ki_filtern(tab, "wie viele je art")), "aus dem Zwischenspeicher")
  expect_identical(nochmal, e)
  expect_length(prompts(claude), 1)
})

test_that("Auswertung ohne Filter zählt alle Zeilen; die aktuelle Auswertung steht im Prompt", {
  skip_on_os("windows")
  claude <- claude_antwort('{"expr": "", "gruppen": [], "werte": [{"name": "anzahl", "expr": "n()"}],
    "sortieren": "", "hoechstens": 0, "erklaerung": "Test"}')
  tab <- tabelle_mit(claude)
  e <- suppressMessages(fertig(davR:::dav_tabelle_ki_filtern(tab, "wie viele")))
  expect_false(e$filter)
  expect_null(e$zeilen)
  expect_identical(e$n, nrow(sw))
  expect_identical(e$auswertung$spalten[[1]]$werte, I(list(as.numeric(nrow(sw)))))
  expect_identical(e$expr, "")

  # Mit Auswertung als Kontext ist es eine andere Frage, also kein Treffer im Zwischenspeicher
  e2 <- suppressMessages(fertig(davR:::dav_tabelle_ki_filtern(tab, "wie viele", auswertung = "werte: anzahl = n()")))
  expect_true(e2$ok)
  p <- prompts(claude)
  expect_length(p, 2)
  expect_false(grepl("Aktuelle Auswertung", p[1]))
  expect_match(p[2], "Aktuelle Auswertung: werte: anzahl = n()", fixed = TRUE)
})

test_that("Fehler in der Auswertung: zweiter Versuch mit dem Fehler im Prompt, dann Fehlerkarte", {
  skip_on_os("windows")
  claude <- claude_antwort('{"expr": "", "gruppen": [{"name": "art", "expr": "species"}],
    "werte": [{"name": "h", "expr": "height"}], "sortieren": "", "hoechstens": 0, "erklaerung": "Test"}')
  tab <- tabelle_mit(claude)
  e <- fertig(davR:::dav_tabelle_ki_filtern(tab, "größen"))
  expect_false(e$ok)
  expect_match(e$fehler, "h ergibt je Gruppe mehr als einen Wert")
  expect_identical(e$expr, "gruppen: art = species · werte: h = height")
  p <- prompts(claude)
  expect_length(p, 2)
  expect_match(p[2], "Deine Antwort gruppen: art = species · werte: h = height ging nicht: Beim Auswerten: h ergibt", fixed = TRUE)
  expect_length(ls(tab$ki_cache), 0)
})

test_that("Keine Auswertung und kein Filter: nur die Erklärung kommt zurück", {
  skip_on_os("windows")
  claude <- claude_antwort('{"expr": "", "gruppen": [], "werte": [], "sortieren": "", "hoechstens": 0,
    "erklaerung": "Die Tabelle hat keine Spalte für Bundesländer."}')
  e <- fertig(davR:::dav_tabelle_ki_filtern(tabelle_mit(claude), "wie viele je bundesland"))
  expect_true(e$ok)
  expect_false(e$filter)
  expect_null(e$auswertung)
  expect_identical(e$erklaerung, "Die Tabelle hat keine Spalte für Bundesländer.")
})

test_that("Ältere Antworten ohne die neuen Felder bleiben reine Filter", {
  skip_on_os("windows")
  claude <- claude_antwort('{"expr": "height > 200", "erklaerung": "Test"}')
  e <- suppressMessages(fertig(davR:::dav_tabelle_ki_filtern(tabelle_mit(claude), "groß")))
  expect_true(e$filter)
  expect_null(e$auswertung)
  expect_identical(e$n, sum(sw$height > 200, na.rm = TRUE))
})

test_that("Prompt und Schema kennen Auswertungen", {
  schema <- jsonlite::fromJSON(davR:::dav_tabelle_ki_schema(), simplifyVector = FALSE)
  expect_setequal(unlist(schema$required), c("expr", "gruppen", "werte", "sortieren", "hoechstens", "erklaerung"))
  expect_identical(schema$properties$werte$items$required, list("name", "expr"))
  expect_false(schema$properties$werte$items$additionalProperties)
  system <- davR:::dav_tabelle_ki_system()
  expect_match(system, "n() für die Zahl der Zeilen", fixed = TRUE)
  expect_match(system, "aktuelle Auswertung", fixed = TRUE)
})


# Wertefilter ----

# So kommt er vom Browser (werteFuerR() in inst/dav_tabelle/daten.js), auch durch jsonlite wie im Server
wert <- function(spalte, werte = character(), ohne = FALSE, na = FALSE) list(spalte = spalte, ohne = ohne, werte = werte, na = na)
werte_lesen <- function(..., daten = sw, json = FALSE) {
  roh <- list(...)
  if (json) roh <- jsonlite::fromJSON(jsonlite::toJSON(list(werte = roh), auto_unbox = TRUE), simplifyVector = TRUE)$werte
  davR:::dav_tabelle_ki_werte_lesen(roh, daten)
}
# Dieselben Bedingungen in dplyr
mit_dplyr <- function(w, daten = sw) {
  daten$.zeile <- seq_len(nrow(daten))
  dplyr::filter(daten, !!!w$bedingungen)$.zeile
}

test_that("Wertefilter: Zeilen wie in der Tabelle und wie in dplyr, auch mit NA", {
  faelle <- list(
    list(wert("species", c("Human", "Droid")), which(sw$species %in% c("Human", "Droid"))),
    list(wert("species", na = TRUE), which(is.na(sw$species))),
    list(wert("species", "Human", na = TRUE), which(sw$species %in% "Human" | is.na(sw$species))),
    # ohne Human: NA bleibt, wie im Browser
    list(wert("species", "Human", ohne = TRUE), which(is.na(sw$species) | sw$species != "Human")),
    list(wert("species", "Human", ohne = TRUE, na = TRUE), which(!is.na(sw$species) & sw$species != "Human")),
    list(wert("species"), integer())
  )
  for (f in faelle) {
    for (json in c(FALSE, TRUE)) {
      w <- werte_lesen(f[[1]], json = json)
      expect_identical(w$zeilen, f[[2]])
      expect_identical(mit_dplyr(w), f[[2]])
    }
  }
  w <- werte_lesen(wert("species", "Human"), wert("sex", "male", ohne = TRUE), json = TRUE)
  expect_identical(w$zeilen, which(sw$species %in% "Human" & !sw$sex %in% "male"))
  expect_identical(w$text, 'species %in% "Human", !sex %in% "male"')
  expect_identical(w$kurz, w$text)
  expect_null(werte_lesen())
  expect_null(davR:::dav_tabelle_ki_werte_lesen(jsonlite::fromJSON('{"werte": []}')$werte, sw))
})

test_that("Wertefilter: Faktoren über ihre Stufen, Namen mit Leerzeichen, falsche Angaben", {
  d <- data.frame(`Bundes land` = c("Wien", NA, "Graz"), f = factor(c("a", "b", NA), levels = c("a", "b", "c")),
                  zahl = 1:3, check.names = FALSE)
  w <- werte_lesen(wert("Bundes land", "Wien", ohne = TRUE, na = TRUE), wert("f", c("a", "c"), na = TRUE), daten = d)
  # Graz in der dritten Zeile, dort ist f NA
  expect_identical(w$zeilen, 3L)
  expect_identical(w$text, '!`Bundes land` %in% c("Wien", NA), f %in% c("a", "c", NA)')
  expect_identical(werte_lesen(wert("f", "c"), daten = d)$zeilen, integer())
  expect_identical(mit_dplyr(werte_lesen(wert("Bundes land", "Wien", ohne = TRUE), daten = d), d), 2:3)

  expect_error(werte_lesen(wert("gibtsnicht", "x")), "Spalte, die es nicht gibt")
  expect_error(werte_lesen(wert("height", "1")), "„height“ ist keine Textspalte")
  expect_error(werte_lesen(wert("species", "Wookie")), "„Wookie“ gibt es in „species“ nicht")
  expect_error(werte_lesen(wert("species", NA_character_)), "nicht lesbar")
  expect_error(werte_lesen(wert("species", 3)), "nicht lesbar")
  expect_error(werte_lesen(wert("f", "d"), daten = d), "„d“ gibt es in „f“ nicht")
})

test_that("Wertefilter vor Claude: Claude filtert nur die Auswahl, Prompt, Code und Zwischenspeicher wissen davon", {
  skip_on_os("windows")
  claude <- claude_antwort('{"expr": "height > mean(height, na.rm = TRUE)", "gruppen": [{"name": "art", "expr": "species"}],
    "werte": [{"name": "anzahl", "expr": "n()"}], "sortieren": "-anzahl", "hoechstens": 0, "erklaerung": "Test"}')
  tab <- tabelle_mit(claude)
  w <- werte_lesen(wert("sex", "male"))
  basis <- which(sw$sex %in% "male")
  # mean() sieht nur die ausgewählten Zeilen
  soll <- basis[which(sw$height[basis] > mean(sw$height[basis], na.rm = TRUE))]

  meldungen <- character()
  e <- withCallingHandlers(fertig(davR:::dav_tabelle_ki_filtern(tab, "überdurchschnittlich groß", werte = w)), message = function(m) {
    meldungen <<- c(meldungen, conditionMessage(m))
    invokeRestart("muffleMessage")
  })
  expect_true(e$ok)
  expect_identical(as.integer(e$zeilen) + 1L, soll)
  expect_identical(e$n_basis, length(basis))
  expect_identical(e$werte, 'sex %in% "male"')
  expect_identical(e$auswertung$n_gruppen, dplyr::n_distinct(sw$species[soll]))
  expect_match(meldungen, sprintf("^Wertefilter sex %%in%% \"male\": %d von 87 Zeilen", length(basis)), all = FALSE)
  expect_match(prompts(claude)[1], sprintf('Wertefilter, schon angewendet .*es bleiben %d Zeilen\\): sex %%in%% "male"', length(basis)))

  # Der kopierte Code filtert erst die Auswahl, dann wie Claude
  expect_match(e$code, 'sw |>\n  dplyr::filter(sex %in% "male") |>\n  dplyr::filter(height > mean(height, na.rm = TRUE)) |>', fixed = TRUE)
  ohne <- new.env(parent = baseenv())
  assign("sw", sw, envir = ohne)
  nochmal <- eval(parse(text = e$code), envir = ohne)
  expect_identical(nochmal$anzahl[1], max(table(sw$species[soll])))
  expect_identical(sum(nochmal$anzahl), length(soll))

  # Anderer Wertefilter, andere Frage; derselbe kommt aus dem Zwischenspeicher
  suppressMessages(fertig(davR:::dav_tabelle_ki_filtern(tab, "überdurchschnittlich groß", werte = werte_lesen(wert("sex", "female")))))
  expect_length(prompts(claude), 2)
  expect_message(fertig(davR:::dav_tabelle_ki_filtern(tab, "überdurchschnittlich groß", werte = w)), "aus dem Zwischenspeicher")
  expect_length(prompts(claude), 2)
})

test_that("Langer Wertefilter: kurze Fassung im Prompt, Zwischenspeicher über einen Hash", {
  skip_on_os("windows")
  d <- data.frame(id = sprintf("wert_%05d", 1:3000), x = 1:3000)
  claude <- claude_antwort('{"expr": "x > 10", "gruppen": [], "werte": [], "sortieren": "", "hoechstens": 0, "erklaerung": "Test"}')
  tab <- tabelle_mit(claude, d)
  w <- werte_lesen(wert("id", d$id[1:2000]), daten = d)
  expect_gt(nchar(w$text), 10000)
  expect_identical(w$kurz, "id nur 2000 Werte (zu viele zum Aufzählen)")
  e <- suppressMessages(fertig(davR:::dav_tabelle_ki_filtern(tab, "groß", werte = w)))
  expect_true(e$ok)
  expect_identical(e$n, 1990L)
  expect_match(prompts(claude)[1], "): id nur 2000 Werte (zu viele zum Aufzählen)", fixed = TRUE)
  expect_lt(max(nchar(ls(tab$ki_cache), type = "bytes")), 10000)
  expect_message(fertig(davR:::dav_tabelle_ki_filtern(tab, "groß", werte = w)), "aus dem Zwischenspeicher")
})

test_that("Neu rechnen ohne Claude, wenn sich der Wertefilter ändert, auch über den Server", {
  tab <- tabelle_mit("claude-gibt-es-hier-nicht")
  tab$schluessel <- "neu"
  spec <- list(gruppen = list(list(name = "art", expr = "species")), werte = list(list(name = "anzahl", expr = "n()")),
               sortieren = "-anzahl", hoechstens = 0)
  inhalt <- list(filter = "height > mean(height, na.rm = TRUE)", auswertung = spec, werte = list(wert("sex", "female")))
  roh <- jsonlite::fromJSON(jsonlite::toJSON(inhalt, auto_unbox = TRUE), simplifyVector = TRUE)
  basis <- which(sw$sex %in% "female")
  soll <- basis[which(sw$height[basis] > mean(sw$height[basis], na.rm = TRUE))]

  expect_message(e <- davR:::dav_tabelle_ki_neu(tab, roh$filter, roh$auswertung, roh$werte), "neu gerechnet ohne Claude")
  expect_true(e$ok)
  expect_identical(as.integer(e$zeilen) + 1L, soll)
  expect_identical(e$n_basis, length(basis))
  expect_identical(e$auswertung$n_gruppen, dplyr::n_distinct(sw$species[soll]))
  expect_match(e$code, 'dplyr::filter(sex %in% "female")', fixed = TRUE)

  # Wertefilter weg: wieder alle Zeilen als Basis; nur Auswertung: über die Auswahl
  alle <- suppressMessages(davR:::dav_tabelle_ki_neu(tab, roh$filter, roh$auswertung, NULL))
  expect_identical(alle$n_basis, nrow(sw))
  expect_identical(alle$werte, "")
  nur_auswertung <- suppressMessages(davR:::dav_tabelle_ki_neu(tab, "", roh$auswertung, roh$werte))
  expect_false(nur_auswertung$filter)
  expect_identical(sum(unlist(nur_auswertung$auswertung$spalten[[2]]$werte)), as.numeric(length(basis)))
  expect_error(davR:::dav_tabelle_ki_neu(tab, "", NULL, roh$werte), "keinen KI-Filter und keine Auswertung")
  expect_error(davR:::dav_tabelle_ki_neu(tab, "system('ls')", NULL, NULL))

  anfrage <- function(body) {
    a <- list(PATH_INFO = "/neu/ki_neu", REQUEST_METHOD = "POST", CONTENT_TYPE = "application/json",
              rook.input = list(read = function() charToRaw(body)))
    antwort <- suppressMessages(davR:::dav_tabelle_anfrage(a, tab, "", "/neu/"))
    jsonlite::fromJSON(rawToChar(antwort$body))
  }
  ueber_server <- anfrage(jsonlite::toJSON(inhalt, auto_unbox = TRUE))
  expect_true(ueber_server$ok)
  expect_identical(as.integer(ueber_server$zeilen) + 1L, soll)
  kaputt <- anfrage('{"filter": "height > 1", "auswertung": null, "werte": [{"spalte": "height", "ohne": false, "werte": ["1"], "na": false}]}')
  expect_false(kaputt$ok)
  expect_match(kaputt$fehler, "keine Textspalte")
})
