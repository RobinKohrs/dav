#' Vienna Public Transport Stop × Route Table
#'
#' One row per unique Wiener Linien stop and route combination, derived from
#' the official GTFS feed. Useful for mapping which lines serve a given stop.
#'
#' @format A tibble with 7,312 rows and 7 columns:
#' \describe{
#'   \item{`stop_id`}{Character. GTFS stop identifier.}
#'   \item{`stop_name`}{Character. Stop name.}
#'   \item{`stop_lat`}{Numeric. Latitude (WGS84).}
#'   \item{`stop_lon`}{Numeric. Longitude (WGS84).}
#'   \item{`route_short_name`}{Character. Line number or name (e.g. `"U1"`, `"72A"`).}
#'   \item{`route_type`}{Integer. GTFS route type (`0` tram, `1` metro, `3` bus, …).}
#'   \item{`route_color`}{Character. Hex colour of the line, without `#`.}
#' }
#' @source Wiener Linien GTFS:
#'   \url{https://www.wienerlinien.at/ogd_realtime/doku/ogd/gtfs}
#'
#' @seealso [geodata_vienna_bezirke]
#'
#' @keywords datasets Vienna
"data_vienna_gtfs_stop_routes"
