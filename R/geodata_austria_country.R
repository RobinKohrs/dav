#' Austria Country Boundary at Multiple Resolutions
#'
#' A named list of Austria's national boundary as `sf` polygons, derived from
#' Eurostat/GISCO. Used by [at_get_austria_poly()] to return a single
#' resolution.
#'
#' @format A named list of `sf` objects with names `"60"`, `"10"`, and `"01"`
#'   (GISCO resolution codes: 1:60 million, 1:10 million, 1:1 million).
#'   Each element has columns:
#' \describe{
#'   \item{`name`}{Character. Country name (`"Österreich"`).}
#'   \item{`name_en`}{Character. English name (`"Austria"`).}
#'   \item{`iso3_code`}{Character. ISO 3166-1 alpha-3 (`"AUT"`).}
#'   \item{`geometry`}{Polygon / multipolygon geometry in EPSG:4326 (WGS84).}
#' }
#'
#' @source Eurostat GISCO countries, via \pkg{giscoR}.
#'   See \url{https://ec.europa.eu/eurostat/web/gisco/geodata/reference-data/administrative-units-statistical-units/countries}.
#'
#' @seealso [at_get_austria_poly()]
#'
#' @examples
#' names(geodata_austria_country)
#' plot(sf::st_geometry(geodata_austria_country[["10"]]))
#'
#' @keywords datasets spatial sf Austria
"geodata_austria_country"
