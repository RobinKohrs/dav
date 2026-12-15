.imerg_nodata <- 29999
.imerg_ua <- "davR (IMERG PPS HTTPS client; https://github.com/robinkohrs/dav)"

.imerg_run_catalog <- function() {
  tibble::tibble(
    run = c("early", "late", "final"),
    host = c(
      "https://jsimpsonhttps.pps.eosdis.nasa.gov",
      "https://jsimpsonhttps.pps.eosdis.nasa.gov",
      "https://arthurhouhttps.pps.eosdis.nasa.gov"
    ),
    path_prefix = c("imerg/gis/early", "imerg/gis", "gpmdata"),
    layout = c("year_month", "year_month", "year_month_day"),
    products = list(
      c("30min", "3hr", "1day"),
      c("30min", "3hr", "1day", "3day", "7day", "1month"),
      c("30min", "1day", "1month")
    ),
    latency = c("~4–5 hours", "~14–15 hours", "~3–4 months")
  )
}

.imerg_normalize_run <- function(run) {
  x <- tolower(trimws(as.character(run)[1]))
  aliases <- c(
    early = "early", e = "early", nrt = "early",
    late = "late", l = "late",
    final = "final", f = "final", research = "final"
  )
  if (!x %in% names(aliases)) {
    cli::cli_abort(c(
      "Unknown IMERG {.arg run} {.val {run}}.",
      "i" = "Use {.code early}, {.code late}, or {.code final}."
    ))
  }
  unname(aliases[[x]])
}

.imerg_normalize_temporal <- function(temporal) {
  x <- tolower(trimws(as.character(temporal)[1]))
  x <- gsub("[ _\\-]", "", x)
  aliases <- c(
    `30min` = "30min", `30m` = "30min", `30minutes` = "30min",
    halfhourly = "30min", halfhour = "30min", `0.5h` = "30min",
    `3hr` = "3hr", `3h` = "3hr", `3hourly` = "3hr", `3hours` = "3hr",
    `1day` = "1day", `1d` = "1day", daily = "1day", day = "1day",
    `3day` = "3day", `3d` = "3day", `3days` = "3day",
    `7day` = "7day", `7d` = "7day", `7days` = "7day", weekly = "7day",
    `1month` = "1month", `1m` = "1month", monthly = "1month", month = "1month"
  )
  if (!x %in% names(aliases)) {
    cli::cli_abort(c(
      "Unknown IMERG {.arg temporal} {.val {temporal}}.",
      "i" = "Use 30min, 3hr, 1day, 3day, 7day, or 1month (availability depends on run)."
    ))
  }
  unname(aliases[[x]])
}

.imerg_check_product <- function(run, temporal) {
  catlg <- .imerg_run_catalog()
  info <- catlg[catlg$run == run, , drop = FALSE]
  allowed <- info$products[[1]]
  if (!temporal %in% allowed) {
    cli::cli_abort(c(
      "IMERG {run} does not provide {.val {temporal}} GIS files.",
      "i" = "Available: {paste(allowed, collapse = ', ')}."
    ))
  }
  info
}

.imerg_scale_factor <- function(run, temporal, variable = "accum") {
  variable <- tolower(as.character(variable)[1])
  if (variable %in% c("rate", "total.rate")) {
    if (identical(temporal, "1month")) 1000 else 10
  } else if (identical(temporal, "1month")) {
    1
  } else {
    10
  }
}

.imerg_units <- function(run, temporal, variable = "accum") {
  variable <- tolower(as.character(variable)[1])
  if (variable %in% c("rate", "total.rate")) {
    if (identical(temporal, "1month")) "mm/h (monthly mean)" else "mm/h"
  } else {
    glue::glue("mm over {temporal}")
  }
}

.imerg_dir_url <- function(run, year, month, day = NULL, text = FALSE) {
  catlg <- .imerg_run_catalog()
  info <- catlg[catlg$run == run, , drop = FALSE]
  host <- info$host
  if (text) {
    host <- paste0(host, "/text")
  }
  yyyy <- sprintf("%04d", as.integer(year))
  mm <- sprintf("%02d", as.integer(month))
  if (identical(info$layout, "year_month_day")) {
    if (is.null(day)) {
      return(paste(host, info$path_prefix, yyyy, mm, sep = "/"))
    }
    dd <- sprintf("%02d", as.integer(day))
    return(paste(host, info$path_prefix, yyyy, mm, dd, "gis", sep = "/"))
  }
  paste(host, info$path_prefix, yyyy, mm, sep = "/")
}

