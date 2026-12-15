.dav_clms_catalogue_url = "https://catalogue.dataspace.copernicus.eu/odata/v1/Products"
.dav_clms_download_url = "https://download.dataspace.copernicus.eu/odata/v1/Products"

.dav_clms_layer = function(
  id,
  code,
  group,
  title,
  min_year,
  cadence = "yearly",
  year_style = "S",
  families = "HRLVLCC",
  values = "",
  aliases = character(),
  wekeo = NULL,
  s3_prefix = NULL,
  wekeo_dataset = NULL,
  wekeo_product = NULL,
  wekeo_confidence = NULL,
  years_20m = integer(),
  min_year_10m = NULL
) {
  list(
    id = id,
    code = code,
    group = group,
    title = title,
    min_year = as.integer(min_year),
    cadence = cadence,
    year_style = year_style,
    families = unique(as.character(families)),
    values = values,
    aliases = unique(c(id, aliases)),
    wekeo = wekeo,
    s3_prefix = s3_prefix,
    wekeo_dataset = wekeo_dataset,
    wekeo_product = wekeo_product,
    wekeo_confidence = wekeo_confidence,
    years_20m = as.integer(years_20m),
    min_year_10m = if (is.null(min_year_10m)) NULL else as.integer(min_year_10m)
  )
}

.dav_clms_hrl_catalog = list(
  .dav_clms_layer(
    "tcd", "TCD", "forests", "Tree Cover Density", 2012L,
    cadence = "3-yearly (20 m), yearly from 2018 (10 m)",
    values = "0-100% crown cover; 20 m in 2012/2015, 10 m from 2018",
    aliases = c("tree-cover-density", "tree_cover_density", "tree-cover"),
    wekeo = "https://land.copernicus.eu/en/products/high-resolution-layer-forests-and-tree-cover",
    s3_prefix = "CLMS/landcover_landuse/tree_cover_density/clms_vlcc_tree-cover-density_europe_10m_yearly_v1/{year}/01/01",
    wekeo_dataset = "EO:EEA:DAT:HRL:TCF",
    wekeo_product = "Tree Cover Density",
    wekeo_confidence = "Tree Cover Density Confidence Layer",
    years_20m = c(2012L, 2015L),
    min_year_10m = 2018L
  ),
  .dav_clms_layer(
    "dlt", "DLT", "forests", "Dominant Leaf Type", 2018L,
    values = "broadleaved / coniferous",
    aliases = c("dominant-leaf-type", "leaf-type"),
    wekeo = "https://land.copernicus.eu/en/products/high-resolution-layer-forests-and-tree-cover"
  ),
  .dav_clms_layer(
    "fty", "FTY", "forests", "Forest Type", 2018L,
    cadence = "3-yearly",
    values = "FAO forest type (filters street trees, orchards, <0.5 ha)",
    aliases = c("forest-type", "forest_type"),
    wekeo = "https://land.copernicus.eu/en/products/high-resolution-layer-forests-and-tree-cover"
  ),
  .dav_clms_layer(
    "fadsl", "FADSL", "forests", "Forest Additional Support Layer", 2018L,
    cadence = "3-yearly",
    wekeo = "https://land.copernicus.eu/en/products/high-resolution-layer-forests-and-tree-cover"
  ),
  .dav_clms_layer(
    "gra", "GRA", "grasslands", "Grassland", 2017L,
    values = "0 = non-grassland, 1 = grassland",
    aliases = c("grassland", "grass"),
    wekeo = "https://land.copernicus.eu/en/products/high-resolution-layer-grasslands",
    s3_prefix = "CLMS/landcover_landuse/grassland_and_herbaceous/clms_vlcc_grassland_europe_10m_yearly_v1/{year}/01/01"
  ),
  .dav_clms_layer(
    "her", "HER", "grasslands", "Herbaceous Cover", 2017L,
    aliases = c("herbaceous", "herbaceous-cover"),
    wekeo = "https://land.copernicus.eu/en/products/high-resolution-layer-grasslands"
  ),
  .dav_clms_layer(
    "plough", "PLOUGH", "grasslands", "Ploughing Indicator", 2017L,
    values = "years since last ploughing",
    aliases = c("ploughing"),
    wekeo = "https://land.copernicus.eu/en/products/high-resolution-layer-grasslands"
  ),
  .dav_clms_layer(
    "grame", "GRAME", "grasslands", "Grassland Mowing Events", 2017L,
    aliases = c("mowing-events", "mowing"),
    wekeo = "https://land.copernicus.eu/en/products/high-resolution-layer-grasslands"
  ),
  .dav_clms_layer(
    "gramd1", "GRAMD1", "grasslands", "Grassland Mowing Date (event 1)", 2017L,
    aliases = c("gramd"),
    wekeo = "https://land.copernicus.eu/en/products/high-resolution-layer-grasslands"
  ),
  .dav_clms_layer(
    "gramd2", "GRAMD2", "grasslands", "Grassland Mowing Date (event 2)", 2017L,
    wekeo = "https://land.copernicus.eu/en/products/high-resolution-layer-grasslands"
  ),
  .dav_clms_layer(
    "gramd3", "GRAMD3", "grasslands", "Grassland Mowing Date (event 3)", 2017L,
    wekeo = "https://land.copernicus.eu/en/products/high-resolution-layer-grasslands"
  ),
  .dav_clms_layer(
    "gramd4", "GRAMD4", "grasslands", "Grassland Mowing Date (event 4)", 2017L,
    wekeo = "https://land.copernicus.eu/en/products/high-resolution-layer-grasslands"
  ),
  .dav_clms_layer(
    "cty", "CTY", "croplands", "Crop Types", 2017L,
    values = "19 crop type classes, MMU 0.25 ha",
    aliases = c("crop-types", "crop_types", "crops"),
    wekeo = "https://land.copernicus.eu/en/products/high-resolution-layer-croplands"
  ),
  .dav_clms_layer(
    "cpbsa", "CPBSA", "croplands", "Bare Soil After", 2017L,
    wekeo = "https://land.copernicus.eu/en/products/high-resolution-layer-croplands"
  ),
  .dav_clms_layer(
    "cpbsb", "CPBSB", "croplands", "Bare Soil Before", 2017L,
    wekeo = "https://land.copernicus.eu/en/products/high-resolution-layer-croplands"
  ),
  .dav_clms_layer(
    "cpcsy", "CPCSY", "croplands", "Cropping Seasons", 2017L,
    wekeo = "https://land.copernicus.eu/en/products/high-resolution-layer-croplands"
  ),
  .dav_clms_layer(
    "cpcst", "CPCST", "croplands", "Cropping Season Types", 2017L,
    cadence = "multi-year",
    year_style = "P",
    wekeo = "https://land.copernicus.eu/en/products/high-resolution-layer-croplands"
  ),
  .dav_clms_layer(
    "cpflp", "CPFLP", "croplands", "Fallow Land Presence", 2017L,
    wekeo = "https://land.copernicus.eu/en/products/high-resolution-layer-croplands"
  ),
  .dav_clms_layer(
    "cpfld", "CPFLD", "croplands", "Fallow Land Duration", 2017L,
    cadence = "multi-year",
    year_style = "P",
    wekeo = "https://land.copernicus.eu/en/products/high-resolution-layer-croplands"
  ),
  .dav_clms_layer(
    "cpmcd", "CPMCD", "croplands", "Main Crop Duration", 2017L,
    wekeo = "https://land.copernicus.eu/en/products/high-resolution-layer-croplands"
  ),
  .dav_clms_layer(
    "cpmce", "CPMCE", "croplands", "Main Crop Emergence", 2017L,
    wekeo = "https://land.copernicus.eu/en/products/high-resolution-layer-croplands"
  ),
  .dav_clms_layer(
    "cpmch", "CPMCH", "croplands", "Main Crop Harvest", 2017L,
    wekeo = "https://land.copernicus.eu/en/products/high-resolution-layer-croplands"
  ),
  .dav_clms_layer(
    "cpscd", "CPSCD", "croplands", "Secondary Crop Duration", 2017L,
    wekeo = "https://land.copernicus.eu/en/products/high-resolution-layer-croplands"
  ),
  .dav_clms_layer(
    "cpsce", "CPSCE", "croplands", "Secondary Crop Emergence", 2017L,
    wekeo = "https://land.copernicus.eu/en/products/high-resolution-layer-croplands"
  ),
  .dav_clms_layer(
    "cpsct", "CPSCT", "croplands", "Secondary Crop Types", 2017L,
    wekeo = "https://land.copernicus.eu/en/products/high-resolution-layer-croplands"
  ),
  .dav_clms_layer(
    "imd", "IMD", "imperviousness", "Imperviousness Density", 2006L,
    cadence = "3-yearly",
    families = c("NVLCC", "HRLVLCC", "HRL_NVLCC"),
    values = "0-100% sealing",
    aliases = c("imperviousness", "impervious", "sealing"),
    wekeo = "https://land.copernicus.eu/en/products/high-resolution-layer-imperviousness",
    wekeo_dataset = "EO:EEA:DAT:HRL:IMP",
    wekeo_product = "Imperviousness Density",
    wekeo_confidence = "Confidence layer for Imperviousness Density"
  ),
  .dav_clms_layer(
    "ibu", "IBU", "imperviousness", "Impervious Built-Up", 2006L,
    cadence = "3-yearly",
    families = c("NVLCC", "HRLVLCC", "HRL_NVLCC"),
    values = "buildings yes/no",
    aliases = c("built-up", "impervious-built-up"),
    wekeo = "https://land.copernicus.eu/en/products/high-resolution-layer-imperviousness",
    wekeo_dataset = "EO:EEA:DAT:HRL:IMP",
    wekeo_product = "Impervious Built-up",
    wekeo_confidence = "Confidence layer for Impervious Built-up"
  ),
  .dav_clms_layer(
    "waw", "WAW", "water", "Water and Wetness", 2015L,
    cadence = "3-yearly",
    families = c("NVLCC", "HRLVLCC", "HRL_NVLCC"),
    values = "permanent / temporary water and wetness",
    aliases = c("water-wetness", "water_and_wetness", "wetness"),
    wekeo = "https://land.copernicus.eu/en/products/high-resolution-layer-water-and-wetness"
  ),
  .dav_clms_layer(
    "clcplus", "BACKBONE", "clcplus", "CLCplus Backbone", 2018L,
    year_style = "custom",
    families = "CLCPLUS",
    values = "11 land cover classes, 10 m raster",
    aliases = c("backbone", "clcplus-backbone", "clc+"),
    wekeo = "https://land.copernicus.eu/en/products/clc-backbone"
  )
)

