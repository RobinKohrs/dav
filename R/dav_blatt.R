#' Ein Tabellenblatt der amtlichen Statistik lesen
#'
#' Liest ein Blatt aus Excel (xlsx, xlsm, xls) oder ODS, das wie eine Tabelle
#' der amtlichen Statistik gebaut ist: Titel darüber, ein Kopf über mehrere
#' Zeilen mit verbundenen Zellen, Fußnoten darunter und Zeichen wie „-“ oder
#' „X“, wo eine Zahl stehen würde. Heraus kommt eine Zeile je Datenzeile des
#' Blatts.
#'
#' - **Spaltennamen** setzen sich aus den Kopfzeilen zusammen, etwa
#'   „November 2026 · Anzahl“. Am Zeilenende getrennte Wörter wie
#'   „Personen-kraftwagen“ werden wieder zusammengesetzt.
#' - **Zahlen:** Eine Spalte wird Zahl, wenn in ihr nur Zahlen und Zeichen
#'   stehen. „-“ (nichts vorhanden) wird 0; „X“, „.“, „/“ und „…“ werden `NA`.
#'   Werte in Klammern oder mit „r“ oder „p“ dahinter zählen als Zahl.
#' - **Gliederungsspalten** links werden nach unten aufgefüllt, wo weiter rechts
#'   in der Zeile eine Beschriftung steht: „MINIS“ steht im Blatt nur beim
#'   ersten Mini, hier bei allen.
#' - **`zeilenart`** sagt, was eine Zeile ist: „Summe“ (insgesamt, zusammen),
#'   „darunter“ (Teil der Zeile darüber), „Mittelwert“ (Durchschnitt) oder
#'   „Einzelwert“. Wer zusammenzählt, nimmt nur die Einzelwerte. Erkannt wird das
#'   an den Wörtern der Beschriftung, nicht an den Zahlen. Die Spalte gibt es
#'   nur, wenn das Blatt solche Zeilen hat.
#'
#' Der Titel steht im Attribut `titel`. Zeilen zwischen Titel und Kopf, Fußnoten
#' und Quellenvermerk stehen in `hinweise`, wie oft welches Zeichen gelesen
#' wurde in `zeichen`. Sieht das Blatt nicht so aus, etwa weil der Kopf in der
#' ersten Zeile steht und nichts darunter, liest die Funktion es wie
#' `readxl::read_excel()` oder `readODS::read_ods()`.
#'
#' @param pfad Pfad zur Datei.
#' @param blatt Name oder Nummer des Blatts. Standard ist das erste Blatt mit
#'   einer solchen Tabelle.
#' @return Ein Tibble.
#' @seealso [dav_blaetter()] für alle Blätter einer Datei,
#'   [dav_tabelle_datei()] zum Anschauen im Browser.
#' @export
#' @examples
#' \dontrun{
#' pkw <- dav_blatt_lesen("fz8_202611.xlsx", blatt = "FZ 8.3")
#' attr(pkw, "titel")
#' attr(pkw, "hinweise")
#' pkw |> dplyr::filter(zeilenart == "Einzelwert")
#' }
dav_blatt_lesen <- function(pfad, blatt = NULL) {
  pfad <- dav_blatt_pfad(pfad)
  art <- dav_blatt_art(pfad)
  namen <- dav_blatt_namen(pfad, art)
  name <- if (is.null(blatt)) {
    dav_blatt_erstes(dav_blaetter_lesen(pfad, art, namen))
  } else {
    dav_tabelle_datei_blatt(blatt, namen, basename(pfad))
  }
  dav_blatt_lesen_intern(pfad, art, name) %||% dav_blatt_einfach(pfad, art, name)
}


#' Die Blätter einer Excel- oder ODS-Datei mit ihren Titeln
#'
#' Zeigt, was in einer Datei mit vielen Blättern steht, etwa einer
#' Monatsstatistik des Kraftfahrt-Bundesamts mit 31 Blättern.
#'
#' @param pfad Pfad zur Datei.
#' @return Ein Tibble mit einer Zeile je Blatt: `blatt` (Name), `titel` (der
#'   Titel über der Tabelle, falls erkannt) und `tabelle`: „amtlich“ (Titel und
#'   Kopf erkannt, [dav_blatt_lesen()] räumt auf), „einfach“ (Kopf in der ersten
#'   Zeile) oder „keine“ (etwa ein Deckblatt).
#' @export
#' @examples
#' \dontrun{
#' dav_blaetter("fz8_202611.xlsx")
#' }
dav_blaetter <- function(pfad) {
  pfad <- dav_blatt_pfad(pfad)
  art <- dav_blatt_art(pfad)
  dav_blaetter_lesen(pfad, art, dav_blatt_namen(pfad, art))
}