.imerg_request <- function(url, path = NULL, timeout_seconds = 120) {
  cred <- .imerg_credentials()
  req <- httr2::request(url)
  req <- httr2::req_auth_basic(req, cred$user, cred$password)
  req <- httr2::req_user_agent(req, .imerg_ua)
  req <- httr2::req_timeout(req, timeout_seconds)
  req <- httr2::req_error(req, is_error = function(resp) FALSE)
  if (is.null(path)) {
    httr2::req_perform(req)
  } else {
    httr2::req_perform(req, path = path)
  }
}

.imerg_status_abort <- function(resp, url) {
  code <- httr2::resp_status(resp)
  if (code == 401L || code == 403L) {
    cli::cli_abort(c(
      "PPS authentication failed (HTTP {code}) for {.url {url}}.",
      "i" = "Check {.code PPS_USER} / {.code PPS_PASS}. Username and password are usually your registered email.",
      "i" = "Register at {.url https://registration.pps.eosdis.nasa.gov/} and enable the matching archive (NRT vs research)."
    ))
  }
  if (code >= 400L) {
    cli::cli_abort("PPS request failed with HTTP {code} for {.url {url}}.")
  }
  invisible(resp)
}

.imerg_parse_text_listing <- function(body) {
  lines <- unlist(strsplit(body, "\r?\n"))
  lines <- trimws(lines)
  lines <- lines[nzchar(lines)]
  lines <- lines[!startsWith(lines, "<")]
  lines
}

.imerg_parse_html_listing <- function(body) {
  doc <- xml2::read_html(body)
  hrefs <- xml2::xml_text(xml2::xml_find_all(doc, "//a/@href"))
  hrefs[nzchar(hrefs)]
}

.imerg_list_hrefs <- function(run, year, month, day = NULL, timeout_seconds = 60) {
  text_url <- paste0(.imerg_dir_url(run, year, month, day, text = TRUE), "/")
  html_url <- paste0(.imerg_dir_url(run, year, month, day, text = FALSE), "/")

  resp <- .imerg_request(text_url, timeout_seconds = timeout_seconds)
  code <- httr2::resp_status(resp)
  if (code == 404L) {
    return(character())
  }
  if (code == 200L) {
    body <- httr2::resp_body_string(resp)
    if (!grepl("^\\s*<", body)) {
      hrefs <- .imerg_parse_text_listing(body)
      if (length(hrefs) > 0) {
        return(hrefs)
      }
    }
  } else if (code %in% c(401L, 403L)) {
    .imerg_status_abort(resp, text_url)
  }

  resp <- .imerg_request(html_url, timeout_seconds = timeout_seconds)
  if (httr2::resp_status(resp) == 404L) {
    return(character())
  }
  .imerg_status_abort(resp, html_url)
  body <- httr2::resp_body_string(resp)
  .imerg_parse_html_listing(body)
}

.imerg_parse_hms <- function(x) {
  hh <- as.integer(substr(x, 1, 2))
  mm <- as.integer(substr(x, 3, 4))
  ss <- as.integer(substr(x, 5, 6))
  hh * 3600 + mm * 60 + ss
}

.imerg_duration_seconds <- function(temporal) {
  switch(
    temporal,
    `30min` = 30 * 60,
    `3hr` = 3 * 3600,
    `1day` = 24 * 3600,
    `3day` = 3 * 24 * 3600,
    `7day` = 7 * 24 * 3600,
    `1month` = NA_real_,
    NA_real_
  )
}

.imerg_parse_filename <- function(filename) {
  fn <- basename(filename)
  tibble::tibble(
    filename = fn,
    prefix = stringr::str_extract(fn, "^3B-[A-Z0-9-]+"),
    date_raw = stringr::str_extract(fn, "(?<=3IMERG\\.)\\d{8}"),
    start_hms = stringr::str_extract(fn, "(?<=-S)\\d{6}"),
    end_hms = stringr::str_extract(fn, "(?<=-E)\\d{6}"),
    sequence = stringr::str_extract(fn, "(?<=\\.)\\d{4}(?=\\.V)"),
    version = stringr::str_extract(fn, "V\\d+[A-Z]?"),
    temporal_suffix = stringr::str_extract(fn, "(30min|3hr|1day|3day|7day|1month)"),
    variable = dplyr::case_when(
      grepl("total\\.rate", fn, ignore.case = TRUE) ~ "rate",
      grepl("total\\.accum", fn, ignore.case = TRUE) ~ "accum",
      grepl("liquidPercent|ice\\.tif|liquid\\.tif|numValid|numPrecip", fn) ~ "other",
      grepl("\\.tfw$", fn, ignore.case = TRUE) ~ "worldfile",
      grepl("\\.tif$", fn, ignore.case = TRUE) ~ "accum",
      grepl("\\.zip$", fn, ignore.case = TRUE) ~ "zip",
      TRUE ~ NA_character_
    ),
    ext = tolower(tools::file_ext(fn))
  )
}

