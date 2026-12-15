#' Eine CSV-, Excel- oder ODS-Datei als Tabelle öffnen
#'
#' Liest eine Datei und öffnet sie wie [dav_tabelle()] im Browser, mit Suche,
#' Sortieren und „KI fragen“. Im Terminal geht dasselbe mit dem Befehl
#' `dav-tabelle daten.xlsx`, den [dav_tabelle_befehl_einrichten()] einmal
#' anlegt.
#'
#' CSV, TSV und TXT (auch mit `.gz`) liest readr. Trennzeichen (`;`, Tab, `,`
#' oder `|`), Dezimalzeichen und Kodierung erkennt die Funktion selbst: Mit
#' Semikolon gilt wie bei `readr::read_csv2()` das Komma als Dezimalzeichen und
#' der Punkt als Tausendertrenner. Ist die Datei kein gültiges UTF-8, liest sie
#' sie als Windows-1252, wie Excel unter Windows CSV schreibt. Excel (xlsx,
#' xlsm, xls) liest readxl, ODS (ods, fods) readODS.
#'
#' Den Typ einer Spalte bestimmen am Ende alle Zeilen, nicht nur die ersten
#' 1000. Sonst gingen Werte verloren, wenn in einer Zahlenspalte erst weiter
#' unten Text steht. Bei CSV liest readr dafür nur dann ein zweites Mal, wenn
#' der erste, schnelle Versuch solche Werte meldet.
#'
#' Blätter wie in der amtlichen Statistik, mit Titel, einem Kopf über mehrere
#' Zeilen und Fußnoten, liest [dav_blatt_lesen()]: Die Tabelle zeigt dann den
#' Titel, gute Spaltennamen, Zahlen statt Text und die Fußnoten als Hinweise.
#' Hat die Datei mehrere Blätter, wechselt ein Klick auf den Titel das Blatt;
#' jedes Blatt hat seine eigene Adresse. Ohne `blatt` öffnet sich das erste
#' Blatt mit einer Tabelle, nicht ein Deckblatt.
#'
#' „R-Code kopieren“ in der KI-Karte beginnt mit genau dem Aufruf, der die Datei
#' gelesen hat, und läuft so ohne Änderung in R.
#'
#' @param pfad Pfad zur Datei.
#' @param blatt Tabellenblatt bei Excel und ODS, als Name oder Nummer. Standard
#'   ist das erste mit einer Tabelle.
#' @param ueberspringen Zeilen über der Kopfzeile, die wegfallen, etwa ein Titel.
#'   Schaltet die Erkennung aus.
#' @param erkennen Titel, Kopf und Fußnoten amtlicher Tabellen erkennen. Mit
#'   `FALSE` liest readxl oder readODS das Blatt, wie es ist.
#' @param modell Modell für „KI fragen“. Standard wie bei [dav_tabelle()].
#' @inheritParams dav_tabelle
#' @return Wie [dav_tabelle()].
#' @seealso [dav_tabelle_befehl_einrichten()] für den Befehl im Terminal.
#' @export
#' @examples
#' \dontrun{
#' dav_tabelle_datei("~/Downloads/bevoelkerung.xlsx", blatt = "Gemeinden")
#' dav_tabelle_datei("export.csv", ueberspringen = 2, ki = FALSE)
#' }
dav_tabelle_datei <- function(pfad,
                              blatt = NULL,
                              ueberspringen = 0,
                              erkennen = TRUE,
                              titel = NULL,
                              ansicht = c("browser", "viewer"),
                              ki = TRUE,
                              modell = NULL,
                              beispielwerte = TRUE,
                              port = NULL) {
  gelesen <- dav_tabelle_datei_lesen(pfad, blatt, ueberspringen, erkennen)
  blaetter <- if (!is.null(gelesen$blaetter)) list(liste = gelesen$blaetter, aktuell = gelesen$blatt, lesen = gelesen$lesen)
  dav_tabelle_starten(
    gelesen$daten, gelesen$code, titel %||% gelesen$titel, match.arg(ansicht), ki,
    modell %||% eval(formals(dav_tabelle)$modell), beispielwerte, port,
    notizen = gelesen$notizen, blaetter = blaetter
  )
}


