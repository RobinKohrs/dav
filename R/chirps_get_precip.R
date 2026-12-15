# CHIRPS v3.0 precipitation from the Climate Hazards Center (UC Santa Barbara)
#
# How the download works:
#   1. Turn start/end into the list of periods (days, pentads, dekads, months or years).
#   2. Read the server's folder listings to see which files exist (final first,
#      preliminary as a fallback for the most recent periods).
#   3. For each file, read only the requested area:
#      - Cloud-Optimized GeoTIFFs (.cog) are cropped on the server via GDAL /vsicurl/,
#        so only a few hundred KB are transferred per file.
#      - Plain GeoTIFFs (.tif) are downloaded in full (15-25 MB) and cropped locally.
#   4. Everything is cached, so the same request a second time does not touch the server.

.chirps_base_url <- "https://data.chc.ucsb.edu/products/CHIRPS/v3.0"
.chirps_cell_size <- 0.05
.chirps_user_agent <- "davR (CHIRPS download; https://github.com/robinkohrs/dav)"

# The server blocks clients for a while when they send too many requests,
# so wait briefly after every file read from the server (not from the cache).
.chirps_pause_seconds <- 0.2

# Folder listings are kept for the R session, so each folder is fetched only once.
.chirps_listings <- new.env(parent = emptyenv())


# Arguments -------------------------------------------------------------------

.chirps_normalize_timestep <- function(timestep) {
  x <- tolower(gsub("[ _\\-]", "", as.character(timestep)[1]))
  aliases <- c(
    daily = "daily", day = "daily", days = "daily", `1d` = "daily",
    pentad = "pentad", pentads = "pentad", pentadal = "pentad", `5d` = "pentad",
    dekad = "dekad", dekads = "dekad", dekadal = "dekad", `10d` = "dekad",
    monthly = "monthly", month = "monthly", months = "monthly", `1m` = "monthly",
    annual = "annual", yearly = "annual", year = "annual", years = "annual", `1y` = "annual"
  )
  if (is.na(x) || !x %in% names(aliases)) {
    cli::cli_abort(c(
      "Unknown {.arg timestep} {.val {timestep}}.",
      "i" = "Use one of: daily, pentad, dekad, monthly, annual."
    ))
  }
  unname(aliases[[x]])
}

# "2024" means the whole year and "2024-07" the whole month:
# as `start` it is the first day, as `end` the last day.
.chirps_parse_date <- function(x, arg, side) {
  if (inherits(x, "Date")) {
    return(x)
  }
  if (inherits(x, "POSIXt")) {
    return(as.Date(x))
  }

  text <- trimws(as.character(x)[1])

  if (grepl("^[0-9]{4}$", text)) {
    if (side == "start") {
      return(as.Date(paste0(text, "-01-01")))
    }
    return(as.Date(paste0(text, "-12-31")))
  }

  if (grepl("^[0-9]{4}-[0-9]{1,2}$", text)) {
    first_day <- as.Date(paste0(text, "-01"))
    if (side == "start") {
      return(first_day)
    }
    return(first_day + unname(lubridate::days_in_month(first_day)) - 1)
  }

  date <- suppressWarnings(lubridate::as_date(text))
  if (is.na(date)) {
    cli::cli_abort("Could not read {.arg {arg}} value {.val {x}} as a date.")
  }
  date
}

# Snap a bbox outwards to the 0.05 degree CHIRPS grid.
.chirps_snap_bbox <- function(bbox) {
  cell <- .chirps_cell_size
  tiny <- 1e-9
  c(
    xmin = max(-180, floor(bbox[["xmin"]] / cell + tiny) * cell),
    xmax = min(180, ceiling(bbox[["xmax"]] / cell - tiny) * cell),
    ymin = max(-60, floor(bbox[["ymin"]] / cell + tiny) * cell),
    ymax = min(60, ceiling(bbox[["ymax"]] / cell - tiny) * cell)
  )
}


# Periods and file names ------------------------------------------------------

