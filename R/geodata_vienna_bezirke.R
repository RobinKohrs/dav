#' Vienna's 23 Municipal Districts (Gemeindebezirke)
#'
#' Polygon boundaries of the 23 Wiener Gemeindebezirke, filtered from the
#' Statistik Austria municipality (Gemeinde) shapefile. Vienna's districts
#' are coded as municipalities with GKZ `90101`–`92301`.
#'
#' Help: [Gliederung Österreichs in Gemeinden (OGD)](https://data.statistik.gv.at/web/meta.jsp?dataset=OGDEXT_GEM_1),
#' [Regionale Gliederungen](https://www.statistik.at/services/tools/regionale-internationale-daten/regionale-daten-und-gliederungen/regionale-gliederungen).
#'
#' @format An `sf` object with 23 rows and 5 columns:
#' \describe{
#'   \item{`bezirk`}{Integer. District number (1–23).}
#'   \item{`name`}{Character. District name (e.g. `"Innere Stadt"`).}
#'   \item{`gkz`}{Character. Official 5-digit municipality code.}
#'   \item{`year`}{Integer. Reference year of the source shapefile.}
#'   \item{`geometry`}{Multipolygon geometry in EPSG:4326 (WGS84).}
#' }
#'
#' @source Statistik Austria municipal boundaries (WFS, 2026-01-01):
#'   \url{https://data.statistik.gv.at/web/meta.jsp?dataset=OGDEXT_GEM_1}
#' @references Statistik Austria.
#'   [Regionale Gliederungen](https://www.statistik.at/services/tools/regionale-internationale-daten/regionale-daten-und-gliederungen/regionale-gliederungen).
#'
#' @seealso [geodata_austria_capitals], [geodata_vienna_zaehlbezirke_poi]
#'
#' @examples
#' plot(geodata_vienna_bezirke["name"])
#'
#' @keywords datasets spatial sf Vienna Austria
"geodata_vienna_bezirke"