#' Den Befehl dav-tabelle für das Terminal einrichten
#'
#' Legt ein kleines Skript `dav-tabelle` an, das [dav_tabelle_datei()] aufruft.
#' Danach öffnet `dav-tabelle daten.xlsx` im Terminal die Datei im Browser.
#' Einmal einrichten genügt, auch nach einem Update von davR. Nur nach einem
#' Wechsel der R-Version noch einmal aufrufen, das Skript merkt sich den Pfad
#' zu `Rscript`.
#'
#' Im Terminal:
#' ```
#' dav-tabelle daten.csv
#' dav-tabelle bericht.xlsx --blatt Gemeinden --ueberspringen 2
#' dav-tabelle --hilfe
#' ```
#' Beenden mit Strg+C.
#'
#' @param ordner Ordner für das Skript. Er sollte im `PATH` der Shell liegen.
#' @param ueberschreiben Eine Datei `dav-tabelle`, die nicht von davR stammt,
#'   ersetzen.
#' @return Unsichtbar der Pfad des Skripts.
#' @export
dav_tabelle_befehl_einrichten <- function(ordner = "~/.local/bin", ueberschreiben = FALSE) {
  stopifnot(is.character(ordner), length(ordner) == 1, is.logical(ueberschreiben), length(ueberschreiben) == 1)
  ordner <- path.expand(ordner)
  ziel <- file.path(ordner, "dav-tabelle")
  rscript <- file.path(R.home("bin"), "Rscript")
  inhalt <- c(
    "#!/bin/sh",
    "# dav-tabelle aus davR: öffnet eine CSV-, Excel- oder ODS-Datei als Tabelle im Browser",
    sprintf("exec %s -e 'davR:::dav_tabelle_befehl()' \"$@\"", shQuote(rscript))
  )

  # Ein fremdes Programm gleichen Namens nicht stillschweigend ersetzen
  if (file.exists(ziel) && !ueberschreiben) {
    bisher <- suppressWarnings(readLines(ziel, n = 3, warn = FALSE))
    if (!any(grepl("dav-tabelle aus davR", bisher, fixed = TRUE, useBytes = TRUE))) {
      stop(ziel, " gibt es schon und stammt nicht von davR. Mit ueberschreiben = TRUE ersetzen.", call. = FALSE)
    }
  }
  dir.create(ordner, recursive = TRUE, showWarnings = FALSE)
  writeLines(inhalt, ziel)
  Sys.chmod(ziel, "755")

  stopifnot(file.exists(ziel), identical(readLines(ziel), inhalt))
  im_pfad <- normalizePath(ordner) %in% normalizePath(strsplit(Sys.getenv("PATH"), .Platform$path.sep)[[1]], mustWork = FALSE)
  message("Eingerichtet: ", ziel, "\nIm Terminal: dav-tabelle daten.xlsx")
  if (!im_pfad) {
    message("Dieser R-Sitzung fehlt ", ordner, " im PATH. Findet die Shell den Befehl nicht, in ~/.zshrc eintragen:\n",
            "  export PATH=\"", ordner, ":$PATH\"")
  }
  invisible(ziel)
}


# Datei lesen: Aufruf bauen, ausführen, Ergebnis prüfen ----