# One row per period that overlaps start..end.
# `part` is the pentad (1-6) or dekad (1-3) within its month.
.chirps_periods <- function(start, end, timestep) {
  if (timestep == "daily") {
    days <- seq(start, end, by = "day")
    return(tibble::tibble(date = days, date_end = days, part = NA_integer_))
  }

  if (timestep == "annual") {
    years <- seq(lubridate::year(start), lubridate::year(end))
    return(tibble::tibble(
      date = as.Date(sprintf("%d-01-01", years)),
      date_end = as.Date(sprintf("%d-12-31", years)),
      part = NA_integer_
    ))
  }

  months <- seq(
    lubridate::floor_date(start, "month"),
    lubridate::floor_date(end, "month"),
    by = "month"
  )
  last_days <- months + unname(lubridate::days_in_month(months)) - 1

  if (timestep == "monthly") {
    return(tibble::tibble(date = months, date_end = last_days, part = NA_integer_))
  }

  # Pentads start on days 1, 6, 11, 16, 21, 26; dekads on days 1, 11, 21.
  # The last period of a month always runs to the end of the month.
  first_days <- if (timestep == "pentad") c(1, 6, 11, 16, 21, 26) else c(1, 11, 21)

  periods <- lapply(seq_along(months), function(i) {
    period_start <- months[i] + first_days - 1
    period_end <- c(period_start[-1] - 1, last_days[i])
    tibble::tibble(date = period_start, date_end = period_end, part = seq_along(first_days))
  })
  periods <- dplyr::bind_rows(periods)

  periods[periods$date_end >= start & periods$date <= end, ]
}

# Folder (relative to the base URL) and file name for each period.
# Only daily final, pentad final and monthly final files exist as .cog.
.chirps_locations <- function(periods, timestep, version, daily_method) {
  yyyy <- format(periods$date, "%Y")
  mm <- format(periods$date, "%m")
  dd <- format(periods$date, "%d")

  if (timestep == "daily" && version == "final") {
    folder <- paste0("daily/final/", daily_method, "/cogs/", yyyy)
    filename <- paste0("chirps-v3.0.", daily_method, ".", yyyy, ".", mm, ".", dd, ".cog")
    return(tibble::tibble(folder = folder, filename = filename))
  }

  if (timestep == "daily" && version == "prelim") {
    folder <- paste0("daily/prelim/sat/", yyyy)
    filename <- paste0("chirps-v3.0.prelim.", yyyy, ".", mm, ".", dd, ".tif")
    return(tibble::tibble(folder = folder, filename = filename))
  }

  stem <- switch(
    timestep,
    pentad = paste0("chirps-v3.0.", yyyy, ".", mm, ".", periods$part),
    dekad = paste0("chirps-v3.0.", yyyy, ".", mm, ".", periods$part),
    monthly = paste0("chirps-v3.0.", yyyy, ".", mm),
    annual = paste0("chirps-v3.0.", yyyy)
  )
  product_folder <- c(pentad = "pentads", dekad = "dekads", monthly = "monthly", annual = "annual")[[timestep]]

  if (version == "prelim") {
    folder <- paste0("prelim/", product_folder, "/global/tifs")
    return(tibble::tibble(folder = folder, filename = paste0(stem, ".tif")))
  }

  if (timestep %in% c("pentad", "monthly")) {
    folder <- paste0(product_folder, "/global/cogs")
    return(tibble::tibble(folder = folder, filename = paste0(stem, ".cog")))
  }

  folder <- paste0(product_folder, "/global/tifs")
  tibble::tibble(folder = folder, filename = paste0(stem, ".tif"))
}


# Server access ---------------------------------------------------------------

# Run `fun` up to `tries` times. The CHIRPS server sometimes refuses
# connections for a while, so failed attempts wait a little longer each time.
.chirps_retry <- function(fun, tries = 3, wait_seconds = 10) {
  for (attempt in seq_len(tries)) {
    result <- tryCatch(fun(), error = function(e) e)
    if (!inherits(result, "error")) {
      return(result)
    }
    if (attempt < tries) {
      Sys.sleep(wait_seconds * attempt)
    }
  }
  result
}

