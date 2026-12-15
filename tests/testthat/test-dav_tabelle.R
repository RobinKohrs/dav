# Prüfung und Auswertung der KI-Ausdrücke; Claude selbst wird hier nicht gefragt

gemeinden <- data.frame(
  name = c("Graz", "Leoben", "Innsbruck", "Wien", "Gröbming"),
  bundesland = c("Steiermark", "Steiermark", "Tirol", "Wien", "Steiermark"),
  einwohner = c(298479L, 24400L, 132493L, 2005760L, NA),
  gegruendet = as.Date(c("1128-01-01", "1173-01-01", "1180-01-01", "0881-01-01", "1100-01-01")),
  `mit leerzeichen` = c(1, 2, 3, 4, 5),
  check.names = FALSE
)

anwenden <- function(text) davR:::dav_tabelle_ki_anwenden(text, gemeinden)

test_that("erlaubte Ausdrücke filtern wie dplyr::filter()", {
  expect_equal(anwenden('bundesland == "Steiermark" & einwohner > 25000')$zeilen, 1L)
  expect_equal(anwenden('grepl("gr", name, ignore.case = TRUE)')$zeilen, c(1L, 5L))
  expect_equal(anwenden("is.na(einwohner)")$zeilen, 5L)
  expect_equal(anwenden("einwohner == ave(einwohner, bundesland, FUN = max)")$zeilen, c(3L, 4L))
  expect_equal(anwenden("min_rank(desc(einwohner)) <= 2")$zeilen, c(1L, 4L))
  expect_equal(anwenden("stringr::str_detect(name, 'ö')")$zeilen, 5L)
  expect_equal(anwenden("lubridate::year(gegruendet) < 1150")$zeilen, c(1L, 4L, 5L))
  expect_equal(anwenden("`mit leerzeichen` >= 4")$zeilen, c(4L, 5L))
  expect_equal(anwenden("row_number() <= 2")$zeilen, 1:2)
  expect_equal(anwenden("TRUE")$zeilen, 1:5)
})

test_that("NA zählt wie in dplyr::filter() als nicht behalten", {
  ergebnis <- anwenden("einwohner > 100000")
  expect_equal(ergebnis$zeilen, c(1L, 3L, 4L))
  expect_equal(ergebnis$n_na, 1L)
})

test_that("gefährliche oder fremde Ausdrücke werden abgelehnt", {
  expect_error(anwenden('system("echo hallo")'), "nicht erlaubt")
  expect_error(anwenden("base::system('ls')"), "nicht erlaubt")
  expect_error(anwenden("utils:::head(name)"), "nicht erlaubt")
  expect_error(anwenden('ave(name, name, FUN = "system")'), "FUN")
  expect_error(anwenden("ave(einwohner, bundesland, FUN = function(x) x)"), "FUN|nicht erlaubt")
  expect_error(anwenden("einwohner > (x <- 1)"), "nicht erlaubt")
  expect_error(anwenden("get('system')('ls')"), "nicht erlaubt")
  expect_error(anwenden("eval(quote(name))"), "nicht erlaubt")
  expect_error(anwenden("einwohner > 1; name == 'Graz'"), "genau ein Ausdruck")
  expect_error(anwenden("Sys.getenv('HOME') == name"), "nicht erlaubt")
  expect_error(anwenden("gibtsnicht > 3"), "keine Spalte")
  expect_error(anwenden("einwohner + 1"), "statt TRUE/FALSE")
  expect_error(anwenden("c(TRUE, FALSE)"), "2 Werte für 5 Zeilen")
  expect_error(anwenden("einwohner >"), "kein gültiges R")
})

test_that("Auswertung sieht keine Funktionen außerhalb der Liste", {
  umgebung <- davR:::dav_tabelle_ki_umgebung()
  expect_false(exists("system", envir = umgebung))
  expect_identical(parent.env(umgebung), emptyenv())
})

test_that("R-Code nennt Pakete und Zeilennamen", {
  ausdruck <- quote(str_detect(name, "a") & year(gegruendet) > 1100)
  code <- davR:::dav_tabelle_ki_r_code(ausdruck, "gemeinden")
  expect_match(code, "stringr::str_detect", fixed = TRUE)
  expect_match(code, "lubridate::year", fixed = TRUE)
  expect_match(code, "dplyr::filter(", fixed = TRUE)
  expect_match(davR:::dav_tabelle_ki_r_code(quote(mpg > 30), "mtcars", TRUE), "rownames_to_column", fixed = TRUE)
})

