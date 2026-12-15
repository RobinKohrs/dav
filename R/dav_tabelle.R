#' Eine Tabelle ansehen, durchsuchen und mit Claude filtern oder auszählen
#'
#' Öffnet einen Data Frame als schnelle, interaktive Tabelle im Browser oder im
#' Viewer von RStudio und Positron. Die Suche ist unscharf und geht über alle
#' Spalten: fehlende Umlaute, einzelne Tippfehler und Kürzel aus
#' Buchstabenfolgen („stmk“ für „Steiermark“) finden trotzdem. Ein Klick auf
#' einen Spaltenkopf sortiert, mit Shift nach mehreren Spalten. Über jeder
#' Spalte zeigt eine kleine Grafik, wie sich die Werte verteilen und welche
#' davon gerade zu sehen sind. Ein Klick auf eine Zeile zeigt sie ganz.
#'
#' Der Trichter im Kopf einer Textspalte (oder ein Klick auf ihre kleine
#' Grafik) listet ihre Werte mit Anzahl zum Abhaken, mit Suche, „Alle“ und
#' „nur“. Innerhalb einer Spalte gilt jeder angehakte Wert, über mehrere
#' Spalten müssen alle passen. Der Wertefilter gilt auch für „KI fragen“: R
#' wendet ihn an, bevor Claudes Filter und Auswertung rechnen, und rechnet
#' beides ohne neue Frage nach, wenn sich die Auswahl ändert. Der kopierte
#' R-Code beginnt dann mit `dplyr::filter(spalte %in% c(...))`.
#'
#' Mit „KI fragen“ (oder ⌥K) beschreibst du in eigenen Worten, welche Zeilen du
#' sehen willst, etwa „Gemeinden in Tirol mit mehr als 10.000 Einwohnern“.
#' Claude Code übersetzt die Frage in einen R-Ausdruck für `dplyr::filter()`,
#' davR prüft ihn gegen eine Liste erlaubter Funktionen und wertet ihn in R auf
#' dem ganzen Datensatz aus. Die Tabelle zeigt den Ausdruck, damit du siehst,
#' was gefiltert wurde, und kopiert ihn auf Wunsch als R-Code. Eine
#' Anschlussfrage („davon nur die in Innsbruck-Land“) verfeinert den Filter.
#'
#' Fragen nach Zahlen („wie viele je Bundesland?“, „mittlere Einwohnerzahl der
#' zehn größten Bezirke“) beantwortet Claude mit einer Auswertung: was je
#' Gruppe berechnet wird, wie mit `dplyr::group_by()` und `dplyr::summarise()`,
#' dazu Sortierung und höchstens wie viele Zeilen. Jeder Ausdruck darin läuft
#' durch dieselbe Prüfung, R rechnet über alle (gefilterten) Zeilen. Das
#' Ergebnis steht als kleine Tabelle in der Karte, „Ergebnis kopieren“ legt es
#' für Excel in die Zwischenablage, „R-Code kopieren“ die ganze Pipeline.
#'
#' An Claude gehen nur Spaltennamen, Typen und einige Beispielwerte, nie der
#' ganze Datensatz.
#'
#' Suche:
#' * Mehrere Wörter müssen alle vorkommen, in beliebigen Spalten.
#' * `spalte:wert` sucht nur in einer Spalte (der Spaltenname darf abgekürzt sein).
#' * `spalte>5000`, `spalte<=2020-01-01`, `spalte=Wien`, `spalte!=Wien` vergleichen.
#' * `-wort` schließt Zeilen mit diesem Wort aus (auch `-2023`), `"genaue Wendung"` sucht ohne Unschärfe.
#' * Ein Datum meint den ganzen Tag (`datum>2023-06-01` ab dem 2. Juni), mit Uhrzeit
#'   ist es ein Zeitpunkt wie in R (`zeit>2024-03-01 09:00` nimmt 09:00:30 mit).
#'
#' Tasten: `/` oder ⌘K springt in die Suche, ⌥K wechselt zwischen Suchen und
#' KI, Esc leert die Eingabe, ↑/↓ blättern in der Zeilenansicht.
#'
#' Manche Spalten zeigt die Tabelle umgewandelt: Listen, Matrizen und
#' verschachtelte Data Frames als Text, `units` und `difftime` als Zahl mit
#' Einheit, `integer64` als Zahl (als Text, wenn die Werte für den Browser zu
#' groß sind), SPSS- und Stata-Spalten mit Labels (`haven_labelled`) mit ihren
#' Codes. Eine Faktorstufe `NA` gilt als fehlender Wert.
#'
#' @param daten Ein Data Frame, Tibble oder sf-Objekt. Die Geometrie wird
#'   ausgeblendet, [dav_tabelle_zeilen()] gibt sie mit zurück.
#' @param titel Überschrift. Standard ist der Name des Objekts.
#' @param ansicht `"browser"` (Standard) oder `"viewer"` für den Viewer von
#'   RStudio oder Positron.
#' @param ki „KI fragen“ anbieten (Filter und Auswertungen). Braucht Claude Code (`claude`) auf diesem
#'   Rechner; den Pfad findet davR selbst oder über `options(davR.claude = "…")`.
#' @param modell Modell, das die Fragen übersetzt.
#' @param beispielwerte Beispielwerte der Spalten an Claude schicken. Ohne sie
#'   kennt Claude nur Namen und Typen und trifft Schreibweisen schlechter.
#' @param port Port des lokalen Servers. Standard ist ein freier Port.
#'
#' @return Unsichtbar ein Objekt der Klasse `dav_tabelle` mit der Adresse der
#'   Tabelle. Der Server läuft weiter, bis R endet oder [dav_tabelle_stopp()]
#'   ihn beendet. Ohne interaktive Sitzung (`Rscript`) wartet die Funktion, bis
#'   du sie abbrichst; mit `options(davR.tabelle_warten = FALSE)` startet sie
#'   nur den Server und kehrt sofort zurück. Beim Knitten (R Markdown, Quarto)
#'   öffnet sie keine Tabelle und gibt unsichtbar `NULL` zurück.
#' @seealso [dav_tabelle_zeilen()] holt die gerade sichtbaren Zeilen zurück
#'   nach R.
#' @export
#' @examples
#' \dontrun{
#' dav_tabelle(mtcars)
#'
#' bezirke <- dav_tabelle(geodata_vienna_bezirke, ansicht = "viewer")
#' # … in der Tabelle suchen oder Claude fragen, dann:
#' auswahl <- dav_tabelle_zeilen(bezirke)
#' }
dav_tabelle <- function(daten,
                        titel = NULL,
                        ansicht = c("browser", "viewer"),
                        ki = TRUE,
                        modell = "claude-opus-5-5", # QUELLEN.md Q4
                        beispielwerte = TRUE,
                        port = NULL) {
  objekt <- paste(deparse(substitute(daten), width.cutoff = 500L), collapse = " ")
  dav_tabelle_starten(daten, objekt, titel, match.arg(ansicht), ki, modell, beispielwerte, port)
}

