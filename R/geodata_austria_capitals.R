#' Polygons for Austria's 9 State Capitals
#'
#' Spatial polygon data for Austria's 9 Landeshauptstädte (state capitals),
#' filtered from the official Statistik Austria municipal boundaries shapefile.
#'
#' Help: [Gliederung Österreichs in Gemeinden (OGD)](https://data.statistik.gv.at/web/meta.jsp?dataset=OGDEXT_GEM_1),
#' [Regionale Gliederungen](https://www.statistik.at/services/tools/regionale-internationale-daten/regionale-daten-und-gliederungen/regionale-gliederungen).
#'
#' @format An `sf` object with 9 rows and 3 columns:
#' \describe{
#'   \item{`g_id`}{Character. Official municipality code (GKZ).}
#'   \item{`g_name`}{Character. Capital name.}
#'   \item{`geom`}{Multipolygon geometry in EPSG:31287 (MGI / Austria Lambert).}
#' }
#' @source Statistik Austria municipal boundaries (`OGDEXT_GEM_1`):
#'   \url{https://data.statistik.gv.at/web/meta.jsp?dataset=OGDEXT_GEM_1}
#'   Download used: \url{https://data.statistik.gv.at/data/OGDEXT_GEM_1_STATISTIK_AUSTRIA_20250101.zip}
#' @references Statistik Austria.
#'   [Regionale Gliederungen](https://www.statistik.at/services/tools/regionale-internationale-daten/regionale-daten-und-gliederungen/regionale-gliederungen).
#' @details Filtered to the official municipality codes (GKZ) for Wien,
#'   St. Pölten, Eisenstadt, Linz, Graz, Klagenfurt am Wörthersee, Salzburg,
#'   Innsbruck, and Bregenz.
#'
#' @seealso [geodata_vienna_bezirke]
#'
#' @examples
#' plot(geodata_austria_capitals["geom"])
#'
#' @keywords datasets spatial sf Austria
"geodata_austria_capitals"