test_that("Spaltenbeschreibung für Claude enthält Typen und Werte, auf Wunsch keine Werte", {
  text <- davR:::dav_tabelle_ki_spalten(gemeinden)
  expect_match(text, "bundesland (Text, 3 verschiedene Werte). Alle Werte: \"Steiermark\"", fixed = TRUE)
  expect_match(text, "`mit leerzeichen`", fixed = TRUE)
  expect_match(text, "einwohner (ganze Zahl, 1 NA): von 24400 bis 2005760", fixed = TRUE)
  ohne <- davR:::dav_tabelle_ki_spalten(gemeinden, beispielwerte = FALSE)
  expect_false(grepl("Graz", ohne))
  expect_false(grepl("24400", ohne))
})

test_that("Aufbereiten macht aus Listen, sf und Zeilennamen einfache Spalten", {
  mit_liste <- tibble::tibble(a = 1:2, b = list(1:3, letters))
  auf <- davR:::dav_tabelle_aufbereiten(mit_liste)
  expect_type(auf$daten$b, "character")
  expect_equal(auf$daten$b[1], "1, 2, 3")

  auf <- davR:::dav_tabelle_aufbereiten(mtcars)
  expect_true(auf$zeilennamen)
  expect_equal(names(auf$daten)[1], "zeilenname")

  # bloße Nummern wie nach einem Teilauszug sind keine Zeilennamen
  auszug <- data.frame(a = 1:5)[c(3, 1), , drop = FALSE]
  expect_false(davR:::dav_tabelle_aufbereiten(auszug)$zeilennamen)

  doppelt <- data.frame(a = 1, a = 2, check.names = FALSE)
  expect_equal(names(davR:::dav_tabelle_aufbereiten(doppelt)$daten), c("a", "a_1"))
})

test_that("Aufbereiten merkt sich Originalnamen und umgewandelte Spalten", {
  rn <- data.frame(zeilenname = c("a", "b"), x = 1:2, row.names = c("r1", "r2"))
  auf <- davR:::dav_tabelle_aufbereiten(rn)
  # die eigene Spalte behält ihren Namen, die Zeilennamen weichen aus
  expect_equal(names(auf$daten), c("zeilenname_1", "zeilenname", "x"))
  expect_equal(auf$namen_original, c(NA, "zeilenname", "x"))
  expect_equal(auf$daten$zeilenname_1, c("r1", "r2"))

  leer <- data.frame(1:2, 3:4)
  names(leer) <- c("", "a")
  auf <- davR:::dav_tabelle_aufbereiten(leer)
  expect_equal(names(auf$daten), c("V1", "a"))
  expect_equal(auf$namen_original, c("", "a"))
  expect_length(auf$umgewandelt, 0)

  d <- data.frame(dauer = 1:2)
  d$dauer <- as.difftime(c(1.5, 2), units = "hours")
  d$liste <- list(1, "a")
  auf <- davR:::dav_tabelle_aufbereiten(d)
  expect_equal(auf$umgewandelt, c(dauer = "difftime", liste = "list"))
})

test_that("Faktorstufe NA wird ein fehlender Wert, für Browser und KI gleich", {
  f <- factor(c("a", NA, "b"), exclude = NULL)
  auf <- davR:::dav_tabelle_aufbereiten(data.frame(f = f))
  expect_equal(levels(auf$daten$f), c("a", "b"))
  expect_equal(is.na(auf$daten$f), c(FALSE, TRUE, FALSE))
  expect_equal(auf$umgewandelt, c(f = "factor"))

  geordnet <- factor(c("x", NA), levels = c("x", NA), exclude = NULL, ordered = TRUE)
  expect_true(is.ordered(davR:::dav_tabelle_aufbereiten(data.frame(g = geordnet))$daten$g))
})

test_that("haven_labelled behält die Codes, die Labels hängen für Claude dran", {
  zahl <- structure(c(1, 2, 99, NA), labels = c(ja = 1, nein = 2), na_values = 99,
                    class = c("haven_labelled_spss", "haven_labelled", "vctrs_vctr", "double"))
  text <- structure(c("a", "b", NA, "a"), labels = c(Alpha = "a", Beta = "b"),
                    class = c("haven_labelled", "vctrs_vctr", "character"))
  d <- data.frame(id = 1:4)
  d$zahl <- zahl
  d$text <- text
  auf <- davR:::dav_tabelle_aufbereiten(d)
  expect_equal(as.vector(auf$daten$zahl), c(1, 2, 99, NA))
  expect_equal(attr(auf$daten$zahl, "dav_labels"), c(ja = 1, nein = 2))
  expect_false(inherits(auf$daten$text, "haven_labelled"))
  expect_equal(auf$umgewandelt, c(zahl = "haven_labelled_spss", text = "haven_labelled"))
  # vorher lief toJSON hier in eine endlose Rekursion
  expect_silent(davR:::dav_tabelle_daten_bauen(auf, "t", "d", list(an = FALSE)))
})