.dav_clms_norm_layer_id = function(x) {
  x = tolower(trimws(as.character(x[[1L]])))
  x = gsub("[ _]+", "-", x)
  x = gsub("^\\.+", "", x)
  x
}

.dav_clms_match_layer = function(layer) {
  if (is.null(layer) || length(layer) != 1L || is.na(layer) || !nzchar(as.character(layer))) {
    cli::cli_abort("{.arg layer} must be a single, non-empty id. See {.fn dav_clms_hrl_layers}.")
  }
  key = .dav_clms_norm_layer_id(layer)
  for (spec in .dav_clms_hrl_catalog) {
    aliases = vapply(spec$aliases, .dav_clms_norm_layer_id, character(1))
    if (key %in% aliases) {
      return(spec)
    }
  }
  ids = vapply(.dav_clms_hrl_catalog, `[[`, character(1), "id")
  cli::cli_abort(c(
    "Unknown CLMS HRL {.arg layer} {.val {layer}}.",
    "i" = "Use one of {.val {ids}}.",
    "i" = "Call {.fn dav_clms_hrl_layers} for titles and groups."
  ))
}

.dav_clms_group_aliases = list(
  forests = c("forests", "forest", "trees", "tree-cover-and-forests"),
  grasslands = c("grasslands", "grassland", "grass"),
  croplands = c("croplands", "cropland", "crops"),
  imperviousness = c("imperviousness", "impervious", "sealing"),
  water = c("water", "wetness", "water-and-wetness", "water-wetness"),
  clcplus = c("clcplus", "clc+", "backbone", "clcplus-backbone")
)

.dav_clms_match_group = function(group) {
  if (is.null(group) || length(group) != 1L || is.na(group) || !nzchar(as.character(group))) {
    cli::cli_abort("{.arg group} must be a single, non-empty id. See {.fn dav_clms_hrl_layers}.")
  }
  key = .dav_clms_norm_layer_id(group)
  for (g in names(.dav_clms_group_aliases)) {
    aliases = vapply(.dav_clms_group_aliases[[g]], .dav_clms_norm_layer_id, character(1))
    if (key %in% aliases) {
      return(g)
    }
  }
  groups = names(.dav_clms_group_aliases)
  cli::cli_abort(c(
    "Unknown CLMS HRL {.arg group} {.val {group}}.",
    "i" = "Use one of {.val {groups}}."
  ))
}