.imerg_shift_month <- function(x, n) {
  lubridate::`%m+%`(x, lubridate::period(n, "month"))
}

.imerg_enrich_parsed <- function(parsed, run, year, month, day = NULL) {
  prefix <- parsed$prefix
  prefix[is.na(prefix)] <- ""
  temporal <- parsed$temporal_suffix
  temporal[is.na(temporal) & grepl("HHR-E|HHR-L|HHR-GIS", prefix)] <- "30min"
  temporal[is.na(temporal) & grepl("DAY-L|DAY-GIS", prefix)] <- "1day"
  temporal[is.na(temporal) & grepl("MO-L|MO-GIS", prefix)] <- "1month"
  parsed$temporal <- temporal

  parsed$run <- dplyr::case_when(
    grepl("-E$|HHR-E", prefix) ~ "early",
    grepl("-L$|HHR-L|DAY-L|MO-L", prefix) ~ "late",
    grepl("GIS", prefix) ~ "final",
    TRUE ~ run
  )

  ok <- !is.na(parsed$date_raw) & !is.na(parsed$start_hms)
  start <- rep(as.POSIXct(NA_real_, tz = "UTC"), nrow(parsed))
  end <- start
  if (any(ok)) {
    dates <- as.Date(parsed$date_raw[ok], format = "%Y%m%d")
    start[ok] <- as.POSIXct(dates, tz = "UTC") + .imerg_parse_hms(parsed$start_hms[ok])
    end[ok] <- as.POSIXct(dates, tz = "UTC") + .imerg_parse_hms(parsed$end_hms[ok])
    wrap <- ok & !is.na(end) & !is.na(start) & end < start
    wrap[is.na(wrap)] <- FALSE
    end[wrap] <- end[wrap] + 86400
  }
  parsed$timestamp <- start
  parsed$start <- start
  parsed$end <- end

  dur <- vapply(parsed$temporal, .imerg_duration_seconds, numeric(1))
  parsed$period_end <- parsed$end
  parsed$period_start <- parsed$end - dur + 1
  monthly <- parsed$temporal %in% "1month" & !is.na(parsed$date_raw)
  if (any(monthly)) {
    parsed$period_start[monthly] <- as.POSIXct(as.Date(parsed$date_raw[monthly], "%Y%m%d"), tz = "UTC")
    parsed$period_end[monthly] <- .imerg_shift_month(parsed$period_start[monthly], 1) - 1
  }

  html_base <- .imerg_dir_url(run, year, month, day, text = FALSE)
  parsed$url <- paste(html_base, parsed$filename, sep = "/")
  parsed$year <- as.integer(year)
  parsed$month <- as.integer(month)
  parsed$day <- if (is.null(day)) NA_integer_ else as.integer(day)
  parsed
}

.imerg_is_precip_file <- function(parsed, temporal, variable = "accum") {
  if (nrow(parsed) == 0) {
    return(logical())
  }
  keep <- !is.na(parsed$temporal) & parsed$temporal == temporal
  keep <- keep & !parsed$variable %in% c("other", "worldfile")
  keep <- keep & parsed$ext %in% c("tif", "zip")
  if (identical(variable, "rate")) {
    keep <- keep & parsed$variable %in% c("rate", "zip")
  } else if (identical(variable, "accum")) {
    keep <- keep & parsed$variable %in% c("accum", "zip")
  }
  keep
}

.imerg_prefer_tif <- function(files) {
  if (nrow(files) == 0) {
    return(files)
  }
  files$pref <- ifelse(files$ext == "tif", 1L, 2L)
  files <- files[order(files$timestamp, files$pref, files$filename), , drop = FALSE]
  files <- files[!duplicated(paste(files$timestamp, files$temporal)), , drop = FALSE]
  files$pref <- NULL
  files
}

.imerg_list_one_dir <- function(run, year, month, temporal, day = NULL, variable = "accum",
                                timeout_seconds = 60) {
  hrefs <- .imerg_list_hrefs(run, year, month, day, timeout_seconds = timeout_seconds)
  if (length(hrefs) == 0) {
    return(.imerg_empty_catalog())
  }
  names_only <- basename(sub("/$", "", hrefs))
  names_only <- names_only[!names_only %in% c("", ".", "..")]
  names_only <- names_only[!grepl("^(Parent Directory|Name|Last modified)", names_only)]
  parsed <- .imerg_parse_filename(names_only)
  parsed <- .imerg_enrich_parsed(parsed, run, year, month, day)
  parsed <- parsed[.imerg_is_precip_file(parsed, temporal, variable), , drop = FALSE]
  .imerg_prefer_tif(parsed)
}

