.dav_copdem_stac_url = "https://earth-search.aws.element84.com/v1"

.dav_copdem_products = c(
  "glo-90" = "cop-dem-glo-90",
  "glo-30" = "cop-dem-glo-30"
)

.dav_copdem_default_cache = function() {
  src_file = system.file("R", "dav_copernicus_dem.R", package = "davR")
  if (nzchar(src_file) && file.exists(src_file)) {
    return(file.path(dirname(dirname(src_file)), "_copernicus_dem_cache"))
  }
  file.path(tools::R_user_dir("davR", "cache"), "copernicus_dem")
}

.dav_copdem_resolve_dir = function(path, arg, default = NULL) {
  if (is.null(path) || (is.character(path) && !nzchar(path))) {
    path = default
  }
  if (is.null(path) || !is.character(path) || length(path) != 1L || is.na(path) || !nzchar(path)) {
    cli::cli_abort("{.arg {arg}} must be a single, non-empty path.")
  }
  path = path.expand(path)
  if (!dir.exists(path)) {
    dir.create(path, recursive = TRUE)
  }
  normalizePath(path, winslash = "/", mustWork = TRUE)
}

.dav_copdem_as_sf = function(x) {
  if (is.character(x) && length(x) == 1L && nzchar(x)) {
    path = path.expand(x)
    if (!file.exists(path)) {
      cli::cli_abort("Vector file not found: {.path {path}}")
    }
    x = sf::st_read(path, quiet = TRUE)
  }
  if (inherits(x, "sfg")) {
    x = sf::st_sf(geometry = sf::st_sfc(x))
  } else if (inherits(x, "sfc")) {
    x = sf::st_sf(geometry = x)
  }
  if (!inherits(x, "sf")) {
    cli::cli_abort("{.arg x} must be an {.cls sf} object or a path to a vector file.")
  }
  if (nrow(x) < 1L) {
    cli::cli_abort("{.arg x} has no features.")
  }
  if (is.na(sf::st_crs(x))) {
    cli::cli_abort("{.arg x} must have a CRS.")
  }
  sf::st_make_valid(x)
}

.dav_copdem_product = function(product, collection) {
  if (!is.null(collection) && nzchar(collection)) {
    return(as.character(collection[[1L]]))
  }
  raw = tolower(trimws(as.character(product[[1L]])))
  raw = gsub("[ _]", "-", raw)
  aliases = c(
    "glo-90" = "glo-90", glo90 = "glo-90", "90" = "glo-90",
    "cop-dem-glo-90" = "glo-90", glo = "glo-90",
    "glo-30" = "glo-30", glo30 = "glo-30", "30" = "glo-30",
    "cop-dem-glo-30" = "glo-30"
  )
  if (!raw %in% names(aliases)) {
    cli::cli_abort(c(
      "Unknown {.arg product} {.val {product}}.",
      "i" = "Use {.val glo-90} or {.val glo-30}, or pass {.arg collection} directly."
    ))
  }
  unname(.dav_copdem_products[[aliases[[raw]]]])
}

.dav_copdem_crs_string = function(crs) {
  if (is.null(crs) || (length(crs) == 1L && is.na(crs))) {
    return(NULL)
  }
  if (inherits(crs, "crs")) {
    epsg = crs$epsg
    if (!is.null(epsg) && !is.na(epsg)) {
      return(sprintf("EPSG:%s", epsg))
    }
    return(crs$wkt)
  }
  if (is.numeric(crs)) {
    return(sprintf("EPSG:%s", as.integer(crs[[1L]])))
  }
  raw = trimws(as.character(crs[[1L]]))
  if (!nzchar(raw)) {
    return(NULL)
  }
  if (grepl("^[0-9]+$", raw)) {
    return(sprintf("EPSG:%s", raw))
  }
  raw
}