dav_tabelle_datei_lesen <- function(pfad, blatt = NULL, ueberspringen = 0, erkennen = TRUE) {
  # Holen ----
  stopifnot(is.character(pfad), length(pfad) == 1, !is.na(pfad))
  stopifnot(is.null(blatt) || (length(blatt) == 1 && !is.na(blatt)))
  if (!is.numeric(ueberspringen) || length(ueberspringen) != 1 || is.na(ueberspringen) || ueberspringen < 0) {
    stop("`ueberspringen` muss eine Zahl ab 0 sein.", call. = FALSE)
  }
  ueberspringen <- as.integer(ueberspringen)
  if (!is.logical(erkennen) || length(erkennen) != 1 || is.na(erkennen)) stop("`erkennen` muss TRUE oder FALSE sein.", call. = FALSE)
  if (!file.exists(pfad)) stop(dav_tabelle_datei_fehlt(pfad), call. = FALSE)
  if (dir.exists(pfad)) stop(pfad, " ist ein Ordner, keine Datei.", call. = FALSE)
  pfad <- normalizePath(pfad, mustWork = TRUE)
  datei <- basename(pfad)

  endung <- tools::file_ext(sub("\\.(gz|bz2|xz)$", "", datei, ignore.case = TRUE))
  art <- switch(tolower(endung), csv = , tsv = , txt = , tab = "text", xlsx = , xlsm = , xls = "excel", ods = , fods = "ods", NA)
  if (is.na(art)) {
    stop(sprintf("Mit „.%s“ kann dav_tabelle nichts anfangen. Es liest csv, tsv, txt, xlsx, xlsm, xls, ods und fods.", endung),
         call. = FALSE)
  }

  if (art == "text") return(dav_tabelle_datei_ausfuehren(dav_tabelle_datei_text(pfad, ueberspringen), art, datei, ueberspringen))

  # Blätter ----
  namen <- dav_blatt_namen(pfad, art)
  if (!length(namen)) stop(datei, " hat keine Tabellenblätter.", call. = FALSE)
  erkennen <- erkennen && ueberspringen == 0
  # Titel und Art jedes Blatts, für den Umschalter im Browser und das erste Blatt mit einer Tabelle
  uebersicht <- if (erkennen && length(namen) > 1) dav_blaetter_lesen(pfad, art, namen)
  name <- if (is.null(blatt) && !is.null(uebersicht)) dav_blatt_erstes(uebersicht) else dav_tabelle_datei_blatt(blatt, namen, datei)

  # Ausgeben ----
  lesen <- function(name) dav_tabelle_datei_blatt_lesen(pfad, art, name, namen, ueberspringen, erkennen)
  c(lesen(name), list(blatt = name, blaetter = uebersicht, lesen = lesen))
}

# Ein Blatt: amtliche Tabellen über dav_blatt_lesen(), alle anderen mit readxl oder readODS
dav_tabelle_datei_blatt_lesen <- function(pfad, art, name, namen, ueberspringen, erkennen) {
  datei <- basename(pfad)
  tabelle <- if (erkennen) dav_blatt_lesen_intern(pfad, art, name)
  if (is.null(tabelle)) {
    lesen <- if (art == "excel") {
      dav_tabelle_datei_blaetter(pfad, name, ueberspringen, namen, quote(readxl::read_excel),
                                 list(guess_max = 21474836L)) # alle Zeilen statt 1000 (QUELLEN.md Q12)
    } else {
      dav_tabelle_datei_blaetter(pfad, name, ueberspringen, namen, quote(readODS::read_ods), list()) # QUELLEN.md Q14
    }
    return(dav_tabelle_datei_ausfuehren(lesen, art, datei, ueberspringen))
  }

  aufruf <- as.call(c(quote(davR::dav_blatt_lesen), list(pfad), if (length(namen) > 1) list(blatt = name)))
  message(sprintf(
    "Gelesen: %s · Blatt „%s“%s · Titel, Kopf und Fußnoten erkannt · %s Zeilen, %s Spalten",
    datei, name, if (length(namen) > 1) sprintf(" (%d von %d)", match(name, namen), length(namen)) else "",
    dav_tabelle_zahl(nrow(tabelle)), dav_tabelle_zahl(ncol(tabelle))
  ))
  list(
    daten = tabelle,
    code = paste(deparse(aufruf, width.cutoff = 500L), collapse = " "),
    titel = attr(tabelle, "titel") %||% paste(datei, "·", name),
    notizen = dav_tabelle_datei_notizen(tabelle)
  )
}

