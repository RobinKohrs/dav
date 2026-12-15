.wl_gtfs_base_url = "https://www.wienerlinien.at/ogd_realtime/doku/ogd/gtfs"
.wl_gtfs_files = c("routes.txt", "trips.txt", "shapes.txt")

.wl_default_cache_dir = function() {
  src_file = system.file("R", "wl_get_lines.R", package = "davR")
  if (nzchar(src_file) && file.exists(src_file)) {
    return(file.path(dirname(dirname(src_file)), "_wiener_linien_cache"))
  }
  file.path(tools::R_user_dir("davR", "cache"), "wiener_linien")
}

.wl_resolve_cache_dir = function(cache_dir) {
  if (is.null(cache_dir) || !nzchar(cache_dir)) {
    cache_dir = .wl_default_cache_dir()
  }
  if (!is.character(cache_dir) || length(cache_dir) != 1L || is.na(cache_dir)) {
    cli::cli_abort("{.arg cache_dir} must be a single, non-empty path.")
  }
  cache_dir = path.expand(cache_dir)
  if (!dir.exists(cache_dir)) {
    dir.create(cache_dir, recursive = TRUE)
  }
  cache_dir
}

.wl_gtfs_url = function(gtfs_dir, filename) {
  if (is.null(gtfs_dir) || !nzchar(gtfs_dir)) {
    return(paste0(.wl_gtfs_base_url, "/", filename))
  }
  gtfs_dir = trimws(as.character(gtfs_dir[[1L]]))
  paste0(sub("/+$", "", gtfs_dir), "/", filename)
}

.wl_gtfs_cached_ok = function(path) {
  isTRUE(file.exists(path) && file.info(path)$size > 1000)
}

.wl_download_gtfs_file = function(url, dest, timeout_seconds) {
  tmp = paste0(dest, ".download")
  on.exit(unlink(tmp), add = TRUE)
  cli::cli_alert_info("Fetching {.url {url}}")
  args = list(
    url,
    httr::user_agent("davR"),
    httr::timeout(timeout_seconds),
    httr::write_disk(tmp, overwrite = TRUE)
  )
  if (interactive()) {
    args = c(args, list(httr::progress()))
  }
  resp = do.call(httr::GET, args)
  if (httr::http_error(resp)) {
    cli::cli_abort(
      "Could not download {.file {basename(dest)}}: HTTP {httr::status_code(resp)} from {.url {url}}."
    )
  }
  first = readLines(tmp, n = 1L, warn = FALSE, encoding = "UTF-8")
  if (length(first) == 0L || grepl("^\\s*<(!DOCTYPE|html)", first, ignore.case = TRUE)) {
    cli::cli_abort("Expected GTFS CSV from {.url {url}}, got HTML or an empty file.")
  }
  ok = file.rename(tmp, dest)
  if (!isTRUE(ok)) {
    file.copy(tmp, dest, overwrite = TRUE)
  }
  dest
}

.wl_gtfs_file_path = function(
  filename,
  gtfs_dir = NULL,
  cache_dir = NULL,
  overwrite = FALSE,
  timeout_seconds = 300
) {
  local_dir = !is.null(gtfs_dir) && nzchar(gtfs_dir) &&
    !grepl("^https?://", gtfs_dir, ignore.case = TRUE)
  if (local_dir) {
    path = file.path(path.expand(gtfs_dir), filename)
    if (!file.exists(path)) {
      cli::cli_abort("GTFS file not found: {.path {path}}")
    }
    return(path)
  }

  cache_dir = .wl_resolve_cache_dir(cache_dir)
  dest = file.path(cache_dir, filename)
  if (!overwrite && .wl_gtfs_cached_ok(dest)) {
    cli::cli_alert_info("Using cached {.path {dest}}")
    return(dest)
  }

  url = .wl_gtfs_url(gtfs_dir, filename)
  .wl_download_gtfs_file(url, dest, timeout_seconds)
}

.wl_read_gtfs_csv = function(path) {
  df = readr::read_csv(path, show_col_types = FALSE, progress = FALSE)
  names(df)[1] = sub("^\ufeff", "", names(df)[1])
  df
}