.dav_copdem_padded_bboxes = function(x, padding, pad_crs) {
  padding = as.numeric(padding[[1L]])
  if (!is.finite(padding) || padding < 0) {
    cli::cli_abort("{.arg padding} must be a non-negative number of metres.")
  }
  g = sf::st_geometry(x)
  if (padding == 0) {
    g2 = sf::st_transform(g, 4326)
  } else if (is.null(pad_crs)) {
    old_s2 = sf::sf_use_s2(TRUE)
    on.exit(sf::sf_use_s2(old_s2), add = TRUE)
    g2 = sf::st_buffer(sf::st_transform(g, 4326), padding)
  } else {
    pad_crs = .dav_copdem_crs_string(pad_crs)
    g2 = sf::st_transform(sf::st_buffer(sf::st_transform(g, pad_crs), padding), 4326)
  }
  mat = t(vapply(seq_along(g2), function(i) {
    as.numeric(sf::st_bbox(g2[i]))
  }, numeric(4)))
  colnames(mat) = c("xmin", "ymin", "xmax", "ymax")
  tibble::as_tibble(mat)
}

.dav_copdem_bboxes_to_multipolygon = function(bboxes) {
  coords = lapply(seq_len(nrow(bboxes)), function(i) {
    xmin = bboxes$xmin[[i]]
    ymin = bboxes$ymin[[i]]
    xmax = bboxes$xmax[[i]]
    ymax = bboxes$ymax[[i]]
    list(list(
      c(xmin, ymin),
      c(xmax, ymin),
      c(xmax, ymax),
      c(xmin, ymax),
      c(xmin, ymin)
    ))
  })
  list(type = jsonlite::unbox("MultiPolygon"), coordinates = coords)
}

.dav_copdem_s3_to_https = function(href) {
  if (is.null(href) || !nzchar(href)) {
    return(NA_character_)
  }
  if (grepl("^https?://", href, ignore.case = TRUE)) {
    return(href)
  }
  m = regexec("^s3://([^/]+)/(.+)$", href)
  g = regmatches(href, m)[[1]]
  if (length(g) != 3L) {
    return(href)
  }
  sprintf("https://%s.s3.amazonaws.com/%s", g[[2]], g[[3]])
}

.dav_copdem_item_href = function(feat) {
  assets = feat$assets
  if (is.null(assets) || length(assets) == 0L) {
    return(NA_character_)
  }
  if (!is.null(assets$data$href)) {
    return(assets$data$href)
  }
  for (a in assets) {
    roles = unlist(a$roles, use.names = FALSE)
    if ("data" %in% roles) {
      return(a$href)
    }
  }
  assets[[1L]]$href
}

.dav_copdem_items_to_tibble = function(features) {
  if (length(features) == 0L) {
    return(tibble::tibble(
      item_id = character(),
      href = character(),
      xmin = double(),
      ymin = double(),
      xmax = double(),
      ymax = double()
    ))
  }
  rows = lapply(features, function(feat) {
    bb = unlist(feat$bbox, use.names = FALSE)
    if (length(bb) < 4L) {
      bb = rep(NA_real_, 4L)
    }
    tibble::tibble(
      item_id = as.character(feat$id),
      href = .dav_copdem_item_href(feat),
      xmin = as.numeric(bb[[1]]),
      ymin = as.numeric(bb[[2]]),
      xmax = as.numeric(bb[[3]]),
      ymax = as.numeric(bb[[4]])
    )
  })
  out = dplyr::bind_rows(rows)
  out$https = vapply(out$href, .dav_copdem_s3_to_https, character(1), USE.NAMES = FALSE)
  dplyr::distinct(out, item_id, .keep_all = TRUE)
}