.dav_clms_nz_arg = function(x) {
  if (is.null(x) || length(x) == 0L) {
    return(FALSE)
  }
  if (length(x) == 1L && (is.na(x) || (is.character(x) && !nzchar(x)))) {
    return(FALSE)
  }
  TRUE
}

.dav_clms_resolve_specs = function(layer, group) {
  grp = if (.dav_clms_nz_arg(group)) .dav_clms_match_group(group) else NULL
  if (!.dav_clms_nz_arg(layer)) {
    if (is.null(grp)) {
      cli::cli_abort(c(
        "Provide {.arg layer} and/or {.arg group}.",
        "i" = "Example: {.code dav_clms_download_hrl(group = \"grasslands\", layer = \"gra\", year = 2023, roi = x)}",
        "i" = "Call {.fn dav_clms_hrl_layers} for ids."
      ))
    }
    specs = Filter(function(s) identical(s$group, grp), .dav_clms_hrl_catalog)
    if (length(specs) == 0L) {
      cli::cli_abort("No layers in group {.val {grp}}.")
    }
    return(specs)
  }
  specs = lapply(as.character(layer), .dav_clms_match_layer)
  if (!is.null(grp)) {
    bad = vapply(specs, function(s) !identical(s$group, grp), logical(1))
    if (any(bad)) {
      ids = vapply(specs[bad], `[[`, character(1), "id")
      ok = vapply(
        Filter(function(s) identical(s$group, grp), .dav_clms_hrl_catalog),
        `[[`,
        character(1),
        "id"
      )
      cli::cli_abort(c(
        "Layer {.val {ids}} is not in group {.val {grp}}.",
        "i" = "{.val {grp}} layers: {.val {ok}}."
      ))
    }
  }
  specs
}

.dav_clms_crop_path_for_spec = function(
  filename,
  cache_dir,
  year,
  region,
  spec,
  n_layers,
  confidence
) {
  layer_id = if (isTRUE(confidence)) paste0(spec$id, "cl") else spec$id
  res = .dav_clms_native_resolution(spec, year)
  if (n_layers == 1L) {
    return(.dav_clms_crop_path(
      cache_dir, year, region, filename, layer_id = layer_id, resolution = res
    ))
  }
  if (is.null(filename)) {
    return(.dav_clms_crop_path(
      cache_dir, year, region, NULL, layer_id = layer_id, resolution = res
    ))
  }
  if (!is.character(filename) || length(filename) != 1L || is.na(filename) || !nzchar(filename)) {
    cli::cli_abort("{.arg filename} must be a directory when downloading multiple layers.")
  }
  filename = path.expand(filename)
  is_dir = dir.exists(filename) || grepl("[/\\\\]$", filename) ||
    !grepl("\\.[Tt][Ii][Ff][Ff]?$", filename)
  if (!is_dir) {
    cli::cli_abort(c(
      "{.arg filename} must be a directory when downloading multiple layers.",
      "i" = "Got a GeoTIFF path {.path {filename}}."
    ))
  }
  if (!dir.exists(filename)) {
    dir.create(filename, recursive = TRUE)
  }
  file.path(filename, paste0(layer_id, "_", year, "_", res, ".tif"))
}

.dav_clms_roi_as_sf = function(x) {
  if (inherits(x, "sfg")) {
    x = sf::st_sf(geometry = sf::st_sfc(x))
  } else if (inherits(x, "sfc")) {
    x = sf::st_sf(geometry = x)
  }
  if (!inherits(x, "sf")) {
    cli::cli_abort("{.arg roi} must be an {.cls sf} object.")
  }
  if (is.na(sf::st_crs(x))) {
    cli::cli_abort("{.arg roi} must have a CRS.")
  }
  sf::st_make_valid(x)
}

.dav_clms_roi_hash = function(region) {
  geom = sf::st_union(sf::st_geometry(region))
  wkt = sf::st_as_text(sf::st_transform(geom, 4326))
  tmp = tempfile()
  on.exit(unlink(tmp), add = TRUE)
  writeLines(wkt, tmp, useBytes = TRUE)
  unname(substr(tools::md5sum(tmp), 1L, 10L))
}

.dav_clms_roi_wkt = function(region) {
  geom = sf::st_union(sf::st_geometry(sf::st_transform(region, 4326)))
  geom = sf::st_make_valid(geom)
  geom = sf::st_simplify(geom, dTolerance = 0.0005, preserveTopology = TRUE)
  gtype = as.character(sf::st_geometry_type(geom, by_geometry = FALSE))
  if (!identical(gtype, "POLYGON")) {
    geom = sf::st_convex_hull(geom)
  }
  wkt = sf::st_as_text(sf::st_geometry(geom)[[1L]])
  wkt = gsub("^POLYGON \\(", "POLYGON(", wkt)
  wkt = gsub(", ", ",", wkt)
  if (nchar(wkt) > 3500L) {
    bb = sf::st_bbox(geom)
    wkt = sprintf(
      "POLYGON((%s %s,%s %s,%s %s,%s %s,%s %s))",
      bb["xmin"], bb["ymin"],
      bb["xmax"], bb["ymin"],
      bb["xmax"], bb["ymax"],
      bb["xmin"], bb["ymax"],
      bb["xmin"], bb["ymin"]
    )
  }
  wkt
}

.dav_clms_odata_get = function(url, timeout_seconds = 60) {
  resp = httr::GET(
    url,
    httr::user_agent("davR-cdse-client/1.0"),
    httr::timeout(timeout_seconds)
  )
  if (httr::http_error(resp)) {
    body = httr::content(resp, as = "text", encoding = "UTF-8")
    cli::cli_abort(c(
      "CDSE catalogue request failed (HTTP {httr::status_code(resp)}).",
      "x" = "{body}"
    ))
  }
  jsonlite::fromJSON(httr::content(resp, as = "text", encoding = "UTF-8"), simplifyVector = TRUE)
}

