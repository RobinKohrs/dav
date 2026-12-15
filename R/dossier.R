#' Eine Kachel ins Dossier von Central do Trabalho legen
#'
#' Legt `text` als Kachel in das Recherche-Dossier eines Projekts in Central do
#' Trabalho, mit dem Skript und der Zeile als Quelle (in Central do Trabalho steht dann
#' „R · mieten.R · Z. 42“). Typisch ist ein Satz mit einem Ergebnis, mit
#' `glue::glue()` gebaut.
#'
#' Wird dasselbe Skript noch einmal ausgeführt, ersetzt das neue Ergebnis den
#' Text der alten Kachel, statt eine zweite anzulegen. Wiedererkannt wird die
#' Kachel an Skript und Zeile, oder an `schluessel`, wenn angegeben. Ihre
#' Überschrift und ein eigener Gedanke dazu bleiben.
#'
#' Das Dossier ist die Datei `Recherche.cdt-dossier.json` im Projektordner (bis
#' 21.11.2026 `Recherche.caderno-dossier.json`; liegt nur die alte da, wird sie
#' weitergeschrieben, bis die App sie umbenennt).
#' Gefunden wird es so: der nächste Ordner über dem Skript, der schon ein
#' Dossier hat; sonst der Ordner, der gerade in Central do Trabalho offen ist.
#' Central do Trabalho muss dafür nicht laufen; ist das Dossier dort offen, zeigt es
#' die Kachel beim nächsten Öffnen.
#'
#' @param text Der Satz für die Kachel, ein einzelner Text.
#' @param thema Die Überschrift im Dossier, unter die die Kachel kommt, so
#'   geschrieben wie dort (Groß- und Kleinschreibung egal). Gibt es sie noch
#'   nicht, wird sie angelegt. `NULL` legt eine neue Kachel unter „Neu“ und lässt
#'   eine bestehende, wo sie ist.
#' @param gedanke Ein eigener Gedanke zur Kachel; leer lässt einen bestehenden.
#' @param schluessel Woran die Kachel wiedererkannt wird. Standard: Skript und
#'   Zeile des Aufrufs. Sinnvoll, wenn sich die Zeile oft verschiebt, z. B.
#'   `schluessel = "median-neumiete"`.
#' @param projekt Der Projektordner, wenn er nicht gefunden werden soll.
#'
#' @return Unsichtbar die Kachel als Liste, so wie sie im Dossier steht.
#' @export
#'
#' @examples
#' \dontrun{
#' median_neu <- 11.4
#' dossier(glue::glue("Median-Neumiete 2025: {median_neu} €/m²."), thema = "Die Mieten steigen")
#' }
dossier <- function(text, thema = NULL, gedanke = "", schluessel = NULL, projekt = NULL) {
  text <- trimws(as.character(text))
  if (length(text) != 1 || is.na(text) || !nzchar(text)) {
    cli::cli_abort("{.arg text} muss ein einzelner, nicht leerer Text sein.")
  }

  wo <- dossier_aufruf(sys.call())
  projekt <- projekt %||% dossier_projekt(wo$pfad)
  if (is.null(projekt)) {
    cli::cli_abort("Kein Dossier gefunden. Öffne den Projektordner in Central do Trabalho oder gib {.arg projekt} an.")
  }
  projekt <- normalizePath(projekt, mustWork = TRUE)
  datei <- dossier_datei(projekt)

  daten <- if (file.exists(datei)) {
    jsonlite::read_json(datei, simplifyVector = FALSE)
  } else {
    list(version = 1L, sections = list(), entries = list())
  }
  if (!identical(as.integer(daten$version), 1L)) {
    cli::cli_abort("Das Dossier {.file {datei}} stammt aus einer neueren Version von Central do Trabalho und bleibt unverändert.")
  }

  # Die Quelle: das Skript relativ zum Projekt, mit der Zeile als Stelle
  quelle <- if (!is.null(wo$pfad)) {
    list(
      path = dossier_relativ(wo$pfad, projekt),
      title = basename(wo$pfad),
      page = if (is.null(wo$zeile)) "" else paste0("Z. ", wo$zeile)
    )
  } else {
    list(app = "R", title = "Konsole", page = "")
  }
  schluessel <- schluessel %||% paste(quelle$path %||% "Konsole", wo$zeile %||% text)
  # "caderno-dossier" bleibt, auch nach der Umbenennung der App: sonst bekäme dieselbe Stelle eine
  # neue Kennung und ihre Kachel läge doppelt im Dossier
  id <- paste0("r-", substr(cli::hash_md5(paste("caderno-dossier", projekt, schluessel)), 1, 24))

  # Die Überschrift: eine bestehende mit diesem Namen, sonst eine neue am Ende
  abschnitt <- NULL
  if (!is.null(thema)) {
    titel <- vapply(daten$sections, function(s) tolower(trimws(s$title)), character(1))
    treffer <- which(titel == tolower(trimws(thema)))
    if (length(treffer)) {
      abschnitt <- daten$sections[[treffer[1]]]$id
      thema <- daten$sections[[treffer[1]]]$title
    } else {
      abschnitt <- paste0("t-", substr(cli::hash_md5(paste(projekt, thema)), 1, 16))
      reihenfolge <- vapply(daten$sections, function(s) as.numeric(s$order), numeric(1))
      daten$sections[[length(daten$sections) + 1]] <- list(
        id = abschnitt, title = trimws(thema), note = "",
        order = if (length(reihenfolge)) max(reihenfolge) + 1 else 0
      )
    }
  }

  ids <- vapply(daten$entries, function(e) e$id, character(1))
  da <- which(ids == id)
  if (length(da)) {
    kachel <- daten$entries[[da]]
    kachel$text <- text
    kachel$source <- quelle
    kachel$hidden <- FALSE
    if (nzchar(gedanke)) kachel$note <- gedanke
    if (!is.null(abschnitt)) kachel$section <- abschnitt
    daten$entries[[da]] <- kachel
  } else {
    kachel <- list(
      id = id, text = text, source = quelle, sourceNote = "", note = gedanke,
      section = abschnitt %||% "inbox", order = round(as.numeric(Sys.time()) * 1000),
      starred = FALSE, question = FALSE, hidden = FALSE
    )
    daten$entries[[length(daten$entries) + 1]] <- kachel
  }

  # Erst neben die Datei schreiben, dann umbenennen: ein halb geschriebenes Dossier gibt es nie
  json <- jsonlite::toJSON(daten, auto_unbox = TRUE, null = "null", pretty = TRUE, digits = NA)
  neu <- tempfile(".cdt-dossier-", tmpdir = projekt, fileext = ".tmp")
  writeLines(enc2utf8(as.character(json)), neu, useBytes = TRUE)
  if (!file.rename(neu, datei)) {
    unlink(neu)
    cli::cli_abort("Das Dossier {.file {datei}} ließ sich nicht schreiben.")
  }

  wohin <- if (is.null(thema)) "" else paste0(" · ", thema)
  cli::cli_alert_success("Im Dossier {.val {basename(projekt)}}{wohin}: {text}")
  invisible(kachel)
}