test_that("Matrizen und verschachtelte Data Frames werden lesbar, ohne Auffüllen", {
  d <- data.frame(x = c(1, 5, 10, -3, 100))
  d$z <- scale(d$x)
  d$m <- matrix(c(1.5, 2, 3, 4, 5, 10, 20, 30, 40, NA), ncol = 2)
  auf <- davR:::dav_tabelle_aufbereiten(d)
  expect_type(auf$daten$z, "double")
  expect_equal(which(auf$daten$z > 0), 5L)
  expect_equal(auf$daten$m, c("1.5 · 10", "2 · 20", "3 · 30", "4 · 40", "5 · NA"))

  p <- tibble::tibble(id = 1:3)
  p$koord <- tibble::tibble(lon = c(13, 16.37, NA), lat = c(47.8, 48.2, 47))
  p$leer <- tibble::tibble(.rows = 3)
  auf <- davR:::dav_tabelle_aufbereiten(p)
  expect_equal(auf$daten$koord, c("13 · 47.8", "16.37 · 48.2", "NA · 47"))
  expect_equal(auf$daten$leer, rep(NA_character_, 3))
})

test_that("Listenspalten: alle Werte als Text, NA bleibt fehlend, Tabellen zeigen Zeilen × Spalten", {
  auf <- davR:::dav_tabelle_aufbereiten(tibble::tibble(l = list(NULL, NA, 1:10, data.frame(a = 1:100), "x", 1:1e6)))
  expect_equal(auf$daten$l[1:5], c(NA, NA, "1, 2, 3, 4, 5, 6, 7, 8, 9, 10", "<data.frame · 100 × 1>", "x"))
  expect_match(auf$daten$l[6], "… (1000000 Werte)", fixed = TRUE)
  expect_lt(nchar(auf$daten$l[6]), 600)

  # starwars: R2-D2 hat 7 Filme, alle sind zu finden
  skip_if_not_installed("dplyr")
  sw <- davR:::dav_tabelle_aufbereiten(dplyr::starwars)$daten
  expect_identical(sum(grepl("Phantom Menace", sw$films)), sum(vapply(dplyr::starwars$films, function(f) "The Phantom Menace" %in% f, logical(1))))
})

test_that("Verschachtelte Listen werden flach, Tabellen darin bleiben ein Platzhalter", {
  l <- list(list(1, "zwei", 3), list(), list(list()), list(1, data.frame(a = 1:3)), data.frame(a = 1:2, b = 3:4),
            list(a = list(b = 1:2, c = NA), d = TRUE), list(NULL, "x"), as.list(1:150), c(NaN, 2), NaN, NA_character_,
            factor("f"), as.Date("2024-05-01"), list(as.Date("2024-05-01"), 2L))
  auf <- davR:::dav_tabelle_aufbereiten(tibble::tibble(l = l))
  expect_identical(auf$daten$l[1:7], c("1, zwei, 3", NA, NA, "<list · 2>", "<data.frame · 2 × 2>", "1, 2, NA, TRUE", "x"))
  expect_match(auf$daten$l[8], "^1, 2, 3, .*100 … \\(150 Werte\\)$")
  expect_identical(auf$daten$l[9:14], c("NaN, 2", NA, NA, "f", "2024-05-01", "2024-05-01, 2"))
  expect_identical(davR:::dav_tabelle_ki_anwenden('grepl("zwei", l)', auf$daten)$zeilen, 1L)
  expect_identical(davR:::dav_tabelle_als_text(list()), character())

  # Eine Million Zeilen mit kurzen Vektoren bleiben schnell
  viele <- rep(list(1:3, "a", c(1.5, NA), NULL), 25e4)
  zeit <- system.time(text <- davR:::dav_tabelle_als_text(viele))[["elapsed"]]
  expect_identical(text[1:4], c("1, 2, 3", "a", "1.5, NA", NA))
  expect_lt(zeit, 10)
})

test_that("Verschachtelte Listen: jeder Wert wie gedruckt, viele Zeilen schnell, sehr tiefe als Platzhalter", {
  text <- function(l) davR:::dav_tabelle_als_text(l)
  expect_identical(text(list(list(TRUE, 1.5), list(as.raw(1), 2), list(1+2i, 3L), list(factor("a"), 1),
                             list(list(mean), "x"), list(as.POSIXlt("2024-05-01 10:00", tz = "UTC"), NA),
                             list(NULL, list(NULL)), list(1, list(2, list(3, list(4))), 5))),
                   c("TRUE, 1.5", "01, 2", "1+2i, 3", "a, 1", "<function>, x", "2024-05-01 10:00:00, NA", NA,
                     "1, 2, 3, 4, 5"))
  # Gekürzt wie bei Vektoren
  expect_match(text(list(as.list(1:150)))[1], "^1, 2, .*, 100 … \\(150 Werte\\)$")
  expect_match(text(list(list(strrep("x", 600))))[1], "… (1 Werte)", fixed = TRUE)

  # Tiefer als 100 Ebenen: Platzhalter statt Absturz
  tief <- "unten"
  for (i in 1:1e4) tief <- list(tief)
  expect_identical(text(list(tief, list(list(list("unten"))))), c("<list · 1>", "unten"))

  # Wie JSON mit simplifyVector = FALSE: 2e5 Zeilen in wenigen Sekunden
  json <- rep(list(list(id = 1L, name = "Wien", tags = list("a", "b"))), 2e5)
  zeit <- system.time(t <- text(json))[["elapsed"]]
  expect_identical(t[c(1, 2e5)], rep("1, Wien, a, b", 2))
  expect_lt(zeit, 5)
})

