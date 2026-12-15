.vienna_1m_dem_base_url = "https://www.wien.gv.at/ma41datenviewer/downloads/geodaten"
.vienna_1m_dem_referer = "https://www.wien.gv.at/MA41datenviewer/public/"
.vienna_1m_dem_user_agent = paste(
  "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)",
  "AppleWebKit/537.36 (KHTML, like Gecko)",
  "Chrome/128.0.0.0 Safari/537.36"
)

#' @noRd
.vienna_1m_dem_tile_ids = function() {
  blocks = unlist(lapply(1:5, function(tens) tens * 10 + 2:9), use.names = FALSE)
  paste0(rep(blocks, each = 4L), "_", 1:4)
}

.vienna_normalize_dem_mode = function(mode) {
  if (length(mode) < 1L || is.na(mode[[1L]])) {
    cli::cli_abort("{.arg mode} must be {.val dtm} (terrain) or {.val dsm} (surface).")
  }
  raw = tolower(trimws(as.character(mode[[1L]])))
  if (raw %in% c("dtm", "dgm", "terrain")) {
    return("dtm")
  }
  if (raw %in% c("dsm", "dom", "surface")) {
    return("dsm")
  }
  cli::cli_abort(
    "{.arg mode} must be {.val dtm} (terrain / DGM) or {.val dsm} (surface / DOM), not {.val {mode[[1L]]}}."
  )
}

.vienna_dem_product = function(mode) {
  if (identical(mode, "dtm")) "dgm" else "dom"
}

.vienna_normalize_tile_id = function(tiles) {
  if (is.null(tiles) || length(tiles) == 0L) {
    return(.vienna_1m_dem_tile_ids())
  }
  tiles = trimws(as.character(tiles))
  tiles = tiles[!is.na(tiles) & nzchar(tiles)]
  tiles = gsub("[/\\-]", "_", tiles)
  tiles = sub("\\.0$", "", tiles)
  if (length(tiles) == 0L) {
    cli::cli_abort("{.arg tiles} is empty after normalisation.")
  }
  bad = tiles[!grepl("^[0-9]{2}_[1-4]$", tiles)]
  if (length(bad) > 0L) {
    cli::cli_abort(
      "Invalid tile id{?s}: {.val {bad}}. Use the map labels, e.g. {.val 47_1} or {.val 47/1}."
    )
  }
  unique(tiles)
}

.vienna_1m_dem_url = function(tile, product) {
  sprintf(
    "%s/%s_tif/%s_%s_tif.zip",
    .vienna_1m_dem_base_url,
    product,
    tile,
    product
  )
}

.vienna_1m_dem_request_headers = function() {
  httr::add_headers(
    `User-Agent` = .vienna_1m_dem_user_agent,
    Referer = .vienna_1m_dem_referer,
    `Accept-Language` = "de-AT,de;q=0.9,en;q=0.8",
    Accept = "*/*"
  )
}

.vienna_http_get = function(url, destfile = NULL, timeout_seconds = 300, progress = FALSE) {
  # Force HTTP/1.1: over HTTP/2 the Wien gateway drops large responses
  # with ENHANCE_YOUR_CALM.
  args = list(
    url,
    .vienna_1m_dem_request_headers(),
    httr::timeout(timeout_seconds),
    httr::config(http_version = 2L)
  )
  if (!is.null(destfile)) {
    args = c(args, list(httr::write_disk(destfile, overwrite = TRUE)))
  }
  if (isTRUE(progress) && interactive()) {
    args = c(args, list(httr::progress()))
  }
  do.call(httr::GET, args)
}

.vienna_download_with_retry = function(
  url,
  destfile,
  timeout_seconds,
  verbose,
  tile,
  max_attempts = 5L
) {
  last_code = NA_integer_
  for (attempt in seq_len(max_attempts)) {
    resp = tryCatch(
      .vienna_http_get(
        url,
        destfile = destfile,
        timeout_seconds = timeout_seconds,
        progress = verbose
      ),
      error = function(e) e
    )

    if (inherits(resp, "error")) {
      if (verbose) {
        cli::cli_alert_warning(
          "Tile {.val {tile}} attempt {attempt}/{max_attempts} failed: {conditionMessage(resp)}"
        )
      }
      if (attempt < max_attempts) {
        Sys.sleep(2^attempt)
      }
      next
    }

    last_code = httr::status_code(resp)
    if (last_code == 200L) {
      return(list(ok = TRUE, status = last_code, resp = resp))
    }
    if (last_code == 404L) {
      return(list(ok = FALSE, status = last_code, resp = resp))
    }
    if (last_code %in% c(403L, 429L, 503L) && attempt < max_attempts) {
      wait = 5 * 2^(attempt - 1L)
      if (verbose) {
        cli::cli_alert_warning(
          "HTTP {last_code} for tile {.val {tile}}; waiting {wait}s (Wien gateway throttle)."
        )
      }
      Sys.sleep(wait)
      next
    }
    return(list(ok = FALSE, status = last_code, resp = resp))
  }
  list(ok = FALSE, status = last_code, resp = NULL)
}

