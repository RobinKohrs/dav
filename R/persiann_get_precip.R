.persiann_grid <- list(
  nrows = 480L,
  ncols = 1440L,
  xmin = 0,
  xmax = 360,
  ymin = -60,
  ymax = 60,
  res = 0.25,
  nodata = -9999,
  crs = "EPSG:4326"
)

.persiann_base_url <- "https://persiann.eng.uci.edu/CHRSdata/PERSIANN"

.persiann_timestep_info <- function() {
  tibble::tibble(
    timestep = c("hourly", "3hourly", "6hourly", "daily", "monthly", "yearly"),
    folder = c("hrly", "3hrly", "6hrly", "daily", "monthly", "yearly"),
    hours = list(
      0:23,
      c(0, 3, 6, 9, 12, 15, 18, 21),
      c(0, 6, 12, 18),
      integer(),
      integer(),
      integer()
    ),
    by = c("1 hour", "3 hours", "6 hours", "1 day", "1 month", "1 year"),
    units = c(
      "mm over 1 hour",
      "mm over 3 hours",
      "mm over 6 hours",
      "mm over 24 hours",
      "mm over the calendar month",
      "mm over the calendar year"
    )
  )
}

.persiann_normalize_timestep <- function(timestep) {
  if (missing(timestep) || is.null(timestep) || !nzchar(trimws(as.character(timestep)[1]))) {
    cli::cli_abort("{.arg timestep} must be supplied.")
  }
  x <- tolower(trimws(as.character(timestep)[1]))
  x <- gsub("[ _\\-]", "", x)
  aliases <- c(
    hourly = "hourly", hrly = "hourly", `1hrly` = "hourly", `1h` = "hourly",
    hour = "hourly", hours = "hourly",
    `3hourly` = "3hourly", `3hrly` = "3hourly", `3h` = "3hourly",
    `6hourly` = "6hourly", `6hrly` = "6hourly", `6h` = "6hourly",
    daily = "daily", `1d` = "daily", day = "daily", days = "daily",
    monthly = "monthly", `1m` = "monthly", month = "monthly", months = "monthly",
    yearly = "yearly", `1y` = "yearly", annual = "yearly", year = "yearly",
    years = "yearly"
  )
  if (!x %in% names(aliases)) {
    cli::cli_abort(c(
      "Unknown {.arg timestep} {.val {timestep}}.",
      "i" = "Use one of: hourly, 3hourly, 6hourly, daily, monthly, yearly."
    ))
  }
  unname(aliases[[x]])
}

.persiann_as_utc <- function(x, arg = "start") {
  if (inherits(x, "POSIXt")) {
    return(lubridate::with_tz(as.POSIXct(x), "UTC"))
  }
  if (inherits(x, "Date")) {
    return(lubridate::as_datetime(x, tz = "UTC"))
  }
  if (is.numeric(x) && length(x) == 1 && x >= 1900 && x <= 2100) {
    return(lubridate::as_datetime(sprintf("%04d-01-01", as.integer(x)), tz = "UTC"))
  }
  if (is.character(x) && length(x) == 1) {
    parsed <- lubridate::parse_date_time(
      x,
      orders = c("YmdHMS", "YmdHM", "YmdH", "Ymd", "Ym", "Y"),
      tz = "UTC",
      quiet = TRUE
    )
    if (!is.na(parsed)) {
      return(parsed)
    }
  }
  cli::cli_abort("Could not parse {.arg {arg}} value {.val {x}} as a date/time.")
}

.persiann_snap <- function(dt, timestep) {
  dt <- lubridate::with_tz(dt, "UTC")
  if (timestep == "hourly") {
    return(lubridate::floor_date(dt, "hour"))
  }
  if (timestep %in% c("3hourly", "6hourly")) {
    dt <- lubridate::floor_date(dt, "hour")
    step <- if (timestep == "3hourly") 3L else 6L
    h <- lubridate::hour(dt)
    lubridate::hour(dt) <- (h %/% step) * step
    return(dt)
  }
  if (timestep == "daily") {
    return(lubridate::as_datetime(lubridate::as_date(dt), tz = "UTC"))
  }
  if (timestep == "monthly") {
    return(lubridate::floor_date(dt, "month"))
  }
  lubridate::floor_date(dt, "year")
}