# Was der Browser unter „Hinweise“ zeigt: Fußnoten, gelesene Zeichen, wozu zeilenart da ist
dav_tabelle_datei_notizen <- function(tabelle) {
  zeichen <- attr(tabelle, "zeichen") %||% integer()
  als <- ifelse(names(zeichen) %in% dav_blatt_null, "0", "NA")
  notizen <- list(
    hinweise = I(attr(tabelle, "hinweise") %||% character()),
    zeichen = I(sprintf("„%s“ als %s (%s %s)", names(zeichen), als, dav_tabelle_zahl(zeichen), ifelse(zeichen == 1, "Zelle", "Zellen")))
  )
  if ("zeilenart" %in% names(tabelle)) {
    anzahl <- table(factor(tabelle$zeilenart, c("Summe", "darunter", "Mittelwert")))
    anzahl <- anzahl[anzahl > 0]
    notizen$zeilenart <- sprintf(
      "Die Spalte zeilenart kennzeichnet %s. Wer zusammenzählt, nimmt nur „Einzelwert“.",
      paste(sprintf("%s %s", anzahl, c(Summe = "Summen", darunter = "darunter-Zeilen", Mittelwert = "Mittelwerte")[names(anzahl)]),
            collapse = ", ")
    )
  }
  notizen
}

# Den Aufruf ausführen, Warnungen sammeln, sagen, was gelesen wurde
dav_tabelle_datei_ausfuehren <- function(lesen, art, datei, ueberspringen) {
  # Was der Aufruf an Warnungen bringt, sammeln statt Zeile für Zeile ausgeben
  ausfuehren <- function(aufruf) {
    warnungen <- character()
    daten <- withCallingHandlers(
      eval(aufruf, baseenv()),
      warning = function(w) {
        warnungen <<- c(warnungen, conditionMessage(w))
        invokeRestart("muffleWarning")
      }
    )
    list(daten = daten, warnungen = warnungen)
  }
  ergebnis <- ausfuehren(lesen$aufruf)

  # readr rät den Typ aus höchstens 1000 Zeilen, ein Wert weiter unten, der nicht passt, wird NA. Dann noch einmal
  # mit allen Zeilen; das kostet bei 1 Mio. Zeilen 3 s statt 0,4 s, darum nicht immer (QUELLEN.md Q13)
  if (art == "text") {
    typfehler <- dav_tabelle_datei_typfehler(ergebnis$daten)
    if (typfehler > 0) {
      message(sprintf("%s Werte passen nicht zum Typ, den readr aus den ersten Zeilen geraten hat. Lese mit allen Zeilen noch einmal.",
                      dav_tabelle_zahl(typfehler)))
      lesen$aufruf$guess_max <- Inf
      ergebnis <- ausfuehren(lesen$aufruf)
    }
  }
  daten <- ergebnis$daten
  warnungen <- ergebnis$warnungen

  # Prüfen ----
  stopifnot(is.data.frame(daten))
  if (ncol(daten) == 0) stop("In ", datei, " steht nichts, das wie eine Tabelle aussieht.", call. = FALSE)
  probleme <- if (art == "text") readr::problems(daten) else NULL
  message(sprintf(
    "Gelesen: %s · %s · %s %s, %s %s%s",
    datei, lesen$beschreibung, dav_tabelle_zahl(nrow(daten)), if (nrow(daten) == 1) "Zeile" else "Zeilen",
    dav_tabelle_zahl(ncol(daten)), if (ncol(daten) == 1) "Spalte" else "Spalten",
    if (ueberspringen > 0) sprintf(" · %d Zeilen darüber weggelassen", ueberspringen) else ""
  ))
  if (NROW(probleme) > 0) {
    erstes <- probleme[1, ]
    message(sprintf(
      "Achtung: readr meldet %s Stellen, die nicht passen, etwa Zeile %s, Spalte %s: erwartet %s, steht „%s“. Dort steht NA.",
      dav_tabelle_zahl(nrow(probleme)), erstes$row, erstes$col, erstes$expected, erstes$actual
    ))
  }
  if (length(warnungen)) {
    message(sprintf("Achtung: %d Warnungen beim Lesen, die erste: %s", length(warnungen), warnungen[1]))
  }

  # Ausgeben ----
  list(
    daten = daten,
    code = paste(deparse(lesen$aufruf, width.cutoff = 500L), collapse = " "),
    titel = if (is.null(lesen$blatt)) datei else paste(datei, "·", lesen$blatt)
  )
}