test_that("Verschachtelte Listen: jeder Typ für sich, tiefe Zeilen bremsen und vertauschen nichts", {
  als_text <- davR:::dav_tabelle_als_text_listen
  # unlist() über alle Zeilen machte aus 300000L neben 0,5 eine 3e+05
  z <- list(list(einwohner = 300000L, 353), list(300000L), list(TRUE, 2), list(2L, 3.5, list(4L)), list(as.raw(1), TRUE))
  expect_identical(als_text(z), c("300000, 353", "300000", "TRUE, 2", "2, 3.5, 4", "01, TRUE"))
  expect_identical(als_text(z), vapply(z, function(w) als_text(list(w)), ""))

  tief <- function(d) {
    x <- "unten"
    for (k in seq_len(d)) x <- list(k, x)
    x
  }
  l <- list(list(1, list(2, list(3))), tief(5), list("a", "b"), tief(120), list(list(list("x")), "y"), list())
  expect_identical(als_text(l), c("1, 2, 3", "5, 4, 3, 2, 1, unten", "a, b", "<list · 2>", "x, y", NA))
  expect_identical(als_text(l), vapply(l, function(w) als_text(list(w)), ""))
})

test_that("Verschachtelte Listen: Aufrufe und Umgebungen neben Unterlisten bleiben in ihrer Zeile", {
  text <- function(l) davR:::dav_tabelle_als_text(l)
  lauf <- list(list(aufruf = quote(lm(y ~ x)), optionen = list(n = 10)),
               list(aufruf = quote(glm(y ~ x, family = binomial)), optionen = list(n = 20)),
               list(aufruf = quote(mean(x)), optionen = list(n = 30)))
  expect_identical(text(lauf), c("<call>, 10", "<call>, 20", "<call>, 30"))
  drei <- new.env()
  assign("a", 1, envir = drei)
  assign("b", 2, envir = drei)
  expect_identical(text(list(list(new.env(), list("Wien")), list("Graz"), list(drei, list(1, 2)),
                             list(quote(f(x, y)), list("z")), list(sum, list(TRUE)))),
                   c("<environment>, Wien", "Graz", "<environment>, 1, 2", "<call>, z", "<function>, TRUE"))
  auf <- davR:::dav_tabelle_aufbereiten(tibble::tibble(lauf = lauf))
  expect_identical(davR:::dav_tabelle_ki_anwenden('grepl("30", lauf)', auf$daten)$zeilen, 3L)
})

test_that("integer64 wird ohne bit64 exakt gelesen: Zahl, oder Text, wenn zu groß", {
  int64 <- function(tief, hoch) {
    structure(readBin(writeBin(as.integer(rbind(tief, hoch)), raw(), size = 4L, endian = "little"),
                      "double", n = length(tief), size = 8L, endian = "little"), class = "integer64")
  }
  klein <- int64(c(999L, -5L, 0L, NA), c(0L, -1L, NA, 0L))
  expect_equal(davR:::dav_tabelle_int64(klein), c(999, -5, NA, 2147483648))
  gross <- int64(c(2112454933L, 1L, 0L, -5L), c(287445236L, NA, NA, -1L))
  expect_equal(davR:::dav_tabelle_int64(gross), c("1234567890123456789", "-9223372036854775807", NA, "-5"))

  d <- data.frame(id = 1:4)
  d$id <- klein
  auf <- davR:::dav_tabelle_aufbereiten(d)
  expect_equal(which(auf$daten$id > 1000), 4L)
  expect_equal(auf$umgewandelt, c(id = "integer64"))
})