.dav_clms_odata_search = function(filter) {
  url = paste0(
    .dav_clms_catalogue_url,
    "?$filter=", utils::URLencode(filter, reserved = TRUE),
    "&$select=Id,Name,S3Path,ContentLength",
    "&$top=1000"
  )
  rows = list()
  repeat {
    payload = .dav_clms_odata_get(url)
    value = payload$value
    if (is.data.frame(value) && nrow(value) > 0L) {
      rows[[length(rows) + 1L]] = tibble::as_tibble(value)
    } else if (is.list(value) && length(value) > 0L) {
      rows[[length(rows) + 1L]] = dplyr::bind_rows(value)
    }
    url = payload[["@odata.nextLink"]]
    if (is.null(url) || !nzchar(url)) {
      break
    }
  }
  if (length(rows) == 0L) {
    return(tibble::tibble(Id = character(), Name = character(), S3Path = character()))
  }
  dplyr::distinct(dplyr::bind_rows(rows), Id, .keep_all = TRUE)
}

.dav_clms_intersects_filter = function(name_filter, wkt) {
  paste0(
    "Collection/Name eq 'CLMS' and ",
    name_filter, " and ",
    "OData.CSC.Intersects(area=geography'SRID=4326;", wkt, "')"
  )
}

.dav_clms_native_resolution = function(spec, year) {
  y20 = spec$years_20m
  if (length(y20) && as.integer(year) %in% as.integer(y20)) {
    "20m"
  } else {
    "10m"
  }
}

.dav_clms_search_hrl_tiles = function(
  spec,
  year,
  wkt,
  region = NULL,
  confidence = FALSE,
  cells = NULL
) {
  code = spec$code
  if (isTRUE(confidence)) {
    code = paste0(code, "CL")
  }
  empty = tibble::tibble(Id = character(), Name = character(), S3Path = character())
  tiles = empty
  used_family = NA_character_
  resolution = .dav_clms_native_resolution(spec, year)

  if (identical(resolution, "10m") && is.null(cells)) {
    odata_ok = TRUE
    for (fam in spec$families) {
      if (identical(spec$year_style, "custom")) {
        name_filter = paste0(
          "contains(Name,'CLCPLUS') and contains(Name,'R10m') and ",
          "contains(Name,'S", year, "')"
        )
      } else if (identical(spec$year_style, "P")) {
        name_filter = paste0(
          "contains(Name,'", fam, "_", code, "_') and contains(Name,'_R10m_')"
        )
      } else {
        needle = paste0(fam, "_", code, "_S", year, "_R10m")
        name_filter = paste0("contains(Name,'", needle, "')")
      }
      hit = tryCatch(
        .dav_clms_odata_search(.dav_clms_intersects_filter(name_filter, wkt)),
        error = function(e) {
          odata_ok <<- FALSE
          empty
        }
      )
      if (identical(spec$year_style, "P") && nrow(hit) > 0L) {
        hit = hit[grepl(as.character(year), hit$Name), , drop = FALSE]
      }
      if (nrow(hit) > 0L) {
        tiles = hit
        used_family = fam
        break
      }
    }

    if (nrow(tiles) == 0L && !is.null(spec$s3_prefix) && !is.null(region) && !isTRUE(confidence)) {
      tiles = .dav_clms_search_s3_tiles(spec, year, region)
      if (nrow(tiles) > 0L) {
        used_family = spec$families[[1]]
      }
    }
  } else if (identical(resolution, "10m") && !is.null(cells) && !is.null(spec$s3_prefix) && !isTRUE(confidence)) {
    tiles = .dav_clms_search_s3_tiles(spec, year, region, cells = cells)
    if (nrow(tiles) > 0L) {
      used_family = spec$families[[1]]
    }
  }

  wekeo_ok = !is.null(spec$wekeo_dataset) && !is.null(region)
  if (wekeo_ok && identical(resolution, "10m") && !is.null(spec$s3_prefix)) {
    wekeo_ok = FALSE
  }
  if (nrow(tiles) == 0L && wekeo_ok) {
    tiles = .dav_wekeo_search_hrl_tiles(
      spec,
      year,
      region,
      confidence = confidence,
      resolution = resolution,
      cells = cells
    )
    if (nrow(tiles) > 0L) {
      used_family = "WEKEO"
    }
  }

  attr(tiles, "family") = used_family
  tiles
}

.dav_clms_eea1000_cells = function(region) {
  .dav_clms_eea_cells_by_feature(region, kind = "1000")
}

.dav_clms_eea100_cells = function(region) {
  .dav_clms_eea_cells_by_feature(region, kind = "100")
}

.dav_clms_eea_cells_by_feature = function(region, kind = c("100", "1000")) {
  kind = match.arg(kind)
  g = sf::st_geometry(sf::st_transform(region, 3035))
  cells = character()
  for (i in seq_along(g)) {
    bb = sf::st_bbox(g[[i]])
    if (identical(kind, "100")) {
      xs = seq.int(as.integer(floor(bb[["xmin"]] / 1e5)), as.integer(floor(bb[["xmax"]] / 1e5)))
      ys = seq.int(as.integer(floor(bb[["ymin"]] / 1e5)), as.integer(floor(bb[["ymax"]] / 1e5)))
      cells = c(cells, as.vector(outer(xs, ys, function(x, y) sprintf("E%02dN%02d", x, y))))
    } else {
      xs = seq.int(
        as.integer(floor(bb[["xmin"]] / 1e6) * 10L),
        as.integer(floor(bb[["xmax"]] / 1e6) * 10L),
        by = 10L
      )
      ys = seq.int(
        as.integer(floor(bb[["ymin"]] / 1e6) * 10L),
        as.integer(floor(bb[["ymax"]] / 1e6) * 10L),
        by = 10L
      )
      cells = c(cells, as.vector(outer(xs, ys, function(x, y) sprintf("E%02dN%02d", x, y))))
    }
  }
  unique(cells)
}

.dav_clms_s3_list_prefix = function(prefix) {
  aws.s3::get_bucket(
    bucket = "eodata",
    prefix = prefix,
    max = 50,
    base_url = .dav_clms_s3_endpoint,
    region = "",
    use_https = TRUE,
    path_style = TRUE,
    check_region = FALSE
  )
}