# objekt ist der Code, der die Daten liefert: der Name in R oder der Aufruf, der eine Datei liest
# notizen: Hinweise zur Tabelle für den Browser; blaetter: list(liste, aktuell, lesen) bei Dateien mit mehreren Blättern
dav_tabelle_starten <- function(daten, objekt, titel, ansicht, ki, modell, beispielwerte, port, notizen = NULL, blaetter = NULL) {
  # Holen ----
  if (!is.data.frame(daten)) {
    stop("`daten` muss ein Data Frame sein, nicht ", class(daten)[1], ".", call. = FALSE)
  }
  stopifnot(
    is.logical(ki), length(ki) == 1,
    is.logical(beispielwerte), length(beispielwerte) == 1,
    is.character(modell), length(modell) == 1
  )
  if (is.null(titel)) titel <- if (nchar(objekt) <= 60) objekt else "Tabelle"

  # Beim Knitten würde der Server das Rendern für immer aufhalten
  if (isTRUE(getOption("knitr.in.progress"))) {
    message("dav_tabelle() ist interaktiv und läuft beim Knitten nicht.")
    return(invisible(NULL))
  }

  # Aufbereiten ----
  claude <- if (isTRUE(ki)) dav_tabelle_claude_finden() else NULL
  ki_status <- list(
    an = !is.null(claude),
    modell = modell,
    grund = if (!isTRUE(ki)) {
      "Der KI-Filter ist ausgeschaltet (ki = FALSE)."
    } else if (is.null(claude)) {
      "Claude Code nicht gefunden. Installiere es oder setze options(davR.claude = \"/pfad/zu/claude\")."
    }
  )

  # Ausgeben ----
  tab <- new.env(parent = emptyenv())
  tab$schluessel <- paste(as.character(dav_tabelle_zufall(12)), collapse = "")
  tab$claude <- claude
  tab$modell <- modell
  tab$beispielwerte <- beispielwerte
  tab$ki_status <- ki_status
  tab$blaetter <- blaetter
  tab$blatt <- blaetter$aktuell
  aufbereitet <- dav_tabelle_laden(tab, daten, objekt, titel, notizen)

  server <- dav_tabelle_server_starten(tab, port)
  tab$server <- server$server
  tab$url <- server$url
  assign(tab$schluessel, tab, envir = .dav_tabellen)
  assign(".letzte", tab$schluessel, envir = .dav_tabellen)

  message(sprintf(
    "dav_tabelle: %s Zeilen, %s Spalten (%s)%s · KI: %s\n%s",
    dav_tabelle_zahl(nrow(daten)), dav_tabelle_zahl(ncol(aufbereitet$daten)),
    dav_tabelle_groesse(length(tab$kopf) + length(tab$bin)),
    if (length(aufbereitet$hinweise)) paste0(" · ", paste(aufbereitet$hinweise, collapse = " · ")) else "",
    if (ki_status$an) modell else "aus",
    tab$url
  ))

  dav_tabelle_oeffnen(tab$url, ansicht)

  ergebnis <- structure(list(schluessel = tab$schluessel, url = tab$url), class = "dav_tabelle")

  # Ohne interaktive Sitzung bedient nur diese Schleife den Server
  if (getOption("davR.tabelle_warten", !interactive())) {
    message("Läuft, bis du abbrichst (Strg+C).")
    while (exists(tab$schluessel, envir = .dav_tabellen, inherits = FALSE)) httpuv::service(100)
  }

  invisible(ergebnis)
}

# Daten in die Tabelle legen: beim Start und bei jedem Wechsel des Blatts. Suche, Filter und KI fangen neu an
dav_tabelle_laden <- function(tab, daten, objekt, titel, notizen = NULL) {
  aufbereitet <- dav_tabelle_aufbereiten(daten)
  stopifnot(
    nrow(aufbereitet$daten) == nrow(daten),
    length(aufbereitet$namen_original) == ncol(aufbereitet$daten),
    all(names(aufbereitet$umgewandelt) %in% names(aufbereitet$daten))
  )
  zusatz <- list(notizen = notizen)
  if (!is.null(tab$blaetter)) zusatz <- c(zusatz, list(blatt = tab$blatt, blaetter = tab$blaetter$liste))
  paket <- dav_tabelle_daten_bauen(aufbereitet, titel, objekt, tab$ki_status, zusatz)

  tab$original <- dav_tabelle_kopie(daten)
  tab$daten <- aufbereitet$daten
  tab$zeilennamen <- aufbereitet$zeilennamen
  tab$namen_original <- aufbereitet$namen_original
  tab$umgewandelt <- aufbereitet$umgewandelt
  tab$objekt <- objekt
  tab$titel <- titel
  tab$kopf <- paket$kopf
  tab$bin <- paket$bin
  tab$stand <- list(zeilen = NULL, suche = "", werte = "", ki = NULL, sortierung = "")
  tab$ki_cache <- new.env(parent = emptyenv())
  tab$ki_spalten <- NULL
  invisible(aufbereitet)
}

# Der Browser nennt in jeder Anfrage das Blatt, das er zeigt; ist es ein anderes als in R, wird es gelesen
dav_tabelle_blatt_waehlen <- function(tab, name) {
  if (is.null(tab$blaetter) || is.null(name) || identical(name, tab$blatt)) return(invisible(FALSE))
  if (!name %in% tab$blaetter$liste$blatt) stop(sprintf("Ein Blatt „%s“ gibt es in dieser Datei nicht.", name), call. = FALSE)
  try(dav_tabelle_ki_abbrechen(tab), silent = TRUE)
  gelesen <- tab$blaetter$lesen(name)
  tab$blatt <- name
  dav_tabelle_laden(tab, gelesen$daten, gelesen$code, gelesen$titel, gelesen$notizen)
  invisible(TRUE)
}

# ?blatt=FZ+8.3 aus der Adresse; + ist ein Leerzeichen
dav_tabelle_anfrage_blatt <- function(abfrage) {
  teile <- strsplit(sub("^\\?", "", abfrage %||% ""), "&", fixed = TRUE)[[1]]
  teile <- teile[startsWith(teile, "blatt=")]
  if (!length(teile)) return(NULL)
  name <- httpuv::decodeURIComponent(gsub("+", " ", substring(teile[1], 7L), fixed = TRUE))
  Encoding(name) <- "UTF-8"
  name
}


