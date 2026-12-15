#' Weather Stations in Austrian Capitals
#'
#' Selected GeoSphere Austria weather stations located in or representative of
#' the nine Austrian federal state capitals. A filtered subset of
#' [geosphere_get_stations()].
#'
#' @format An `sf` object with 10 rows and 14 columns:
#' \describe{
#'   \item{type}{Type of station (e.g. COMBINED, INDIVIDUAL).}
#'   \item{id}{Unique station identifier.}
#'   \item{group_id}{Group identifier, if applicable.}
#'   \item{name}{Name of the station.}
#'   \item{state}{Austrian federal state (Bundesland).}
#'   \item{lat}{Latitude of the station.}
#'   \item{lon}{Longitude of the station.}
#'   \item{altitude}{Altitude of the station in meters.}
#'   \item{valid_from}{Start date of data validity (ISO 8601).}
#'   \item{valid_to}{End date of data validity (ISO 8601).}
#'   \item{has_sunshine}{Logical; whether the station measures sunshine duration.}
#'   \item{has_global_radiation}{Logical; whether the station measures global radiation.}
#'   \item{is_active}{Logical; whether the station is currently active.}
#'   \item{geometry}{POINT geometry in EPSG:4326 (WGS84).}
#' }
#' @source Derived from [geosphere_get_stations()], filtered by station IDs
#'   in `data-raw/prepare-stations-capitals.R`. Original data from GeoSphere
#'   Austria.
#' @keywords datasets spatial sf Austria
#' @examples
#' \donttest{
#'   head(geodata_austria_capital_stations)
#' }
"geodata_austria_capital_stations"