test_that("Nachkommastellen: der genaueste Wert zählt, Rechenrauschen nicht", {
  stellen <- function(x) davR:::dav_tabelle_stellen(x)$dezimalen
  expect_equal(stellen(c(rep(1, 9999), 12.5)), 1L)
  expect_equal(stellen(c(seq(0.1, 900, by = 0.1), 19.99)), 2L)
  expect_equal(stellen(c(rep(0.5, 1e5), 0.123)), 3L)
  expect_equal(stellen(0.1 + 0.2), 1L)
  expect_equal(stellen(c(2.675, 1.005)), 3L)
  expect_equal(stellen(c(123456789.123, 1234567890.12)), 3L)
  expect_equal(stellen(0.123456), 6L)
  expect_equal(stellen(c(1e-7, 1)), 7L)
  expect_equal(stellen(c(NA, NaN, Inf, -Inf, 1e300)), 0L)
  expect_equal(stellen(sum(rep(0.1, 1e6))), 0L)
  # Riesige Werte neben vielen Kommazahlen: kein Überlauf beim Prüfen
  expect_equal(stellen(c(rep(0.1234, 6000), .Machine$double.xmax)), 4L)
  expect_true(davR:::dav_tabelle_stellen(c(1, 2))$ganzzahl)
  expect_false(davR:::dav_tabelle_stellen(c(1, 2.5))$ganzzahl)
})

test_that("Kopf und Binärblock passen bytegenau zusammen", {
  d <- data.frame(
    text = c("Graz", NA, "Wien"),
    f = factor(c("b", "a", NA)),
    l = c(TRUE, NA, FALSE),
    i = c(1L, NA, -7L),
    x = c(-0, NaN, 12.5),
    inf = c(Inf, -Inf, NA),
    datum = as.Date(c("2024-01-31", NA, "1969-12-31")),
    zeit = as.POSIXct(c("2024-12-31 23:59:59.999999", NA, "1970-01-01 00:00:00"), tz = "UTC", format = "%Y-%m-%d %H:%M:%OS")
  )
  paket <- davR:::dav_tabelle_daten_bauen(davR:::dav_tabelle_aufbereiten(d), "t", "d", list(an = FALSE))
  kopf <- jsonlite::fromJSON(rawToChar(paket$kopf), simplifyVector = FALSE)
  expect_equal(kopf$bytes, length(paket$bin))
  breite <- c(i8 = 1, i32 = 4, f64 = 8)
  lesen <- function(s) {
    p <- s$puffer
    expect_equal(p$start %% 8, 0)
    expect_lte(p$start + p$n * breite[[p$art]], kopf$bytes)
    roh <- paket$bin[p$start + seq_len(p$n * breite[[p$art]])]
    if (p$art == "f64") readBin(roh, "double", n = p$n, size = 8, endian = "little")
    else readBin(roh, "integer", n = p$n, size = breite[[p$art]], endian = "little")
  }
  sp <- stats::setNames(kopf$spalten, vapply(kopf$spalten, `[[`, "", "name"))

  expect_equal(unlist(sp$text$stufen)[lesen(sp$text)[c(1, 3)] + 1], c("Graz", "Wien"))
  expect_equal(lesen(sp$text)[2], -1L)
  expect_equal(lesen(sp$f), c(1L, 0L, -1L))
  expect_equal(lesen(sp$l), c(1L, -1L, 0L))
  expect_equal(lesen(sp$i), c(1, NA, -7))
  x <- lesen(sp$x)
  expect_identical(1 / x[1], Inf) # -0 kommt als 0
  expect_true(is.nan(x[2]))
  expect_equal(unlist(sp$x$nan), 1L)
  expect_equal(sp$x$dezimalen, 1L)
  expect_null(sp$x$einheit)
  expect_true("einheit" %in% names(sp$x))
  expect_equal(lesen(sp$inf)[1:2], c(Inf, -Inf))
  expect_equal(lesen(sp$datum), c(19753, NA, -1))
  expect_identical(lesen(sp$zeit)[1], as.numeric(d$zeit[1])) # keine 15-Stellen-Rundung mehr
  expect_equal(sp$zeit$tz, "UTC")
})