#' Die gerade sichtbaren Zeilen einer Tabelle zurück nach R holen
#'
#' Gibt die Zeilen zurück, die in einer mit [dav_tabelle()] geöffneten Tabelle
#' gerade zu sehen sind, in der angezeigten Reihenfolge, mit allen Spalten des
#' ursprünglichen Objekts (bei sf-Objekten mit Geometrie). Ohne Suche, Filter
#' und Sortierung ist das der ganze Datensatz.
#'
#' @param tabelle Das Ergebnis von [dav_tabelle()]. Standard ist die Tabelle,
#'   die zuletzt geöffnet oder im Browser benutzt wurde.
#' @return Die Zeilen als Objekt derselben Klasse wie die Eingabe.
#' @export
dav_tabelle_zeilen <- function(tabelle = NULL) {
  # Holen ----
  tab <- dav_tabelle_holen(tabelle)
  n <- nrow(tab$original)
  stand <- tab$stand

  offen <- setdiff(ls(.dav_tabellen, all.names = TRUE), ".letzte")
  if (is.null(tabelle) && length(offen) > 1) {
    message(sprintf("dav_tabelle_zeilen: %d Tabellen offen, genommen ist die zuletzt benutzte: „%s“ (%s)",
                    length(offen), tab$titel, tab$url))
  }
  if (!is.null(stand$fehler)) {
    stop("Der Browser hat zuletzt einen ungültigen Stand geschickt (", stand$fehler, "). ",
         "Ändere die Ansicht im Browser und versuch es noch einmal.", call. = FALSE)
  }

  if (is.null(stand$zeilen)) {
    message(sprintf("dav_tabelle_zeilen: alle %s Zeilen (keine Suche, kein Filter, keine Sortierung)", dav_tabelle_zahl(n)))
    return(dav_tabelle_kopie(tab$original))
  }

  # Prüfen ----
  zeilen <- stand$zeilen
  stopifnot(is.integer(zeilen), !anyNA(zeilen), all(zeilen >= 1L & zeilen <= n), !anyDuplicated(zeilen))

  # Ausgeben ----
  erg <- tab$original[zeilen, , drop = FALSE]
  stopifnot(nrow(erg) == length(zeilen))
  # Nach `[.data.frame` fehlt der Platz für neue Spalten, sonst warnt := beim ersten Mal
  if (inherits(erg, "data.table")) {
    erg <- tryCatch(getExportedValue("data.table", "setalloccol")(erg), error = function(e) erg)
  }

  wie <- c(
    if (nzchar(stand$suche %||% "")) sprintf("Suche „%s“", stand$suche),
    if (nzchar(stand$werte %||% "")) sprintf("Wertefilter %s", stand$werte),
    if (!is.null(stand$ki)) sprintf("KI-Filter %s", stand$ki),
    if (nzchar(stand$sortierung %||% "")) sprintf("sortiert nach %s", stand$sortierung)
  )
  message(sprintf(
    "dav_tabelle_zeilen: %s von %s Zeilen (%s)",
    dav_tabelle_zahl(length(zeilen)), dav_tabelle_zahl(n),
    if (length(wie)) paste(wie, collapse = ", ") else "wie im Browser"
  ))
  erg
}


#' Den Server einer Tabelle beenden
#'
#' @param tabelle Das Ergebnis von [dav_tabelle()]. Standard ist die Tabelle,
#'   die zuletzt geöffnet oder im Browser benutzt wurde.
#' @param alle Alle offenen Tabellen beenden.
#' @return Unsichtbar die Zahl der beendeten Tabellen.
#' @export
dav_tabelle_stopp <- function(tabelle = NULL, alle = FALSE) {
  schluessel <- if (isTRUE(alle)) {
    setdiff(ls(.dav_tabellen, all.names = TRUE), ".letzte")
  } else {
    dav_tabelle_holen(tabelle)$schluessel
  }
  for (s in schluessel) {
    tab <- get(s, envir = .dav_tabellen)
    try(dav_tabelle_ki_abbrechen(tab), silent = TRUE)
    # Der Server kann schon weg sein, etwa nach httpuv::stopAllServers()
    try(httpuv::stopServer(tab$server), silent = TRUE)
    rm(list = s, envir = .dav_tabellen)
  }
  invisible(length(schluessel))
}


#' @export
print.dav_tabelle <- function(x, ...) {
  laeuft <- exists(x$schluessel, envir = .dav_tabellen, inherits = FALSE)
  cat("<dav_tabelle>", x$url, if (laeuft) "" else "(beendet)", "\n")
  invisible(x)
}


# Offene Tabellen ----

# Damit dav_tabelle_zeilen() und dav_tabelle_stopp() sie finden; .onLoad hält es über load_all() hinweg
.dav_tabellen <- new.env(parent = emptyenv())

dav_tabelle_holen <- function(tabelle) {
  schluessel <- if (is.null(tabelle)) {
    offen <- setdiff(ls(.dav_tabellen, all.names = TRUE), ".letzte")
    if (!length(offen)) stop("Es ist keine Tabelle offen.", call. = FALSE)
    letzte <- get0(".letzte", envir = .dav_tabellen, inherits = FALSE)
    if (is.null(letzte) || !letzte %in% offen) {
      stop("Die zuletzt benutzte Tabelle ist schon beendet. Gib die Tabelle an, etwa dav_tabelle_zeilen(tab).",
           call. = FALSE)
    }
    letzte
  } else if (inherits(tabelle, "dav_tabelle")) {
    tabelle$schluessel
  } else {
    stop("`tabelle` muss ein Ergebnis von dav_tabelle() sein.", call. = FALSE)
  }
  if (!exists(schluessel, envir = .dav_tabellen, inherits = FALSE)) {
    stop("Diese Tabelle ist schon beendet.", call. = FALSE)
  }
  get(schluessel, envir = .dav_tabellen)
}


# Aufbereiten: Spalten vereinfachen ----