.dav_clms_search_s3_tiles = function(spec, year, region, cells = NULL) {
  if (is.null(spec$s3_prefix) || !nzchar(spec$s3_prefix)) {
    return(tibble::tibble(Id = character(), Name = character(), S3Path = character()))
  }
  if (!.dav_clms_s3_ready()) {
    return(tibble::tibble(Id = character(), Name = character(), S3Path = character()))
  }
  base = gsub("{year}", as.character(year), spec$s3_prefix, fixed = TRUE)
  if (is.null(cells)) {
    cells = .dav_clms_eea100_cells(region)
  }
  needle = paste0("CLMS_", spec$families[[1]], "_", spec$code, "_S", year, "_R10m_")
  rows = list()
  for (cell in cells) {
    pref = paste0(base, "/", needle, cell, "_")
    keys = tryCatch(
      {
        b = .dav_clms_s3_list_prefix(pref)
        vapply(b, function(obj) obj$Key, character(1))
      },
      error = function(e) character()
    )
    tifs = keys[grepl("\\.tif$", keys, ignore.case = TRUE) & !grepl("\\.aux\\.xml$", keys)]
    tifs = tifs[!grepl("legend", tifs)]
    for (key in tifs) {
      name = sub("\\.tif$", "", basename(key), ignore.case = TRUE)
      folder = sub("/[^/]+$", "", key)
      rows[[length(rows) + 1L]] = tibble::tibble(
        Id = NA_character_,
        Name = name,
        S3Path = paste0("/eodata/", folder)
      )
    }
  }
  if (length(rows) == 0L) {
    return(tibble::tibble(Id = character(), Name = character(), S3Path = character()))
  }
  dplyr::distinct(dplyr::bind_rows(rows), Name, .keep_all = TRUE)
}

.dav_clms_s3_object_key = function(s3_path, name) {
  prefix = sub("^/+", "", s3_path)
  prefix = sub("^[Ee][Oo][Dd][Aa][Tt][Aa]/", "", prefix)
  paste0(prefix, "/", name, ".tif")
}

.dav_clms_download_s3 = function(s3_path, name, destfile) {
  aws.s3::save_object(
    object = .dav_clms_s3_object_key(s3_path, name),
    bucket = "eodata",
    file = destfile,
    base_url = .dav_clms_s3_endpoint,
    region = "",
    use_https = TRUE,
    path_style = TRUE,
    check_region = FALSE
  )
  destfile
}

.dav_clms_download_odata = function(id, name, destfile, timeout_seconds, verbose) {
  url = paste0(
    .dav_clms_download_url, "(", id, ")",
    "/Nodes(", name, ")",
    "/Nodes(", name, ".tif)/$value"
  )
  token = .dav_clms_access_token()
  args = list(
    url,
    httr::add_headers(Authorization = paste("Bearer", token)),
    httr::write_disk(destfile, overwrite = TRUE),
    httr::user_agent("davR-cdse-client/1.0"),
    httr::timeout(timeout_seconds),
    httr::config(followlocation = TRUE, unrestricted_auth = 1L)
  )
  if (isTRUE(verbose) && interactive()) {
    args = c(args, list(httr::progress()))
  }
  resp = do.call(httr::GET, args)

  if (httr::status_code(resp) %in% c(401L, 403L)) {
    .dav_clms_env$expires_at = Sys.time() - 1
    token = .dav_clms_access_token()
    args[[2]] = httr::add_headers(Authorization = paste("Bearer", token))
    resp = do.call(httr::GET, args)
  }

  if (httr::http_error(resp) || !file.exists(destfile) || isTRUE(file.info(destfile)$size < 1000)) {
    body = tryCatch(httr::content(resp, as = "text", encoding = "UTF-8"), error = function(e) "")
    cli::cli_abort(c(
      "Download of tile {.val {name}} failed (HTTP {httr::status_code(resp)}).",
      "x" = "{body}"
    ))
  }
  destfile
}

.dav_clms_download_tile = function(
  id,
  name,
  s3_path,
  destfile,
  timeout_seconds,
  verbose,
  source = "cdse",
  location = NULL,
  dataset_id = NULL
) {
  if (identical(source, "wekeo")) {
    return(.dav_wekeo_download_product(
      dataset_id = dataset_id,
      name = name,
      location = location,
      destfile = destfile,
      timeout_seconds = timeout_seconds,
      verbose = verbose
    ))
  }
  if (.dav_clms_s3_ready()) {
    ok = tryCatch(
      {
        .dav_clms_download_s3(s3_path, name, destfile)
        TRUE
      },
      error = function(e) {
        if (verbose) {
          cli::cli_alert_warning("S3 download failed for {.val {name}}: {conditionMessage(e)}")
        }
        FALSE
      }
    )
    if (isTRUE(ok) && file.exists(destfile) && isTRUE(file.info(destfile)$size > 1000)) {
      return(destfile)
    }
  }
  if (is.null(id) || length(id) != 1L || is.na(id) || !nzchar(id)) {
    cli::cli_abort("S3 download failed for tile {.val {name}} and no OData id is available.")
  }
  .dav_clms_download_odata(id, name, destfile, timeout_seconds, verbose)
}

.dav_clms_write_vrt = function(tif_paths, vrt_path) {
  tif_paths = tif_paths[file.exists(tif_paths)]
  if (length(tif_paths) == 0L) {
    cli::cli_abort("No GeoTIFF tiles to mosaic.")
  }
  if (!dir.exists(dirname(vrt_path))) {
    dir.create(dirname(vrt_path), recursive = TRUE)
  }
  terra::vrt(tif_paths, filename = vrt_path, overwrite = TRUE)
  normalizePath(vrt_path, winslash = "/", mustWork = TRUE)
}

.dav_clms_default_cache = function(cache_dir, fallback = "clms_hrl") {
  if (is.null(cache_dir)) {
    cache_dir = file.path(tools::R_user_dir("davR", "cache"), fallback)
  }
  if (!is.character(cache_dir) || length(cache_dir) != 1L || !nzchar(cache_dir)) {
    cli::cli_abort("{.arg cache_dir} must be a single, non-empty path.")
  }
  path.expand(cache_dir)
}

.dav_clms_parse_year = function(year, spec) {
  year = suppressWarnings(as.integer(year[[1L]]))
  if (is.na(year) || year < spec$min_year) {
    cli::cli_abort("{.arg year} must be an integer >= {spec$min_year} ({spec$title}).")
  }
  y20 = spec$years_20m
  min10 = spec$min_year_10m
  if (length(y20) && !is.null(min10) && year < min10 && !(year %in% y20)) {
    cli::cli_abort(c(
      "{spec$title} {year} is not published.",
      "i" = "20 m years: {.val {y20}}.",
      "i" = "10 m yearly from {min10}."
    ))
  }
  year
}