test_that("Stand aus dem Browser wird binär gelesen und streng geprüft", {
  stand <- function(kopf, zeilen = integer(), luecke = NULL) {
    json <- charToRaw(enc2utf8(kopf))
    roh <- c(writeBin(length(json), raw(), size = 4L, endian = "little"), json)
    roh <- c(roh, luecke %||% raw((4L - length(roh) %% 4L) %% 4L))
    c(roh, writeBin(as.integer(zeilen), raw(), size = 4L, endian = "little"))
  }
  lesen <- function(roh, n = 5L) davR:::dav_tabelle_stand_lesen(roh, n)

  s <- lesen(stand('{"suche":"graz","ki":"x > 1","sortierung":"x ↓","alle":false}', c(4, 0, 2)))
  expect_identical(s$zeilen, c(5L, 1L, 3L))
  expect_equal(s$suche, "graz")
  expect_equal(s$ki, "x > 1")
  expect_equal(s$sortierung, "x ↓")

  expect_null(lesen(stand('{"suche":"","ki":null,"sortierung":"","alle":true}'))$zeilen)
  expect_null(lesen(stand('{"suche":"","ki":null,"sortierung":"","alle":false}'))$ki)
  expect_identical(lesen(stand('{"suche":"zzz","ki":null,"sortierung":"","alle":false}'))$zeilen, integer())

  expect_error(lesen(stand('{"suche":"","alle":false}', c(0, 5))), "außerhalb")
  expect_error(lesen(stand('{"suche":"","alle":false}', c(-1))), "außerhalb")
  expect_error(lesen(stand('{"suche":"","alle":false}', c(1, 1))), "doppelt")
  expect_error(lesen(stand('{"suche":"","alle":false}', 1, luecke = as.raw(c(0, 0, 0, 7)))), "Ausrichtung|4 Bytes")
  expect_error(lesen(stand('{"suche":"","alle":false}', 1)[-30]), "4 Bytes|Ausrichtung")
  expect_error(lesen(raw(2)), "zu kurz")
  expect_error(lesen(c(writeBin(100L, raw(), size = 4L), charToRaw("{}"))), "Länge")
  expect_error(lesen(stand('{"suche":3,"alle":false}', 1)), "unvollständig")

  # Wertefilter als Text für die Konsole
  mit_werten <- lesen(stand('{"suche":"","werte":"ort: Wien, Graz","ki":null,"sortierung":"","alle":false}', 1))
  expect_identical(mit_werten$werte, "ort: Wien, Graz")
  expect_identical(lesen(stand('{"suche":"","ki":null,"sortierung":"","alle":true}'))$werte, "")
  expect_error(lesen(stand('{"suche":"","werte":["a","b"],"alle":false}', 1)), "unvollständig")
})

test_that("Server: Inhaltstypen, Kopfzeilen, Stand und zuletzt benutzte Tabelle", {
  d <- data.frame(a = c(3, 1, 2))
  auf <- davR:::dav_tabelle_aufbereiten(d)
  paket <- davR:::dav_tabelle_daten_bauen(auf, "t", "d", list(an = FALSE))
  tab <- new.env(parent = emptyenv())
  tab$schluessel <- "testtabelle"
  tab$original <- d
  tab$daten <- auf$daten
  tab$kopf <- paket$kopf
  tab$bin <- paket$bin
  tab$titel <- "Test"
  tab$url <- "http://127.0.0.1:1/testtabelle/"
  tab$stand <- list(zeilen = NULL, suche = "", ki = NULL, sortierung = "")
  register <- davR:::.dav_tabellen
  alte_letzte <- if (exists(".letzte", envir = register)) get(".letzte", envir = register)
  assign(tab$schluessel, tab, envir = register)
  on.exit({
    rm(list = tab$schluessel, envir = register)
    if (is.null(alte_letzte)) suppressWarnings(rm(".letzte", envir = register)) else assign(".letzte", alte_letzte, envir = register)
  })

  anfrage <- function(datei, methode = "GET", art = NULL, body = raw()) {
    a <- list(PATH_INFO = paste0("/testtabelle/", datei), REQUEST_METHOD = methode,
              rook.input = list(read = function() body))
    a$CONTENT_TYPE <- art
    davR:::dav_tabelle_anfrage(a, tab, system.file("dav_tabelle", package = "davR"), "/testtabelle/")
  }

  bin <- anfrage("daten.bin")
  expect_equal(bin$status, 200L)
  expect_identical(bin$body, paket$bin)
  expect_equal(bin$headers[["Content-Type"]], "application/octet-stream")
  expect_equal(bin$headers[["Content-Encoding"]], "identity")
  expect_equal(bin$headers[["Cache-Control"]], "no-store")
  expect_equal(anfrage("daten.json")$headers[["Content-Encoding"]], "identity")

  json <- charToRaw('{"suche":"","ki":null,"sortierung":"a ↑","alle":false}')
  body <- c(writeBin(length(json), raw(), size = 4L, endian = "little"), json,
            raw((4L - (4L + length(json)) %% 4L) %% 4L), writeBin(c(1L, 2L, 0L), raw(), size = 4L, endian = "little"))
  expect_equal(anfrage("stand", "POST", "application/json", body)$status, 415L)
  expect_equal(anfrage("stand", "POST", "application/x-www-form-urlencoded", body)$status, 415L)
  expect_equal(anfrage("ki", "POST", "text/plain", charToRaw("{}"))$status, 415L)
  expect_equal(anfrage("ki_abbrechen", "POST", "text/plain", charToRaw("{}"))$status, 415L)

  assign(".letzte", "eine_andere", envir = register)
  expect_equal(anfrage("stand", "POST", "application/octet-stream", body)$status, 200L)
  expect_equal(get(".letzte", envir = register), "testtabelle")
  expect_identical(tab$stand$zeilen, c(2L, 3L, 1L))
  expect_message(zeilen <- dav_tabelle_zeilen(), "3 von 3 Zeilen \\(sortiert nach a ↑\\)")
  expect_equal(zeilen$a, c(1, 2, 3))

  # ein kaputter Stand ersetzt den alten, dav_tabelle_zeilen() bricht dann ab
  expect_equal(anfrage("stand", "POST", "application/octet-stream", body[1:5])$status, 400L)
  expect_error(dav_tabelle_zeilen(), "ungültigen Stand")
})