.imerg_empty_catalog <- function() {
  tibble::tibble(
    run = character(),
    temporal = character(),
    version = character(),
    timestamp = as.POSIXct(character(), tz = "UTC"),
    start = as.POSIXct(character(), tz = "UTC"),
    end = as.POSIXct(character(), tz = "UTC"),
    period_start = as.POSIXct(character(), tz = "UTC"),
    period_end = as.POSIXct(character(), tz = "UTC"),
    filename = character(),
    url = character(),
    ext = character(),
    variable = character(),
    year = integer(),
    month = integer(),
    day = integer()
  )
}

.imerg_select_cols <- function(files) {
  if (nrow(files) == 0) {
    return(.imerg_empty_catalog())
  }
  files[, c(
    "run", "temporal", "version", "timestamp", "start", "end",
    "period_start", "period_end", "filename", "url", "ext", "variable",
    "year", "month", "day"
  )]
}

.imerg_list_month <- function(run, year, month, temporal, variable = "accum",
                              timeout_seconds = 60, verbose = FALSE) {
  info <- .imerg_run_catalog()
  info <- info[info$run == run, ]
  if (identical(info$layout, "year_month_day")) {
    hrefs <- .imerg_list_hrefs(run, year, month, day = NULL, timeout_seconds = timeout_seconds)
    days <- unique(as.integer(stringr::str_extract(basename(sub("/$", "", hrefs)), "^\\d{2}$")))
    days <- days[!is.na(days)]
    if (length(days) == 0) {
      days <- 1:31
    }
    out <- lapply(days, function(d) {
      .imerg_list_one_dir(run, year, month, temporal, day = d, variable = variable,
                          timeout_seconds = timeout_seconds)
    })
    return(dplyr::bind_rows(out))
  }
  .imerg_list_one_dir(run, year, month, temporal, day = NULL, variable = variable,
                      timeout_seconds = timeout_seconds)
}


#' List IMERG GIS files on NASA PPS
#'
#' Discovers available GeoTIFF (and zip) names from the PPS directory listing.
#' Filenames are **never constructed**; the directory is the source of truth.
#'
#' @param run Processing stream: `"early"`, `"late"`, or `"final"`.
#' @param year,month Directory to list. Defaults to the current UTC month.
#' @param temporal Accumulation / averaging period (`"30min"`, `"3hr"`,
#'   `"1day"`, …). Availability depends on `run`.
#' @param day Day of month. Used only for Final (`.../YYYY/MM/DD/gis/`). If
#'   `NULL` on Final, every day folder in the month is listed.
#' @param variable `"accum"` (precipitation accumulation, default) or `"rate"`
#'   (Final GIS only).
#' @param timeout_seconds HTTP timeout.
#'
#' @return A tibble of available files and parsed timestamps (from the
#'   filename, not the server "Last modified" time).
#' @export
#' @importFrom httr2 request req_auth_basic req_user_agent req_timeout req_error req_perform resp_status resp_body_string
#' @examples
#' \dontrun{
#' imerg_set_credentials("you@example.com")
#' imerg_list(run = "early", year = 2026, month = 8, temporal = "30min")
#' }
imerg_list <- function(run = "early",
                       year = NULL,
                       month = NULL,
                       temporal = "30min",
                       day = NULL,
                       variable = "accum",
                       timeout_seconds = 60) {
  run <- .imerg_normalize_run(run)
  temporal <- .imerg_normalize_temporal(temporal)
  .imerg_check_product(run, temporal)
  now <- lubridate::now(tzone = "UTC")
  if (is.null(year)) year <- lubridate::year(now)
  if (is.null(month)) month <- lubridate::month(now)
  files <- .imerg_list_month(run, year, month, temporal, variable, timeout_seconds)
  .imerg_select_cols(files)
}