# Zeichen statt Zahlen, nach der Zeichenerklärung des KBA (QUELLEN.md Q19)
dav_blatt_null <- c("-", "–", "—")
dav_blatt_na <- c("X", "x", ".", "/", "…", "...")

# Für die Übersicht und den ersten Blick reichen so viele Zeilen
dav_blatt_probe <- 300L


# Ein Blatt lesen ----

# Die aufgeräumte Tabelle, oder NULL, wenn das Blatt keine amtliche Tabelle ist
dav_blatt_lesen_intern <- function(pfad, art, name) {
  # Holen ----
  probe <- dav_blatt_zellen(pfad, art, name, n_max = dav_blatt_probe)
  erkannt <- dav_blatt_erkennen(probe)
  if (is.null(erkannt) || !erkannt$amtlich) return(NULL)

  # Lange Blätter erst jetzt ganz lesen; einfache große Tabellen liest readxl schneller selbst
  zellen <- probe
  if (nrow(probe$text) >= dav_blatt_probe) {
    zellen <- dav_blatt_zellen(pfad, art, name)
    erkannt <- dav_blatt_erkennen(zellen)
  }

  # Ausgeben ----
  dav_blatt_tabelle(zellen, erkannt)
}

dav_blatt_einfach <- function(pfad, art, name) {
  if (art == "excel") {
    readxl::read_excel(pfad, sheet = name, guess_max = 21474836L) # alle Zeilen (QUELLEN.md Q12)
  } else {
    readODS::read_ods(pfad, sheet = name)
  }
}

# Jede Zelle als Text, als Zahl und ob sie ein Zeichen wie „-“ ist
dav_blatt_zellen <- function(pfad, art, name, n_max = Inf) {
  # Holen ----
  roh <- suppressMessages(if (art == "excel") {
    readxl::read_excel(pfad, sheet = name, col_names = FALSE, col_types = "list", n_max = n_max, .name_repair = "minimal")
  } else {
    # readODS gibt Zahlen als Text in der Form 1234.5
    readODS::read_ods(pfad, sheet = name, col_names = FALSE, col_types = NA, n_max = n_max, .name_repair = "minimal")
  })
  m <- nrow(roh)
  k <- ncol(roh)

  # Aufbereiten ----
  text <- matrix(NA_character_, m, k)
  wert <- matrix(NA_real_, m, k)
  for (j in seq_len(k)) {
    spalte <- roh[[j]]
    if (art == "excel") {
      zahl <- vapply(spalte, is.numeric, logical(1))
      wert[zahl, j] <- unlist(spalte[zahl])
      text[, j] <- vapply(spalte, function(x) if (length(x) == 1 && !is.na(x)) as.character(x) else NA_character_, character(1))
    } else {
      text[, j] <- as.character(spalte)
    }
  }
  text[] <- trimws(gsub("\\s+", " ", text))
  text[!is.na(text) & !nzchar(text)] <- NA

  # Text, der eine Zahl ist: 1.234,5 oder (12) oder 12 p
  offen <- is.na(wert) & !is.na(text)
  wert[offen] <- dav_blatt_zahl(text[offen], art)
  zahl <- !is.na(wert)
  zeichen <- !zahl & text %in% c(dav_blatt_null, dav_blatt_na)
  wert[zeichen & text %in% dav_blatt_null] <- 0

  list(text = text, wert = wert, zahl = zahl, zeichen = zeichen)
}

