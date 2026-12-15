.vienna_buildings_wfs_url = "https://data.wien.gv.at/daten/geo"
.vienna_buildings_layer = "ogdwien:FMZKBKMOGD"
.vienna_buildings_max_count = 400000L
.vienna_buildings_numeric_cols = c(
  "FMZK_ID", "F_KLASSE", "H_KLASSE", "KLASSE_SUB",
  "O_KOTE", "U_KOTE", "HOEHE_DGM", "T_KOTE",
  "BW_GEB_ID", "BW_BRK_ID", "BW_SON_ID"
)

#' @noRd
.vienna_buildings_query_url = function(..., bbox = NULL) {
  query = list(
    service = "WFS",
    version = "2.0.0",
    request = "GetFeature",
    typeNames = .vienna_buildings_layer,
    ...
  )
  if (!is.null(bbox)) {
    coords = sprintf("%.3f", unname(bbox[c("xmin", "ymin", "xmax", "ymax")]))
    query$bbox = paste(c(coords, "EPSG:31256"), collapse = ",")
  }
  httr::modify_url(.vienna_buildings_wfs_url, query = query)
}

.vienna_buildings_count = function(bbox, timeout_seconds) {
  url = .vienna_buildings_query_url(resultType = "hits", bbox = bbox)
  resp = .vienna_http_get(url, timeout_seconds = timeout_seconds)
  if (httr::status_code(resp) != 200L) {
    cli::cli_abort("WFS hit count failed (HTTP {httr::status_code(resp)}): {.url {url}}")
  }
  txt = httr::content(resp, as = "text", encoding = "UTF-8")
  matched = regmatches(txt, regexpr('numberMatched="[0-9]+"', txt))
  if (length(matched) == 0L) {
    cli::cli_abort("WFS response has no {.field numberMatched}: {.url {url}}")
  }
  as.integer(gsub("[^0-9]", "", matched))
}

.vienna_buildings_fetch_page = function(start_index, page_size, bbox, label, timeout_seconds, verbose) {
  url = .vienna_buildings_query_url(
    outputFormat = "application/json",
    count = as.integer(page_size),
    startIndex = as.integer(start_index),
    sortBy = "SE_SDO_ROWID",
    bbox = bbox
  )
  tmp = tempfile(fileext = ".geojson")
  on.exit(unlink(tmp), add = TRUE)
  result = .vienna_download_with_retry(
    url = url,
    destfile = tmp,
    timeout_seconds = timeout_seconds,
    verbose = verbose,
    tile = label
  )
  if (!isTRUE(result$ok)) {
    cli::cli_abort("WFS request for {label} failed (HTTP {result$status}): {.url {url}}")
  }
  .vienna_buildings_tidy_page(sf::st_read(tmp, quiet = TRUE))
}

# Pages are read separately, so a column that is NULL on a whole page comes
# back as character. Force one schema so the pages can be bound together.
.vienna_buildings_tidy_page = function(page) {
  for (col in intersect(.vienna_buildings_numeric_cols, names(page))) {
    page[[col]] = suppressWarnings(as.numeric(page[[col]]))
  }
  for (col in intersect(c("LAYER", "BEZUG"), names(page))) {
    page[[col]] = as.character(page[[col]])
  }
  sf::st_crs(page) = 31256
  page
}

.vienna_buildings_finalize = function(pages) {
  x = do.call(rbind, pages)
  x = x[!duplicated(x$SE_SDO_ROWID), ]
  x = x[, setdiff(names(x), c("id", "SE_SDO_ROWID", "SE_ANNO_CAD_DATA"))]
  x$hoehe_m = x$O_KOTE - x$HOEHE_DGM
  x = sf::st_cast(x, "MULTIPOLYGON", warn = FALSE)
  rownames(x) = NULL
  x
}

.vienna_buildings_download = function(bbox, page_size, sleep, timeout_seconds, verbose) {
  total = .vienna_buildings_count(bbox, timeout_seconds)
  if (total == 0L) {
    cli::cli_abort("The WFS returned no buildings for this area. Is it inside Vienna?")
  }
  n_pages = ceiling(total / page_size)
  if (verbose) {
    total_fmt = format(total, big.mark = ",")
    cli::cli_alert_info(
      "Bauk\u00f6rpermodell: {total_fmt} {cli::qty(total)}feature{?s} in {n_pages} page{?s}"
    )
  }

  pages = vector("list", n_pages)
  for (i in seq_len(n_pages)) {
    label = sprintf("page %d/%d", i, n_pages)
    if (verbose) {
      cli::cli_alert_info("Downloading {label}")
    }
    pages[[i]] = .vienna_buildings_fetch_page(
      start_index = (i - 1L) * page_size,
      page_size = page_size,
      bbox = bbox,
      label = label,
      timeout_seconds = timeout_seconds,
      verbose = verbose
    )
    if (i < n_pages && sleep > 0) {
      Sys.sleep(sleep)
    }
  }

  x = .vienna_buildings_finalize(pages)
  if (nrow(x) != total && verbose) {
    cli::cli_alert_warning(
      "Expected {total} features but got {nrow(x)}; the layer may have changed during the download."
    )
  }
  x
}