.persiann_seq <- function(start, end, timestep, info) {
  start <- .persiann_snap(start, timestep)
  end <- .persiann_snap(end, timestep)
  if (end < start) {
    cli::cli_abort("{.arg end} is before {.arg start}.")
  }
  times <- seq(start, end, by = info$by)
  if (timestep %in% c("3hourly", "6hourly")) {
    times <- times[lubridate::hour(times) %in% info$hours[[1]]]
  }
  times
  times
}

.persiann_file_for <- function(dt, timestep, info) {
  yy <- sprintf("%02d", lubridate::year(dt) %% 100L)
  ddd <- sprintf("%03d", lubridate::yday(dt))
  hh <- sprintf("%02d", lubridate::hour(dt))
  mm <- sprintf("%02d", lubridate::month(dt))
  yyyy <- sprintf("%04d", lubridate::year(dt))

  filename <- switch(
    timestep,
    hourly = glue::glue("m6s4rr{yy}{ddd}{hh}.bin.gz"),
    `3hourly` = glue::glue("m6s4_3h{yy}{ddd}{hh}.bin.gz"),
    `6hourly` = glue::glue("m6s4_6h{yy}{ddd}{hh}.bin.gz"),
    daily = glue::glue("ms6s4_d{yy}{ddd}.bin.gz"),
    monthly = glue::glue("ms6s4_m{yy}{mm}.bin.gz"),
    yearly = glue::glue("ms6s4_y{yy}.bin.gz")
  )
  filename <- as.character(filename)

  url <- if (timestep == "hourly") {
    paste(.persiann_base_url, info$folder, yyyy, filename, sep = "/")
  } else {
    paste(.persiann_base_url, info$folder, filename, sep = "/")
  }

  rel <- if (timestep == "hourly") {
    file.path(info$folder, yyyy, filename)
  } else {
    file.path(info$folder, filename)
  }

  list(datetime = dt, filename = filename, url = url, rel = rel)
}

.persiann_catalog <- function(start, end, timestep) {
  meta <- .persiann_timestep_info()
  info <- meta[meta$timestep == timestep, , drop = FALSE]
  times <- .persiann_seq(start, end, timestep, info)
  if (length(times) < 1) {
    cli::cli_abort("No {timestep} timestamps fall between {.arg start} and {.arg end}.")
  }
  rows <- lapply(times, function(dt) .persiann_file_for(dt, timestep, info))
  tibble::tibble(
    datetime = do.call(c, lapply(rows, `[[`, "datetime")),
    filename = vapply(rows, `[[`, character(1), "filename"),
    url = vapply(rows, `[[`, character(1), "url"),
    rel = vapply(rows, `[[`, character(1), "rel"),
    units = info$units
  )
}

.persiann_cache_dir <- function(dest_dir = NULL) {
  if (!is.null(dest_dir)) {
    return(dest_dir)
  }
  if (getRversion() >= "4.0.0") {
    return(file.path(tools::R_user_dir("davR", "cache"), "persiann"))
  }
  file.path(tempdir(), "persiann")
}

.persiann_download_one <- function(url, dest, overwrite = FALSE, timeout_seconds = 120) {
  dir.create(dirname(dest), recursive = TRUE, showWarnings = FALSE)
  if (file.exists(dest) && !overwrite && file.info(dest)$size > 0) {
    return(list(path = dest, status = "cached"))
  }

  part <- paste0(dest, ".part")
  if (file.exists(part)) {
    unlink(part, force = TRUE)
  }

  ua <- "davR (PERSIANN download; https://github.com/robinkohrs/dav)"
  resp <- tryCatch(
    httr::GET(
      url,
      httr::user_agent(ua),
      httr::write_disk(part, overwrite = TRUE),
      httr::timeout(timeout_seconds)
    ),
    error = function(e) e
  )

  if (inherits(resp, "error")) {
    if (file.exists(part)) unlink(part, force = TRUE)
    return(list(path = NA_character_, status = "error", detail = conditionMessage(resp)))
  }

  code <- httr::status_code(resp)
  if (code == 404L) {
    if (file.exists(part)) unlink(part, force = TRUE)
    return(list(path = NA_character_, status = "missing"))
  }
  if (code >= 400L || !file.exists(part) || file.info(part)$size == 0) {
    if (file.exists(part)) unlink(part, force = TRUE)
    return(list(path = NA_character_, status = "error", detail = paste("HTTP", code)))
  }

  ok <- file.rename(part, dest)
  if (!ok) {
    file.copy(part, dest, overwrite = TRUE)
    unlink(part, force = TRUE)
  }
  list(path = dest, status = "downloaded")
}