#' Latest available IMERG GIS file
#'
#' Lists the current and previous UTC month (Final: those months' day folders)
#' and returns the file with the maximum filename observation timestamp.
#'
#' @inheritParams imerg_list
#' @export
#' @examples
#' \dontrun{
#' imerg_latest(run = "early", temporal = "30min")
#' }
imerg_latest <- function(run = "early",
                         temporal = "30min",
                         variable = "accum",
                         timeout_seconds = 60) {
  run <- .imerg_normalize_run(run)
  temporal <- .imerg_normalize_temporal(temporal)
  .imerg_check_product(run, temporal)
  now <- lubridate::floor_date(lubridate::now(tzone = "UTC"), "month")
  months <- unique(c(now, .imerg_shift_month(now, -1)))
  if (identical(run, "final")) {
    months <- unique(c(.imerg_shift_month(now, -3), .imerg_shift_month(now, -4), .imerg_shift_month(now, -2)))
  }
  files <- dplyr::bind_rows(lapply(months, function(d) {
    .imerg_list_month(
      run, lubridate::year(d), lubridate::month(d),
      temporal, variable, timeout_seconds
    )
  }))
  files <- .imerg_select_cols(files)
  if (nrow(files) == 0) {
    cli::cli_abort("No IMERG {run} {.val {temporal}} files found in the latest PPS directories.")
  }
  files <- files[order(files$timestamp, decreasing = TRUE), , drop = FALSE]
  files[1, , drop = FALSE]
}


.imerg_local_rel <- function(files) {
  day_part <- ifelse(is.na(files$day), "", sprintf("%02d", files$day))
  rel <- file.path(files$run, sprintf("%04d", files$year), sprintf("%02d", files$month))
  rel <- ifelse(nzchar(day_part), file.path(rel, day_part), rel)
  file.path(rel, files$filename)
}

.imerg_unzip_accum <- function(zip_path, variable = "accum") {
  needle <- if (identical(variable, "rate")) "total.rate.tif" else "total.accum.tif"
  out_dir <- file.path(dirname(zip_path), tools::file_path_sans_ext(basename(zip_path)))
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  utils::unzip(zip_path, exdir = out_dir)
  hits <- list.files(out_dir, pattern = needle, recursive = TRUE, full.names = TRUE)
  if (length(hits) == 0) {
    hits <- list.files(out_dir, pattern = "\\.tif$", recursive = TRUE, full.names = TRUE)
    hits <- hits[!grepl("ice|liquid|Percent|numValid|numPrecip|tfw", hits, ignore.case = TRUE)]
  }
  if (length(hits) == 0) {
    cli::cli_abort("No precipitation GeoTIFF found inside {.path {zip_path}}.")
  }
  hits[[1]]
}


#' Download IMERG GIS files discovered by [imerg_list()]
#'
#' Skips files that already exist unless `overwrite = TRUE`. Zip files (Final)
#' are unpacked to the accumulation (or rate) GeoTIFF.
#'
#' @param files A tibble from [imerg_list()], [imerg_latest()], or
#'   [imerg_download_range()].
#' @param dest_dir Root directory. Files are stored as
#'   `dest_dir/<run>/YYYY/MM/<filename>`.
#' @param overwrite Re-download existing files.
#' @param timeout_seconds HTTP timeout per file.
#' @param verbose Progress messages.
#'
#' @return `files` with a `local_path` column pointing at the GeoTIFF to read.
#' @export
imerg_download <- function(files,
                           dest_dir = NULL,
                           overwrite = FALSE,
                           timeout_seconds = 120,
                           verbose = TRUE) {
  if (is.null(files) || nrow(files) == 0) {
    cli::cli_abort("No IMERG files to download.")
  }
  dest_dir <- .imerg_cache_dir(dest_dir)
  files$local_path <- NA_character_
  files$status <- NA_character_
  rel <- .imerg_local_rel(files)
  if (verbose) {
    cli::cli_progress_bar("IMERG download", total = nrow(files), clear = TRUE)
  }
  for (i in seq_len(nrow(files))) {
    dest <- file.path(dest_dir, rel[i])
    dir.create(dirname(dest), recursive = TRUE, showWarnings = FALSE)
    tif_guess <- dest
    if (identical(files$ext[i], "zip")) {
      tif_guess <- file.path(
        dirname(dest),
        tools::file_path_sans_ext(files$filename[i]),
        paste0(tools::file_path_sans_ext(files$filename[i]), ".tif")
      )
    }
    existing_tif <- if (file.exists(dest) && grepl("\\.tif$", dest)) dest else {
      hits <- list.files(dirname(dest), pattern = "total\\.(accum|rate)\\.tif$",
                         recursive = TRUE, full.names = TRUE)
      if (length(hits)) hits[[1]] else NA_character_
    }
    if (!overwrite && !is.na(existing_tif) && file.exists(existing_tif) &&
        file.info(existing_tif)$size > 0 && identical(files$ext[i], "tif")) {
      files$local_path[i] <- dest
      files$status[i] <- "cached"
    } else if (!overwrite && identical(files$ext[i], "zip") && file.exists(dest) &&
               file.info(dest)$size > 0) {
      files$local_path[i] <- .imerg_unzip_accum(dest, files$variable[i])
      files$status[i] <- "cached"
    } else {
      part <- paste0(dest, ".part")
      if (file.exists(part)) unlink(part, force = TRUE)
      resp <- tryCatch(
        .imerg_request(files$url[i], path = part, timeout_seconds = timeout_seconds),
        error = function(e) e
      )
      if (inherits(resp, "error")) {
        if (file.exists(part)) unlink(part, force = TRUE)
        files$status[i] <- "error"
      } else {
        code <- httr2::resp_status(resp)
        if (code == 404L) {
          if (file.exists(part)) unlink(part, force = TRUE)
          files$status[i] <- "missing"
        } else if (code >= 400L) {
          if (file.exists(part)) unlink(part, force = TRUE)
          if (code %in% c(401L, 403L)) {
            .imerg_status_abort(resp, files$url[i])
          }
          files$status[i] <- "error"
        } else if (!file.exists(part) || file.info(part)$size < 1000) {
          if (file.exists(part)) unlink(part, force = TRUE)
          files$status[i] <- "error"
        } else {
          ok <- file.rename(part, dest)
          if (!ok) {
            file.copy(part, dest, overwrite = TRUE)
            unlink(part, force = TRUE)
          }
          if (identical(files$ext[i], "zip")) {
            files$local_path[i] <- .imerg_unzip_accum(dest, files$variable[i])
          } else {
            files$local_path[i] <- dest
          }
          files$status[i] <- "downloaded"
        }
      }
    }
    if (verbose) cli::cli_progress_update()
  }
  if (verbose) cli::cli_progress_done()
  n_ok <- sum(!is.na(files$local_path))
  n_skip <- sum(files$status == "cached", na.rm = TRUE)
  n_dl <- sum(files$status == "downloaded", na.rm = TRUE)
  if (verbose) {
    cli::cli_alert_success(
      "IMERG: {n_ok} file{?s} ready ({n_dl} downloaded, {n_skip} cached) in {.path {dest_dir}}"
    )
  }
  files
}

