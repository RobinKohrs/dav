# ============================================================================
# ACEA: Pkw-Neuzulassungen nach Antrieb, aus den monatlichen Pressemitteilungen
# ============================================================================

.ACEA_MEDIEN_URL <- "https://www.acea.auto/wp-json/wp/v2/media"

# Spaltenköpfe der Tabellen, ohne Fußnotenziffer (QUELLEN.md Q21)
.ACEA_ANTRIEBE <- c(
  "BATTERY ELECTRIC" = "BEV",
  "PLUG-IN HYBRID"   = "PHEV",
  "HYBRID ELECTRIC"  = "HEV",
  "OTHERS"           = "Sonstige",
  "PETROL"           = "Benzin",
  "DIESEL"           = "Diesel",
  "TOTAL"            = "Insgesamt"
)

.ACEA_SUMMEN <- c("EUROPEAN UNION", "EFTA", "EU + EFTA + UK")

.ACEA_MONATE_DE <- c(
  "J\u00e4nner", "Februar", "M\u00e4rz", "April", "Mai", "Juni",
  "Juli", "August", "September", "Oktober", "November", "Dezember"
)

# Anzahl wie "2,211,071"; Veränderungen wie "+63.3" oder "3.4" haben
# Vorzeichen oder Punkt und zählen nicht (QUELLEN.md Q22)
.ACEA_ZAHL <- "^[0-9][0-9,]*$"

# Strich für "keine Angabe", in der PDF meist das Zeichen U+A7F7 (QUELLEN.md Q23)
.ACEA_STRICH <- "^[-\u2013\u2014\ua7f7]$"


#' Pkw-Neuzulassungen in Europa nach Antrieb (ACEA, monatlich)
#'
#' Holt die monatlichen Pkw-Neuzulassungen nach Antriebsart für die
#' EU-Länder, Island, Norwegen, die Schweiz und das Vereinigte Königreich aus
#' den Pressemitteilungen „New car registrations …“ des Herstellerverbands
#' ACEA. Je Monat gibt es eine PDF mit zwei Tabellen, eine für den Monat und
#' eine für Jänner bis zu diesem Monat; beide stehen in der Ergebnistabelle,
#' jeweils mit dem Vorjahr, wie ACEA es abdruckt.
#'
#' ACEA veröffentlicht seit 2023 nur noch PDFs, keine Excel-Dateien. Die
#' Funktion sucht die PDF über die Medienliste der ACEA-Website, nimmt bei
#' mehreren Fassungen eines Monats die zuletzt hochgeladene und liest die
#' Tabellen mit `pdftools`. Nicht jeder Monat hat eine eigene
#' Pressemitteilung: Für Juli 2026 gibt es keine, die Zahlen stecken nur in
#' „Jänner bis August“. Gelesen werden die PDFs ab September 2023.
#'
#' Die Zahlen des laufenden Jahres sind laut ACEA vorläufig. Spätere
#' Pressemitteilungen können frühere Monate berichtigen, auch die
#' Vorjahreswerte.
#'
#' Antriebe: `BEV` (batterieelektrisch), `PHEV` (Plug-in-Hybrid), `HEV`
#' (Voll- und Mildhybride), `Sonstige` (Brennstoffzelle, Erdgas, Autogas,
#' E85 und andere), `Benzin`, `Diesel` und `Insgesamt`. Ein Strich, eine
#' leere Zelle oder „########“ in der PDF wird `NA`; Lettland etwa weist
#' Hybride nicht eigens aus.
#'
#' @param jahr Jahr der Zulassungen. `NULL` (Standard) ist das laufende Jahr.
#' @param monat Monat oder Monate als Zahl, z. B. `10` oder `1:6`. `NULL`
#'   (Standard) holt alle Monate, die für `jahr` erschienen sind. Ein Monat,
#'   zu dem es keine Pressemitteilung gibt, bricht mit einer Liste der
#'   erschienenen Monate ab.
#' @param datei Pfad zu einer schon geladenen ACEA-PDF. Dann wird nichts
#'   heruntergeladen und `jahr` und `monat` kommen aus der PDF.
#'
#' @return Ein `tibble`, eine Zeile je Land, Jahr, Zeitraum und Antrieb:
#' \describe{
#'   \item{`land`}{Land oder Summe, wie in der PDF (englisch).}
#'   \item{`gruppe`}{`"EU"`, `"EFTA"`, `"UK"` oder `"EU + EFTA + UK"`.}
#'   \item{`ebene`}{`"land"` oder `"summe"` (EUROPEAN UNION, EFTA,
#'     EU + EFTA + UK). Wer über Länder summiert, filtert vorher
#'     `ebene == "land"`.}
#'   \item{`jahr`}{Jahr der Zahl: das Berichtsjahr oder das Vorjahr.}
#'   \item{`monat`}{Berichtsmonat als Zahl.}
#'   \item{`zeitraum`}{`"monat"` (nur dieser Monat) oder `"jahr_bisher"`
#'     (Jänner bis Berichtsmonat).}
#'   \item{`antrieb`}{siehe oben.}
#'   \item{`anzahl`}{Neuzulassungen, ganze Zahl.}
#'   \item{`quelle`}{Link zur PDF oder der Pfad aus `datei`.}
#' }
#'
#' @source ACEA (European Automobile Manufacturers' Association),
#'   Pressemitteilungen zu den Pkw-Neuzulassungen, auf Basis der nationalen
#'   Verbände, der ACEA-Mitglieder und von Mobility Global.
#'   \url{https://www.acea.auto/nav/?content=press-releases},
#'   z. B. \url{https://www.acea.auto/files/Press_release_car_registrations_October_2026.pdf}
#' @seealso [statistik_kfz_neuzulassungen()] für Österreich,
#'   [kba_neuzulassungen()] für Deutschland
#'
#' @importFrom dplyr bind_rows case_when if_else
#' @importFrom cli cli_abort
#' @export
#' @examples
#' \dontrun{
#' # Oktober 2026: Monat und Jänner bis Oktober
#' okt <- acea_neuzulassungen(2026, 10)
#'
#' # Anteil der Elektroautos in der EU, Jänner bis Oktober 2026
#' eu <- okt[okt$land == "EUROPEAN UNION" & okt$zeitraum == "jahr_bisher" &
#'   okt$jahr == 2026, ]
#' eu$anzahl[eu$antrieb == "BEV"] / eu$anzahl[eu$antrieb == "Insgesamt"]
#'
#' # Alle erschienenen Monate 2026
#' acea_neuzulassungen(2026)
#' }
acea_neuzulassungen <- function(jahr = NULL, monat = NULL, datei = NULL) {
  if (!requireNamespace("pdftools", quietly = TRUE)) {
    cli::cli_abort("Dafür braucht es das Paket {.pkg pdftools}: {.code install.packages(\"pdftools\")}")
  }

  if (!is.null(datei)) {
    return(.acea_lesen(pdftools::pdf_text(datei), quelle = datei))
  }

  if (is.null(jahr)) jahr <- as.integer(format(Sys.Date(), "%Y"))
  pdfs <- .acea_pdfs(jahr)
  if (is.null(monat)) monat <- sort(pdfs$monat)

  fehlt <- setdiff(monat, pdfs$monat)
  if (length(fehlt) > 0) {
    fehlt <- .ACEA_MONATE_DE[fehlt]
    erschienen <- .ACEA_MONATE_DE[sort(pdfs$monat)]
    cli::cli_abort(c(
      "Keine ACEA-Pressemitteilung für {fehlt} {jahr}.",
      "i" = "Erschienen sind: {erschienen}."
    ))
  }

  urls <- pdfs$url[match(monat, pdfs$monat)]
  dplyr::bind_rows(lapply(urls, .acea_laden))
}