.persiann_read_rast <- function(path) {
  n <- .persiann_grid$nrows * .persiann_grid$ncols
  con <- gzfile(path, "rb")
  on.exit(close(con), add = TRUE)
  vals <- readBin(con, what = "numeric", n = n, size = 4L, endian = "big")
  if (length(vals) != n) {
    cli::cli_abort("Unexpected file size in {.path {path}} ({length(vals)} values, expected {n}).")
  }
  vals[vals <= -9000] <- NA_real_

  r <- terra::rast(
    nrows = .persiann_grid$nrows,
    ncols = .persiann_grid$ncols,
    xmin = .persiann_grid$xmin,
    xmax = .persiann_grid$xmax,
    ymin = .persiann_grid$ymin,
    ymax = .persiann_grid$ymax,
    crs = .persiann_grid$crs
  )
  terra::values(r) <- vals
  names(r) <- "precip_mm"
  r
}

.persiann_lon360 <- function(lon) {
  ifelse(lon < 0, lon + 360, lon)
}

.persiann_as_bbox <- function(bbox) {
  if (is.null(bbox)) {
    return(NULL)
  }
  if (inherits(bbox, c("sf", "sfc"))) {
    bbox <- sf::st_transform(bbox, 4326)
    e <- sf::st_bbox(bbox)
    return(c(xmin = unname(e[["xmin"]]), xmax = unname(e[["xmax"]]),
             ymin = unname(e[["ymin"]]), ymax = unname(e[["ymax"]])))
  }
  if (inherits(bbox, c("SpatVector", "SpatRaster", "SpatExtent"))) {
    if (inherits(bbox, "SpatExtent")) {
      e <- bbox
    } else {
      if (terra::crs(bbox) != "" && !grepl("4326|WGS 84|longlat", terra::crs(bbox), ignore.case = TRUE)) {
        bbox <- terra::project(bbox, "EPSG:4326")
      }
      e <- terra::ext(bbox)
    }
    return(c(xmin = terra::xmin(e), xmax = terra::xmax(e),
             ymin = terra::ymin(e), ymax = terra::ymax(e)))
  }
  if (!is.numeric(bbox) || length(bbox) != 4L) {
    cli::cli_abort("{.arg bbox} must be {.code c(xmin, xmax, ymin, ymax)} or an sf/terra object.")
  }
  if (!is.null(names(bbox)) && all(c("xmin", "xmax", "ymin", "ymax") %in% names(bbox))) {
    return(c(xmin = bbox[["xmin"]], xmax = bbox[["xmax"]],
             ymin = bbox[["ymin"]], ymax = bbox[["ymax"]]))
  }
  c(xmin = bbox[1], xmax = bbox[2], ymin = bbox[3], ymax = bbox[4])
}

.persiann_prep_rast <- function(r, lon = NULL, bbox = NULL) {
  use_180 <- FALSE
  if (!is.null(lon) && any(lon < 0, na.rm = TRUE)) {
    use_180 <- TRUE
  }
  if (!is.null(bbox) && (bbox["xmin"] < 0 || bbox["xmax"] < 0)) {
    use_180 <- TRUE
  }
  if (use_180) {
    r <- terra::rotate(r)
  }
  if (!is.null(bbox)) {
    e <- terra::ext(bbox["xmin"], bbox["xmax"], bbox["ymin"], bbox["ymax"])
    r <- terra::crop(r, e, snap = "out")
  }
  r
}