.imerg_cache_dir <- function(dest_dir = NULL) {
  if (!is.null(dest_dir)) {
    return(dest_dir)
  }
  if (getRversion() >= "4.0.0") {
    return(file.path(tools::R_user_dir("davR", "cache"), "imerg"))
  }
  file.path(tempdir(), "imerg")
}

.imerg_discover_range <- function(start, end, run, temporal, variable, timeout_seconds, verbose = FALSE) {
  start <- .persiann_as_utc(start, "start")
  end <- .persiann_as_utc(end, "end")
  months <- .imerg_month_seq(start, end)
  if (verbose) {
    cli::cli_alert_info(
      "Listing IMERG {run} {.val {temporal}} in {length(months)} month{?s} on PPS"
    )
  }
  files <- dplyr::bind_rows(lapply(months, function(d) {
    .imerg_list_month(
      run, lubridate::year(d), lubridate::month(d),
      temporal, variable, timeout_seconds
    )
  }))
  files <- .imerg_select_cols(files)
  files[!is.na(files$timestamp) & files$timestamp >= start & files$timestamp <= end, ]
}

.imerg_one_per_utc_day <- function(files) {
  if (nrow(files) == 0) {
    return(files)
  }
  files$day_utc <- as.Date(files$timestamp, tz = "UTC")
  files <- files[order(files$day_utc, files$timestamp), ]
  files <- files[order(files$timestamp, decreasing = TRUE), ]
  files <- files[!duplicated(files$day_utc), ]
  files$day_utc <- NULL
  files[order(files$timestamp), ]
}

.imerg_month_seq <- function(start, end) {
  start <- lubridate::floor_date(start, "month")
  end <- lubridate::floor_date(end, "month")
  out <- start
  while (utils::tail(out, 1) < end) {
    out <- c(out, .imerg_shift_month(utils::tail(out, 1), 1))
  }
  out
}


#' Download IMERG GIS files for a time range
#'
#' Lists each involved `YYYY/MM` directory once, filters by filename timestamp,
#' then downloads.
#'
#' @param start,end Inclusive UTC range (Date, POSIXct, or string).
#' @inheritParams imerg_list
#' @inheritParams imerg_download
#' @export
imerg_download_range <- function(start,
                                 end = start,
                                 run = "early",
                                 temporal = "30min",
                                 dest_dir = NULL,
                                 variable = "accum",
                                 overwrite = FALSE,
                                 timeout_seconds = 120,
                                 verbose = TRUE) {
  run <- .imerg_normalize_run(run)
  temporal <- .imerg_normalize_temporal(temporal)
  .imerg_check_product(run, temporal)
  files <- .imerg_discover_range(start, end, run, temporal, variable, timeout_seconds, verbose)
  if (nrow(files) == 0) {
    cli::cli_abort("No IMERG {run} {.val {temporal}} files in that time range.")
  }
  imerg_download(
    files, dest_dir = dest_dir, overwrite = overwrite,
    timeout_seconds = timeout_seconds, verbose = verbose
  )
}