#' Wiener Linien GTFS lines as one LINESTRING per line and direction
#'
#' Builds route geometries from the Wiener Linien GTFS feed. A GTFS route has
#' no geometry of its own; shapes hang off trips. Many trips are short turns
#' or the opposite direction, so this function does **not** merge all shapes
#' of a line. It picks the longest trip per `line` × `direction_id` and draws
#' that trip's shape as a single LINESTRING.
#'
#' By default the current feed is fetched from
#' <https://www.wienerlinien.at/ogd_realtime/doku/ogd/gtfs>
#' (`routes.txt`, `trips.txt`, `shapes.txt`) and stored in
#' `_wiener_linien_cache/` in the davR source tree (gitignored). Repeat
#' calls reuse those files unless `overwrite = TRUE`.
#'
#' @param gtfs_dir Optional local folder or base URL with at least
#'   `routes.txt`, `trips.txt`, and `shapes.txt`. Default `NULL` uses the
#'   Wiener Linien OGD GTFS. BOM in the first column name is stripped.
#' @param agency Agency to keep. Wiener Linien is `"04"`. Use `"03"` for
#'   Wiener Lokalbahnen (WLB). Can be a vector.
#' @param cache_dir Directory for downloaded GTFS files. Default is
#'   `_wiener_linien_cache` in the package source. When davR is installed
#'   without the source tree, this falls back to
#'   `tools::R_user_dir("davR", "cache")/wiener_linien`. Unused if
#'   `gtfs_dir` is a local folder.
#' @param overwrite If `TRUE`, re-download GTFS files even if they are
#'   already in `cache_dir`.
#'
#' @return An `sf` object (EPSG:4326), one row per line and direction, with
#'   `line`, `direction_id`, `towards`, `route_type`, `route_color`,
#'   `shape_id`, `shape_len`, and `geometry`.
#'
#' @export
#'
#' @examples
#' \dontrun{
#' linien = wl_get_lines()
#' linien[linien$line == "1", ]
#' }
#' @importFrom dplyr transmute filter inner_join left_join semi_join group_by
#'   summarise arrange slice ungroup select mutate desc join_by
#' @importFrom tidyr replace_na
#' @importFrom rlang .data
#' @importFrom sf st_as_sf
wl_get_lines = function(
  gtfs_dir = NULL,
  agency = "04",
  cache_dir = NULL,
  overwrite = FALSE
) {
  paths = lapply(
    .wl_gtfs_files,
    .wl_gtfs_file_path,
    gtfs_dir = gtfs_dir,
    cache_dir = cache_dir,
    overwrite = overwrite
  )
  names(paths) = .wl_gtfs_files

  df_routes_raw = .wl_read_gtfs_csv(paths[["routes.txt"]])
  df_trips_raw = .wl_read_gtfs_csv(paths[["trips.txt"]])
  df_shapes = .wl_read_gtfs_csv(paths[["shapes.txt"]])

  df_routes = df_routes_raw %>%
    transmute(
      route_id = as.character(route_id),
      agency_id = as.character(agency_id),
      line = as.character(route_short_name),
      route_type = as.integer(route_type),
      route_color = as.character(route_color)
    ) %>%
    filter(.data$agency_id %in% agency)

  df_trips = df_trips_raw %>%
    transmute(
      route_id = as.character(route_id),
      trip_id = as.character(trip_id),
      shape_id = as.character(shape_id),
      towards = as.character(trip_headsign),
      direction_id = as.integer(direction_id)
    ) %>%
    filter(!is.na(shape_id), shape_id != "")

  df_shapes = df_shapes %>%
    transmute(
      shape_id = as.character(shape_id),
      shape_pt_lat = as.double(shape_pt_lat),
      shape_pt_lon = as.double(shape_pt_lon),
      shape_pt_sequence = as.integer(shape_pt_sequence),
      shape_dist_traveled = as.double(shape_dist_traveled)
    )

  df_shape_len = df_shapes %>%
    group_by(shape_id) %>%
    summarise(shape_len = max(shape_dist_traveled, na.rm = TRUE), .groups = "drop")

  df_trips_wl = df_trips %>%
    inner_join(df_routes, join_by(route_id)) %>%
    left_join(df_shape_len, join_by(shape_id)) %>%
    mutate(shape_len = replace_na(shape_len, 0))

  df_longest = df_trips_wl %>%
    group_by(line, direction_id) %>%
    arrange(desc(shape_len), trip_id) %>%
    slice(1) %>%
    ungroup()

  df_longest_meta = df_longest %>%
    select(shape_id, line, direction_id, towards, route_type, route_color, shape_len)

  df_shape_rep = df_shapes %>%
    semi_join(df_longest, join_by(shape_id)) %>%
    left_join(df_longest_meta, join_by(shape_id)) %>%
    arrange(shape_id, shape_pt_sequence)

  df_shape_rep %>%
    group_by(line, direction_id, towards, route_type, route_color, shape_id, shape_len) %>%
    summarise(
      geometry = sf::st_sfc(
        sf::st_linestring(cbind(shape_pt_lon, shape_pt_lat)),
        crs = 4326
      ),
      .groups = "drop"
    ) %>%
    sf::st_as_sf()
}
