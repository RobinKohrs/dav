#' Get Austria Boundary Shape at Specified Resolution
#'
#' Retrieves the administrative boundary of Austria as an sf object,
#' using pre-packaged data derived from Eurostat/GISCO.
#'
#' The data is included within the package as [geodata_austria_country].
#' Available resolutions correspond to the GISCO distribution codes. See
#' \url{https://ec.europa.eu/eurostat/web/gisco/geodata/reference-data/administrative-units-statistical-units/countries}
#'
#' @param resolution Character string. The desired resolution code.
#'   Available options packaged are: `"60"` (1:60 million) (low), `"10"`
#'   (1:10 million) (medium), `"01"` (1:1 million) (high). Defaults to `"10"`.
#'
#' @return An \code{\link[sf]{sf}} object representing the boundary of Austria
#'   at the specified resolution. Includes columns for name, ISO2 code, and geometry.
#' @export
#' @importFrom sf st_geometry
#'
#' @seealso [geodata_austria_country]
#'
#' @examples
#' \dontrun{
#'   if (requireNamespace("sf", quietly = TRUE)) {
#'     aut_shape_med = at_get_austria_poly()
#'     plot(sf::st_geometry(aut_shape_med), main = "Austria (10M)")
#'
#'     aut_shape_high = at_get_austria_poly(resolution = "01")
#'     plot(sf::st_geometry(aut_shape_high), main = "Austria (01)", border = "blue")
#'
#'     aut_shape_low = at_get_austria_poly(resolution = "60")
#'     plot(sf::st_geometry(aut_shape_low), main = "Austria (60)", border = "red")
#'   }
#' }
at_get_austria_poly = function(resolution = "10") {

  shape_data = davR::geodata_austria_country

  # Validate the requested resolution
  available_resolutions = names(shape_data)
  if (!resolution %in% available_resolutions) {
    stop(
      "Invalid resolution requested: '", resolution, "'.\n",
      "Available resolutions in this package are: ",
      paste(sapply(available_resolutions, function(x) paste0("'", x, "'")), collapse = ", ")
    )
  }

  # Select the shape object for the requested resolution
  selected_shape = shape_data[[resolution]]

  return(selected_shape)
}