# Spalten so umbauen, dass Browser und KI-Filter dieselben einfachen Vektoren sehen
dav_tabelle_aufbereiten <- function(daten) {
  hinweise <- character()

  if (inherits(daten, "sf")) {
    geometrie <- attr(daten, "sf_column")
    daten <- sf::st_drop_geometry(daten)
    hinweise <- c(hinweise, sprintf("Geometrie „%s“ ausgeblendet", geometrie))
  }
  daten <- as.data.frame(daten, stringsAsFactors = FALSE, optional = TRUE)
  n_zeilen <- nrow(daten)

  # Namen: leere bekommen V<Nummer>, doppelte ein _1
  namen_original <- names(daten)
  namen_original[is.na(namen_original)] <- ""
  namen <- namen_original
  leer <- namen == ""
  namen[leer] <- paste0("V", which(leer))
  namen <- make.unique(namen, sep = "_")
  if (!identical(namen, names(daten))) {
    hinweise <- c(hinweise, "Spaltennamen eindeutig gemacht")
    names(daten) <- namen
  }

  # Zeilennamen wie bei mtcars werden zur ersten Spalte, bloße Nummern nicht
  zeilennamen <- .row_names_info(daten) > 0L && !all(grepl("^[0-9]+$", rownames(daten)))
  if (zeilennamen) {
    spalte_zn <- utils::tail(make.unique(c(namen, "zeilenname"), sep = "_"), 1)
    vorne <- data.frame(rownames(daten), stringsAsFactors = FALSE)
    names(vorne) <- spalte_zn
    daten <- cbind(vorne, daten)
    rownames(daten) <- NULL
    namen_original <- c(NA_character_, namen_original)
    hinweise <- c(hinweise, sprintf("Zeilennamen als Spalte „%s“", spalte_zn))
  }

  umgewandelt <- stats::setNames(character(), character())
  mit_labels <- character()
  for (i in seq_along(daten)) {
    x <- daten[[i]]
    name <- names(daten)[i]
    klasse <- class(x)[1]
    neu <- TRUE

    # Vorstufen: danach geht x durch die Kette unten wie eine gewöhnliche Spalte
    if (is.matrix(x) && ncol(x) == 1L) x <- x[, 1]
    if (inherits(x, "haven_labelled")) {
      # Codes bleiben, damit der R-Code auch am Original filtert; die Labels hängen für Claude dran
      labels <- attr(x, "labels")
      x <- as.vector(unclass(x))
      if (length(labels)) {
        attr(x, "dav_labels") <- labels
        mit_labels <- c(mit_labels, name)
      }
    }
    if (is.factor(x) && anyNA(levels(x))) {
      x <- factor(x, levels = levels(x)[!is.na(levels(x))], ordered = is.ordered(x))
      hinweise <- c(hinweise, sprintf("Stufe NA in „%s“ als fehlender Wert", name))
    }
    if (is.character(x) && any(dav_tabelle_text_kaputt(x))) {
      x <- dav_tabelle_text_heil(x)
      hinweise <- c(hinweise, sprintf("Ungültige Bytes in „%s“ als <xx>", name))
    }
    if (inherits(x, "integer64")) {
      x <- dav_tabelle_int64(x)
      if (is.character(x)) hinweise <- c(hinweise, sprintf("„%s“ als Text, die Zahlen sind für den Browser zu groß", name))
    }

    if (inherits(x, "POSIXlt")) {
      x <- as.POSIXct(x)
    } else if (inherits(x, "units")) {
      einheit <- as.character(attr(x, "units"))
      x <- as.numeric(x)
      attr(x, "dav_einheit") <- einheit
    } else if (inherits(x, "difftime") && !inherits(x, "hms")) {
      einheit <- attr(x, "units")
      x <- as.numeric(x)
      attr(x, "dav_einheit") <- einheit
    } else if (is.list(x) || is.matrix(x) || is.complex(x) || is.raw(x) || inherits(x, c("hms", "sfc"))) {
      x <- dav_tabelle_als_text(x)
    } else if (!is.atomic(x) || !(is.numeric(x) || is.character(x) || is.logical(x) || is.factor(x) ||
                                    inherits(x, c("Date", "POSIXct")))) {
      x <- as.character(x)
    } else if (identical(x, daten[[i]])) {
      neu <- FALSE
    }

    if (neu) {
      if (is.character(x)) x <- dav_tabelle_text_heil(x)
      daten[[i]] <- x
      umgewandelt[name] <- klasse
    }
  }
  if (length(mit_labels) == 1) hinweise <- c(hinweise, sprintf("„%s“ zeigt Codes statt Labels", mit_labels))
  if (length(mit_labels) > 1) hinweise <- c(hinweise, sprintf("%d Spalten zeigen Codes statt Labels", length(mit_labels)))

  stopifnot(nrow(daten) == n_zeilen, length(namen_original) == ncol(daten), !anyDuplicated(names(daten)))
  list(
    daten = daten, zeilennamen = zeilennamen, hinweise = hinweise,
    namen_original = namen_original, umgewandelt = umgewandelt
  )
}

# Listen, Matrizen und Exoten als lesbarer Text, eine Zeile je Wert
dav_tabelle_als_text <- function(x) {
  if (inherits(x, "sfc")) return(format(x, width = 80))
  if (is.data.frame(x)) {
    # Nicht über format(): bei Tibbles kommen da die gedruckten Zeilen heraus
    x <- as.data.frame(x)
    if (ncol(x) == 0) return(rep(NA_character_, nrow(x)))
    teile <- lapply(x, dav_tabelle_als_text_teil)
    return(do.call(paste, c(unname(teile), sep = " · ")))
  }
  if (is.matrix(x)) {
    if (ncol(x) == 0) return(rep(NA_character_, nrow(x)))
    teile <- lapply(seq_len(ncol(x)), function(j) dav_tabelle_als_text_teil(x[, j]))
    return(do.call(paste, c(teile, sep = " · ")))
  }
  if (is.list(x)) {
    # Alle Werte, damit Suche und KI-Filter sie finden; nur sehr lange Listen gekürzt
    text <- rep(NA_character_, length(x))
    laengen <- lengths(x)

    # Schnell: einfache Vektoren mit 1 bis 100 Werten, je Typ und Länge alle auf einmal
    typ <- vapply(x, function(wert) {
      if (is.object(wert)) "" else if (is.atomic(wert)) typeof(wert) else if (is.list(wert)) "list" else ""
    }, character(1), USE.NAMES = FALSE)
    einfach <- nzchar(typ) & typ != "list" & laengen >= 1 & laengen <= 100
    for (gruppe in split(which(einfach), paste(typ[einfach], laengen[einfach]))) {
      k <- laengen[[gruppe[[1]]]]
      roh <- unlist(x[gruppe], use.names = FALSE)
      werte <- matrix(dav_tabelle_text_heil(roh), ncol = k, byrow = TRUE)
      text[gruppe] <- if (k == 1) werte[, 1] else do.call(paste, c(lapply(seq_len(k), function(j) werte[, j]), sep = ", "))
      if (k == 1) text[gruppe[is.na(roh)]] <- NA_character_
    }
    lang <- which(einfach & nchar(text) > 500)
    text[lang] <- sprintf("%s … (%d Werte)", substr(text[lang], 1, 500), laengen[lang])

    # Verschachtelte Listen flach, alle auf einmal
    listen <- which(typ == "list" & laengen > 0)
    text[listen] <- dav_tabelle_als_text_listen(x[listen])

    # Der Rest einzeln: Faktoren, Daten, lange Vektoren, Tabellen
    rest <- which(!einfach & typ != "list" & laengen > 0)
    text[rest] <- vapply(x[rest], dav_tabelle_als_text_wert, character(1), USE.NAMES = FALSE)
    stopifnot(length(text) == length(x))
    return(text)
  }
  as.character(x)
}

# Ein Listenelement, das keine einfache Liste ist, als Text; eine Tabelle nur mit ihrer Größe
dav_tabelle_als_text_wert <- function(wert) {
  if (is.null(wert) || length(wert) == 0) return(NA_character_)
  if (is.data.frame(wert)) return(sprintf("<%s · %d × %d>", class(wert)[1], nrow(wert), ncol(wert)))
  if (inherits(wert, "POSIXlt")) wert <- as.POSIXct(wert)
  if (!is.atomic(wert)) return(sprintf("<%s · %d>", class(wert)[1], length(wert)))
  if (length(wert) == 1 && is.na(wert)) return(NA_character_)
  text <- paste(dav_tabelle_text_heil(utils::head(wert, 100)), collapse = ", ")
  if (length(wert) > 100 || nchar(text) > 500) text <- sprintf("%s … (%d Werte)", substr(text, 1, 500), length(wert))
  text
}

