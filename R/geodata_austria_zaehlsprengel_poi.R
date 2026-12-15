#' Poles of Inaccessibility / Centroids for Austria-wide Zählsprengel
#'
#' A point dataset containing one representative interior point
#' (pole of inaccessibility or centroid) per Zählsprengel across all of Austria.
#' Used by [statistik_get_zsp_einkommen()] to query the Statistik Austria WMS
#' service for income data at Zählsprengel level.
#'
#' Help: [Zählsprengel (OGD)](https://data.statistik.gv.at/web/meta.jsp?dataset=OGDEXT_ZSP_1),
#' [Regionale Gliederungen](https://www.statistik.at/services/tools/regionale-internationale-daten/regionale-daten-und-gliederungen/regionale-gliederungen).
#'
#' @format An `sf` object with one row per Zählsprengel and the following columns:
#' \describe{
#'   \item{ZGEB}{Character. The Zählsprengel code (8-digit Kennziffer).}
#'   \item{geometry}{Point geometry in EPSG:3857 (WGS 84 / Pseudo-Mercator).}
#' }
#' @source Derived from Statistik Austria Zählsprengel polygon boundaries
#'   (original CRS: EPSG:31287 MGI / Austria Lambert).
#'   Metadata: \url{https://data.statistik.gv.at/web/meta.jsp?dataset=OGDEXT_ZSP_1}
#' @references Statistik Austria.
#'   [Regionale Gliederungen](https://www.statistik.at/services/tools/regionale-internationale-daten/regionale-daten-und-gliederungen/regionale-gliederungen);
#'   [Zählsprengel (OGD)](https://data.statistik.gv.at/web/meta.jsp?dataset=OGDEXT_ZSP_1).
#'
#' @seealso [statistik_get_zsp_einkommen()], [geodata_vienna_zaehlbezirke_poi]
#'
#' @examples
#' plot(geodata_austria_zaehlsprengel_poi["geometry"])
#'
#' @keywords datasets spatial sf Austria
"geodata_austria_zaehlsprengel_poi"