# File names in one server folder. A folder that does not exist gives character(0).
.chirps_list_folder <- function(folder, timeout_seconds) {
  if (!is.null(.chirps_listings[[folder]])) {
    return(.chirps_listings[[folder]])
  }

  url <- paste0(.chirps_base_url, "/", folder, "/")
  response <- .chirps_retry(function() {
    httr::GET(url, httr::user_agent(.chirps_user_agent), httr::timeout(timeout_seconds))
  })

  if (inherits(response, "error")) {
    cli::cli_abort(c(
      "Could not reach the CHIRPS server.",
      "x" = conditionMessage(response),
      "i" = "The server at {.url {.chirps_base_url}} sometimes blocks connections for a few minutes. Try again later."
    ))
  }

  status <- httr::status_code(response)
  if (status == 404L) {
    files <- character(0)
  } else if (status >= 400L) {
    cli::cli_abort("CHIRPS folder {.url {url}} returned HTTP {status}.")
  } else {
    html <- httr::content(response, as = "text", encoding = "UTF-8")
    files <- regmatches(html, gregexpr("chirps-v3\\.0[^\"<>/ ]+\\.(cog|tif)", html))[[1]]
    files <- unique(files)
  }

  assign(folder, files, envir = .chirps_listings)
  files
}

.chirps_files_exist <- function(locations, timeout_seconds) {
  exists <- logical(nrow(locations))
  for (folder in unique(locations$folder)) {
    in_folder <- locations$folder == folder
    available <- .chirps_list_folder(folder, timeout_seconds)
    exists[in_folder] <- locations$filename[in_folder] %in% available
  }
  exists
}

# Which file to use for each period: final where it exists,
# otherwise preliminary (if allowed), otherwise none.
.chirps_catalog <- function(periods, timestep, daily_method, prelim, timeout_seconds) {
  catalog <- dplyr::bind_cols(
    periods,
    .chirps_locations(periods, timestep, "final", daily_method)
  )
  catalog$version <- "final"
  catalog$daily_method <- if (timestep == "daily") daily_method else NA_character_
  catalog$available <- .chirps_files_exist(catalog, timeout_seconds)

  # Annual files have no preliminary version.
  use_prelim <- prelim && timestep != "annual" && any(!catalog$available)
  if (!use_prelim) {
    return(catalog)
  }

  missing <- which(!catalog$available)
  prelim_locations <- .chirps_locations(catalog[missing, ], timestep, "prelim", daily_method)
  prelim_available <- .chirps_files_exist(prelim_locations, timeout_seconds)

  replace <- missing[prelim_available]
  catalog$folder[replace] <- prelim_locations$folder[prelim_available]
  catalog$filename[replace] <- prelim_locations$filename[prelim_available]
  catalog$version[replace] <- "prelim"
  # Preliminary daily data are always disaggregated with IMERG ("sat").
  if (timestep == "daily") {
    catalog$daily_method[replace] <- "sat"
  }
  catalog$available[replace] <- TRUE

  catalog
}

.chirps_download_file <- function(url, dest, overwrite, timeout_seconds) {
  if (file.exists(dest) && !overwrite && file.info(dest)$size > 0) {
    return("cached")
  }

  dir.create(dirname(dest), recursive = TRUE, showWarnings = FALSE)
  part <- paste0(dest, ".part")

  response <- .chirps_retry(function() {
    httr::GET(
      url,
      httr::user_agent(.chirps_user_agent),
      httr::write_disk(part, overwrite = TRUE),
      httr::timeout(timeout_seconds)
    )
  })

  failed <- inherits(response, "error") || httr::status_code(response) >= 400L
  if (failed) {
    unlink(part, force = TRUE)
    detail <- if (inherits(response, "error")) conditionMessage(response) else paste("HTTP", httr::status_code(response))
    stop(detail, call. = FALSE)
  }

  file.rename(part, dest)
  "downloaded"
}