# Einfache Listen (ohne Klasse) flach als Text, Ebene für Ebene für alle zugleich, wie unlist().
# Faktoren und Daten so, wie sie gedruckt werden. Steckt eine Tabelle darin oder ist die Liste tiefer
# als 100 Ebenen, zeigt das Element nur seine Größe
dav_tabelle_als_text_listen <- function(listen) {
  n <- length(listen)
  besitzer <- rep(seq_len(n), lengths(listen))
  teile <- unlist(listen, recursive = FALSE, use.names = FALSE)
  if (is.null(teile)) teile <- list()
  offen <- rep(TRUE, length(teile))
  nur_groesse <- logical(n)
  # Zeilen ohne offene Teile kommen beiseite, sonst rechnet eine einzige tiefe Zeile jede Ebene über alle.
  # Erst ab der Hälfte der Teile, sonst kostet das Umkopieren mehr, als es spart
  beiseite <- list()
  for (ebene in seq_len(100)) {
    i <- which(offen)
    if (!length(i)) break
    liste <- vapply(teile[i], is.list, NA, USE.NAMES = FALSE)
    objekt <- vapply(teile[i], is.object, NA, USE.NAMES = FALSE)
    if (any(objekt)) {
      k <- i[objekt]
      tabelle <- vapply(teile[k], is.data.frame, NA, USE.NAMES = FALSE)
      nur_groesse[besitzer[k[tabelle]]] <- TRUE
      teile[k] <- lapply(teile[k], dav_tabelle_als_text_objekt)
      liste[objekt] <- FALSE
    }
    offen[] <- FALSE
    if (!any(liste)) break
    # Aufrufe und Umgebungen: lengths() zählt ihre Teile, unlist() lässt sie ganz, also vorher zu Text
    j <- i[!liste]
    atomar <- vapply(teile[j], is.atomic, NA, USE.NAMES = FALSE) | vapply(teile[j], is.null, NA, USE.NAMES = FALSE)
    fremd <- j[!atomar]
    if (length(fremd)) teile[fremd] <- lapply(teile[fremd], function(w) sprintf("<%s>", class(w)[1]))
    # Eine Ebene tiefer: Listen werden ihre Elemente; die sind noch zu prüfen, Vektoren nicht
    offen[i[liste]] <- TRUE
    laengen <- lengths(teile)
    besitzer <- rep(besitzer, laengen)
    offen <- rep(offen, laengen)
    teile <- unlist(teile, recursive = FALSE, use.names = FALSE)
    if (is.null(teile)) teile <- list()
    zeile_offen <- logical(n)
    zeile_offen[besitzer[offen]] <- TRUE
    fertig <- !zeile_offen[besitzer]
    if (any(fertig) && sum(fertig) * 2 >= length(fertig)) {
      beiseite[[length(beiseite) + 1]] <- list(teile = teile[fertig], besitzer = besitzer[fertig])
      teile <- teile[!fertig]
      besitzer <- besitzer[!fertig]
      offen <- offen[!fertig]
    }
  }
  # Tiefer als 100 Ebenen: nicht weiter auspacken
  nur_groesse[besitzer[offen]] <- TRUE
  teile[offen] <- list(NULL)

  # Wieder in der Reihenfolge der Zeilen; jede Zeile liegt ganz in einem Stück, order() ist stabil
  if (length(beiseite)) {
    teile <- c(unlist(lapply(beiseite, `[[`, "teile"), recursive = FALSE, use.names = FALSE), teile)
    besitzer <- c(unlist(lapply(beiseite, `[[`, "besitzer"), use.names = FALSE), besitzer)
    reihe <- order(besitzer, method = "radix")
    teile <- teile[reihe]
    besitzer <- besitzer[reihe]
  }
  stopifnot(length(teile) == length(besitzer))

  # Funktionen und Ähnliches lassen sich nicht zu Text machen
  werte <- unlist(teile, use.names = FALSE)
  if (!is.null(werte) && !is.atomic(werte)) {
    fremd <- !vapply(teile, function(w) is.null(w) || is.atomic(w), NA, USE.NAMES = FALSE)
    teile[fremd] <- lapply(teile[fremd], function(w) sprintf("<%s>", class(w)[1]))
    werte <- unlist(teile, use.names = FALSE)
  }
  anzahl <- tabulate(rep(besitzer, lengths(teile)), n)
  text <- dav_tabelle_text_heil(werte)
  # unlist() hebt alles auf einen Typ: TRUE neben Zahlen wird 1, 300000L neben 0,5 wird 3e+05. Diese Werte je Typ für sich
  if (typeof(werte) %in% c("logical", "integer", "double", "complex")) {
    typen <- vapply(teile, typeof, "", USE.NAMES = FALSE)
    stelle <- rep(seq_along(teile), lengths(teile))
    for (typ in setdiff(unique(typen[lengths(teile) > 0]), typeof(werte))) {
      gleich <- typen == typ
      text[gleich[stelle]] <- dav_tabelle_text_heil(unlist(teile[gleich], use.names = FALSE))
    }
  }
  stopifnot(length(text) == sum(anzahl))

  ergebnis <- dav_tabelle_als_text_zeilen(text, anzahl)
  ergebnis[nur_groesse] <- sprintf("<list · %d>", lengths(listen)[nur_groesse])
  ergebnis
}

# Objekt in einer Liste: Faktoren, Daten und Zeiten als Text, Tabellen fallen weg (NULL)
dav_tabelle_als_text_objekt <- function(wert) {
  if (is.data.frame(wert)) return(NULL)
  tryCatch({
    if (inherits(wert, "POSIXlt")) wert <- as.POSIXct(wert)
    if (is.atomic(wert)) as.character(wert) else sprintf("<%s>", class(wert)[1])
  }, error = function(e) sprintf("<%s>", class(wert)[1]))
}

# Werte als Text, je Zeile anzahl Stück hintereinander: höchstens 100 Werte und 500 Zeichen je Zeile
dav_tabelle_als_text_zeilen <- function(werte, anzahl) {
  text <- rep(NA_character_, length(anzahl))
  anfang <- cumsum(anzahl) - anzahl
  gezeigt <- pmin(anzahl, 100)
  for (k in setdiff(unique(gezeigt), 0)) {
    zeilen <- which(gezeigt == k)
    spalten <- lapply(seq_len(k), function(j) werte[anfang[zeilen] + j])
    text[zeilen] <- if (k == 1) spalten[[1]] else do.call(paste, c(spalten, sep = ", "))
  }
  lang <- which(anzahl > 100 | nchar(text) > 500)
  text[lang] <- sprintf("%s … (%d Werte)", substr(text[lang], 1, 500), anzahl[lang])
  text
}

# Texte, die sich nicht als Zeichen lesen lassen: ungültiges UTF-8 oder Kodierung "bytes". An ihnen brechen
# nchar() und das JSON für den Browser ab
dav_tabelle_text_kaputt <- function(text) {
  kodierung <- Encoding(text)
  utf8 <- kodierung == "UTF-8" | (kodierung == "unknown" & isTRUE(l10n_info()[["UTF-8"]]))
  !is.na(text) & (kodierung == "bytes" | (utf8 & !validUTF8(text)))
}

# Solche Texte lesbar machen, jedes ungültige Byte als <ff> wie in iconv(); Zahlen sind immer lesbar
dav_tabelle_text_heil <- function(text) {
  if (is.null(oldClass(text)) && typeof(text) %in% c("logical", "integer", "double", "complex")) return(as.character(text))
  text <- as.character(text)
  kaputt <- dav_tabelle_text_kaputt(text)
  if (any(kaputt)) text[kaputt] <- iconv(text[kaputt], "UTF-8", "UTF-8", sub = "byte")
  text
}

