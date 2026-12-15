.statistik_atlas_headers <- function() {
  httr::add_headers(
    `User-Agent` = paste0(
      "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) ",
      "AppleWebKit/537.36 (KHTML, like Gecko) ",
      "Chrome/120.0.0.0 Safari/537.36"
    ),
    `Accept`  = "application/json, text/javascript, */*; q=0.01",
    `Referer` = "https://www.statistik.at/atlas/"
  )
}

.statistik_atlas_get_json <- function(query, error_label) {
  resp <- httr::GET(
    "https://www.statistik.at/gs-atlas/ATLAS_IMAP_WFS/ows",
    query = query,
    .statistik_atlas_headers()
  )
  httr::stop_for_status(resp)
  txt <- httr::content(resp, as = "text", encoding = "UTF-8")
  if (!grepl("^\\s*[{\\[]", txt)) {
    snippet <- substr(gsub("[[:space:]]+", " ", txt), 1L, 300L)
    cli::cli_abort(c(
      "Statistik Austria WFS did not return JSON for {error_label}.",
      "x" = "{snippet}"
    ))
  }
  jsonlite::fromJSON(txt, simplifyVector = FALSE)
}

# Look up STATatlas DDT tables for Gemeinde population by year.
# Each year is a separate materialized view (e.g. mv_t0374_them_bev_alter_2026).
# YEAR in viewparams is the geometry vintage used by STATatlas, not the data year.
.statistik_atlas_gem_ddt_catalog <- function() {
  data <- .statistik_atlas_get_json(
    query = list(
      service      = "WFS",
      version      = "1.0.0",
      request      = "GetFeature",
      typeName     = "ATLAS_IMAP_WFS:GET_ATLAS_MAP_PG",
      outputFormat = "application/json",
      viewparams   = "map_id:them_bevoelkerung_alter"
    ),
    error_label = "STATatlas map config"
  )

  out <- list()
  for (feat in data$features %||% list()) {
    wp <- feat$properties$wms_params
    if (is.character(wp) && length(wp) == 1L && nzchar(wp)) {
      wp <- tryCatch(jsonlite::fromJSON(wp), error = function(e) NULL)
    }
    ddt <- if (is.list(wp)) wp$DDT else NULL
    if (!is.character(ddt) || length(ddt) != 1L) next
    m <- regexec("_them_bev_alter_([0-9]{4})$", ddt)
    hit <- regmatches(ddt, m)[[1]]
    if (length(hit) != 2L) next
    y <- hit[[2L]]
    if (!is.null(out[[y]])) next
    geom_year <- wp$YEAR
    if (!is.character(geom_year) || length(geom_year) != 1L || !nzchar(geom_year)) {
      geom_year <- paste0(y, "-01-01")
    }
    out[[y]] <- list(ddt = ddt, geom_year = geom_year)
  }
  out
}

.statistik_get_pop_gemeinden_one <- function(year, cfg, verbose = TRUE) {
  if (verbose) {
    cli::cli_alert_info("Fetching Gemeinde population for {year} ({cfg$ddt})...")
  }

  stichtag <- as.Date(paste0(year, "-01-01"))
  viewparams <- paste0(
    "DDT:", cfg$ddt, ";",
    "YEAR:", cfg$geom_year, ";",
    "V1:bev_gesamt;V2:bev_gesamt;V1_ABS:bev_gesamt;",
    "GEN:100;V2FILTER:-1;WIENFLAG:23;"
  )

  data <- .statistik_atlas_get_json(
    query = list(
      service      = "WFS",
      version      = "1.0.0",
      request      = "GetFeature",
      typeName     = "ATLAS_IMAP_WFS:DATA_GEM_GDB_DDT_DS_PG",
      outputFormat = "application/json",
      viewparams   = viewparams,
      propertyName = "ID,NAME,V1,V1_ABS"
    ),
    error_label = paste("Gemeinde population", year)
  )

  feats <- data$features %||% list()
  if (length(feats) == 0L) {
    cli::cli_abort("No Gemeinde features returned for year {year}.")
  }

  .scalar_chr <- function(x) {
    if (is.null(x) || length(x) == 0L || (length(x) == 1L && is.na(x))) {
      return(NA_character_)
    }
    as.character(x[[1L]])
  }
  .scalar_int <- function(x) {
    if (is.null(x) || length(x) == 0L || (length(x) == 1L && is.na(x))) {
      return(NA_integer_)
    }
    suppressWarnings(as.integer(x[[1L]]))
  }

  out <- lapply(feats, function(feat) {
    p <- feat$properties %||% list()
    data.frame(
      g_id     = .scalar_chr(p$ID),
      g_name   = .scalar_chr(p$NAME),
      bev      = {
        v <- .scalar_int(p$V1_ABS)
        if (is.na(v)) .scalar_int(p$V1) else v
      },
      year     = as.integer(year),
      stichtag = stichtag,
      stringsAsFactors = FALSE
    )
  })
  out <- dplyr::bind_rows(out)
  out <- out[!is.na(out$g_id) & nzchar(out$g_id), ]
  out <- out[order(out$g_id), ]
  rownames(out) <- NULL
  tibble::as_tibble(out)
}