# Holen ----

# Alle Pressemitteilungs-PDFs eines Jahres, je Monat die zuletzt hochgeladene (QUELLEN.md Q25)
.acea_pdfs <- function(jahr) {
  medien <- httr2::request(.ACEA_MEDIEN_URL) |>
    httr2::req_user_agent("davR") |>
    httr2::req_url_query(
      search    = paste("car_registrations", jahr),
      mime_type = "application/pdf",
      per_page  = 100,
      `_fields` = "source_url,date"
    ) |>
    httr2::req_perform() |>
    httr2::resp_body_json(simplifyVector = TRUE)

  if (length(medien) == 0) {
    cli::cli_abort("Bei ACEA gibt es keine Pressemitteilung zu den Neuzulassungen {jahr}.")
  }

  # z. B. Press_release_car_registrations_October_2026.pdf, _January_2025_rev.pdf,
  # Dezember auch als _full_year_2023.pdf
  muster <- paste0(
    "car_registrations[_-](", paste(month.name, collapse = "|"), "|full_year)[_-]", jahr
  )
  name <- regmatches(medien$source_url, regexec(muster, medien$source_url))
  name <- vapply(name, function(n) if (length(n) == 2) n[2] else NA_character_, character(1))

  pdfs <- data.frame(
    url   = medien$source_url,
    datum = medien$date,
    monat = match(name, c(month.name, "full_year"))
  )
  pdfs$monat[pdfs$monat == 13] <- 12L
  pdfs <- pdfs[!is.na(pdfs$monat), ]

  pdfs <- pdfs[order(pdfs$datum, decreasing = TRUE), ]
  pdfs[!duplicated(pdfs$monat), c("monat", "url")]
}

.acea_laden <- function(url) {
  pdf <- tempfile(fileext = ".pdf")
  on.exit(unlink(pdf))
  httr2::request(url) |>
    httr2::req_user_agent("davR") |>
    httr2::req_perform(path = pdf)
  .acea_lesen(pdftools::pdf_text(pdf), quelle = url)
}