# Ein Teil einer Zeile aus mehreren Spalten; NA bleibt als „NA“ lesbar
dav_tabelle_als_text_teil <- function(x) {
  text <- dav_tabelle_als_text(x)
  text[is.na(text)] <- "NA"
  text
}

# integer64 steckt bitweise in einem double; ohne bit64 liefert as.numeric() Unsinn, darum selbst auslesen
dav_tabelle_int64 <- function(x) {
  worte <- readBin(writeBin(as.vector(unclass(x)), raw(), size = 8L, endian = "little"),
                   "integer", n = 2L * length(x), size = 4L, endian = "little")
  # Das Bitmuster 0x80000000 liest R als NA_integer_, gemeint ist hier -2^31
  tief <- as.numeric(worte[c(TRUE, FALSE)])
  tief[is.na(tief)] <- -2^31
  tief[tief < 0] <- tief[tief < 0] + 2^32
  hoch <- as.numeric(worte[c(FALSE, TRUE)])
  hoch_na <- is.na(hoch)
  hoch[hoch_na] <- -2^31
  # NA von integer64 ist -2^63: oberes Wort -2^31, unteres 0
  fehlt <- hoch_na & tief == 0

  zahl <- hoch * 2^32 + tief
  zahl[fehlt] <- NA_real_
  if (all(abs(zahl) <= 2^53, na.rm = TRUE)) return(zahl)

  # Zu groß für double: exakt als Text, gerechnet in Blöcken zu 1e6 (2^32 = 4294 * 1e6 + 967296)
  oben <- hoch * 4294
  unten <- hoch * 967296 + tief
  uebertrag <- floor(unten / 1e6)
  rest <- unten - uebertrag * 1e6
  oben <- oben + uebertrag
  negativ <- oben < 0 & rest > 0
  oben[negativ] <- oben[negativ] + 1
  rest[negativ] <- 1e6 - rest[negativ]
  vorzeichen <- ifelse(oben < 0 | negativ, "-", "")
  oben <- abs(oben)
  text <- ifelse(oben == 0, sprintf("%s%.0f", vorzeichen, rest), sprintf("%s%.0f%06.0f", vorzeichen, oben, rest))
  text[fehlt] <- NA_character_
  text
}


# Ausgeben: Kopf als JSON, Werte als ein Binärblock ----

# Kopf: Namen, Typen, Stufen, wo jede Spalte im Block liegt. Block: little-endian, jede Spalte ab einem Vielfachen von 8.
dav_tabelle_daten_bauen <- function(aufbereitet, titel, objekt, ki_status, zusatz = list()) {
  daten <- aufbereitet$daten
  n <- nrow(daten)
  breite <- c(i8 = 1, i32 = 4, f64 = 8)

  # Größe vorab, damit niemand lange auf einen Fehler wartet
  bytes_je_zeile <- sum(vapply(daten, function(x) {
    if (is.factor(x) || is.character(x)) 4 else if (is.logical(x)) 1 else 8
  }, numeric(1)))
  if (n * bytes_je_zeile > 2^31 - 1) {
    stop("Die Tabelle ist zu groß für den Browser (", dav_tabelle_groesse(n * bytes_je_zeile),
         "). Bitte Zeilen oder Spalten auswählen.", call. = FALSE)
  }

  spalten <- vector("list", ncol(daten))
  teile <- vector("list", 2L * ncol(daten))
  start <- 0
  for (i in seq_along(daten)) {
    name <- names(daten)[i]
    klasse <- if (name %in% names(aufbereitet$umgewandelt)) aufbereitet$umgewandelt[[name]] else class(daten[[i]])[1]
    spalte <- dav_tabelle_spalte(name, daten[[i]], klasse)
    stopifnot(length(spalte$roh) == n * breite[[spalte$art]])

    kopf <- spalte$kopf
    kopf$puffer <- list(start = start, n = n, art = spalte$art)
    spalten[[i]] <- kopf
    luecke <- (8 - length(spalte$roh) %% 8) %% 8
    teile[[2L * i - 1L]] <- spalte$roh
    teile[[2L * i]] <- raw(luecke)
    start <- start + length(spalte$roh) + luecke
  }
  bin <- do.call(c, c(list(raw()), teile))

  inhalt <- list(
    titel = titel,
    objekt = objekt,
    n = n,
    zeilennamen = aufbereitet$zeilennamen,
    hinweise = I(aufbereitet$hinweise),
    ki = ki_status,
    bytes = length(bin),
    spalten = spalten
  )
  inhalt <- c(inhalt, zusatz[!vapply(zusatz, is.null, logical(1))])
  kopf <- jsonlite::toJSON(inhalt, auto_unbox = TRUE, na = "null", null = "null", digits = NA)
  kopf <- charToRaw(enc2utf8(as.character(kopf)))

  # Prüfen: jede Spalte liegt ganz im Block
  stopifnot(length(bin) == start)
  for (s in spalten) {
    stopifnot(s$puffer$start %% 8 == 0, s$puffer$start + n * breite[[s$puffer$art]] <= length(bin))
  }
  # Längere Texte schafft der Browser nicht in einem Stück
  if (length(kopf) > 5e8) {
    stop("Die Tabelle hat zu viele verschiedene Texte für den Browser (", dav_tabelle_groesse(length(kopf)),
         "). Bitte Zeilen oder Spalten auswählen.", call. = FALSE)
  }

  list(kopf = kopf, bin = bin)
}

# Eine Spalte: Kopf für das JSON und ihre Werte als rohe Bytes
dav_tabelle_spalte <- function(name, x, klasse = class(x)[1]) {
  if (is.factor(x)) {
    codes <- as.integer(unclass(x)) - 1L
    codes[is.na(codes)] <- -1L
    return(list(
      kopf = list(name = name, typ = "faktor", klasse = klasse, stufen = I(levels(x)), geordnet = is.ordered(x)),
      roh = writeBin(codes, raw(), size = 4L, endian = "little"),
      art = "i32"
    ))
  }
  if (is.character(x)) {
    # Jeder Text nur einmal, je Zeile ein Code; -1 heißt NA
    x <- as.vector(unclass(x))
    stufen <- unique(x)
    stufen <- stufen[!is.na(stufen)]
    codes <- match(x, stufen, nomatch = 0L) - 1L
    return(list(
      kopf = list(name = name, typ = "text", klasse = klasse, stufen = I(stufen)),
      roh = writeBin(codes, raw(), size = 4L, endian = "little"),
      art = "i32"
    ))
  }
  if (is.logical(x)) {
    werte <- as.integer(x)
    werte[is.na(werte)] <- -1L
    return(list(
      kopf = list(name = name, typ = "logisch", klasse = klasse),
      roh = writeBin(werte, raw(), size = 1L, endian = "little"),
      art = "i8"
    ))
  }

  # Zahl, Datum, Zeitpunkt als double: NA und NaN werden NaN, `nan` sagt, welche echte NaN sind
  werte <- as.numeric(x)
  null <- which(werte == 0)
  werte[null] <- 0 # -0 sähe im Browser wie „-0“ aus
  typ <- if (inherits(x, "Date")) "datum" else if (inherits(x, "POSIXct")) "zeit" else "zahl"
  kopf <- list(name = name, typ = typ, klasse = klasse, nan = I(which(is.nan(werte)) - 1L))

  if (typ == "zeit") {
    tz <- attr(x, "tzone")
    kopf$tz <- if (is.null(tz) || !nzchar(tz[1])) Sys.timezone() else tz[1]
  } else if (typ == "zahl") {
    stellen <- if (is.integer(x)) list(ganzzahl = TRUE, dezimalen = 0L) else dav_tabelle_stellen(werte)
    kopf$ganzzahl <- stellen$ganzzahl
    kopf$einheit <- attr(x, "dav_einheit")
    if (is.null(kopf$einheit)) kopf["einheit"] <- list(NULL)
    kopf$dezimalen <- stellen$dezimalen
  }
  list(kopf = kopf, roh = writeBin(werte, raw(), size = 8L, endian = "little"), art = "f64")
}