# Sagt, wo gesucht wurde und welche lesbaren Dateien dort liegen
dav_tabelle_datei_fehlt <- function(pfad) {
  ordner <- normalizePath(dirname(path.expand(pfad)), mustWork = FALSE)
  meldung <- sprintf("Datei nicht gefunden: %s\nGesucht in %s", basename(pfad), ordner)
  if (!dir.exists(ordner)) return(paste0(meldung, ", den Ordner gibt es nicht."))
  da <- list.files(ordner, pattern = "\\.(csv|tsv|txt|tab|xlsx|xlsm|xls|ods|fods)(\\.(gz|bz2|xz))?$", ignore.case = TRUE)
  if (!length(da)) return(paste0(meldung, ". Dort liegt keine CSV-, Excel- oder ODS-Datei."))
  zeigen <- utils::head(da, 8)
  paste0(meldung, ". Dort liegen:\n", paste0("  ", zeigen, collapse = "\n"),
         if (length(da) > length(zeigen)) sprintf("\n  … und %d weitere", length(da) - length(zeigen)))
}

# Excel und ODS: Blatt wählen, Aufruf bauen
dav_tabelle_datei_blaetter <- function(pfad, blatt, ueberspringen, blaetter, leser, extra) {
  name <- dav_tabelle_datei_blatt(blatt, blaetter, basename(pfad))
  argumente <- list(path = pfad)
  if (length(blaetter) > 1) argumente$sheet <- name
  if (ueberspringen > 0) argumente$skip <- ueberspringen
  list(
    aufruf = as.call(c(leser, argumente, extra)),
    blatt = if (length(blaetter) > 1) name,
    beschreibung = if (length(blaetter) > 1) {
      sprintf("Blatt „%s“ (%d von %d: %s)", name, match(name, blaetter), length(blaetter), paste(blaetter, collapse = ", "))
    } else {
      sprintf("Blatt „%s“", name)
    }
  )
}

# Erst der genaue Name, dann die Nummer, dann der Name ohne Groß- und Kleinschreibung
dav_tabelle_datei_blatt <- function(blatt, blaetter, datei) {
  if (!length(blaetter)) stop(datei, " hat keine Tabellenblätter.", call. = FALSE)
  if (is.null(blatt)) return(blaetter[1])
  blatt <- as.character(blatt)
  if (blatt %in% blaetter) return(blatt)
  if (grepl("^[0-9]+$", blatt) && as.integer(blatt) %in% seq_along(blaetter)) return(blaetter[as.integer(blatt)])
  treffer <- blaetter[tolower(blaetter) == tolower(blatt)]
  if (length(treffer) == 1) return(treffer)
  stop(sprintf("In %s gibt es kein Blatt „%s“. Es gibt: %s", datei, blatt, paste(blaetter, collapse = ", ")), call. = FALSE)
}

# CSV, TSV, TXT: Kodierung, Trennzeichen und Dezimalzeichen aus dem Anfang der Datei
dav_tabelle_datei_text <- function(pfad, ueberspringen) {
  kodierung <- dav_tabelle_datei_kodierung(pfad)
  verbindung <- gzfile(pfad, open = "rt", encoding = kodierung)
  zeilen <- tryCatch(readLines(verbindung, n = 200L + ueberspringen, warn = FALSE), finally = close(verbindung))
  if (ueberspringen > 0) zeilen <- zeilen[-seq_len(ueberspringen)]
  zeilen <- zeilen[nzchar(trimws(zeilen))]
  trenner <- dav_tabelle_datei_trenner(zeilen)
  dezimal <- dav_tabelle_datei_dezimal(zeilen, trenner)

  argumente <- list(file = pfad, delim = trenner)
  ort <- list()
  if (dezimal == ",") ort <- list(decimal_mark = ",", grouping_mark = ".") # wie read_csv2 (QUELLEN.md Q15)
  if (kodierung != "UTF-8") ort$encoding <- kodierung
  if (length(ort)) argumente$locale <- as.call(c(quote(readr::locale), ort))
  if (ueberspringen > 0) argumente$skip <- ueberspringen
  argumente <- c(argumente, list(show_col_types = FALSE, progress = FALSE))

  name <- c(";" = "Semikolon", "\t" = "Tab", "," = "Komma", "|" = "senkrechtem Strich")[[trenner]]
  list(
    aufruf = as.call(c(quote(readr::read_delim), argumente)),
    blatt = NULL,
    beschreibung = paste(c(
      sprintf("Text mit %s", name),
      if (dezimal == ",") "Dezimalkomma",
      if (kodierung != "UTF-8") kodierung
    ), collapse = " · ")
  )
}