test_that("Abbrechen einer KI-Frage geht über ki_abbrechen", {
  skip_if_not(exists("dav_tabelle_ki_abbrechen", envir = asNamespace("davR"), inherits = FALSE),
              "dav_tabelle_ki_abbrechen() fehlt noch")
  tab <- new.env(parent = emptyenv())
  tab$schluessel <- "abbrechen"
  a <- list(PATH_INFO = "/abbrechen/ki_abbrechen", REQUEST_METHOD = "POST", CONTENT_TYPE = "application/json",
            rook.input = list(read = function() charToRaw("{}")))
  antwort <- davR:::dav_tabelle_anfrage(a, tab, "", "/abbrechen/")
  expect_equal(antwort$status, 200L)
  expect_equal(jsonlite::fromJSON(rawToChar(antwort$body)), list(ok = TRUE, abgebrochen = FALSE))
})

test_that("dav_tabelle_zeilen() gibt data.tables mit Platz für := zurück", {
  skip_if_not_installed("data.table")
  dt <- getExportedValue("data.table", "data.table")(a = 1:5, b = letters[1:5])
  tab <- new.env(parent = emptyenv())
  tab$schluessel <- "dt_test"
  tab$original <- dt
  tab$stand <- list(zeilen = c(5L, 3L), suche = "", ki = NULL, sortierung = "a ↓")
  assign("dt_test", tab, envir = davR:::.dav_tabellen)
  on.exit(rm("dt_test", envir = davR:::.dav_tabellen))
  r <- suppressMessages(dav_tabelle_zeilen(structure(list(schluessel = "dt_test"), class = "dav_tabelle")))
  expect_equal(r$a, c(5L, 3L))
  expect_gt(getExportedValue("data.table", "truelength")(r), ncol(r))

  # Ohne Filter eine Kopie: set() und := am Ergebnis lassen das Original in Ruhe
  tab$stand <- list(zeilen = NULL, suche = "", ki = NULL, sortierung = "")
  alle <- suppressMessages(dav_tabelle_zeilen(structure(list(schluessel = "dt_test"), class = "dav_tabelle")))
  getExportedValue("data.table", "set")(alle, j = "a", value = 0L)
  getExportedValue("data.table", "set")(alle, j = "neu", value = 1L)
  expect_equal(alle$a, rep(0L, 5))
  expect_equal(dt$a, 1:5)
  expect_equal(tab$original$a, 1:5)
  expect_false("neu" %in% names(tab$original))
  # andere Tabellen bleiben, wie sie sind
  df <- data.frame(a = 1:2)
  expect_identical(davR:::dav_tabelle_kopie(df), df)
})

test_that("data.table: setorder() und set() am Objekt nach dem Öffnen erreichen die Tabelle nicht", {
  skip_if_not_installed("data.table")
  dtab <- function(f) getExportedValue("data.table", f)
  dt <- dtab("data.table")(ort = c("Wien", "Graz", "Linz", "Salzburg", "Innsbruck"),
                           einwohner = c(1900000L, 290000L, 200000L, 155000L, 130000L))
  register <- davR:::.dav_tabellen
  alte_letzte <- if (exists(".letzte", envir = register)) get(".letzte", envir = register)
  withr::defer(if (is.null(alte_letzte)) suppressWarnings(rm(".letzte", envir = register)) else
    assign(".letzte", alte_letzte, envir = register))

  # Ohne echten Server
  local_mocked_bindings(dav_tabelle_server_starten = function(tab, port) list(server = NULL, url = "http://127.0.0.1:1/x/"))
  withr::local_options(davR.tabelle_warten = FALSE)
  tabelle <- suppressMessages(dav_tabelle(dt, ki = FALSE))
  withr::defer(dav_tabelle_stopp(tabelle))
  tab <- davR:::dav_tabelle_holen(tabelle)
  vorher <- c(1900000L, 290000L, 200000L, 155000L, 130000L)

  # Im Browser Wien und Graz gefiltert, danach in der Sitzung umsortiert und geändert
  tab$stand <- list(zeilen = c(1L, 2L), suche = "", ki = "einwohner > 250000", sortierung = "")
  dtab("setorder")(dt, einwohner)
  dtab("set")(dt, i = which(dt$ort == "Graz"), j = "einwohner", value = 1L)
  expect_identical(dt$ort[1:2], c("Innsbruck", "Salzburg"))
  expect_identical(suppressMessages(dav_tabelle_zeilen(tabelle))$ort, c("Wien", "Graz"))
  expect_identical(tab$original$einwohner, vorher)
  expect_identical(tab$daten$einwohner, vorher)
})