# Wie viele Nachkommastellen der genaueste endliche Wert braucht: 0 bis 6, sonst 7.
# Rauschen wie bei 0.1 + 0.2 zählt nicht: relativ 1e-9 und höchstens ein Tausendstel der letzten Stelle.
dav_tabelle_stellen <- function(werte) {
  w <- werte[is.finite(werte)]
  if (!length(w)) return(list(ganzzahl = FALSE, dezimalen = 0L))

  passt <- function(w, k) {
    s <- w * 10^k
    abstand <- abs(s - round(s))
    ok <- abstand <= abs(s) * 1e-9 & abstand <= 1e-3
    # Über 1e304 läuft w * 10^k über; so große Zahlen sind ohnehin ganz
    ok[!is.finite(s)] <- TRUE
    ok
  }

  # Eine Probe gibt den Mindestwert; braucht schon sie 7, ist die Antwort klar
  k0 <- 0L
  if (length(w) > 5000L) {
    k0 <- dav_tabelle_stellen(w[round(seq(1, length(w), length.out = 1000L))])$dezimalen
    if (k0 == 7L) return(list(ganzzahl = FALSE, dezimalen = 7L))
  }
  ganzzahl <- k0 == 0L && all(w == round(w))

  # Alle Werte mit k0 Stellen prüfen, nur die übrigen Stelle für Stelle
  stellen <- k0
  uebrig <- w[!passt(w, k0)]
  for (k in 0:6) {
    if (!length(uebrig)) break
    fertig <- passt(uebrig, k)
    if (any(fertig)) stellen <- max(stellen, k)
    uebrig <- uebrig[!fertig]
  }
  if (length(uebrig)) stellen <- 7L
  list(ganzzahl = ganzzahl, dezimalen = stellen)
}


# Server ----

dav_tabelle_server_starten <- function(tab, port = NULL) {
  ordner <- system.file("dav_tabelle", package = "davR")
  if (!nzchar(ordner)) stop("Die Dateien der Tabelle fehlen im Paket (inst/dav_tabelle).", call. = FALSE)

  # Der Schlüssel im Pfad hält andere Webseiten im Browser von der Tabelle fern
  pfad <- paste0("/", tab$schluessel, "/")
  app <- list(call = function(anfrage) {
    tryCatch(
      dav_tabelle_anfrage(anfrage, tab, ordner, pfad),
      error = function(e) dav_tabelle_json_antwort(list(ok = FALSE, fehler = conditionMessage(e)), 500L)
    )
  })

  ports <- if (is.null(port)) {
    zufall <- as.integer(dav_tabelle_zufall(40))
    unique(20000L + (zufall[c(TRUE, FALSE)] * 256L + zufall[c(FALSE, TRUE)]) %% 40000L)
  } else {
    as.integer(port)
  }
  for (p in ports) {
    server <- tryCatch(httpuv::startServer("127.0.0.1", p, app), error = function(e) NULL)
    if (!is.null(server)) return(list(server = server, url = sprintf("http://127.0.0.1:%d%s", p, pfad)))
  }
  stop("Kein freier Port für die Tabelle gefunden.", call. = FALSE)
}

dav_tabelle_anfrage <- function(anfrage, tab, ordner, pfad) {
  weg <- anfrage$PATH_INFO
  if (!startsWith(weg, pfad)) return(dav_tabelle_antwort(404L, "Nicht gefunden", "text/plain"))
  datei <- substring(weg, nchar(pfad) + 1L)
  if (datei == "") datei <- "index.html"
  methode <- anfrage$REQUEST_METHOD
  art <- tolower(anfrage$CONTENT_TYPE %||% "")

  if (datei %in% c("daten.json", "daten.bin", "stand", "ki", "ki_neu")) {
    dav_tabelle_blatt_waehlen(tab, dav_tabelle_anfrage_blatt(anfrage$QUERY_STRING))
  }

  if (methode == "GET" && datei == "daten.json") {
    return(dav_tabelle_antwort(200L, tab$kopf, "application/json; charset=utf-8"))
  }
  if (methode == "GET" && datei == "daten.bin") {
    return(dav_tabelle_antwort(200L, tab$bin, "application/octet-stream"))
  }

  # Nur diese Inhaltstypen: einfache Formular-Posts fremder Seiten kommen so nicht durch
  if (methode == "POST" && datei == "stand") {
    if (!startsWith(art, "application/octet-stream")) return(dav_tabelle_antwort(415L, "Nur application/octet-stream", "text/plain"))
    stand <- tryCatch(
      dav_tabelle_stand_lesen(anfrage$rook.input$read(), nrow(tab$daten)),
      error = function(e) e
    )
    if (inherits(stand, "error")) {
      # Lieber ein klarer Fehler in dav_tabelle_zeilen() als ein alter Stand
      tab$stand <- list(fehler = conditionMessage(stand))
      return(dav_tabelle_json_antwort(list(ok = FALSE, fehler = conditionMessage(stand)), 400L))
    }
    tab$stand <- stand
    if (exists(tab$schluessel, envir = .dav_tabellen, inherits = FALSE)) {
      assign(".letzte", tab$schluessel, envir = .dav_tabellen)
    }
    return(dav_tabelle_json_antwort(list(ok = TRUE)))
  }

  if (methode == "POST" && datei %in% c("ki", "ki_abbrechen", "ki_neu")) {
    if (!startsWith(art, "application/json")) return(dav_tabelle_antwort(415L, "Nur JSON", "text/plain"))
    inhalt <- tryCatch({
      roh <- rawToChar(anfrage$rook.input$read())
      Encoding(roh) <- "UTF-8"
      jsonlite::fromJSON(roh, simplifyVector = TRUE)
    }, error = function(e) NULL)
    if (is.null(inhalt)) return(dav_tabelle_json_antwort(list(ok = FALSE, fehler = "Anfrage nicht lesbar"), 400L))

    if (datei == "ki_abbrechen") {
      return(dav_tabelle_json_antwort(list(ok = TRUE, abgebrochen = isTRUE(dav_tabelle_ki_abbrechen(tab)))))
    }
    # Neuer Wertefilter: die letzte Antwort von Claude neu rechnen, ohne Claude
    if (datei == "ki_neu") {
      ergebnis <- tryCatch(
        dav_tabelle_ki_neu(tab, inhalt$filter, inhalt$auswertung, inhalt$werte),
        error = function(e) list(ok = FALSE, fehler = conditionMessage(e))
      )
      return(dav_tabelle_json_antwort(ergebnis))
    }

    if (is.null(tab$claude)) return(dav_tabelle_json_antwort(list(ok = FALSE, fehler = "Der KI-Filter ist nicht verfügbar.")))
    frage <- trimws(inhalt$frage %||% "")
    if (!nzchar(frage)) return(dav_tabelle_json_antwort(list(ok = FALSE, fehler = "Die Frage ist leer.")))
    werte <- tryCatch(dav_tabelle_ki_werte_lesen(inhalt$werte, tab$daten), error = function(e) e)
    if (inherits(werte, "error")) return(dav_tabelle_json_antwort(list(ok = FALSE, fehler = conditionMessage(werte))))
    return(promises::then(
      dav_tabelle_ki_filtern(tab, frage, inhalt$filter, dav_tabelle_ki_auswertung_text(inhalt$auswertung), werte),
      onFulfilled = function(ergebnis) dav_tabelle_json_antwort(ergebnis),
      onRejected = function(fehler) dav_tabelle_json_antwort(list(ok = FALSE, fehler = conditionMessage(fehler)))
    ))
  }

  typen <- c(
    "index.html" = "text/html; charset=utf-8",
    "app.css" = "text/css; charset=utf-8",
    "app.js" = "text/javascript; charset=utf-8",
    "blaetter.js" = "text/javascript; charset=utf-8",
    "daten.js" = "text/javascript; charset=utf-8",
    "suche.js" = "text/javascript; charset=utf-8",
    "tabelle.js" = "text/javascript; charset=utf-8",
    "werte.js" = "text/javascript; charset=utf-8"
  )
  if (methode == "GET" && datei %in% names(typen)) {
    pfad_datei <- file.path(ordner, datei)
    return(dav_tabelle_antwort(200L, readBin(pfad_datei, "raw", file.size(pfad_datei)), typen[[datei]]))
  }

  dav_tabelle_antwort(404L, "Nicht gefunden", "text/plain")
}