#' Incrementally update a local IMERG archive
#'
#' Lists the current and previous UTC month and downloads only files that are
#' not already on disk.
#'
#' @inheritParams imerg_download
#' @inheritParams imerg_list
#' @export
imerg_update <- function(dest_dir = NULL,
                         run = "early",
                         temporal = "30min",
                         variable = "accum",
                         timeout_seconds = 120,
                         verbose = TRUE) {
  run <- .imerg_normalize_run(run)
  temporal <- .imerg_normalize_temporal(temporal)
  .imerg_check_product(run, temporal)
  now <- lubridate::floor_date(lubridate::now(tzone = "UTC"), "month")
  months <- unique(c(now, .imerg_shift_month(now, -1)))
  files <- dplyr::bind_rows(lapply(months, function(d) {
    .imerg_list_month(
      run, lubridate::year(d), lubridate::month(d),
      temporal, variable, timeout_seconds
    )
  }))
  files <- .imerg_select_cols(files)
  if (nrow(files) == 0) {
    cli::cli_alert_warning("No IMERG files listed; nothing to update.")
    return(files)
  }
  imerg_download(
    files, dest_dir = dest_dir, overwrite = FALSE,
    timeout_seconds = timeout_seconds, verbose = verbose
  )
}


#' Read an IMERG GIS GeoTIFF as millimetres
#'
#' Applies NASA's integer scaling and the missing-data value `29999`. Early/Late
#' 30 min–7 day accumulations are stored as 0.1 mm (`/ 10`). Monthly Late/Final
#' accumulations are already millimetres (`/ 1`). Final *rate* files use `/ 10`
#' (or `/ 1000` for monthly mean rate).
#'
#' @param path Path to a `.tif` (or a zip from Final GIS).
#' @param run,temporal Used to choose the scale factor. Parsed from the filename
#'   when omitted.
#' @param variable `"accum"` or `"rate"`.
#' @param scale If `FALSE`, return the raw integers.
#'
#' @return A [terra::SpatRaster] in millimetres (or mm/h for rate).
#' @export
imerg_read_rast <- function(path, run = NULL, temporal = NULL, variable = "accum",
                            scale = TRUE) {
  if (grepl("\\.zip$", path, ignore.case = TRUE)) {
    path <- .imerg_unzip_accum(path, variable)
  }
  meta <- .imerg_parse_filename(path)
  meta <- .imerg_enrich_parsed(meta, if (is.null(run)) "early" else run, 2000, 1, NULL)
  if (is.null(run)) run <- meta$run[1]
  if (is.null(temporal)) temporal <- meta$temporal[1]
  r <- terra::rast(path)
  r[r == .imerg_nodata] <- NA
  if (isTRUE(scale)) {
    r <- r / .imerg_scale_factor(run, temporal, variable)
  }
  names(r) <- "precip_mm"
  terra::varnames(r) <- "precip_mm"
  terra::units(r) <- if (variable == "rate") "mm/h" else "mm"
  if (!is.na(meta$timestamp[1])) {
    terra::time(r) <- meta$timestamp[1]
  }
  r
}