test_that("Ungültiges UTF-8 und bytes-Texte: die Tabelle geht auf, die Bytes stehen als <xx> da", {
  kaputt <- "Stra\xdfe"
  bytes <- `Encoding<-`("x\xff", "bytes")
  d <- data.frame(id = 1:3)
  d$t <- c(kaputt, "Graz", NA)
  d$b <- c(bytes, "a", "b")
  d$flach <- list(kaputt, "a", 1)
  d$tief <- list(list(kaputt, 1), list(list(bytes)), list("ä", bytes))
  d$lang <- list(rep(kaputt, 101), "a", NULL)
  auf <- davR:::dav_tabelle_aufbereiten(d)
  expect_identical(auf$daten$t, c("Stra<df>e", "Graz", NA))
  expect_identical(auf$daten$b, c("x<ff>", "a", "b"))
  expect_identical(auf$daten$flach, c("Stra<df>e", "a", "1"))
  expect_identical(auf$daten$tief, c("Stra<df>e, 1", "x<ff>", "ä, x<ff>"))
  expect_match(auf$daten$lang[1], "^Stra<df>e, .* … \\(101 Werte\\)$")
  for (spalte in c("t", "b", "flach", "tief", "lang")) expect_false(any(davR:::dav_tabelle_text_kaputt(auf$daten[[spalte]])))
  expect_match(paste(auf$hinweise, collapse = " · "), "Ungültige Bytes in „t“", fixed = TRUE)
  expect_no_error(davR:::dav_tabelle_daten_bauen(auf, "t", "d", list(an = FALSE)))
  expect_identical(davR:::dav_tabelle_ki_anwenden('grepl("Stra", tief) | grepl("Stra", t)', auf$daten)$zeilen, 1L)

  # Gültige Texte, auch in latin1, bleiben, wie sie sind
  latin <- `Encoding<-`("Stra\xdfe", "latin1")
  expect_identical(davR:::dav_tabelle_text_heil(c(latin, "Straße", NA)), c(latin, "Straße", NA))
  # Zahlen werden nur umgewandelt, Faktoren über ihre Stufen geprüft
  expect_identical(davR:::dav_tabelle_text_heil(c(1.5, NA, 3)), c("1.5", NA, "3"))
  expect_identical(davR:::dav_tabelle_text_heil(factor(c(kaputt, "a"))), c("Stra<df>e", "a"))
  expect_identical(davR:::dav_tabelle_aufbereiten(data.frame(t = c("Straße", "Graz")))$umgewandelt, stats::setNames(character(), character()))
})

test_that("Beim Knitten startet kein Server", {
  alt <- options(knitr.in.progress = TRUE)
  on.exit(options(alt))
  expect_message(ergebnis <- dav_tabelle(mtcars, ki = FALSE), "Knitten")
  expect_null(ergebnis)
})

test_that("Ohne offene Tabelle sagen dav_tabelle_zeilen() und dav_tabelle_stopp() das", {
  verzeichnis <- davR:::.dav_tabellen
  vorher <- as.list(verzeichnis, all.names = TRUE)
  on.exit({
    rm(list = ls(verzeichnis, all.names = TRUE), envir = verzeichnis)
    list2env(vorher, envir = verzeichnis)
  })
  rm(list = ls(verzeichnis, all.names = TRUE), envir = verzeichnis)
  expect_error(davR::dav_tabelle_zeilen(), "keine Tabelle offen")
  # Nach dav_tabelle_stopp(alle = TRUE) zeigt .letzte noch auf die beendete Tabelle
  assign(".letzte", "beendet", envir = verzeichnis)
  expect_error(davR::dav_tabelle_zeilen(), "keine Tabelle offen")
  expect_error(davR::dav_tabelle_stopp(), "keine Tabelle offen")
  assign("andere", new.env(), envir = verzeichnis)
  expect_error(davR::dav_tabelle_zeilen(), "zuletzt benutzte Tabelle ist schon beendet")
})

test_that("Das Verzeichnis der offenen Tabellen hängt an einer Option", {
  expect_identical(getOption("davR.tabellen"), davR:::.dav_tabellen)
})

test_that("Größe steht bei kleinen Tabellen in KB", {
  expect_equal(davR:::dav_tabelle_groesse(4200), "4 KB")
  expect_equal(davR:::dav_tabelle_groesse(43.5e6), "43,5 MB")
})

test_that("Zufall für Schlüssel und Port lässt set.seed() unberührt", {
  set.seed(1)
  vorher <- .Random.seed
  davR:::dav_tabelle_zufall(16)
  expect_identical(.Random.seed, vorher)
})