# Lesen ----

# seiten: Text der PDF, eine Seite je Element (pdftools::pdf_text)
.acea_lesen <- function(seiten, quelle = NA_character_) {
  tabellen <- seiten[grepl("BY MARKET AND POWER SOURCE", seiten)]
  if (length(tabellen) == 0) {
    cli::cli_abort("Keine Tabelle nach Antrieb in der PDF gefunden: {quelle}")
  }

  ergebnis <- dplyr::bind_rows(lapply(tabellen, .acea_tabelle))
  ergebnis$quelle <- quelle
  ergebnis
}

# Eine Seite: Kopf mit den Antrieben, darunter Monat und Jahre, dann je Land
# eine Zeile bis zur ersten Leerzeile
.acea_tabelle <- function(seite) {
  zeilen <- strsplit(seite, "\n")[[1]]

  zeitraum <- if (any(grepl("MONTHLY", zeilen))) "monat" else "jahr_bisher"

  kopf <- grep("BATTERY ELECTRIC", zeilen)[1]
  antriebe <- strsplit(trimws(zeilen[kopf]), "\\s{2,}")[[1]]
  antriebe <- unname(.ACEA_ANTRIEBE[sub("[0-9]+$", "", antriebe)])

  # "October" auf der Monatsseite, "Jan-Oct" auf der Seite Jänner bis Monat
  monatskopf <- strsplit(trimws(zeilen[kopf + 1]), "\\s+")[[1]][1]
  monat <- match(substr(sub(".*-", "", monatskopf), 1, 3), month.abb)

  # "2026  2025  26/25  2026  2025  26/25 …": je Antrieb Berichtsjahr und Vorjahr
  spalten <- .acea_woerter(zeilen[kopf + 2])
  spalten <- spalten[grepl("^[0-9]{4}$", spalten$wort), ]

  rest <- zeilen[-seq_len(kopf + 2)]
  leer <- match(TRUE, trimws(rest) == "", nomatch = length(rest) + 1)
  laender <- rest[seq_len(leer - 1)]

  tabelle <- dplyr::bind_rows(lapply(laender, .acea_zeile, spalten = spalten))
  tabelle$jahr     <- as.integer(spalten$wort[tabelle$spalte])
  tabelle$antrieb  <- rep(antriebe, each = 2)[tabelle$spalte]
  tabelle$monat    <- monat
  tabelle$zeitraum <- zeitraum

  # Länder stehen über ihrer Summe: EU-Länder, EUROPEAN UNION, EFTA-Länder, EFTA, UK (QUELLEN.md Q26)
  eu_ende <- max(which(tabelle$land == "EUROPEAN UNION"))
  tabelle$gruppe <- dplyr::case_when(
    tabelle$land == "EU + EFTA + UK" ~ "EU + EFTA + UK",
    tabelle$land == "United Kingdom" ~ "UK",
    seq_len(nrow(tabelle)) <= eu_ende ~ "EU",
    TRUE ~ "EFTA"
  )
  tabelle$ebene <- dplyr::if_else(tabelle$land %in% .ACEA_SUMMEN, "summe", "land")

  tabelle[c("land", "gruppe", "ebene", "jahr", "monat", "zeitraum", "antrieb", "anzahl")]
}

# Eine Länderzeile: Name, dann die Zahlen, jede rechtsbündig unter ihrer
# Jahreszahl. Leere Zellen, Striche und "########" bleiben NA (QUELLEN.md Q23).
.acea_zeile <- function(zeile, spalten) {
  woerter <- .acea_woerter(zeile)
  ist_zahl <- grepl(.ACEA_ZAHL, woerter$wort)
  ist_wert <- ist_zahl | grepl(.ACEA_STRICH, woerter$wort) | grepl("^#+$", woerter$wort)
  erster_wert <- match(TRUE, ist_wert)

  werte <- woerter[ist_zahl, ]
  spalte <- vapply(werte$ende, function(e) which.min(abs(spalten$ende - e)), integer(1))

  anzahl <- rep(NA_integer_, nrow(spalten))
  anzahl[spalte] <- as.integer(gsub(",", "", werte$wort))

  tibble::tibble(
    land   = paste(woerter$wort[seq_len(erster_wert - 1)], collapse = " "),
    spalte = seq_len(nrow(spalten)),
    anzahl = anzahl
  )
}

# Wörter einer Textzeile und die Stelle ihres letzten Zeichens
.acea_woerter <- function(zeile) {
  treffer <- gregexpr("\\S+", zeile)[[1]]
  data.frame(
    wort = regmatches(zeile, list(treffer))[[1]],
    ende = as.integer(treffer + attr(treffer, "match.length") - 1)
  )
}