# GDAL settings for reading .cog files directly from the server:
# do not list the folder on every open, retry on server errors, identify ourselves.
.chirps_use_gdal_settings <- function() {
  settings <- c(
    GDAL_DISABLE_READDIR_ON_OPEN = "EMPTY_DIR",
    GDAL_HTTP_MAX_RETRY = "3",
    GDAL_HTTP_RETRY_DELAY = "10",
    GDAL_HTTP_USERAGENT = .chirps_user_agent
  )
  previous <- terra::getGDALconfig(names(settings))
  terra::setGDALconfig(names(settings), settings)
  previous
}


# Reading one file ------------------------------------------------------------

# CHIRPS marks ocean and missing cells with -9999 (or NaN).
.chirps_clean_values <- function(r) {
  terra::ifel(r < -9000, NA, r)
}

.chirps_write_raster <- function(r, dest) {
  dir.create(dirname(dest), recursive = TRUE, showWarnings = FALSE)
  part <- paste0(dest, ".part")
  terra::writeRaster(r, part, filetype = "GTiff", overwrite = TRUE, gdal = "COMPRESS=DEFLATE")
  file.rename(part, dest)
}

# Returns list(raster, status). `bbox` NULL means the whole grid.
.chirps_read_period <- function(row, bbox, cache_dir, overwrite, timeout_seconds) {
  url <- paste(.chirps_base_url, row$folder, row$filename, sep = "/")
  full_file <- file.path(cache_dir, row$folder, row$filename)

  # Whole grid: download the file as it is.
  if (is.null(bbox)) {
    status <- .chirps_download_file(url, full_file, overwrite, timeout_seconds)
    r <- .chirps_clean_values(terra::rast(full_file))
    return(list(raster = r, status = status))
  }

  area <- terra::ext(bbox[["xmin"]], bbox[["xmax"]], bbox[["ymin"]], bbox[["ymax"]])
  area_key <- sprintf("%.2f_%.2f_%.2f_%.2f", bbox[["xmin"]], bbox[["xmax"]], bbox[["ymin"]], bbox[["ymax"]])
  crop_file <- file.path(
    cache_dir, "crops", area_key, row$folder,
    sub("\\.(cog|tif)$", ".tif", row$filename)
  )

  if (file.exists(crop_file) && !overwrite) {
    return(list(raster = terra::rast(crop_file), status = "cached"))
  }

  if (grepl("\\.cog$", row$filename)) {
    # Cloud-Optimized GeoTIFF: read only the requested window from the server.
    r <- .chirps_retry(function() {
      remote <- terra::rast(paste0("/vsicurl/", url))
      terra::crop(remote, area, snap = "out")
    })
    if (inherits(r, "error")) {
      stop(conditionMessage(r), call. = FALSE)
    }
    status <- "downloaded"
  } else {
    # Plain GeoTIFF: download the whole file once, then crop locally.
    status <- .chirps_download_file(url, full_file, overwrite, timeout_seconds)
    r <- terra::crop(terra::rast(full_file), area, snap = "out")
  }

  r <- .chirps_clean_values(r)
  .chirps_write_raster(r, crop_file)
  list(raster = terra::rast(crop_file), status = status)
}

# All layers must share one grid before they can be stacked.
# Crops of .cog and .tif files can differ by rounding, so align them if needed.
.chirps_stack <- function(layers) {
  template <- layers[[1]]
  for (i in seq_along(layers)) {
    same_grid <- isTRUE(terra::compareGeom(template, layers[[i]], stopOnError = FALSE))
    if (!same_grid) {
      layers[[i]] <- terra::resample(layers[[i]], template, method = "near")
    }
  }
  terra::rast(layers)
}


# Main function ---------------------------------------------------------------