# Werte, die nicht zum Spaltentyp passen; Zeilen mit falscher Spaltenzahl zählen nicht, die heilt kein neuer Versuch
dav_tabelle_datei_typfehler <- function(daten) {
  probleme <- readr::problems(daten)
  sum(!grepl("columns", probleme$expected, fixed = TRUE))
}

# Annahme: Was kein gültiges UTF-8 ist, kommt aus Excel unter Windows (Windows-1252, QUELLEN.md Q16)
dav_tabelle_datei_kodierung <- function(pfad, bytes = 1e7) {
  verbindung <- gzfile(pfad, open = "rb")
  roh <- tryCatch(readBin(verbindung, "raw", bytes), finally = close(verbindung))
  if (length(roh) >= 2 && identical(roh[1:2], as.raw(c(0xff, 0xfe)))) return("UTF-16LE")
  if (length(roh) >= 2 && identical(roh[1:2], as.raw(c(0xfe, 0xff)))) return("UTF-16BE")
  # Am abgeschnittenen Ende kann ein Zeichen halb sein
  if (length(roh) == bytes) {
    ganz <- which(roh < as.raw(0x80))
    if (length(ganz)) roh <- roh[seq_len(max(ganz))]
  }
  gueltig <- tryCatch(!is.na(iconv(list(roh), "UTF-8", "UTF-8")), error = function(e) TRUE)
  if (gueltig) "UTF-8" else "windows-1252"
}

# Das Zeichen, das in den meisten Zeilen gleich oft vorkommt; was in Anführungszeichen steht, zählt nicht.
# Bei Gleichstand gewinnt das frühere in der Liste
dav_tabelle_datei_trenner <- function(zeilen) {
  ohne_text <- gsub('"[^"]*"', "", zeilen)
  kandidaten <- c(";", "\t", ",", "|")
  wertung <- vapply(kandidaten, function(zeichen) {
    anzahl <- lengths(regmatches(ohne_text, gregexpr(zeichen, ohne_text, fixed = TRUE)))
    if (!length(anzahl)) return(0)
    haeufigste <- as.integer(names(which.max(table(anzahl))))
    if (haeufigste == 0) return(0)
    mean(anzahl == haeufigste)
  }, numeric(1))
  if (all(wertung == 0)) return(",")
  kandidaten[which.max(wertung)]
}

# Komma als Dezimalzeichen, wenn Zahlen wie 3,5 oder 1.234,5 vorkommen und keine wie 3.5. 1.234 zählt nicht, das kann ein
# Tausendertrenner sein. Ohne Hinweis gilt beim Semikolon das Komma (wie read_csv2, QUELLEN.md Q15), sonst der Punkt
dav_tabelle_datei_dezimal <- function(zeilen, trenner) {
  if (trenner == ",") return(".")
  felder <- trimws(gsub('"', "", unlist(strsplit(zeilen[-1], trenner, fixed = TRUE)), fixed = TRUE))
  komma <- any(grepl("^[-+]?[0-9.]*,[0-9]+$", felder))
  punkt <- any(grepl("^[-+]?[0-9,]*\\.([0-9]{1,2}|[0-9]{4,})$", felder))
  if (komma && !punkt) return(",")
  if (punkt && !komma) return(".")
  if (trenner == ";") "," else "."
}


# Kommandozeile ----