# Woher der Aufruf kommt: Datei und Zeile. Ein mit source() gelesenes Skript kennt beides
# selbst; in RStudio und Positron fragt die Funktion den Editor und sucht dort die Zeile mit
# dem Aufruf (die Schreibmarke ist nach Strg+Enter schon eine Zeile weiter).
dossier_aufruf <- function(aufruf) {
  ref <- attr(aufruf, "srcref")
  if (!is.null(ref)) {
    pfad <- utils::getSrcFilename(ref, full.names = TRUE)
    if (length(pfad) && nzchar(pfad) && file.exists(pfad)) {
      return(list(pfad = normalizePath(pfad), zeile = ref[[1]]))
    }
  }
  if (requireNamespace("rstudioapi", quietly = TRUE) && rstudioapi::isAvailable()) {
    kontext <- tryCatch(rstudioapi::getSourceEditorContext(), error = function(e) NULL)
    if (!is.null(kontext) && nzchar(kontext$path)) {
      zeilen <- kontext$contents
      marke <- kontext$selection[[1]]$range$start[["row"]]
      aufrufe <- grep("dossier\\s*\\(", zeilen)
      vorher <- aufrufe[aufrufe <= marke]
      zeile <- if (length(vorher)) max(vorher) else if (length(aufrufe)) min(aufrufe) else NULL
      return(list(pfad = normalizePath(kontext$path), zeile = zeile))
    }
  }
  datei <- sub("^--file=", "", grep("^--file=", commandArgs(), value = TRUE))
  if (length(datei) == 1 && file.exists(datei)) {
    return(list(pfad = normalizePath(datei), zeile = NULL))
  }
  list(pfad = NULL, zeile = NULL)
}

# Der nächste Ordner über dem Skript mit einem Dossier, sonst der in Central do Trabalho offene
dossier_projekt <- function(pfad) {
  if (!is.null(pfad)) {
    ordner <- dirname(pfad)
    repeat {
      if (file.exists(dossier_datei(ordner))) return(ordner)
      oben <- dirname(ordner)
      if (identical(oben, ordner)) break
      ordner <- oben
    }
  }
  # Central do Trabalho; bis 21.11.2026 hieß die App Caderno Cabral und schrieb in ihren Ordner
  for (app in c("com.robinkohrs.centraldotrabalho", "com.robinkohrs.cadernocabral")) {
    offen <- file.path(Sys.getenv("HOME"), "Library", "Application Support", app, "dossier-root")
    if (file.exists(offen)) {
      ordner <- trimws(paste(readLines(offen, warn = FALSE, encoding = "UTF-8"), collapse = ""))
      if (nzchar(ordner) && dir.exists(ordner)) return(ordner)
    }
  }
  NULL
}

# Die Dossier-Datei eines Ordners: der neue Name, außer es liegt nur die Datei unter dem alten da
dossier_datei <- function(ordner) {
  neu <- file.path(ordner, "Recherche.cdt-dossier.json")
  alt <- file.path(ordner, "Recherche.caderno-dossier.json")
  if (!file.exists(neu) && file.exists(alt)) alt else neu
}

# Ein Pfad relativ zum Projekt, wie das Dossier ihn speichert; außerhalb bleibt er absolut
dossier_relativ <- function(pfad, projekt) {
  start <- paste0(sub("/$", "", projekt), "/")
  if (startsWith(pfad, start)) substring(pfad, nchar(start) + 1) else pfad
}