.vienna_unzip_tile = function(zip_path, tile_dir, product, tile) {
  if (!dir.exists(tile_dir)) {
    dir.create(tile_dir, recursive = TRUE)
  }
  utils::unzip(zip_path, exdir = tile_dir, overwrite = TRUE)
  expected = file.path(tile_dir, paste0(tile, "_", product, ".tif"))
  if (file.exists(expected)) {
    return(expected)
  }
  found = list.files(
    tile_dir,
    pattern = "\\.(tif|tiff)$",
    ignore.case = TRUE,
    full.names = TRUE
  )
  if (length(found) == 0L) {
    return(NA_character_)
  }
  found[[1L]]
}

.vienna_region_as_sf = function(x) {
  if (inherits(x, "sfg")) {
    x = sf::st_sf(geometry = sf::st_sfc(x))
  } else if (inherits(x, "sfc")) {
    x = sf::st_sf(geometry = x)
  }
  if (!inherits(x, "sf")) {
    cli::cli_abort("{.arg vienna_region_to_crop} must be an {.cls sf} object.")
  }
  if (is.na(sf::st_crs(x))) {
    cli::cli_abort("{.arg vienna_region_to_crop} must have a CRS.")
  }
  sf::st_make_valid(x)
}

.vienna_region_hash = function(region) {
  geom = sf::st_union(sf::st_geometry(region))
  wkt = sf::st_as_text(sf::st_transform(geom, 4326))
  tmp = tempfile()
  on.exit(unlink(tmp), add = TRUE)
  writeLines(wkt, tmp, useBytes = TRUE)
  unname(substr(tools::md5sum(tmp), 1L, 10L))
}

.vienna_write_vrt = function(tif_paths, vrt_path, verbose = FALSE) {
  tif_paths = tif_paths[!is.na(tif_paths) & file.exists(tif_paths)]
  if (length(tif_paths) == 0L) {
    cli::cli_abort("No GeoTIFF tiles to mosaic.")
  }
  vrt_dir = dirname(vrt_path)
  if (!dir.exists(vrt_dir)) {
    dir.create(vrt_dir, recursive = TRUE)
  }
  if (verbose) {
    cli::cli_alert_info("Building mosaic of {length(tif_paths)} tile{?s} \u2192 {.path {vrt_path}}")
  }
  terra::vrt(tif_paths, filename = vrt_path, overwrite = TRUE)
  normalizePath(vrt_path, winslash = "/", mustWork = TRUE)
}

.vienna_crop_dem = function(dem_path, region, out_path, verbose = FALSE) {
  out_dir = dirname(out_path)
  if (!dir.exists(out_dir)) {
    dir.create(out_dir, recursive = TRUE)
  }
  r = terra::rast(dem_path)
  v = terra::vect(region)
  if (!terra::same.crs(r, v)) {
    v = terra::project(v, terra::crs(r))
  }
  if (verbose) {
    cli::cli_alert_info("Cropping DEM to {.arg vienna_region_to_crop} \u2192 {.path {out_path}}")
  }
  cropped = terra::crop(r, v)
  cropped = terra::mask(cropped, v)
  terra::writeRaster(cropped, out_path, overwrite = TRUE)
  normalizePath(out_path, winslash = "/", mustWork = TRUE)
}