# Aufruf aus dem Skript dav-tabelle; Fehler ohne R-Ablaufprotokoll, mit Status 1
dav_tabelle_befehl <- function(argumente = commandArgs(trailingOnly = TRUE), ende = !interactive()) {
  beenden <- function(meldung) {
    message("dav-tabelle: ", meldung)
    if (ende) quit(save = "no", status = 1)
    invisible(NULL)
  }
  einstellungen <- tryCatch(dav_tabelle_befehl_lesen(argumente), error = function(e) e)
  if (inherits(einstellungen, "error")) return(beenden(paste0(conditionMessage(einstellungen), "\nHilfe: dav-tabelle --hilfe")))
  if (einstellungen$hilfe) {
    cat(dav_tabelle_befehl_hilfe, sep = "\n")
    return(invisible(NULL))
  }
  tryCatch(
    dav_tabelle_datei(einstellungen$pfad, blatt = einstellungen$blatt, ueberspringen = einstellungen$ueberspringen,
                      erkennen = einstellungen$erkennen, ki = einstellungen$ki, port = einstellungen$port),
    error = function(e) beenden(conditionMessage(e)),
    # Strg+C ist hier das normale Ende
    interrupt = function(e) {
      message("Tabelle beendet.")
      if (ende) quit(save = "no", status = 0)
      invisible(NULL)
    }
  )
}

dav_tabelle_befehl_hilfe <- c(
  "dav-tabelle: eine CSV-, Excel- oder ODS-Datei als Tabelle im Browser",
  "",
  "  dav-tabelle <datei> [optionen]",
  "",
  "  -b, --blatt NAME|NR        Tabellenblatt bei Excel und ODS, Standard ist das erste mit einer Tabelle",
  "  -s, --ueberspringen N      N Zeilen über der Kopfzeile weglassen, etwa einen Titel",
  "      --roh                  Blatt lesen, wie es ist: Titel, Kopf und Fußnoten nicht erkennen",
  "      --ohne-ki              ohne KI-Filter",
  "      --port N               fester Port statt eines freien",
  "  -h, --hilfe                diese Hilfe",
  "",
  "Formate: csv, tsv, txt (auch .gz), xlsx, xlsm, xls, ods, fods. Beenden mit Strg+C."
)

dav_tabelle_befehl_lesen <- function(argumente) {
  ergebnis <- list(pfad = NULL, blatt = NULL, ueberspringen = 0L, erkennen = TRUE, ki = TRUE, port = NULL, hilfe = FALSE)
  i <- 1L
  while (i <= length(argumente)) {
    option <- argumente[i]
    wert <- NULL
    # --blatt=Daten wie --blatt Daten
    if (grepl("^--[a-z-]+=", option)) {
      wert <- sub("^[^=]*=", "", option)
      option <- sub("=.*$", "", option)
    }
    naechster <- function() {
      if (!is.null(wert)) return(wert)
      if (i == length(argumente)) stop(option, " braucht einen Wert.", call. = FALSE)
      i <<- i + 1L
      argumente[i]
    }
    ganzzahl <- function(text) {
      if (!grepl("^[0-9]+$", text)) stop(option, " braucht eine ganze Zahl, nicht „", text, "“.", call. = FALSE)
      as.integer(text)
    }
    if (option %in% c("-h", "--hilfe", "--help")) {
      ergebnis$hilfe <- TRUE
    } else if (option %in% c("-b", "--blatt")) {
      ergebnis$blatt <- naechster()
    } else if (option %in% c("-s", "--ueberspringen")) {
      ergebnis$ueberspringen <- ganzzahl(naechster())
    } else if (option == "--roh") {
      ergebnis$erkennen <- FALSE
    } else if (option == "--ohne-ki") {
      ergebnis$ki <- FALSE
    } else if (option == "--port") {
      ergebnis$port <- ganzzahl(naechster())
    } else if (startsWith(option, "-")) {
      stop("Unbekannte Option ", option, ".", call. = FALSE)
    } else if (!is.null(ergebnis$pfad)) {
      stop("Bitte nur eine Datei angeben.", call. = FALSE)
    } else {
      ergebnis$pfad <- option
    }
    i <- i + 1L
  }
  if (!ergebnis$hilfe && is.null(ergebnis$pfad)) stop("Welche Datei? Etwa: dav-tabelle daten.xlsx", call. = FALSE)
  ergebnis
}
