#' Poles of Inaccessibility for Vienna Zählbezirke
#'
#' A point dataset containing the pole of inaccessibility (the point furthest
#' from any boundary) for each Zählbezirk (census district) in Vienna.
#' Used by [statistik_get_zsp_einkommen()] to target WMS queries precisely
#' inside each district.
#'
#' Help: [Zählsprengel (OGD)](https://data.statistik.gv.at/web/meta.jsp?dataset=OGDEXT_ZSP_1),
#' [Regionale Gliederungen](https://www.statistik.at/services/tools/regionale-internationale-daten/regionale-daten-und-gliederungen/regionale-gliederungen).
#'
#' @format An `sf` object with one row per Zählbezirk and the following columns:
#' \describe{
#'   \item{ZGEB}{Character. The Zählgebiet code identifying the Zählbezirk.}
#'   \item{geometry}{Point geometry in EPSG:3857 (WGS 84 / Pseudo-Mercator).}
#' }
#' @source Computed from Statistik Austria Zählbezirk polygon boundaries.
#'   Zählsprengel / Zählbezirk metadata:
#'   \url{https://data.statistik.gv.at/web/meta.jsp?dataset=OGDEXT_ZSP_1}
#' @references Statistik Austria.
#'   [Regionale Gliederungen](https://www.statistik.at/services/tools/regionale-internationale-daten/regionale-daten-und-gliederungen/regionale-gliederungen).
#'
#' @seealso [statistik_get_zsp_einkommen()], [geodata_vienna_bezirke]
#'
#' @examples
#' plot(geodata_vienna_zaehlbezirke_poi["geometry"])
#'
#' @keywords datasets spatial sf Vienna Austria
"geodata_vienna_zaehlbezirke_poi"