# Klammern heißen eingeschränkt, r berichtigt, p vorläufig; der Wert gilt (QUELLEN.md Q19)
dav_blatt_zahl <- function(x, art) {
  kern <- sub("\\s*[rp]$", "", sub("^\\((.+)\\)$", "\\1", x))
  maschine <- grepl("^-?[0-9]+(\\.[0-9]+)?([eE][-+]?[0-9]+)?$", kern)
  deutsch <- grepl("^-?[0-9]{1,3}(\\.[0-9]{3})+(,[0-9]+)?$|^-?[0-9]+,[0-9]+$", kern)
  # Als Text in Excel ist 1.234 deutsch geschrieben; in ODS ist es die Zahl selbst
  if (art == "excel") maschine <- maschine & !deutsch else deutsch <- deutsch & !maschine

  wert <- rep(NA_real_, length(x))
  wert[maschine] <- as.numeric(kern[maschine])
  wert[deutsch] <- as.numeric(sub(",", ".", gsub(".", "", kern[deutsch], fixed = TRUE), fixed = TRUE))
  wert
}


# Erkennen: Titel, Kopf, Daten, Fußnoten ----

dav_blatt_erkennen <- function(z) {
  text <- z$text
  m <- nrow(text)
  gefuellt <- !is.na(text)
  if (m < 2 || ncol(text) < 2 || !any(gefuellt)) return(NULL)
  n_gefuellt <- rowSums(gefuellt)
  n_zahl <- rowSums(z$zahl)
  links <- which(colSums(gefuellt) > 0)[1]

  # Datenzeilen ----
  # Eine Kopfzeile mit Jahren sieht aus wie Zahlen; bei ihr ist die Spalte der Beschriftung leer
  jahr <- z$zahl & z$wert == round(z$wert) & z$wert >= 1800 & z$wert <= 2200
  jahreszeile <- !gefuellt[, links] & n_zahl >= 2 & rowSums(jahr, na.rm = TRUE) == n_zahl
  daten <- n_zahl >= 1 & rowSums(z$zahl | z$zeichen) >= n_gefuellt / 2 & !jahreszeile

  # Die Tabelle beginnt, wo auf eine Datenzeile noch eine folgt; eine einzelne Zahl im Titel zählt nicht
  belegt <- which(n_gefuellt > 0)
  folgt <- c(daten[belegt[-1]], FALSE)
  start <- belegt[daten[belegt] & folgt]
  if (!length(start)) return(NULL)
  erste <- start[1]
  letzte <- max(which(daten))
  zeilen <- erste:letzte
  zeilen <- zeilen[n_gefuellt[zeilen] > 0]

  # Kopf ----
  # Zusammenhängende Zeilen über den Daten. Eine Zelle allein gehört dazu, wenn sie rechts der Beschriftung steht
  i <- erste - 1
  while (i >= 1 && n_gefuellt[i] == 0) i <- i - 1
  kopf <- integer()
  while (i >= 1 && n_gefuellt[i] > 0 && (n_gefuellt[i] >= 2 || jahreszeile[i] || !gefuellt[i, links])) {
    kopf <- c(i, kopf)
    i <- i - 1
  }

  # Titel ----
  zeile_text <- function(r) vapply(r, function(i) paste(text[i, gefuellt[i, ]], collapse = " "), character(1))
  oben <- seq_len(if (length(kopf)) kopf[1] - 1 else erste - 1)
  oben <- oben[n_gefuellt[oben] > 0]
  oben_text <- zeile_text(oben)
  # „zurück zum Inhaltsverzeichnis“ ist ein Link, kein Titel
  link <- grepl("^(zurück|zurueck|back)\\b", oben_text, ignore.case = TRUE)
  oben <- oben[!link]
  oben_text <- oben_text[!link]
  # Der Titel: die letzte Zeile mit nur einer Zelle, aber nicht „in 1.000“
  einzeln <- n_gefuellt[oben] == 1
  lang <- which(einzeln & nchar(oben_text) >= 20)
  t <- if (length(lang)) max(lang) else if (any(einzeln)) max(which(einzeln)) else 0L
  titel <- if (t > 0) oben_text[t]
  vorspann <- oben_text[seq_along(oben_text) > t]

  # Fußnoten ----
  unten <- which(seq_len(m) > letzte & n_gefuellt > 0)
  fuss <- zeile_text(unten)
  fuss <- fuss[!grepl("^(hinweise?|anmerkung(en)?|fußnoten?|erläuterung(en)?)\\s*:?$", fuss, ignore.case = TRUE)]
  # Eine Zeile, die klein anfängt, setzt die vorige fort
  weiter <- grepl("^[a-zäöüß]", fuss) & seq_along(fuss) > 1
  fuss <- vapply(split(fuss, cumsum(!weiter)), paste, character(1), collapse = " ", USE.NAMES = FALSE)

  # Eine einfache Tabelle: Kopf in der ersten Zeile, Daten bis zum Ende, keine Zeichen
  spalten <- which(colSums(gefuellt[c(kopf, zeilen), , drop = FALSE]) > 0)
  einfach <- length(kopf) == 1 && kopf == 1 && letzte == max(belegt) && !any(z$zeichen[zeilen, spalten])

  list(titel = titel, hinweise = c(vorspann, fuss), kopf = kopf, zeilen = zeilen, spalten = spalten, amtlich = !einfach)
}