#' Download IMERG precipitation as a raster or point series
#'
#' High-level wrapper around [imerg_list()] / [imerg_download_range()] and
#' [imerg_read_rast()]. Discovers filenames from PPS; never guesses the
#' sequence field in `3B-HHR-E...1320...`.
#'
#' Pass `latest = TRUE` to take the newest file (current + previous month).
#' Pass `lon`/`lat` for a tidy series, `bbox` to crop, or neither for a global
#' (or cropped) [terra::SpatRaster].
#'
#' For `temporal = "1day"`, one file per UTC date is kept (the latest rolling
#' 24-hour accumulation that day) so the result is comparable to PERSIANN daily
#' grids. Use [imerg_download_range()] if you need every 3-hourly 1-day update.
#'
#' @param start,end UTC range. Ignored when `latest = TRUE`.
#' @param timestep Alias of `temporal` (e.g. `"daily"` → `"1day"`).
#' @param run `"early"`, `"late"`, or `"final"`.
#' @param latest If `TRUE`, download only the newest available file.
#' @param dest_dir Cache root for GeoTIFFs (`<run>/YYYY/MM/…`). Defaults to the
#'   davR user cache.
#' @inheritParams persiann_get_precip
#' @inheritParams imerg_list
#'
#' @return A tibble (point mode) or [terra::SpatRaster]. Values are millimetres
#'   after NASA scaling.
#' @seealso [persiann_get_precip()]
#' @export
#' @examples
#' \dontrun{
#' imerg_set_credentials("you@example.com")
#' imerg_get_precip(latest = TRUE, run = "early", timestep = "30min")
#' imerg_get_precip("2026-08-21", "2026-08-25", "daily", run = "early")
#' imerg_get_precip("2026-08-26", timestep = "30min", lon = 16.37, lat = 48.21)
#' }
imerg_get_precip <- function(start = NULL,
                             end = start,
                             timestep = "30min",
                             run = "early",
                             lon = NULL,
                             lat = NULL,
                             bbox = NULL,
                             dest_dir = NULL,
                             latest = FALSE,
                             variable = "accum",
                             overwrite = FALSE,
                             verbose = TRUE,
                             timeout_seconds = 120) {
  run <- .imerg_normalize_run(run)
  temporal <- .imerg_normalize_temporal(timestep)
  .imerg_check_product(run, temporal)
  bbox <- .persiann_as_bbox(bbox)
  dest_dir <- .imerg_cache_dir(dest_dir)

  point_mode <- !is.null(lon) || !is.null(lat)
  if (xor(is.null(lon), is.null(lat))) {
    cli::cli_abort("Provide both {.arg lon} and {.arg lat}, or neither.")
  }
  if (point_mode && (!is.numeric(lon) || !is.numeric(lat) || length(lon) != length(lat))) {
    cli::cli_abort("{.arg lon} and {.arg lat} must be numeric vectors of the same length.")
  }

  if (isTRUE(latest)) {
    files <- imerg_latest(run = run, temporal = temporal, variable = variable,
                          timeout_seconds = timeout_seconds)
  } else {
    if (is.null(start)) {
      cli::cli_abort("Supply {.arg start}/{.arg end}, or set {.code latest = TRUE}.")
    }
    files <- .imerg_discover_range(
      start, end, run, temporal, variable, timeout_seconds, verbose
    )
    if (temporal == "1day" && nrow(files) > 0) {
      files <- .imerg_one_per_utc_day(files)
    }
    if (nrow(files) == 0) {
      cli::cli_abort("No IMERG {run} {.val {temporal}} files in that time range.")
    }
  }

  files <- imerg_download(
    files, dest_dir = dest_dir, overwrite = overwrite,
    timeout_seconds = timeout_seconds, verbose = verbose
  )

  files <- files[!is.na(files$local_path), , drop = FALSE]
  if (nrow(files) == 0) {
    cli::cli_abort("No IMERG files were downloaded.")
  }
  files <- files[order(files$timestamp), , drop = FALSE]

  read_one <- function(i) {
    r <- imerg_read_rast(
      files$local_path[i], run = files$run[i],
      temporal = files$temporal[i], variable = files$variable[i]
    )
    if (!is.null(bbox)) {
      e <- terra::ext(bbox["xmin"], bbox["xmax"], bbox["ymin"], bbox["ymax"])
      r <- terra::crop(r, e, snap = "out")
    }
    names(r) <- format(files$timestamp[i], "%Y-%m-%dT%H%M", tz = "UTC")
    terra::time(r) <- files$timestamp[i]
    r
  }

  if (point_mode) {
    pts <- cbind(lon, lat)
    rows <- vector("list", nrow(files))
    for (i in seq_len(nrow(files))) {
      r <- read_one(i)
      ex <- terra::extract(r, pts)
      rows[[i]] <- tibble::tibble(
        datetime = files$timestamp[i],
        lon = lon,
        lat = lat,
        precip_mm = ex[[ncol(ex)]],
        timestep = temporal,
        units = .imerg_units(run, temporal, variable),
        product = paste("IMERG", run),
        version = files$version[i]
      )
    }
    return(dplyr::bind_rows(rows))
  }

  if (!point_mode && nrow(files) > 100) {
    cli::cli_alert_warning(
      "Returning {nrow(files)} rasters. For long series, pass {.arg lon}/{.arg lat}."
    )
  }
  layers <- lapply(seq_len(nrow(files)), read_one)
  out <- terra::rast(layers)
  terra::time(out) <- files$timestamp
  terra::units(out) <- if (variable == "rate") "mm/h" else "mm"
  terra::varnames(out) <- "precip_mm"
  out
}