.dav_copdem_stac_search = function(
  stac_url,
  collection,
  geometry = NULL,
  bbox = NULL,
  limit = 200L,
  timeout_seconds = 60
) {
  search_url = paste0(sub("/+$", "", stac_url), "/search")
  body = list(
    collections = list(jsonlite::unbox(collection)),
    limit = jsonlite::unbox(as.integer(limit))
  )
  if (!is.null(geometry)) {
    body$intersects = geometry
  }
  if (!is.null(bbox)) {
    body$bbox = as.numeric(bbox)
  }
  payload = jsonlite::toJSON(body, auto_unbox = FALSE, digits = 9, null = "null")

  features = list()
  url = search_url
  method = "POST"
  raw_body = payload

  repeat {
    req = httr2::request(url)
    req = httr2::req_user_agent(req, "davR")
    req = httr2::req_timeout(req, timeout_seconds)
    req = httr2::req_headers(req, Accept = "application/geo+json, application/json")
    req = httr2::req_error(req, is_error = function(resp) FALSE)
    if (identical(method, "POST")) {
      req = httr2::req_body_raw(req, as.character(raw_body), "application/json")
    }
    resp = httr2::req_perform(req)
    code = httr2::resp_status(resp)
    if (code >= 400L) {
      txt = httr2::resp_body_string(resp)
      cli::cli_abort(c(
        "STAC search failed (HTTP {code}) at {.url {url}}.",
        "x" = "{txt}"
      ))
    }
    doc = httr2::resp_body_json(resp, simplifyVector = FALSE)
    page = doc$features
    if (is.null(page)) {
      page = list()
    }
    features = c(features, page)

    matched = doc$numberMatched
    if (is.null(matched) && !is.null(doc$context)) {
      matched = doc$context$matched
    }
    if (!is.null(matched) && length(features) >= as.integer(matched)) {
      break
    }
    if (length(page) == 0L) {
      break
    }

    next_link = NULL
    links = doc$links
    if (is.null(links)) {
      links = list()
    }
    for (lnk in links) {
      if (identical(lnk$rel, "next")) {
        next_link = lnk
        break
      }
    }
    if (is.null(next_link) || is.null(next_link$href) || !nzchar(next_link$href)) {
      break
    }
    url = next_link$href
    next_method = toupper(if (is.null(next_link$method)) "GET" else next_link$method)
    if (identical(next_method, "POST")) {
      method = "POST"
      if (!is.null(next_link$body)) {
        raw_body = jsonlite::toJSON(
          next_link$body,
          auto_unbox = TRUE,
          digits = 9,
          null = "null"
        )
      }
    } else {
      method = "GET"
      raw_body = NULL
    }
  }

  features
}

.dav_copdem_search_unique_tiles = function(stac_url, collection, bboxes, timeout_seconds, verbose) {
  chunk_size = 150L
  n = nrow(bboxes)
  chunks = split(seq_len(n), ceiling(seq_len(n) / chunk_size))
  items = list()
  for (idx in chunks) {
    geom = .dav_copdem_bboxes_to_multipolygon(bboxes[idx, , drop = FALSE])
    items = c(items, .dav_copdem_stac_search(
      stac_url = stac_url,
      collection = collection,
      geometry = geom,
      timeout_seconds = timeout_seconds
    ))
  }
  tiles = .dav_copdem_items_to_tibble(items)
  if (verbose) {
    cli::cli_alert_info(
      "STAC {.val {collection}}: {nrow(tiles)} unique tile{?s} for {n} feature{?s}."
    )
  }
  tiles
}

.dav_copdem_safe_name = function(x) {
  x = as.character(x)
  x[is.na(x)] = ""
  x = gsub("[^A-Za-z0-9._-]+", "_", x)
  x = gsub("^_+|_+$", "", x)
  x[!nzchar(x)] = "feature"
  x
}

.dav_copdem_stems = function(x, filename_col, prefix) {
  n = nrow(x)
  width = max(3L, nchar(as.character(n)))
  if (is.null(filename_col)) {
    raw = sprintf("%s_%0*d", prefix, width, seq_len(n))
  } else {
    if (!filename_col %in% names(x)) {
      cli::cli_abort("Column {.val {filename_col}} is not in {.arg x}.")
    }
    raw = as.character(x[[filename_col]])
    missing = is.na(raw) | !nzchar(raw)
    if (any(missing)) {
      raw[missing] = sprintf("%s_%0*d", prefix, width, which(missing))
    }
  }
  make.unique(.dav_copdem_safe_name(raw), sep = "_")
}

.dav_copdem_xml_escape = function(x) {
  x = gsub("&", "&amp;", x, fixed = TRUE)
  x = gsub("<", "&lt;", x, fixed = TRUE)
  x = gsub(">", "&gt;", x, fixed = TRUE)
  x
}