# Aufräumen: aus den erkannten Zeilen eine Tabelle ----

dav_blatt_tabelle <- function(z, erkannt) {
  zeilen <- erkannt$zeilen
  spalten <- erkannt$spalten

  # Werte ----
  # Zahl wird eine Spalte, in der nur Zahlen und Zeichen stehen
  werte <- lapply(spalten, function(j) {
    t <- z$text[zeilen, j]
    zahlig <- is.na(t) | z$zahl[zeilen, j] | z$zeichen[zeilen, j]
    if (all(zahlig) && any(z$zahl[zeilen, j])) z$wert[zeilen, j] else t
  })
  ist_zahl <- vapply(werte, is.numeric, logical(1))

  # Gliederung ----
  # Beschriftung sind die Textspalten links vor der ersten Zahlenspalte
  beschriftung <- seq_len(match(TRUE, c(ist_zahl, TRUE)) - 1L)
  zeilenart <- dav_blatt_zeilenart(werte[beschriftung], length(zeilen))
  werte[beschriftung] <- dav_blatt_auffuellen(werte[beschriftung])

  # Ausgeben ----
  names(werte) <- dav_blatt_spaltennamen(z$text[erkannt$kopf, spalten, drop = FALSE])
  tabelle <- tibble::as_tibble(werte)
  if (any(zeilenart != "Einzelwert")) tabelle$zeilenart <- zeilenart

  im_zahlenteil <- z$zeichen[zeilen, spalten[ist_zahl], drop = FALSE]
  zeichen <- table(z$text[zeilen, spalten[ist_zahl], drop = FALSE][im_zahlenteil])
  anzahl <- as.integer(zeichen)
  names(anzahl) <- names(zeichen)
  attr(tabelle, "titel") <- erkannt$titel
  attr(tabelle, "hinweise") <- erkannt$hinweise
  attr(tabelle, "zeichen") <- anzahl
  tabelle
}

# Kopfzeilen zu einem Namen je Spalte. Eine Zelle gilt nach rechts bis zur nächsten, aber nicht über eine Grenze
# der Zeile darüber hinaus: So bekommen verbundene Zellen ihren Namen über allen Spalten darunter
dav_blatt_spaltennamen <- function(kopf) {
  k <- ncol(kopf)
  # „Darunter Euro 6“ oben im Kopf gehört zur Spalte links davon: „Benzin insgesamt“ wird „Benzin · Darunter Euro 6“
  if (nrow(kopf) > 0) {
    oben <- kopf[1, ]
    links <- NA_character_
    for (j in seq_len(k)) {
      if (is.na(oben[j])) next
      if (!grepl("^darunter\\b", oben[j], ignore.case = TRUE)) {
        links <- trimws(sub("\\s*insgesamt$", "", oben[j], ignore.case = TRUE))
      } else if (!is.na(links) && nzchar(links)) {
        kopf[1, j] <- paste(links, oben[j], sep = " \u00b7 ")
      }
    }
  }
  teile <- matrix(NA_character_, nrow(kopf), k)
  grenze <- c(TRUE, rep(FALSE, k - 1L))
  for (r in seq_len(nrow(kopf))) {
    aktuell <- NA_character_
    for (j in seq_len(k)) {
      if (grenze[j]) aktuell <- NA_character_
      if (!is.na(kopf[r, j])) aktuell <- kopf[r, j]
      teile[r, j] <- aktuell
    }
    grenze <- grenze | !is.na(kopf[r, ])
  }
  namen <- vapply(seq_len(k), function(j) {
    x <- teile[, j]
    paste(unique(x[!is.na(x)]), collapse = " · ")
  }, character(1))

  # „Personen-kraftwagen“ war ein Umbruch; „Plug-in“ und „Ein- und Ausfuhr“ bleiben
  namen <- gsub("(?<=[a-zäöüß]{2})-\\s*(?!(und|oder|bzw|bis|sowie)\\b)(?=[a-zäöüß]{3})", "",
                namen, perl = TRUE)
  namen[!nzchar(namen)] <- paste("Spalte", which(!nzchar(namen)))
  for (doppelt in unique(namen[duplicated(namen)])) {
    welche <- which(namen == doppelt)
    namen[welche[-1]] <- sprintf("%s (%d)", doppelt, seq_along(welche)[-1])
  }
  namen
}