#' Population by Austrian municipality (Hauptwohnsitz)
#'
#' Downloads the total population (`bev_gesamt`) of every Austrian municipality
#' on 1 January of `year` from the Statistik Austria STATatlas WFS (same
#' endpoint as the interactive map *Bevölkerung nach Alter*). Geometry is
#' dropped; the result is a tidy table with `g_id`.
#'
#' Vienna is returned as **23 Gemeindebezirke** (`g_id` `90101`–`92301`), not as
#' a single municipality, matching `WIENFLAG:23` in the STATatlas request.
#' Rows are joined to the municipal geography STATatlas uses for that layer
#' (typically a recent 1 January), so `g_id` stays comparable across years.
#'
#' Each year uses a separate STATatlas table (e.g. `mv_t0374_them_bev_alter_2026`
#' vs `mv_t0151_them_bev_alter_2008`). The function looks the table id up from
#' the map config, then requests `bev_gesamt` without polygons.
#'
#' Help: [Bevölkerung zu Jahres-/Quartalsanfang](https://www.statistik.at/statistiken/bevoelkerung-und-soziales/bevoelkerung/bevoelkerungsstand/bevoelkerung-zu-jahres-/-quartalsanfang)
#' (topic page),
#' [Standard-Dokumentation Bevölkerungsstand](https://www.statistik.at/fileadmin/shared/QM/Standarddokumentationen/B_1/std_b_bevoelkerungsstand.pdf),
#' [STATatlas: Bevölkerung nach Alter](https://www.statistik.at/atlas/?mapid=them_bevoelkerung_alter).
#'
#' @param year Integer scalar or vector. Calendar year(s) to fetch. STATatlas
#'   currently covers **2002** through the latest published year (2026 at
#'   the time of writing).
#' @param verbose Logical. Print progress messages. Default `TRUE`.
#'
#' @return A tibble with one row per municipality (and year, if `year` has
#'   length > 1):
#' \describe{
#'   \item{`g_id`}{Character. Official 5-digit municipality code (GKZ).}
#'   \item{`g_name`}{Character. Municipality name.}
#'   \item{`bev`}{Integer. Total population (Hauptwohnsitz) on 1 January.}
#'   \item{`year`}{Integer.}
#'   \item{`stichtag`}{`Date`. Always `{year}-01-01`.}
#' }
#'
#' @source Statistik Austria, Statistik des Bevölkerungsstandes, via STATatlas
#'   WFS `ATLAS_IMAP_WFS:DATA_GEM_GDB_DDT_DS_PG`.
#'   Topic page: \url{https://www.statistik.at/statistiken/bevoelkerung-und-soziales/bevoelkerung/bevoelkerungsstand/bevoelkerung-zu-jahres-/-quartalsanfang}
#'   STATatlas: \url{https://www.statistik.at/atlas/?mapid=them_bevoelkerung_alter}
#' @references Statistik Austria.
#'   \emph{Standard-Dokumentation: Quartalsweise Statistik des Bevölkerungsstandes}.
#'   \url{https://www.statistik.at/fileadmin/shared/QM/Standarddokumentationen/B_1/std_b_bevoelkerungsstand.pdf}
#' @seealso [at_get_gemeinden()], [statistik_get_pop_grid()]
#'
#' @importFrom rlang %||% .data
#' @importFrom httr GET add_headers stop_for_status content
#' @importFrom jsonlite fromJSON
#' @importFrom cli cli_abort cli_alert_info cli_alert_success
#' @importFrom dplyr bind_rows arrange
#' @importFrom tibble as_tibble
#' @export
#' @examples
#' \dontrun{
#' # All municipalities, 1 January 2026
#' statistik_get_pop_gemeinden(2026)
#'
#' # Time series 2008–2026
#' statistik_get_pop_gemeinden(2008:2026)
#' }
statistik_get_pop_gemeinden <- function(year, verbose = TRUE) {
  if (!is.numeric(year) || length(year) < 1L || anyNA(year)) {
    cli::cli_abort("{.arg year} must be one or more non-missing numeric values.")
  }
  year <- unique(as.integer(year))

  catalog <- .statistik_atlas_gem_ddt_catalog()
  missing <- year[!as.character(year) %in% names(catalog)]
  if (length(missing) > 0L) {
    available <- sort(as.integer(names(catalog)))
    cli::cli_abort(c(
      "No STATatlas Gemeinde population table for year{?s} {missing}.",
      "i" = "Available years: {min(available)}\u2013{max(available)}."
    ))
  }

  parts <- lapply(year, function(y) {
    .statistik_get_pop_gemeinden_one(
      year = y,
      cfg = catalog[[as.character(y)]],
      verbose = verbose
    )
  })
  out <- dplyr::bind_rows(parts)
  out <- dplyr::arrange(out, .data$year, .data$g_id)

  if (verbose) {
    cli::cli_alert_success(
      "Done. {nrow(out)} rows | {length(unique(out$year))} year(s) | {length(unique(out$g_id))} municipalities."
    )
  }
  out
}