.vienna_buildings_write = function(x, path) {
  if (!dir.exists(dirname(path))) {
    dir.create(dirname(path), recursive = TRUE)
  }
  sf::st_write(
    x,
    path,
    layer = "buildings",
    layer_options = "GEOMETRY_NAME=geometry",
    delete_dsn = TRUE,
    quiet = TRUE
  )
}

#' Download Vienna's building footprints with heights (Baukörpermodell)
#'
#' Downloads the Baukörpermodell of the City of Vienna (MA 41) from the
#' city's open-data WFS (`ogdwien:FMZKBKMOGD`) and returns it as an `sf`
#' object. Each feature is one building part (Baukörper): a footprint
#' polygon from the Flächen-Mehrzweckkarte with the height of its eaves.
#' The whole city has about 680 000 features.
#'
#' This is the same data as the 500 × 500 m `fmzk_bkm_gp` ZIP tiles in the
#' [MA 41 Geodatenviewer](https://www.wien.gv.at/MA41datenviewer/public/),
#' with the same attributes, but in one layer for the whole city, so no
#' tile index is needed. The WFS returns at most 400 000 features per
#' request, so the function downloads in pages of `page_size`.
#'
#' If `vienna_region_to_crop` is `NULL`, the whole city is downloaded and
#' cached as a GeoPackage in `cache_dir`. If an `sf` region is passed, only
#' buildings that intersect it are returned. They are kept whole, not cut
#' at the region boundary. A region is read from the citywide cache when
#' it exists, otherwise only the region's bounding box is downloaded and
#' cached separately.
#'
#' Licence: CC BY 4.0. Attribution: `Datenquelle: Stadt Wien - data.wien.gv.at`.
#'
#' @param cache_dir Directory for the cached GeoPackages. Created if it
#'   does not exist.
#' @param vienna_region_to_crop Optional `sf` (or `sfc`) polygon in any CRS.
#'   If `NULL` (default), return all buildings in Vienna. If set, return only
#'   buildings that intersect this region.
#' @param overwrite If `TRUE`, download again even when a cached
#'   GeoPackage exists.
#' @param page_size Features per WFS request (at most 400 000).
#' @param sleep Seconds to pause between WFS requests (politeness).
#' @param timeout_seconds Passed to [httr::timeout()] for each request.
#' @param verbose Print progress via **cli**.
#'
#' @return An `sf` object with `MULTIPOLYGON` geometries in EPSG:31256
#'   (MGI / Austria GK East). Heights are absolute, in metres above
#'   Wiener Null (156.68 m above the Adriatic datum). Columns as described
#'   in the MA 41 document
#'   [FMZK – Attribute und Wertebereiche](https://www.wien.gv.at/pdf/ma41/fmzk-attribute-wertebereiche.pdf):
#' \describe{
#'   \item{`FMZK_ID`}{Unique ID of the footprint.}
#'   \item{`F_KLASSE`}{Land-use class (`11` = building).}
#'   \item{`LAYER`}{Type of structure, e.g. `"Gebäude"`, `"Überbauung"`,
#'     `"Flugdach"`, `"Portal"`, `"Glashaus"`.}
#'   \item{`BEZUG`}{Historical address code; no longer updated, replaced by
#'     the `BW_*_ID` columns.}
#'   \item{`H_KLASSE`}{Height class 1–9, based on `O_KOTE - HOEHE_DGM`
#'     (e.g. `7` = 16 to < 21 m).}
#'   \item{`KLASSE_SUB`}{Land use where areas lie on top of each other.}
#'   \item{`O_KOTE`}{Absolute height of the eaves.}
#'   \item{`U_KOTE`}{Absolute height of the underside of an overpass
#'     (`"Überbauung"`), otherwise `NA`.}
#'   \item{`HOEHE_DGM`}{Absolute ground height.}
#'   \item{`T_KOTE`}{Lowest ground point on the edges of the footprint.}
#'   \item{`BW_GEB_ID`, `BW_BRK_ID`, `BW_SON_ID`}{Address codes that group
#'     the parts of one building, bridge or other structure.}
#'   \item{`hoehe_m`}{Added by davR: height above ground in metres,
#'     `O_KOTE - HOEHE_DGM`, the same difference MA 41 uses for
#'     `H_KLASSE`.}
#' }
#'
#' @source Stadt Wien – data.wien.gv.at, WFS layer `ogdwien:FMZKBKMOGD`:
#'   \url{https://data.wien.gv.at/daten/geo?service=WFS&request=GetCapabilities}
#' @seealso [dav_download_vienna_1m_dem()], [geodata_vienna_bezirke]
#'
#' @export
#'
#' @examples
#' \dontrun{
#' # All of Vienna (cached after the first call)
#' buildings = dav_download_vienna_buildings(
#'   cache_dir = "~/geodata/wien/buildings"
#' )
#'
#' # Only buildings proper, without canopies, portals etc.
#' gebaeude = buildings[buildings$LAYER == "Gebäude", ]
#'
#' # Only the 1st district
#' innere_stadt = dav_download_vienna_buildings(
#'   cache_dir = "~/geodata/wien/buildings",
#'   vienna_region_to_crop = geodata_vienna_bezirke[
#'     geodata_vienna_bezirke$bezirk == 1,
#'   ]
#' )
#' }
dav_download_vienna_buildings = function(
  cache_dir,
  vienna_region_to_crop = NULL,
  overwrite = FALSE,
  page_size = 50000,
  sleep = 0.5,
  timeout_seconds = 300,
  verbose = TRUE
) {
  if (missing(cache_dir) || !is.character(cache_dir) || length(cache_dir) != 1L || !nzchar(cache_dir)) {
    cli::cli_abort("{.arg cache_dir} must be a single, non-empty path.")
  }
  max_count = .vienna_buildings_max_count
  if (!is.numeric(page_size) || length(page_size) != 1L || page_size < 1 || page_size > max_count) {
    cli::cli_abort("{.arg page_size} must be a single number between 1 and {max_count}.")
  }

  region = NULL
  if (!is.null(vienna_region_to_crop)) {
    region = sf::st_transform(.vienna_region_as_sf(vienna_region_to_crop), 31256)
  }

  cache_dir = path.expand(cache_dir)
  city_path = file.path(cache_dir, "vienna_buildings.gpkg")
  if (!dir.exists(cache_dir)) {
    dir.create(cache_dir, recursive = TRUE)
  }

  if (is.null(region)) {
    if (!overwrite && file.exists(city_path)) {
      if (verbose) {
        cli::cli_alert_success("Using cached buildings {.path {city_path}}")
      }
      return(sf::st_read(city_path, quiet = TRUE))
    }
    buildings = .vienna_buildings_download(
      bbox = NULL,
      page_size = page_size,
      sleep = sleep,
      timeout_seconds = timeout_seconds,
      verbose = verbose
    )
    .vienna_buildings_write(buildings, city_path)
    if (verbose) {
      cli::cli_alert_success("Saved {nrow(buildings)} features \u2192 {.path {city_path}}")
    }
    return(buildings)
  }

  region_bbox = sf::st_bbox(region)

  if (!overwrite && file.exists(city_path)) {
    if (verbose) {
      cli::cli_alert_success("Filtering cached buildings {.path {city_path}} to {.arg vienna_region_to_crop}")
    }
    candidates = sf::st_read(
      city_path,
      wkt_filter = sf::st_as_text(sf::st_as_sfc(region_bbox)),
      quiet = TRUE
    )
    return(sf::st_filter(candidates, region))
  }

  crop_path = file.path(
    cache_dir,
    "crops",
    paste0("vienna_buildings_crop_", .vienna_region_hash(region), ".gpkg")
  )
  if (!overwrite && file.exists(crop_path)) {
    if (verbose) {
      cli::cli_alert_success("Using cached crop {.path {crop_path}}")
    }
    return(sf::st_read(crop_path, quiet = TRUE))
  }

  candidates = .vienna_buildings_download(
    bbox = region_bbox,
    page_size = page_size,
    sleep = sleep,
    timeout_seconds = timeout_seconds,
    verbose = verbose
  )
  buildings = sf::st_filter(candidates, region)
  .vienna_buildings_write(buildings, crop_path)
  if (verbose) {
    cli::cli_alert_success("Saved {nrow(buildings)} features \u2192 {.path {crop_path}}")
  }
  buildings
}