# Stand aus dem Browser: 4 Bytes Länge, JSON-Kopf, Nullbytes bis zum Vielfachen von 4, dann int32 je sichtbarer Zeile (0-basiert)
dav_tabelle_stand_lesen <- function(roh, n) {
  if (length(roh) < 4L) stop("Stand zu kurz", call. = FALSE)
  laenge <- readBin(roh[1:4], "integer", size = 4L, endian = "little")
  if (is.na(laenge) || laenge < 0L || 4 + laenge > length(roh)) stop("Länge des Kopfs passt nicht", call. = FALSE)

  text <- rawToChar(roh[4L + seq_len(laenge)])
  Encoding(text) <- "UTF-8"
  info <- jsonlite::fromJSON(text, simplifyVector = TRUE)
  einzeln <- function(x) is.character(x) && length(x) == 1 && !is.na(x)
  if (!is.list(info) || !einzeln(info$suche %||% "") || !einzeln(info$sortierung %||% "") || !einzeln(info$werte %||% "") ||
      !(is.null(info$ki) || einzeln(info$ki))) {
    stop("Kopf unvollständig", call. = FALSE)
  }

  ab <- 4L + laenge
  luecke <- (4L - ab %% 4L) %% 4L
  if (ab + luecke > length(roh) || any(roh[ab + seq_len(luecke)] != as.raw(0))) stop("Ausrichtung passt nicht", call. = FALSE)
  ab <- ab + luecke
  rest <- length(roh) - ab
  if (rest %% 4L != 0L) stop("Zeilen passen nicht in 4 Bytes", call. = FALSE)

  zeilen <- NULL
  if (!isTRUE(info$alle)) {
    zeilen <- readBin(roh[ab + seq_len(rest)], "integer", n = rest %/% 4L, size = 4L, endian = "little")
    if (anyNA(zeilen) || any(zeilen < 0L | zeilen >= n)) stop("Zeilen außerhalb der Tabelle", call. = FALSE)
    if (anyDuplicated(zeilen)) stop("Zeilen doppelt", call. = FALSE)
    zeilen <- zeilen + 1L
  }
  list(
    zeilen = zeilen,
    suche = info$suche %||% "",
    werte = info$werte %||% "",
    ki = if (!is.null(info$ki) && nzchar(info$ki)) info$ki,
    sortierung = info$sortierung %||% ""
  )
}

dav_tabelle_antwort <- function(status, inhalt, typ) {
  if (is.character(inhalt)) inhalt <- charToRaw(enc2utf8(paste(inhalt, collapse = "\n")))
  list(
    status = status,
    headers = list(
      "Content-Type" = typ,
      # Sonst packt httpuv jede Antwort mit gzip, auf 127.0.0.1 kostet das nur Zeit
      "Content-Encoding" = "identity",
      "Cache-Control" = "no-store",
      "X-Content-Type-Options" = "nosniff",
      "Content-Security-Policy" = "default-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data:"
    ),
    body = inhalt
  )
}

dav_tabelle_json_antwort <- function(inhalt, status = 200L) {
  json <- jsonlite::toJSON(inhalt, auto_unbox = TRUE, na = "null", null = "null", digits = NA)
  dav_tabelle_antwort(status, as.character(json), "application/json; charset=utf-8")
}

dav_tabelle_oeffnen <- function(url, ansicht) {
  viewer <- getOption("viewer")
  if (ansicht == "viewer" && is.function(viewer)) {
    viewer(url)
  } else if (interactive()) {
    utils::browseURL(url)
  }
  invisible(url)
}


# Helfer ----

# Zufall aus dem System, damit der Zufallsstand der R-Sitzung (set.seed) unberührt bleibt
dav_tabelle_zufall <- function(n) {
  bytes <- tryCatch(suppressWarnings(readBin("/dev/urandom", "raw", n)), error = function(e) raw(0))
  if (length(bytes) == n) return(bytes)

  hatte_stand <- exists(".Random.seed", envir = globalenv(), inherits = FALSE)
  alter_stand <- if (hatte_stand) get(".Random.seed", envir = globalenv())
  on.exit(
    if (hatte_stand) assign(".Random.seed", alter_stand, envir = globalenv())
    else if (exists(".Random.seed", envir = globalenv(), inherits = FALSE)) rm(".Random.seed", envir = globalenv())
  )
  set.seed(NULL)
  as.raw(sample.int(256L, n, replace = TRUE) - 1L)
}

# data.table ändert mit := und setorder() an Ort und Stelle; ohne Kopie liefen das Objekt in der Sitzung
# und die Tabelle auseinander
dav_tabelle_kopie <- function(x) {
  if (!inherits(x, "data.table")) return(x)
  tryCatch(getExportedValue("data.table", "copy")(x), error = function(e) x)
}

dav_tabelle_zahl <- function(x) format(x, big.mark = ".", decimal.mark = ",", scientific = FALSE, trim = TRUE)

dav_tabelle_groesse <- function(bytes) {
  if (bytes < 1e6) return(paste(max(1, round(bytes / 1e3)), "KB"))
  paste(format(round(bytes / 1e6, 1), nsmall = 1, decimal.mark = ","), "MB")
}