#' Download CHIRPS v3 precipitation
#'
#' Gets precipitation from CHIRPS v3.0 (Climate Hazards Center InfraRed
#' Precipitation with Stations), a gridded dataset over land at 0.05° (about
#' 5 km), 60°S–60°N, from 1981 to near real time. It combines satellite
#' estimates with station data. No login is needed.
#'
#' Pass `lon`/`lat` for a tidy time series at points, `bbox` for a cropped
#' [terra::SpatRaster], or neither for the full quasi-global grid.
#'
#' ## How the download works
#' For daily, pentad and monthly data the server offers Cloud-Optimized
#' GeoTIFFs. With `lon`/`lat` or `bbox`, only the requested area is read from
#' these files (a few hundred KB instead of 15–25 MB per file). Dekad, annual
#' and preliminary files are downloaded in full and cropped locally. Everything
#' is cached in `dest_dir`, so repeating a request is fast and does not
#' contact the server again.
#'
#' ## Daily data: `daily_method`
#' CHIRPS itself is calculated for pentads (5-day periods) and months. Daily
#' values split each pentad total across its days using the daily pattern of
#' another dataset:
#' * `"rnl"`: ERA5 reanalysis, 1981 to present. Best for long, consistent series.
#' * `"sat"`: NASA IMERG satellite data, 1998 to present.
#'
#' Both add up to the same pentad totals but can put the rain on different
#' days. The data provider recommends pentad or monthly totals where possible,
#' and comparing `"rnl"` and `"sat"` when daily values matter (wet days, dry
#' spells, daily extremes).
#'
#' ## Final and preliminary data
#' Final data are usually complete in the third week of the following month.
#' With `prelim = TRUE` (the default), more recent periods are filled with the
#' preliminary product, which appears about two days after each pentad. The
#' `version` column (or a message, for rasters) shows which periods are
#' preliminary. Preliminary daily data always use `"sat"`.
#'
#' @param start Start of the period: a Date, a year (`2024`), a month
#'   (`"2024-07"`) or a day (`"2024-07-15"`). A year or month means its first day.
#' @param end End of the period, in the same forms. A year or month means its
#'   last day, so `chirps_get_precip(2024, timestep = "monthly")` returns all
#'   twelve months of 2024. Defaults to `start`.
#' @param timestep One of `"daily"`, `"pentad"` (5 days; the last pentad of a
#'   month runs to the month's end), `"dekad"` (10 days; the last dekad runs to
#'   the month's end), `"monthly"`, `"annual"`.
#' @param lon,lat Optional WGS84 coordinates for point time series. Vectors
#'   are allowed (one series per location).
#' @param bbox Optional area `c(xmin, xmax, ymin, ymax)` in WGS84, or an `sf` /
#'   terra object (for example the outline of Austria). Ignored when
#'   `lon`/`lat` are set.
#' @param daily_method How daily values are derived: `"rnl"` (ERA5, from 1981)
#'   or `"sat"` (IMERG, from 1998). Only used for `timestep = "daily"`.
#' @param prelim Use preliminary data for periods without final data?
#' @param dest_dir Cache folder. Defaults to the davR user cache
#'   (`tools::R_user_dir("davR", "cache")/chirps`).
#' @param overwrite If `TRUE`, read the files again even if they are cached.
#' @param verbose Print progress.
#' @param timeout_seconds HTTP timeout per request.
#'
#' @return With `lon`/`lat`: a tibble with one row per period and location
#'   and the columns `date` (first day of the period), `date_end` (last day),
#'   `lon`, `lat`, `precip_mm` (total precipitation in the period, in mm),
#'   `timestep`, `version` (`"final"` or `"prelim"`), `daily_method` and
#'   `product`. Otherwise a [terra::SpatRaster] with one layer per period,
#'   values in mm, `terra::time()` set to the first day of each period and
#'   `terra::longnames()` set to `"final"` or `"prelim"` for each layer.
#'
#' @source Climate Hazards Center, UC Santa Barbara:
#'   <https://data.chc.ucsb.edu/products/CHIRPS/v3.0/>.
#'   Funk, C., Peterson, P., Harrison, L., et al. (2026). The Climate Hazards
#'   Center Infrared Precipitation with Stations, Version 3. Scientific Data,
#'   13, 718. \doi{10.1038/s41597-026-07096-4}
#'
#' @seealso [persiann_get_precip()] (0.25°, hourly to yearly) and
#'   [imerg_get_precip()] (0.1°, half-hourly, NASA login) for other satellite
#'   precipitation products.
#'
#' @export
#'
#' @examples
#' \dontrun{
#' # Daily precipitation in Vienna, July 2024
#' wien <- chirps_get_precip("2024-07", timestep = "daily", lon = 16.37, lat = 48.21)
#'
#' # Monthly totals for Vienna and Innsbruck, 1991 to 2020
#' cities <- chirps_get_precip(
#'   1991, 2020,
#'   timestep = "monthly",
#'   lon = c(16.37, 11.39),
#'   lat = c(48.21, 47.27)
#' )
#'
#' # Monthly grids for Austria in 2024
#' austria <- at_get_austria_poly()
#' r <- chirps_get_precip(2024, timestep = "monthly", bbox = austria)
#' terra::plot(r)
#'
#' # Compare the two daily methods
#' rnl <- chirps_get_precip("2024-09-10", "2024-09-20", lon = 16.37, lat = 48.21)
#' sat <- chirps_get_precip("2024-09-10", "2024-09-20", lon = 16.37, lat = 48.21,
#'                          daily_method = "sat")
#' }
chirps_get_precip <- function(
    start,
    end = start,
    timestep = "daily",
    lon = NULL,
    lat = NULL,
    bbox = NULL,
    daily_method = "rnl",
    prelim = TRUE,
    dest_dir = NULL,
    overwrite = FALSE,
    verbose = TRUE,
    timeout_seconds = 300
) {
  # Check the arguments ---------------------------------------------------------

  timestep <- .chirps_normalize_timestep(timestep)
  start <- .chirps_parse_date(start, "start", side = "start")
  end <- .chirps_parse_date(end, "end", side = "end")
  daily_method <- match.arg(daily_method, c("rnl", "sat"))

  if (end < start) {
    cli::cli_abort("{.arg end} ({end}) is before {.arg start} ({start}).")
  }
  if (start < as.Date("1981-01-01")) {
    cli::cli_abort("CHIRPS starts on 1981-01-01, but {.arg start} is {start}.")
  }
  if (timestep == "daily" && daily_method == "sat" && start < as.Date("1998-01-01")) {
    cli::cli_abort(c(
      "Daily CHIRPS with {.code daily_method = \"sat\"} starts on 1998-01-01.",
      "i" = "Use {.code daily_method = \"rnl\"} for earlier days."
    ))
  }

  point_mode <- !is.null(lon) || !is.null(lat)
  if (xor(is.null(lon), is.null(lat))) {
    cli::cli_abort("Provide both {.arg lon} and {.arg lat}, or neither.")
  }

  if (point_mode) {
    if (!is.numeric(lon) || !is.numeric(lat) || length(lon) != length(lat)) {
      cli::cli_abort("{.arg lon} and {.arg lat} must be numeric vectors of the same length.")
    }
    lon <- ifelse(lon > 180, lon - 360, lon)
    if (any(lat < -60 | lat > 60)) {
      cli::cli_abort("CHIRPS only covers latitudes from 60°S to 60°N.")
    }
    # Read a small area around the points; one extra cell on each side.
    bbox <- c(
      xmin = min(lon) - .chirps_cell_size,
      xmax = max(lon) + .chirps_cell_size,
      ymin = min(lat) - .chirps_cell_size,
      ymax = max(lat) + .chirps_cell_size
    )
  } else {
    bbox <- .persiann_as_bbox(bbox)
  }

  if (!is.null(bbox)) {
    if (bbox[["ymin"]] > 60 || bbox[["ymax"]] < -60) {
      cli::cli_abort("{.arg bbox} is outside the CHIRPS coverage (60°S to 60°N).")
    }
    bbox <- .chirps_snap_bbox(bbox)
  }

  if (is.null(dest_dir)) {
    dest_dir <- file.path(tools::R_user_dir("davR", "cache"), "chirps")
  }

  # Find the files ---------------------------------------------------------------

  periods <- .chirps_periods(start, end, timestep)
  catalog <- .chirps_catalog(periods, timestep, daily_method, prelim, timeout_seconds)

  n_missing <- sum(!catalog$available)
  if (n_missing > 0) {
    missing_dates <- catalog$date[!catalog$available]
    cli::cli_alert_warning(
      "No CHIRPS data yet for {n_missing} period{?s} ({min(missing_dates)} to {max(missing_dates)}); skipped."
    )
  }
  catalog <- catalog[catalog$available, ]
  if (nrow(catalog) == 0) {
    cli::cli_abort("No CHIRPS files are available for this request.")
  }

  n <- nrow(catalog)
  if (verbose) {
    method_note <- if (timestep == "daily") paste0(", daily_method = \"", daily_method, "\"") else ""
    cli::cli_alert_info(
      "CHIRPS v3.0 {timestep}{method_note}: {n} file{?s} from {min(catalog$date)} to {max(catalog$date_end)}"
    )
  }
  if (is.null(bbox) && n > 31) {
    cli::cli_alert_warning(
      "Downloading {n} full global files (15-25 MB each). Pass {.arg bbox} or {.arg lon}/{.arg lat} to read only an area."
    )
  }

  # Read the files ---------------------------------------------------------------

  previous_gdal <- .chirps_use_gdal_settings()
  on.exit(terra::setGDALconfig(names(previous_gdal), previous_gdal), add = TRUE)

  layers <- vector("list", n)
  catalog$status <- NA_character_
  if (verbose) {
    cli::cli_progress_bar("CHIRPS files", total = n, clear = TRUE)
  }
  for (i in seq_len(n)) {
    result <- tryCatch(
      .chirps_read_period(catalog[i, ], bbox, dest_dir, overwrite, timeout_seconds),
      error = function(e) list(raster = NULL, status = "error", message = conditionMessage(e))
    )
    layers[i] <- list(result$raster)
    catalog$status[i] <- result$status
    if (result$status != "cached") {
      Sys.sleep(.chirps_pause_seconds)
    }
    if (verbose) {
      cli::cli_progress_update()
    }
  }
  if (verbose) {
    cli::cli_progress_done()
  }

  failed <- catalog$status == "error"
  if (any(failed)) {
    cli::cli_alert_warning(
      "{sum(failed)} file{?s} could not be read and {?was/were} skipped (first: {catalog$date[failed][1]})."
    )
  }
  catalog <- catalog[!failed, ]
  layers <- layers[!failed]
  if (nrow(catalog) == 0) {
    cli::cli_abort("None of the CHIRPS files could be read. The server may be blocking connections; try again later.")
  }

  if (verbose) {
    n_downloaded <- sum(catalog$status == "downloaded")
    n_cached <- sum(catalog$status == "cached")
    cli::cli_alert_success(
      "Read {nrow(catalog)} file{?s} ({n_downloaded} from the server, {n_cached} from the cache in {.path {dest_dir}})"
    )
  }
  n_prelim <- sum(catalog$version == "prelim")
  if (n_prelim > 0) {
    first_prelim <- min(catalog$date[catalog$version == "prelim"])
    cli::cli_alert_info(
      "Preliminary data for {n_prelim} period{?s} (from {first_prelim} on)."
    )
  }

  # Return points as a table ------------------------------------------------------

  if (point_mode) {
    points <- cbind(lon, lat)
    rows <- vector("list", nrow(catalog))
    for (i in seq_len(nrow(catalog))) {
      values <- terra::extract(layers[[i]], points)
      rows[[i]] <- tibble::tibble(
        date = catalog$date[i],
        date_end = catalog$date_end[i],
        lon = lon,
        lat = lat,
        precip_mm = values[[ncol(values)]],
        timestep = timestep,
        version = catalog$version[i],
        daily_method = catalog$daily_method[i],
        product = "CHIRPS v3.0"
      )
    }
    out <- dplyr::bind_rows(rows)
    attr(out, "source") <- .chirps_base_url
    return(out)
  }

  # Return areas as a raster ------------------------------------------------------

  for (i in seq_along(layers)) {
    names(layers[[i]]) <- format(catalog$date[i])
  }
  out <- .chirps_stack(layers)
  terra::time(out) <- catalog$date
  terra::units(out) <- "mm"
  terra::varnames(out) <- "precip_mm"
  # Per layer: "final" or "prelim", read back with terra::longnames().
  terra::longnames(out) <- catalog$version
  out
}