.dav_clms_crop_path = function(
  cache_dir,
  year,
  region,
  filename,
  layer_id = "tcd",
  resolution = "10m"
) {
  if (is.null(filename)) {
    return(file.path(
      cache_dir,
      "crops",
      paste0(layer_id, "_", year, "_", resolution, "_", .dav_clms_roi_hash(region), ".tif")
    ))
  }
  if (!is.character(filename) || length(filename) != 1L || is.na(filename) || !nzchar(filename)) {
    cli::cli_abort("{.arg filename} must be a single, non-empty file name or path.")
  }
  filename = path.expand(filename)
  if (!grepl("\\.[Tt][Ii][Ff][Ff]?$", filename)) {
    filename = paste0(filename, ".tif")
  }
  if (!identical(dirname(filename), ".")) {
    return(filename)
  }
  file.path(cache_dir, basename(filename))
}

.dav_clms_roi_hash_path = function(crop_path) {
  paste0(crop_path, ".roi_hash")
}

.dav_clms_write_roi_hash = function(crop_path, region) {
  writeLines(.dav_clms_roi_hash(region), .dav_clms_roi_hash_path(crop_path), useBytes = TRUE)
}

.dav_clms_cached_crop_ok = function(crop_path, region) {
  if (!file.exists(crop_path) || isTRUE(file.info(crop_path)$size < 1000)) {
    return(FALSE)
  }
  hash_path = .dav_clms_roi_hash_path(crop_path)
  want = .dav_clms_roi_hash(region)
  if (file.exists(hash_path)) {
    have = readLines(hash_path, warn = FALSE, n = 1L, encoding = "UTF-8")
    return(identical(have, want))
  }
  r = terra::rast(crop_path)
  v = terra::vect(region)
  if (!terra::same.crs(r, v)) {
    v = terra::project(v, terra::crs(r))
  }
  er = as.vector(terra::ext(r))
  ev = as.vector(terra::ext(v))
  px = terra::res(r)
  ev[[1]] >= er[[1]] - px[[1]] &&
    ev[[2]] <= er[[2]] + px[[1]] &&
    ev[[3]] >= er[[3]] - px[[2]] &&
    ev[[4]] <= er[[4]] + px[[2]]
}

.dav_clms_tile_dir = function(cache_dir, spec, year) {
  code = spec$code
  layered = file.path(cache_dir, "tiles", code, as.character(year))
  if (identical(spec$id, "tcd")) {
    legacy = file.path(cache_dir, "tiles", as.character(year))
    if (dir.exists(legacy) && !dir.exists(layered)) {
      return(legacy)
    }
  }
  layered
}

.dav_clms_ensure_hrl_mosaic = function(
  spec,
  year,
  region,
  cache_dir,
  overwrite = FALSE,
  username = NULL,
  password = NULL,
  timeout_seconds = 600,
  verbose = TRUE,
  confidence = FALSE,
  cells = NULL
) {
  tile_dir = .dav_clms_tile_dir(cache_dir, spec, year)
  wkt = if (is.null(cells)) .dav_clms_roi_wkt(region) else ""
  label = if (isTRUE(confidence)) paste0(spec$title, " confidence") else spec$title
  if (verbose) {
    cli::cli_alert_info("Searching CLMS {label} ({spec$code}) {year} \u2026")
  }
  tiles = .dav_clms_search_hrl_tiles(
    spec,
    year,
    wkt,
    region = region,
    confidence = confidence,
    cells = cells
  )
  if (nrow(tiles) == 0L) {
    res = .dav_clms_native_resolution(spec, year)
    msg = c(
      "No {spec$code} {res} tiles for {year} intersect {.arg roi}.",
      "i" = "{spec$title} is {spec$cadence} from {spec$min_year} (EEA38)."
    )
    if (!is.null(spec$wekeo)) {
      msg = c(msg, "i" = "Product page: {.url {spec$wekeo}}")
    }
    if (!is.null(spec$wekeo_dataset)) {
      msg = c(
        msg,
        "i" = "This layer is served from WEkEO ({.val {spec$wekeo_dataset}}). Set {.envvar WEKEO_USERNAME} and {.envvar WEKEO_PASSWORD}."
      )
    }
    cli::cli_abort(msg)
  }
  if (verbose) {
    fam = attr(tiles, "family")
    extra = if (!is.na(fam) && nzchar(fam)) paste0(" [", fam, "]") else ""
    cli::cli_alert_info("Found {nrow(tiles)} tile{?s}{extra}.")
  }

  tile_source = if ("source" %in% names(tiles)) tiles$source else rep("cdse", nrow(tiles))
  if (!all(tile_source == "wekeo") && !.dav_clms_s3_ready()) {
    .dav_clms_access_token(username, password)
  }

  if (identical(.dav_clms_native_resolution(spec, year), "20m")) {
    timeout_seconds = max(as.numeric(timeout_seconds), 1800)
  }

  if (!dir.exists(tile_dir)) {
    dir.create(tile_dir, recursive = TRUE)
  }

  tif_paths = character(nrow(tiles))
  for (i in seq_len(nrow(tiles))) {
    name = tiles$Name[[i]]
    dest = file.path(tile_dir, paste0(name, ".tif"))
    if (!overwrite && file.exists(dest) && isTRUE(file.info(dest)$size > 1000)) {
      if (.dav_wekeo_is_zip(dest)) {
        .dav_wekeo_unzip_tif(dest)
      }
      if (verbose) {
        cli::cli_alert_info("{name}: cached")
      }
      tif_paths[[i]] = dest
      next
    }
    if (verbose) {
      cli::cli_alert_info("{name}: downloading")
    }
    tif_paths[[i]] = .dav_clms_download_tile(
      id = tiles$Id[[i]],
      name = name,
      s3_path = tiles$S3Path[[i]],
      destfile = dest,
      timeout_seconds = timeout_seconds,
      verbose = verbose,
      source = if ("source" %in% names(tiles)) tiles$source[[i]] else "cdse",
      location = if ("location" %in% names(tiles)) tiles$location[[i]] else NULL,
      dataset_id = if ("dataset_id" %in% names(tiles)) tiles$dataset_id[[i]] else NULL
    )
  }

  if (length(tif_paths) == 1L) {
    return(tif_paths[[1L]])
  }
  stem = paste0(spec$code, "_", year, if (isTRUE(confidence)) "_CL" else "", "_mosaic.vrt")
  .dav_clms_write_vrt(tif_paths, file.path(tile_dir, stem))
}