# Eine leere Beschriftung bekommt die von oben, wenn weiter rechts in der Zeile eine steht
dav_blatt_auffuellen <- function(spalten) {
  b <- length(spalten)
  for (p in seq_len(b - 1L)) {
    x <- spalten[[p]]
    rechts <- Reduce(`|`, lapply(spalten[(p + 1L):b], Negate(is.na)))
    von_oben <- c(NA, x)[cummax(ifelse(is.na(x), 0L, seq_along(x))) + 1L]
    luecke <- is.na(x) & rechts
    x[luecke] <- von_oben[luecke]
    spalten[[p]] <- x
  }
  spalten
}

# Was eine Zeile ist, an ihrer Beschriftung erkannt (QUELLEN.md Q20)
dav_blatt_zeilenart <- function(beschriftung, n) {
  trifft <- function(muster) {
    treffer <- vapply(beschriftung, function(x) grepl(muster, x, ignore.case = TRUE, perl = TRUE), logical(n))
    rowSums(matrix(treffer, nrow = n)) > 0
  }
  art <- rep("Einzelwert", n)
  art[trifft("\\b(insgesamt|zusammen|gesamt|summe|total)\\b")] <- "Summe"
  art[trifft("durchschnitt|mittelwert|\\bmedian\\b")] <- "Mittelwert"
  art[trifft("^(darunter\\b|dar\\.)")] <- "darunter"
  art
}


# Datei und Blätter ----

dav_blatt_pfad <- function(pfad) {
  if (!is.character(pfad) || length(pfad) != 1 || is.na(pfad)) stop("`pfad` muss ein Dateipfad sein.", call. = FALSE)
  if (!file.exists(pfad)) stop(dav_tabelle_datei_fehlt(pfad), call. = FALSE)
  normalizePath(pfad, mustWork = TRUE)
}

dav_blatt_art <- function(pfad) {
  endung <- tolower(tools::file_ext(pfad))
  if (endung %in% c("xlsx", "xlsm", "xls")) return("excel")
  if (endung %in% c("ods", "fods")) return("ods")
  stop(sprintf("Blätter gibt es nur in Excel und ODS, nicht in „.%s“.", endung), call. = FALSE)
}

dav_blatt_namen <- function(pfad, art) {
  if (art == "excel") readxl::excel_sheets(pfad) else readODS::list_ods_sheets(pfad)
}

dav_blaetter_lesen <- function(pfad, art, namen) {
  zeilen <- lapply(namen, function(name) {
    z <- dav_blatt_zellen(pfad, art, name, n_max = dav_blatt_probe)
    erkannt <- dav_blatt_erkennen(z)
    tabelle <- if (!is.null(erkannt) && erkannt$amtlich) {
      "amtlich"
    } else if (sum(rowSums(!is.na(z$text)) >= 2) >= 2) {
      "einfach"
    } else {
      "keine"
    }
    tibble::tibble(blatt = name, titel = if (tabelle == "amtlich") erkannt$titel %||% NA_character_ else NA_character_,
                   tabelle = tabelle)
  })
  dplyr::bind_rows(zeilen)
}

# Das erste Blatt, das eine amtliche Tabelle ist, sonst das erste mit einer Tabelle
dav_blatt_erstes <- function(blaetter) {
  for (art in c("amtlich", "einfach")) {
    if (any(blaetter$tabelle == art)) return(blaetter$blatt[blaetter$tabelle == art][1])
  }
  blaetter$blatt[1]
}