#' Download PERSIANN satellite precipitation
#'
#' Pulls the operational CHRS PERSIANN product (0.25°, 60°S–60°N, March 2000–
#' present) from the public HTTP archive for any supported time step. Pass
#' `lon`/`lat` for a tidy point time series, or `bbox` / neither for a
#' [terra::SpatRaster].
#'
#' Files are cached locally so repeat calls do not re-download. Near-real-time
#' files typically appear with a ~2 day delay; missing timestamps are skipped.
#'
#' @param start Start of the period. Date, POSIXct, year (`2024`), or a string
#'   such as `"2024-07-01"` or `"2024-07-01 18"`. UTC.
#' @param end End of the period. Defaults to `start`.
#' @param timestep Time resolution. One of `"hourly"`, `"3hourly"`,
#'   `"6hourly"`, `"daily"`, `"monthly"`, `"yearly"`. Portal aliases such as
#'   `"1hrly"` / `"3hrly"` also work.
#' @param lon,lat Optional WGS84 coordinates for point extraction. Vectors are
#'   allowed (one series per location). Longitude may be −180–180 or 0–360.
#' @param bbox Optional crop extent `c(xmin, xmax, ymin, ymax)`, or an `sf` /
#'   terra object. Ignored when `lon`/`lat` are set.
#' @param dest_dir Directory for cached `.bin.gz` files. Defaults to the davR
#'   user cache.
#' @param overwrite If `TRUE`, re-download files that are already cached.
#' @param verbose Print progress.
#' @param timeout_seconds HTTP timeout per file.
#'
#' @return A tibble with `datetime`, `precip_mm`, and location columns when
#'   `lon`/`lat` are given; otherwise a [terra::SpatRaster] (one layer per
#'   timestamp) with `terra::time()` set.
#'
#' @source <https://persiann.eng.uci.edu/CHRSdata/PERSIANN/>
#'   Hsu et al. (1997), Journal of Applied Meteorology.
#'
#' @seealso [imerg_get_precip()] for NASA IMERG (0.1°, ~4 hour latency, PPS login).
#'
#' @export
#' @importFrom httr GET user_agent write_disk timeout status_code
#' @importFrom terra rast extract rotate crop time
#' @importFrom lubridate with_tz as_datetime as_date floor_date parse_date_time year yday hour month
#' @importFrom cli cli_abort cli_alert_info cli_alert_success cli_alert_warning cli_progress_bar cli_progress_update cli_progress_done
#' @importFrom tibble tibble
#' @importFrom dplyr bind_rows
#' @importFrom glue glue
#'
#' @examples
#' \dontrun{
#' # Daily rainfall at the CHRS portal coordinates (Lake Baikal area)
#' persiann_get_precip(
#'   "2024-07-01", "2024-07-07",
#'   timestep = "daily",
#'   lon = 106.484,
#'   lat = 51.631
#' )
#'
#' # One global daily grid
#' r <- persiann_get_precip("2024-07-15", timestep = "daily")
#'
#' # Crop to a bounding box (Vienna region)
#' r_at <- persiann_get_precip(
#'   "2024-07-01", "2024-07-03",
#'   timestep = "daily",
#'   bbox = c(16, 17, 48, 49)
#' )
#'
#' # 3-hourly, monthly, yearly use the same arguments
#' persiann_get_precip("2024-07-01", "2024-07-02", "3hourly", lon = 16.37, lat = 48.21)
#' persiann_get_precip("2024-01", "2024-06", "monthly", lon = 16.37, lat = 48.21)
#' persiann_get_precip(2020, 2023, "yearly", lon = 16.37, lat = 48.21)
#' }
persiann_get_precip <- function(
    start,
    end = start,
    timestep = "daily",
    lon = NULL,
    lat = NULL,
    bbox = NULL,
    dest_dir = NULL,
    overwrite = FALSE,
    verbose = TRUE,
    timeout_seconds = 120
) {
  timestep <- .persiann_normalize_timestep(timestep)
  start <- .persiann_as_utc(start, "start")
  end <- .persiann_as_utc(end, "end")
  bbox <- .persiann_as_bbox(bbox)
  dest_dir <- .persiann_cache_dir(dest_dir)

  point_mode <- !is.null(lon) || !is.null(lat)
  if (xor(is.null(lon), is.null(lat))) {
    cli::cli_abort("Provide both {.arg lon} and {.arg lat}, or neither.")
  }
  if (point_mode) {
    if (!is.numeric(lon) || !is.numeric(lat) || length(lon) != length(lat)) {
      cli::cli_abort("{.arg lon} and {.arg lat} must be numeric vectors of the same length.")
    }
    if (any(lat < -60 | lat > 60)) {
      cli::cli_abort("PERSIANN only covers latitudes from 60°S to 60°N.")
    }
  }
  if (!is.null(bbox) && (bbox["ymin"] > 60 || bbox["ymax"] < -60)) {
    cli::cli_abort("Requested {.arg bbox} is outside PERSIANN coverage (60°S to 60°N).")
  }

  catalog <- .persiann_catalog(start, end, timestep)
  n <- nrow(catalog)
  if (verbose) {
    cli::cli_alert_info(
      "PERSIANN {timestep}: {n} file{?s} from {format(catalog$datetime[1], tz = 'UTC')} to {format(catalog$datetime[n], tz = 'UTC')} UTC"
    )
  }
  if (!point_mode && n > 100) {
    cli::cli_alert_warning(
      "Returning {n} global/cropped rasters. For long series, pass {.arg lon}/{.arg lat} instead."
    )
  }

  catalog$path <- NA_character_
  catalog$status <- NA_character_
  if (verbose) {
    cli::cli_progress_bar("PERSIANN files", total = n, clear = TRUE)
  }
  for (i in seq_len(n)) {
    dest <- file.path(dest_dir, catalog$rel[i])
    res <- .persiann_download_one(
      catalog$url[i],
      dest,
      overwrite = overwrite,
      timeout_seconds = timeout_seconds
    )
    catalog$path[i] <- res$path
    catalog$status[i] <- res$status
    if (verbose) {
      cli::cli_progress_update()
    }
  }
  if (verbose) {
    cli::cli_progress_done()
  }

  ok <- catalog[!is.na(catalog$path), , drop = FALSE]
  n_miss <- sum(catalog$status == "missing", na.rm = TRUE)
  n_err <- sum(catalog$status == "error", na.rm = TRUE)
  if (n_miss > 0 || n_err > 0) {
    cli::cli_alert_warning(
      "Skipped {n_miss} missing and {n_err} failed file{?s} (near-real-time PERSIANN has a ~2 day delay)."
    )
  }
  if (nrow(ok) == 0) {
    cli::cli_abort("No PERSIANN files could be downloaded for this request.")
  }
  if (verbose) {
    n_dl <- sum(ok$status == "downloaded")
    n_cache <- sum(ok$status == "cached")
    cli::cli_alert_success("Using {nrow(ok)} file{?s} ({n_dl} downloaded, {n_cache} cached) in {.path {dest_dir}}")
  }

  if (point_mode) {
    lon360 <- .persiann_lon360(lon)
    pts <- cbind(lon360, lat)
    rows <- vector("list", nrow(ok))
    for (i in seq_len(nrow(ok))) {
      r <- .persiann_read_rast(ok$path[i])
      ex <- terra::extract(r, pts)
      rows[[i]] <- tibble::tibble(
        datetime = ok$datetime[i],
        lon = lon,
        lat = lat,
        precip_mm = ex[[ncol(ex)]],
        timestep = timestep,
        units = ok$units[i],
        product = "PERSIANN"
      )
    }
    out <- dplyr::bind_rows(rows)
    attr(out, "source") <- "https://persiann.eng.uci.edu/CHRSdata/PERSIANN/"
    return(out)
  }

  layers <- vector("list", nrow(ok))
  for (i in seq_len(nrow(ok))) {
    r <- .persiann_read_rast(ok$path[i])
    r <- .persiann_prep_rast(r, bbox = bbox)
    names(r) <- format(ok$datetime[i], "%Y-%m-%dT%H%M", tz = "UTC")
    layers[[i]] <- r
  }
  out <- terra::rast(layers)
  terra::time(out) <- ok$datetime
  terra::units(out) <- "mm"
  terra::varnames(out) <- "precip_mm"
  out
}