.dav_clms_valid_tif = function(path) {
  if (!file.exists(path) || isTRUE(file.info(path)$size < 1000)) {
    return(FALSE)
  }
  r = try(terra::rast(path), silent = TRUE)
  inherits(r, "SpatRaster") && isTRUE(terra::ncell(r) > 0)
}

.dav_clms_write_int1u = function(r, path) {
  dir = dirname(path)
  if (!dir.exists(dir)) {
    dir.create(dir, recursive = TRUE)
  }
  tmp = file.path(dir, paste0(".tmp_", Sys.getpid(), "_", basename(path)))
  on.exit({
    if (file.exists(tmp)) {
      unlink(tmp)
    }
  }, add = TRUE)
  tryCatch(
    terra::writeRaster(
      r,
      tmp,
      overwrite = TRUE,
      datatype = "INT1U",
      NAflag = 255,
      gdal = c("COMPRESS=LZW", "TILED=YES")
    ),
    error = function(e) {
      if (!.dav_clms_valid_tif(tmp)) {
        cli::cli_abort(c(
          "Could not write {.path {path}}.",
          "x" = "{conditionMessage(e)}"
        ))
      }
    }
  )
  if (!.dav_clms_valid_tif(tmp)) {
    Sys.sleep(0.4)
  }
  if (!.dav_clms_valid_tif(tmp)) {
    cli::cli_abort("Wrote {.path {tmp}} but terra cannot reopen it.")
  }
  if (file.exists(path)) {
    unlink(path)
  }
  ok = file.rename(tmp, path)
  if (!isTRUE(ok)) {
    file.copy(tmp, path, overwrite = TRUE)
    unlink(tmp)
  }
  invisible(path)
}

.dav_clms_crop_hrl = function(src_path, region, out_path, title = "HRL", verbose = FALSE) {
  if (!dir.exists(dirname(out_path))) {
    dir.create(dirname(out_path), recursive = TRUE)
  }
  r = terra::rast(src_path)
  terra::NAflag(r) = 255
  v = terra::vect(region)
  if (!terra::same.crs(r, v)) {
    v = terra::project(v, terra::crs(r))
  }
  if (verbose) {
    cli::cli_alert_info("Cropping {title} to {.arg roi} \u2192 {.path {out_path}}")
  }
  cropped = terra::mask(terra::crop(r, v), v)
  # Detach from the source VRT/tiles before writing. writeRaster() reopens
  # the output and fails on slow disks when hundreds of VRT sources are open.
  cropped = cropped + 0
  terra::NAflag(cropped) = 255
  .dav_clms_write_int1u(cropped, out_path)
  .dav_clms_write_roi_hash(out_path, region)
  normalizePath(out_path, winslash = "/", mustWork = TRUE)
}

#' List CLMS High Resolution Layers
#'
#' Status layers (EEA38, EPSG:3035) that [dav_clms_download_hrl()]
#' can request. Most products are 10 m. Tree Cover Density for 2012
#' and 2015 is 20 m and is fetched from WEkEO rather than CDSE.
#' Forests, grasslands and croplands use the CDSE `HRLVLCC` tile
#' names. Imperviousness, Water and Wetness, and CLCplus Backbone
#' are included with the same API; those tiles are often still on
#' WEkEO rather than CDSE.
#'
#' @return A tibble with `layer`, `code`, `group`, `title`, `min_year`,
#'   `cadence`, and `values`.
#' @export
#' @examples
#' dav_clms_hrl_layers()
dav_clms_hrl_layers = function() {
  rows = lapply(.dav_clms_hrl_catalog, function(spec) {
    tibble::tibble(
      layer = spec$id,
      code = spec$code,
      group = spec$group,
      title = spec$title,
      min_year = spec$min_year,
      cadence = spec$cadence,
      values = spec$values
    )
  })
  dplyr::bind_rows(rows)
}