.dav_copdem_set_vrt_band_names = function(path, band_names) {
  band_names = as.character(band_names)
  xml = paste(readLines(path, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
  parts = strsplit(xml, "<VRTRasterBand\\b", perl = TRUE)[[1]]
  if (length(parts) < 2L) {
    return(invisible(path))
  }
  for (i in seq_along(band_names)) {
    idx = i + 1L
    if (idx > length(parts)) {
      break
    }
    chunk = parts[[idx]]
    desc = sprintf("<Description>%s</Description>", .dav_copdem_xml_escape(band_names[[i]]))
    if (grepl("<Description>", chunk, fixed = TRUE)) {
      chunk = sub("<Description>[^<]*</Description>", desc, chunk)
    } else {
      chunk = sub(">", paste0(">\n    ", desc), chunk)
    }
    parts[[idx]] = chunk
  }
  xml = paste0(parts[[1]], paste0("<VRTRasterBand", parts[-1], collapse = ""))
  writeLines(xml, path, useBytes = TRUE)
  invisible(path)
}

.dav_copdem_union_bbox = function(bboxes) {
  tibble::tibble(
    xmin = min(bboxes$xmin, na.rm = TRUE),
    ymin = min(bboxes$ymin, na.rm = TRUE),
    xmax = max(bboxes$xmax, na.rm = TRUE),
    ymax = max(bboxes$ymax, na.rm = TRUE)
  )
}

.dav_copdem_grid_pixels = function(te, resxy) {
  dx = te[[3]] - te[[1]]
  dy = te[[4]] - te[[2]]
  nx = abs(dx / resxy[[1]])
  ny = abs(dy / resxy[[2]])
  if (!is.finite(nx) || !is.finite(ny)) {
    return(Inf)
  }
  nx * ny
}

.dav_copdem_check_bboxes = function(bboxes) {
  w = bboxes$xmax - bboxes$xmin
  h = bboxes$ymax - bboxes$ymin
  if (any(!is.finite(w) | !is.finite(h) | w <= 0 | h <= 0)) {
    cli::cli_abort("A padded bbox is empty or non-finite. Check geometries and {.arg padding}.")
  }
  if (max(w, na.rm = TRUE) >= 160 || max(h, na.rm = TRUE) >= 80) {
    cli::cli_abort(c(
      "A padded bbox spans {round(max(w), 1)} x {round(max(h), 1)} degrees.",
      "i" = "That usually means {.code st_buffer(2000)} was run on lon/lat without S2, so 2000 is degrees, not metres.",
      "i" = "Buffer in a projected CRS, or pass the unbuffered polygons and use {.arg padding} (metres)."
    ))
  }
}

.dav_copdem_native_res = function(tile_path) {
  as.numeric(terra::res(terra::rast(tile_path)))
}

.dav_copdem_guard_warp = function(te, resxy, what = "warp") {
  n = .dav_copdem_grid_pixels(te, resxy)
  if (n > 5e7) {
    cli::cli_abort(c(
      "Refusing to {what} a raster with {format(n, scientific = TRUE, digits = 2)} cells.",
      "i" = "A unified GeoTIFF of distant features fills the whole union bbox, mostly with NoData.",
      "i" = "Use {.code output = \"vrt\"} for a virtual mosaic of the per-feature GeoTIFFs."
    ))
  }
}

.dav_copdem_mosaic_src = function(tile_paths) {
  tile_paths = unique(tile_paths)
  if (length(tile_paths) == 1L) {
    return(list(src = tile_paths[[1]], tmp = NULL))
  }
  tmp = tempfile(fileext = ".vrt")
  terra::vrt(tile_paths, filename = tmp, overwrite = TRUE)
  list(src = tmp, tmp = tmp)
}

.dav_copdem_rects_intersect = function(a, b) {
  a$xmin <= b$xmax & a$xmax >= b$xmin & a$ymin <= b$ymax & a$ymax >= b$ymin
}

.dav_copdem_download_tiles = function(
  tiles,
  tile_dir,
  overwrite,
  workers,
  timeout_seconds,
  verbose
) {
  if (!dir.exists(tile_dir)) {
    dir.create(tile_dir, recursive = TRUE)
  }
  tiles$dest = file.path(tile_dir, paste0(tiles$item_id, ".tif"))
  sizes = ifelse(file.exists(tiles$dest), file.info(tiles$dest)$size, 0)
  sizes[is.na(sizes)] = 0
  cached = !overwrite & sizes > 10000
  need = tiles[!cached, , drop = FALSE]
  if (verbose) {
    cli::cli_alert_info(
      "Tiles: {sum(cached)} cached, {nrow(need)} to download."
    )
  }
  if (nrow(need) == 0L) {
    return(tiles)
  }

  workers = max(1L, as.integer(workers[[1L]]))
  reqs = lapply(need$https, function(u) {
    req = httr2::request(u)
    req = httr2::req_user_agent(req, "davR")
    req = httr2::req_timeout(req, timeout_seconds)
    httr2::req_error(req, is_error = function(resp) FALSE)
  })

  if (workers > 1L && nrow(need) > 1L) {
    resps = httr2::req_perform_parallel(
      reqs,
      paths = need$dest,
      on_error = "continue",
      progress = verbose,
      max_active = workers
    )
  } else {
    resps = vector("list", nrow(need))
    for (i in seq_len(nrow(need))) {
      if (verbose) {
        cli::cli_alert_info("Downloading {.file {need$item_id[[i]]}}")
      }
      resps[[i]] = httr2::req_perform(reqs[[i]], path = need$dest[[i]])
    }
  }

  for (i in seq_len(nrow(need))) {
    resp = resps[[i]]
    dest = need$dest[[i]]
    id = need$item_id[[i]]
    if (inherits(resp, "error") || is.null(resp)) {
      if (file.exists(dest)) unlink(dest)
      cli::cli_abort("Failed to download tile {.val {id}}.")
    }
    code = httr2::resp_status(resp)
    sz = if (file.exists(dest)) file.info(dest)$size else 0
    if (code >= 400L || !isTRUE(sz > 10000)) {
      if (file.exists(dest)) unlink(dest)
      cli::cli_abort("Tile {.val {id}} failed (HTTP {code}, {sz} bytes).")
    }
  }
  tiles
}

.dav_copdem_target_extent = function(bbox_row, crs) {
  poly = sf::st_as_sfc(
    sf::st_bbox(
      c(
        xmin = bbox_row$xmin,
        ymin = bbox_row$ymin,
        xmax = bbox_row$xmax,
        ymax = bbox_row$ymax
      ),
      crs = 4326
    )
  )
  if (is.null(crs)) {
    bb = sf::st_bbox(poly)
  } else {
    bb = sf::st_bbox(sf::st_transform(poly, crs))
  }
  as.numeric(bb)
}

.dav_copdem_bbox_sf = function(bbox_row) {
  sf::st_sf(geometry = sf::st_as_sfc(sf::st_bbox(
    c(
      xmin = bbox_row$xmin,
      ymin = bbox_row$ymin,
      xmax = bbox_row$xmax,
      ymax = bbox_row$ymax
    ),
    crs = 4326
  )))
}

.dav_copdem_output = function(output) {
  if (is.null(output) || (length(output) == 1L && is.na(output))) {
    return("vrt")
  }
  raw = tolower(trimws(as.character(output[[1L]])))
  raw = sub("^\\.", "", raw)
  if (raw %in% c("tif", "tiff", "geotiff", "gtiff")) {
    return("tif")
  }
  if (raw %in% c("vrt", "virtual")) {
    return("vrt")
  }
  cli::cli_abort("{.arg output} must be {.val tif} or {.val vrt}, not {.val {output}}.")
}
.dav_copdem_write_one = function(
  tile_paths,
  bbox_row,
  dest,
  crs,
  res,
  method,
  overwrite,
  mask_bbox = NULL
) {
  if (!overwrite && file.exists(dest) && isTRUE(file.info(dest)$size > 1000)) {
    return(normalizePath(dest, winslash = "/", mustWork = TRUE))
  }
  if (length(tile_paths) == 0L) {
    return(NA_character_)
  }
  te = .dav_copdem_target_extent(bbox_row, crs)
  tr = if (!is.null(res)) {
    c(res, res)
  } else {
    .dav_copdem_native_res(tile_paths[[1]])
  }
  .dav_copdem_guard_warp(te, tr)

  mosaic = .dav_copdem_mosaic_src(tile_paths)
  cut = NULL
  on.exit({
    if (!is.null(mosaic$tmp) && file.exists(mosaic$tmp)) unlink(mosaic$tmp)
    if (!is.null(cut) && file.exists(cut)) unlink(cut)
  }, add = TRUE)
  args = list(
    srcfile = mosaic$src,
    dstfile = dest,
    te = te,
    tr = tr,
    tap = TRUE,
    r = method,
    of = "GTiff",
    ot = "Float32",
    co = c("COMPRESS=LZW", "TILED=YES"),
    dstnodata = -9999,
    overwrite = TRUE,
    q = TRUE
  )
  if (!is.null(crs)) {
    args$t_srs = crs
  }
  if (!is.null(mask_bbox)) {
    cut = tempfile(fileext = ".gpkg")
    sf::st_write(.dav_copdem_bbox_sf(mask_bbox), cut, quiet = TRUE)
    args$cutline = cut
  }
  do.call(gdalUtilities::gdalwarp, args)
  normalizePath(dest, winslash = "/", mustWork = TRUE)
}

.dav_copdem_write_mosaic = function(
  paths,
  dest,
  output,
  overwrite = FALSE,
  layer_name = "dem",
  method = "bilinear"
) {
  paths = unique(paths[!is.na(paths) & nzchar(paths)])
  if (length(paths) == 0L) {
    return(NA_character_)
  }
  min_size = if (identical(output, "vrt")) 200 else 1000
  if (!overwrite && file.exists(dest) && isTRUE(file.info(dest)$size > min_size)) {
    return(normalizePath(dest, winslash = "/", mustWork = TRUE))
  }

  vrt_dest = if (identical(output, "vrt")) dest else tempfile(fileext = ".vrt")
  on.exit({
    if (!identical(output, "vrt") && file.exists(vrt_dest)) unlink(vrt_dest)
  }, add = TRUE)

  gdalUtilities::gdalbuildvrt(
    gdalfile = paths,
    output.vrt = vrt_dest,
    resolution = "highest",
    r = method,
    vrtnodata = -9999,
    overwrite = TRUE,
    q = TRUE
  )

  if (identical(output, "vrt")) {
    if (!is.null(layer_name) && nzchar(layer_name)) {
      .dav_copdem_set_vrt_band_names(dest, layer_name)
    }
    return(normalizePath(dest, winslash = "/", mustWork = TRUE))
  }

  info = terra::rast(vrt_dest)
  n = terra::ncell(info)
  if (isTRUE(n > 5e7)) {
    cli::cli_abort(c(
      "Refusing to write a unified GeoTIFF with {format(n, scientific = TRUE, digits = 2)} cells.",
      "i" = "Distant features make the union canvas huge and mostly NoData.",
      "i" = "Use {.code output = \"vrt\"} for a virtual mosaic of the per-feature GeoTIFFs."
    ))
  }
  if (file.exists(dest)) {
    unlink(dest)
  }
  gdalUtilities::gdal_translate(
    src_dataset = vrt_dest,
    dst_dataset = dest,
    of = "GTiff",
    ot = "Float32",
    co = c("COMPRESS=LZW", "TILED=YES", "BIGTIFF=IF_SAFER"),
    a_nodata = -9999,
    q = TRUE
  )
  normalizePath(dest, winslash = "/", mustWork = TRUE)
}

#' Copernicus GLO-90 / GLO-30 DEM crops for many features
#'
#' For each feature, queries STAC for the Copernicus DEM tiles that
#' intersect **that feature's** padded bbox and writes one GeoTIFF.
#' Then writes one unified mosaic of those files: a GeoTIFF
#' (`output = "tif"`) or a VRT (`output = "vrt"`).
#'
#' Tiles are cached and shared: two cities that overlap the same 1° tile
#' download it once. Per-feature files are always real crops (pixels on
#' disk). A unified VRT is only XML pointing at those GeoTIFFs.
#'
#' Default catalogue is Element 84 Earth Search
#' (`cop-dem-glo-90` / `cop-dem-glo-30`) with public AWS COGs. No token.
#'
#' Padding is applied in `pad_crs` (metres). Use EPSG:3035 for European
#' cities. For a global set, set `pad_crs = NULL` so **sf** buffers on the
#' sphere (S2) instead.
#'
#' @param x `sf` object, `sfc`, or path to a vector file (`gpkg`, `shp`, …).
#' @param dest_dir Directory for per-feature GeoTIFFs and the unified mosaic.
#' @param cache_dir Tile cache. Default is `_copernicus_dem_cache` in the
#'   davR source tree (gitignored), or `tools::R_user_dir("davR", "cache")`
#'   when the package is installed without sources.
#' @param product `"glo-90"` (default, ~90 m) or `"glo-30"` (~30 m).
#' @param collection Optional STAC collection id. Overrides `product`.
#' @param stac_url STAC API root. Default Element 84 Earth Search.
#' @param padding Buffer in metres around each geometry before the bbox is
#'   taken. Default `5000`. Skip an extra `st_buffer()` on `x` unless you
#'   set `padding = 0`.
#' @param pad_crs CRS for the buffer. Default `3035` (LAEA Europe). `NULL`
#'   uses a geodesic S2 buffer in WGS84.
#' @param filename_col Optional column in `x` used as the per-feature file
#'   basename. Default names are `{prefix}_001.tif`, …
#' @param prefix Prefix when `filename_col` is `NULL`, and the stem of the
#'   unified mosaic (`{prefix}.tif` or `{prefix}.vrt`). Default `"city"`.
#' @param crs Output CRS (`"EPSG:3035"`, `3035`, or `NULL` to keep the
#'   native DEM CRS, EPSG:4326).
#' @param res Output pixel size in `crs` units. `NULL` keeps the source
#'   resolution (or GDAL's default when reprojecting). Use `90` with
#'   `crs = 3035` and GLO-90 for a consistent European grid.
#' @param method GDAL resampling. Default `"bilinear"` (appropriate for a
#'   continuous DEM).
#' @param output Format of the **unified** mosaic: `"vrt"` (default, XML
#'   index of the per-feature GeoTIFFs) or `"tif"` (one GeoTIFF covering
#'   the union of all features). Distant cities make a unified GeoTIFF
#'   huge; use `"vrt"` then.
#' @param overwrite If `TRUE`, re-download tiles and rebuild crops.
#' @param workers Parallel tile downloads. Default `4`.
#' @param timeout_seconds HTTP timeout per STAC request or tile.
#' @param verbose Progress via **cli**.
#' @param layout Ignored (old argument).
#' @param mosaic_vrt Ignored (old argument). Use `output`.
#'
#' @return A named list:
#'   * `data` — `x` as `sf`, with `dem_path` (per-feature GeoTIFF),
#'     `dem_n_tiles`, and `dem_layer`.
#'   * `dem` — path to the unified mosaic (`{prefix}.vrt` or `{prefix}.tif`).
#'
#' @export
#' @importFrom httr2 request req_user_agent req_timeout req_headers req_body_raw
#'   req_perform req_perform_parallel req_error resp_status resp_body_json
#'   resp_body_string
#' @importFrom jsonlite toJSON unbox fromJSON
#' @importFrom tibble tibble as_tibble
#' @importFrom dplyr bind_rows distinct
#' @importFrom cli cli_abort cli_alert_info cli_alert_success cli_alert_warning
#'
#' @examples
#' \dontrun{
#' dem = dav_copernicus_dem(
#'   cities,
#'   dest_dir = "output/copernicus_dem_per_city",
#'   filename_col = "URAU_NAME_CLENA",
#'   padding = 2000,
#'   output = "vrt"
#' )
#' terra::rast(dem$data$dem_path[[1]])
#' terra::rast(dem$dem)
#' }
dav_copernicus_dem = function(
  x,
  dest_dir,
  cache_dir = NULL,
  product = "glo-90",
  collection = NULL,
  stac_url = "https://earth-search.aws.element84.com/v1",
  padding = 5000,
  pad_crs = 3035,
  filename_col = NULL,
  prefix = "city",
  crs = NULL,
  res = NULL,
  method = "bilinear",
  output = "vrt",
  overwrite = FALSE,
  workers = 4,
  timeout_seconds = 300,
  verbose = TRUE,
  layout = NULL,
  mosaic_vrt = NULL
) {
  x = .dav_copdem_as_sf(x)
  collection = .dav_copdem_product(product, collection)
  output = .dav_copdem_output(output)
  if (!is.null(layout)) {
    cli::cli_warn("{.arg layout} is ignored. Per-feature files are always GeoTIFFs; {.arg output} is the unified mosaic.")
  }
  if (!is.null(mosaic_vrt)) {
    cli::cli_warn("{.arg mosaic_vrt} is ignored. Use {.arg output} = {.val vrt} or {.val tif} for the unified mosaic.")
  }
  dest_dir = .dav_copdem_resolve_dir(dest_dir, "dest_dir")
  cache_dir = .dav_copdem_resolve_dir(
    cache_dir,
    "cache_dir",
    default = .dav_copdem_default_cache()
  )
  crs = .dav_copdem_crs_string(crs)
  if (!is.null(res)) {
    res = as.numeric(res[[1L]])
    if (!is.finite(res) || res <= 0) {
      cli::cli_abort("{.arg res} must be a positive number.")
    }
  }

  bboxes = .dav_copdem_padded_bboxes(x, padding, pad_crs)
  .dav_copdem_check_bboxes(bboxes)
  stems = .dav_copdem_stems(x, filename_col, prefix)
  dests = file.path(dest_dir, paste0(stems, ".tif"))
  mosaic_ext = if (identical(output, "vrt")) "vrt" else "tif"
  mosaic_name = paste0(prefix, ".", mosaic_ext)
  if (mosaic_name %in% basename(dests)) {
    mosaic_name = paste0(prefix, "_mosaic.", mosaic_ext)
  }
  mosaic_dest = file.path(dest_dir, mosaic_name)

  if (verbose) {
    cli::cli_alert_info(
      "{nrow(x)} feature{?s}, {padding} m padding \u2192 STAC {.val {collection}}"
    )
  }

  tiles = .dav_copdem_search_unique_tiles(
    stac_url = stac_url,
    collection = collection,
    bboxes = bboxes,
    timeout_seconds = min(timeout_seconds, 120),
    verbose = verbose
  )
  if (nrow(tiles) == 0L) {
    cli::cli_abort("STAC returned no DEM tiles for these features.")
  }

  tile_dir = file.path(cache_dir, "tiles", collection)
  tiles = .dav_copdem_download_tiles(
    tiles = tiles,
    tile_dir = tile_dir,
    overwrite = overwrite,
    workers = workers,
    timeout_seconds = timeout_seconds,
    verbose = verbose
  )
  tiles$dest = normalizePath(tiles$dest, winslash = "/", mustWork = TRUE)

  n_tiles = integer(nrow(x))
  paths = rep(NA_character_, nrow(x))
  layers = stems

  if (verbose) {
    cli::cli_progress_bar("Writing GeoTIFFs", total = nrow(x))
  }
  for (i in seq_len(nrow(x))) {
    hit = .dav_copdem_rects_intersect(tiles, bboxes[i, , drop = FALSE])
    n_tiles[[i]] = sum(hit)
    if (!any(hit)) {
      if (verbose) {
        cli::cli_alert_warning("Feature {i} ({stems[[i]]}): no tiles.")
      }
      layers[[i]] = NA_character_
    } else {
      paths[[i]] = .dav_copdem_write_one(
        tile_paths = tiles$dest[hit],
        bbox_row = bboxes[i, , drop = FALSE],
        dest = dests[[i]],
        crs = crs,
        res = res,
        method = method,
        overwrite = overwrite
      )
    }
    if (verbose) {
      cli::cli_progress_update()
    }
  }
  if (verbose) {
    cli::cli_progress_done()
    n_ok = sum(!is.na(paths))
    cli::cli_alert_success(
      "Wrote {n_ok}/{nrow(x)} GeoTIFF{?s} to {.path {dest_dir}}"
    )
  }

  mosaic_path = .dav_copdem_write_mosaic(
    paths = paths,
    dest = mosaic_dest,
    output = output,
    overwrite = overwrite,
    layer_name = prefix,
    method = method
  )
  if (verbose && !is.na(mosaic_path)) {
    kind = if (identical(output, "vrt")) "VRT" else "GeoTIFF"
    cli::cli_alert_success("Wrote unified {kind} {.path {mosaic_path}}")
  }

  x$dem_path = paths
  x$dem_n_tiles = n_tiles
  x$dem_layer = layers
  list(data = x, dem = if (is.na(mosaic_path)) NULL else mosaic_path)
}