#' Download Vienna 1 m DGM / DOM and return a mosaic path
#'
#' Downloads 1-metre GeoTIFF tiles of Vienna's digital terrain model
#' (DGM / DTM, bare earth) or digital surface model (DOM / DSM, including
#' buildings and trees) from the
#' [MA 41 Geodatenviewer](https://www.wien.gv.at/MA41datenviewer/public/),
#' mosaics them, and returns the path to that raster.
#'
#' Only one product can be requested: `mode = "dtm"` **or** `mode = "dsm"`,
#' never both. The default is DTM.
#'
#' If `vienna_region_to_crop` is `NULL`, the return value is a citywide
#' virtual mosaic (`.vrt`). If an `sf` region is passed, the mosaic is
#' cropped and masked to that polygon and the path to a GeoTIFF is returned.
#'
#' Tile IDs follow the viewer's 2 500 × 2 500 m index grid: the map label
#' `47/1` is the file stem `47_1`. Tiles that do not intersect the city
#' return HTTP 404 and are recorded as missing so later calls skip them.
#' The Wien web gateway may return HTTP 403 if requests arrive too fast;
#' the function uses a browser-like User-Agent, a viewer Referer, and
#' waits between tiles.
#'
#' Licence: CC BY 4.0. Attribution: `Datenquelle: Stadt Wien - data.wien.gv.at`.
#' CRS of the GeoTIFFs is Austria Gauss-Krüger M34 with false northing
#' −5 000 000 (MA 41 “Nord-5Mio”).
#'
#' @param mode `"dtm"` (terrain / DGM, default) or `"dsm"` (surface / DOM).
#'   Aliases: `"dgm"`, `"terrain"` and `"dom"`, `"surface"`.
#'   Only one mode per call.
#' @param cache_dir Directory for zip files, unzipped TIFFs, mosaics, and
#'   missing-tile markers. Created if it does not exist.
#' @param vienna_region_to_crop Optional `sf` (or `sfc`) polygon in any CRS.
#'   If `NULL` (default), return the fully stitched citywide mosaic.
#'   If set, crop and mask the mosaic to this region.
#' @param tiles Character vector of tile IDs (`"47_1"` or `"47/1"`).
#'   `NULL` (default) tries every cell on the index map and skips 404s.
#' @param overwrite If `TRUE`, re-download tiles even when a zip/TIFF is
#'   already cached, and rebuild the mosaic / crop.
#' @param unzip If `TRUE` (default), extract `{tile}_{dgm|dom}.tif` into
#'   `cache_dir/{mode}/tifs/`. Must be `TRUE` to build the mosaic.
#' @param sleep Seconds to pause after each HTTP request (politeness).
#' @param timeout_seconds Passed to [httr::timeout()].
#' @param verbose Print progress via **cli**.
#'
#' @return Character scalar: path to the citywide `.vrt` mosaic, or to a
#'   cropped `.tif` when `vienna_region_to_crop` is set.
#'
#' @export
#' @importFrom httr GET add_headers write_disk progress status_code timeout
#' @importFrom cli cli_abort cli_alert_info cli_alert_success cli_alert_warning cli_alert_danger
#' @importFrom tibble tibble
#' @importFrom dplyr bind_rows
#' @importFrom utils unzip
#'
#' @examples
#' \dontrun{
#' # Citywide DTM (virtual mosaic)
#' dtm_path = dav_download_vienna_1m_dem(
#'   cache_dir = "~/geodata/wien/dem_1m"
#' )
#'
#' # DSM instead
#' dsm_path = dav_download_vienna_1m_dem(
#'   mode = "dsm",
#'   cache_dir = "~/geodata/wien/dem_1m"
#' )
#'
#' # Crop to one district
#' cropped = dav_download_vienna_1m_dem(
#'   cache_dir = "~/geodata/wien/dem_1m",
#'   vienna_region_to_crop = geodata_vienna_bezirke[
#'     geodata_vienna_bezirke$bezirk == 22,
#'   ]
#' )
#' }
dav_download_vienna_1m_dem = function(
  mode = "dtm",
  cache_dir,
  vienna_region_to_crop = NULL,
  tiles = NULL,
  overwrite = FALSE,
  unzip = TRUE,
  sleep = 0.5,
  timeout_seconds = 300,
  verbose = TRUE
) {
  if (length(mode) != 1L) {
    cli::cli_abort("{.arg mode} must be a single value: {.val dtm} or {.val dsm}, not both.")
  }
  if (missing(cache_dir) || !is.character(cache_dir) || length(cache_dir) != 1L || !nzchar(cache_dir)) {
    cli::cli_abort("{.arg cache_dir} must be a single, non-empty path.")
  }
  if (!isTRUE(unzip)) {
    cli::cli_abort("{.arg unzip} must be {.val TRUE} so tiles can be mosaicked.")
  }

  region = NULL
  if (!is.null(vienna_region_to_crop)) {
    region = .vienna_region_as_sf(vienna_region_to_crop)
  }

  mode = .vienna_normalize_dem_mode(mode)
  product = .vienna_dem_product(mode)
  tiles = .vienna_normalize_tile_id(tiles)

  cache_dir = path.expand(cache_dir)
  product_dir = file.path(cache_dir, mode)
  zip_dir = file.path(product_dir, "zips")
  tif_dir = file.path(product_dir, "tifs")
  missing_dir = file.path(product_dir, ".missing")
  mosaic_path = file.path(product_dir, paste0("vienna_", mode, "_1m.vrt"))
  crop_path = NULL
  if (!is.null(region)) {
    crop_dir = file.path(product_dir, "crops")
    crop_path = file.path(
      crop_dir,
      paste0("vienna_", mode, "_1m_crop_", .vienna_region_hash(region), ".tif")
    )
    if (!overwrite && file.exists(crop_path)) {
      if (verbose) {
        cli::cli_alert_success("Using cached crop {.path {crop_path}}")
      }
      return(normalizePath(crop_path, winslash = "/", mustWork = TRUE))
    }
  }

  for (d in c(zip_dir, tif_dir, missing_dir)) {
    if (!dir.exists(d)) {
      dir.create(d, recursive = TRUE)
    }
  }

  if (verbose) {
    cli::cli_alert_info(
      "Vienna 1 m {mode} ({product}): {length(tiles)} tile{?s} \u2192 {.path {product_dir}}"
    )
  }

  rows = vector("list", length(tiles))

  for (i in seq_along(tiles)) {
    tile = tiles[[i]]
    url = .vienna_1m_dem_url(tile, product)
    zip_name = paste0(tile, "_", product, "_tif.zip")
    zip_path = file.path(zip_dir, zip_name)
    expected_tif = file.path(tif_dir, paste0(tile, "_", product, ".tif"))
    missing_marker = file.path(missing_dir, paste0(tile, ".missing"))

    tif_path = if (file.exists(expected_tif)) expected_tif else NA_character_
    status = NA_character_
    did_http = FALSE

    if (!overwrite && file.exists(missing_marker) && !file.exists(zip_path) && !file.exists(expected_tif)) {
      status = "missing"
      zip_path = NA_character_
    } else if (!overwrite && file.exists(expected_tif)) {
      status = "cached"
    } else if (!overwrite && file.exists(zip_path)) {
      status = "cached"
      if (!file.exists(expected_tif)) {
        tif_path = .vienna_unzip_tile(zip_path, tif_dir, product, tile)
      }
    } else {
      did_http = TRUE
      tmp_zip = tempfile(fileext = ".zip")
      result = .vienna_download_with_retry(
        url = url,
        destfile = tmp_zip,
        timeout_seconds = timeout_seconds,
        verbose = verbose,
        tile = tile
      )
      zip_ok = isTRUE(result$ok) &&
        file.exists(tmp_zip) &&
        isTRUE(file.info(tmp_zip)$size > 1000)

      if (identical(result$status, 404L)) {
        writeLines(as.character(Sys.time()), missing_marker)
        status = "missing"
        zip_path = NA_character_
        tif_path = NA_character_
      } else if (zip_ok) {
        file.copy(tmp_zip, zip_path, overwrite = TRUE)
        if (file.exists(missing_marker)) {
          unlink(missing_marker)
        }
        status = "downloaded"
        tif_path = .vienna_unzip_tile(zip_path, tif_dir, product, tile)
      } else {
        status = "failed"
        http_code = result$status
        zip_path = NA_character_
        tif_path = NA_character_
        if (verbose) {
          cli::cli_alert_danger(
            "Tile {.val {tile}} failed (HTTP {http_code})."
          )
        }
      }
      unlink(tmp_zip)
    }

    if (verbose && status %in% c("downloaded", "cached", "missing")) {
      cli::cli_alert_info("{tile}: {status}")
    }

    rows[[i]] = tibble::tibble(
      tile = tile,
      mode = mode,
      product = product,
      status = status,
      url = url,
      zip_path = zip_path,
      tif_path = tif_path
    )

    if (isTRUE(did_http) && i < length(tiles) && sleep > 0) {
      Sys.sleep(sleep)
    }
  }

  out = dplyr::bind_rows(rows)
  tif_ok = out$tif_path[out$status %in% c("cached", "downloaded") & !is.na(out$tif_path)]

  if (verbose) {
    n_ok = length(tif_ok)
    n_miss = sum(out$status == "missing", na.rm = TRUE)
    n_fail = sum(out$status == "failed", na.rm = TRUE)
    cli::cli_alert_success(
      "Done: {n_ok} TIFF{?s}, {n_miss} outside city / missing, {n_fail} failed."
    )
  }

  vrt_path = .vienna_write_vrt(tif_ok, mosaic_path, verbose = verbose)

  if (is.null(region)) {
    return(vrt_path)
  }

  .vienna_crop_dem(vrt_path, region, crop_path, verbose = verbose)
}
