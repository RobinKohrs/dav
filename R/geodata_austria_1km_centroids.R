#' Centroids of Populated 1km INSPIRE Grid Cells in Austria
#'
#' An sf object containing the centroids of all populated 1km INSPIRE grid
#' cells in Austria, with the standard INSPIRE cell identifier. Used by
#' [statistik_get_pop_grid()] to query the Statistik Austria WMS service.
#'
#' Help: [Regionalstatistische Rastereinheiten (OGD)](https://data.statistik.gv.at/web/meta.jsp?dataset=OGDEXT_RASTER_1),
#' [Bevölkerung zu Jahres-/Quartalsanfang](https://www.statistik.at/statistiken/bevoelkerung-und-soziales/bevoelkerung/bevoelkerungsstand/bevoelkerung-zu-jahres-/-quartalsanfang).
#'
#' @format An sf object with 85,705 rows and 2 columns:
#' \describe{
#'   \item{`cell_id`}{Character. INSPIRE 1km grid cell identifier in the form
#'     `"1kmN{northing}E{easting}"`, where northing and easting are the
#'     ETRS89-LAEA (EPSG:3035) coordinates of the cell's south-west corner
#'     in kilometres (integer).}
#'   \item{`geometry`}{Point geometry in EPSG:4326 (WGS84).}
#' }
#'
#' @source Derived from Statistik Austria population registry data.
#'   Cell centroids computed from the INSPIRE 1km grid for Austria
#'   (EPSG:3035, cell size 1000m). Only cells with at least one registered
#'   inhabitant are included.
#'   Grid metadata: \url{https://data.statistik.gv.at/web/meta.jsp?dataset=OGDEXT_RASTER_1}
#'   Topic page: \url{https://www.statistik.at/statistiken/bevoelkerung-und-soziales/bevoelkerung/bevoelkerungsstand/bevoelkerung-zu-jahres-/-quartalsanfang}
#' @references Statistik Austria.
#'   \emph{Standard-Dokumentation: Quartalsweise Statistik des Bevölkerungsstandes}.
#'   \url{https://www.statistik.at/fileadmin/shared/QM/Standarddokumentationen/B_1/std_b_bevoelkerungsstand.pdf}
#'
#' @seealso [statistik_get_pop_grid()], [statistik_get_1km_grid()]
"geodata_austria_1km_centroids"