#' Download a CLMS High Resolution Layer for a region
#'
#' Searches the Copernicus Data Space
#' [OData catalogue](https://documentation.dataspace.copernicus.eu/APIs/OData.html)
#' for High Resolution Layer tiles that intersect `roi`, downloads
#' them, mosaics, and returns a crop masked to the polygon.
#'
#' Most layers are 10 m on CDSE / `eodata`. Tree Cover Density for
#' **2012 and 2015** is 20 m and lives on WEkEO
#' (`EO:EEA:DAT:HRL:TCF`) as 1000 km × 1000 km packages (hundreds of
#' MB per tile, not the 7 GB `_Full` mosaic). Imperviousness (`imd`,
#' `ibu`) is also on WEkEO HDA. Set `WEKEO_USERNAME` /
#' `WEKEO_PASSWORD`.
#'
#' `group` and `layer` can be combined. `layer` is an id from
#' [dav_clms_hrl_layers()]; `group` is one of `forests`, `grasslands`,
#' `croplands`, `imperviousness`, `water`, `clcplus`. If only `group` is
#' set, every layer in that group is downloaded. Several `layer` ids are
#' allowed. A `group` + `layer` pair is checked for consistency.
#'
#' Authentication for CDSE is handled by [dav_clms_auth()]. If a
#' Copernicus S3 profile exists, 10 m tiles are fetched from `eodata`.
#'
#' Nodata is 255. Native CRS is EPSG:3035 (LAEA Europe). The crop
#' keeps the native pixel size (10 m or 20 m).
#'
#' @param layer Layer id or ids (see [dav_clms_hrl_layers()]). Aliases
#'   such as `"grassland"` are accepted. `NULL` downloads every layer
#'   in `group`.
#' @param year Reference year. Some layers are 3-yearly (`fty`, `imd`)
#'   or multi-year periods (`cpfld`). TCD is 2012, 2015 (20 m) or
#'   2018+ (10 m yearly).
#' @param roi `sf` / `sfc` polygon of the area of interest. Any CRS is fine.
#' @param group Optional HRL family: `forests`, `grasslands`,
#'   `croplands`, `imperviousness`, `water`, `clcplus`.
#' @param cache_dir Directory for raw tiles (and for the crop when
#'   `filename` is a bare name). Default
#'   `tools::R_user_dir("davR", "cache")/clms_hrl`.
#' @param filename Optional crop destination. For one layer: a bare name
#'   (`"wien.tif"`) or a full path. For several layers: a directory.
#'   If `NULL`, the name is `{layer}_{year}_{10m|20m}_{hash}.tif`.
#' @param confidence If `TRUE`, download the confidence raster (`TCDCL`,
#'   `GRACL`, …) instead of the status layer.
#' @param overwrite If `TRUE`, re-download tiles and rebuild the crop.
#' @param username,password Passed to [dav_clms_auth()] when HTTPS
#'   download is used.
#' @param timeout_seconds HTTP timeout per tile. 20 m WEkEO packages
#'   can be several hundred MB; the downloader uses at least 1800 s
#'   for those years.
#' @param verbose Print progress via **cli**.
#'
#' @return For one layer, a path. For several layers, a named character
#'   vector of paths.
#' @export
#' @importFrom httr GET HEAD PUT POST add_headers write_disk progress status_code timeout config user_agent http_error content_type_json accept_json
#' @importFrom cli cli_abort cli_alert_info cli_alert_success cli_alert_warning
#' @importFrom jsonlite fromJSON
#' @importFrom tibble as_tibble tibble
#' @importFrom dplyr bind_rows distinct
#' @importFrom utils URLencode
#'
#' @examples
#' \dontrun{
#' dav_clms_hrl_layers()
#'
#' gra = dav_clms_download_hrl(
#'   group = "grasslands",
#'   layer = "gra",
#'   year = 2023,
#'   roi = geodata_vienna_bezirke[geodata_vienna_bezirke$bezirk == 22, ],
#'   filename = "wien_22_gra.tif"
#' )
#' terra::rast(gra)
#' }
dav_clms_download_hrl = function(
  layer = NULL,
  year,
  roi,
  group = NULL,
  cache_dir = NULL,
  filename = NULL,
  confidence = FALSE,
  overwrite = FALSE,
  username = NULL,
  password = NULL,
  timeout_seconds = 600,
  verbose = TRUE
) {
  specs = .dav_clms_resolve_specs(layer, group)
  region = .dav_clms_roi_as_sf(roi)
  cache_dir = .dav_clms_default_cache(cache_dir)
  n = length(specs)
  paths = character(n)
  names(paths) = vapply(specs, `[[`, character(1), "id")

  for (i in seq_along(specs)) {
    spec = specs[[i]]
    this_year = .dav_clms_parse_year(year, spec)
    crop_path = .dav_clms_crop_path_for_spec(
      filename = filename,
      cache_dir = cache_dir,
      year = this_year,
      region = region,
      spec = spec,
      n_layers = n,
      confidence = confidence
    )
    paths[[i]] = .dav_clms_download_hrl_one(
      spec = spec,
      year = this_year,
      region = region,
      cache_dir = cache_dir,
      crop_path = crop_path,
      confidence = confidence,
      overwrite = overwrite,
      username = username,
      password = password,
      timeout_seconds = timeout_seconds,
      verbose = verbose
    )
  }
  if (n == 1L) {
    unname(paths[[1L]])
  } else {
    paths
  }
}

.dav_clms_download_hrl_one = function(
  spec,
  year,
  region,
  cache_dir,
  crop_path,
  confidence,
  overwrite,
  username,
  password,
  timeout_seconds,
  verbose
) {
  if (!overwrite && .dav_clms_cached_crop_ok(crop_path, region)) {
    if (verbose) {
      cli::cli_alert_success("Using cached crop {.path {crop_path}}")
    }
    return(normalizePath(crop_path, winslash = "/", mustWork = TRUE))
  }
  if (!overwrite && file.exists(crop_path) && verbose) {
    cli::cli_alert_warning(
      "Cached crop {.path {crop_path}} does not cover the current {.arg roi}; rebuilding."
    )
  }

  src = .dav_clms_ensure_hrl_mosaic(
    spec = spec,
    year = year,
    region = region,
    cache_dir = cache_dir,
    overwrite = overwrite,
    username = username,
    password = password,
    timeout_seconds = timeout_seconds,
    verbose = verbose,
    confidence = confidence
  )

  title = if (isTRUE(confidence)) paste0(spec$title, " confidence") else spec$title
  .dav_clms_crop_hrl(src, region, crop_path, title = title, verbose = verbose)
}

#' Download CLMS Tree Cover Density for a region
#'
#' Wrapper around [dav_clms_download_hrl()] with `layer = "tcd"`.
#' Default `cache_dir` stays `…/clms_tcd_10m` so existing 10 m caches
#' keep working. Years **2012** and **2015** are the 20 m HRL (WEkEO);
#' **2018+** is the 10 m yearly layer (CDSE / S3).
#'
#' @param year Integer year of the TCD layer: `2012`, `2015`, or
#'   2018 and later.
#' @param roi `sf` / `sfc` polygon of the area of interest. Any CRS is fine.
#' @param cache_dir Directory for raw tiles and the default crop location.
#'   Defaults to `tools::R_user_dir("davR", "cache")/clms_tcd_10m`.
#' @param filename Optional crop destination (bare name or path). See
#'   [dav_clms_download_hrl()].
#' @param overwrite If `TRUE`, re-download tiles and rebuild the crop.
#' @param username,password Passed to [dav_clms_auth()].
#' @param timeout_seconds HTTP timeout per tile.
#' @param verbose Print progress via **cli**.
#'
#' @inherit dav_clms_download_hrl return
#' @export
#' @examples
#' \dontrun{
#' tcd = dav_clms_download_10m_tcd(
#'   year = 2021,
#'   roi = geodata_vienna_bezirke[geodata_vienna_bezirke$bezirk == 22, ],
#'   filename = "wien_22.tif"
#' )
#' terra::rast(tcd)
#' }
dav_clms_download_10m_tcd = function(
  year,
  roi,
  cache_dir = NULL,
  filename = NULL,
  overwrite = FALSE,
  username = NULL,
  password = NULL,
  timeout_seconds = 600,
  verbose = TRUE
) {
  if (is.null(cache_dir)) {
    cache_dir = file.path(tools::R_user_dir("davR", "cache"), "clms_tcd_10m")
  }
  dav_clms_download_hrl(
    layer = "tcd",
    year = year,
    roi = roi,
    cache_dir = cache_dir,
    filename = filename,
    overwrite = overwrite,
    username = username,
    password = password,
    timeout_seconds = timeout_seconds,
    verbose = verbose
  )
}
