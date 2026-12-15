.dav_wekeo_token_url = "https://gateway.prod.wekeo2.eu/identity/gettoken"
.dav_wekeo_api = "https://gateway.prod.wekeo2.eu/hda-broker/api/v1"
.dav_wekeo_clms_license = "Copernicus_Land_Monitoring_Service_Data_Policy"

.dav_wekeo_credentials = function() {
  user = .dav_clms_env_first("WEKEO_USERNAME", "HDA_USER", "HDA_USERNAME")
  pass = .dav_clms_env_first("WEKEO_PASSWORD", "HDA_PASSWORD")
  if ((is.null(user) || is.null(pass)) && file.exists(path.expand("~/.hdarc"))) {
    lines = readLines(path.expand("~/.hdarc"), warn = FALSE)
    kv = function(key) {
      hit = grep(paste0("^\\s*", key, "\\s*:"), lines, value = TRUE, ignore.case = TRUE)
      if (length(hit) == 0L) {
        return(NULL)
      }
      sub("^[^:]+:\\s*", "", hit[[1L]])
    }
    if (is.null(user)) user = kv("user")
    if (is.null(pass)) pass = kv("password")
  }
  list(username = user, password = pass)
}

.dav_wekeo_access_token = function() {
  token = .dav_clms_env$wekeo_token
  expires_at = .dav_clms_env$wekeo_expires_at
  if (.dav_clms_nz(token) && inherits(expires_at, "POSIXt") && Sys.time() < expires_at) {
    return(token)
  }
  creds = .dav_wekeo_credentials()
  if (!.dav_clms_nz(creds$username) || !.dav_clms_nz(creds$password)) {
    cli::cli_abort(c(
      "No WEkEO credentials found.",
      "i" = "Set {.envvar WEKEO_USERNAME} and {.envvar WEKEO_PASSWORD} in {.path ~/.Renviron}."
    ))
  }
  resp = httr::POST(
    .dav_wekeo_token_url,
    body = list(username = creds$username, password = creds$password),
    encode = "json",
    httr::accept_json(),
    httr::user_agent("davR-wekeo-client/1.0"),
    httr::timeout(30)
  )
  payload = httr::content(resp, as = "parsed", type = "application/json")
  if (httr::http_error(resp) || is.null(payload$access_token)) {
    detail = payload$error_description %||% payload$error %||% httr::content(resp, as = "text", encoding = "UTF-8")
    cli::cli_abort(c(
      "WEkEO login failed (HTTP {httr::status_code(resp)}).",
      "i" = "Register at {.url https://wekeo.copernicus.eu/register}.",
      "x" = "{detail}"
    ))
  }
  .dav_clms_env$wekeo_token = payload$access_token
  expires_in = as.numeric(payload$expires_in %||% 3600)
  .dav_clms_env$wekeo_expires_at = Sys.time() + expires_in - 30
  payload$access_token
}

.dav_wekeo_auth_header = function() {
  httr::add_headers(Authorization = paste("Bearer", .dav_wekeo_access_token()))
}

.dav_wekeo_accept_license = function() {
  if (isTRUE(.dav_clms_env$wekeo_license_ok)) {
    return(invisible(TRUE))
  }
  resp = httr::PUT(
    paste0(.dav_wekeo_api, "/termsaccepted/", .dav_wekeo_clms_license),
    .dav_wekeo_auth_header(),
    httr::accept_json(),
    httr::timeout(30)
  )
  if (httr::status_code(resp) %in% c(200L, 201L, 204L)) {
    .dav_clms_env$wekeo_license_ok = TRUE
    return(invisible(TRUE))
  }
  cli::cli_abort(
    "Could not accept the CLMS data policy on WEkEO (HTTP {httr::status_code(resp)})."
  )
}

.dav_wekeo_bbox4326 = function(region) {
  g = sf::st_union(sf::st_geometry(sf::st_transform(region, 4326)))
  as.numeric(sf::st_bbox(g))
}

.dav_wekeo_product_type = function(spec, confidence) {
  if (isTRUE(confidence)) {
    return(spec$wekeo_confidence %||% paste0("Confidence layer for ", spec$wekeo_product))
  }
  spec$wekeo_product
}

.dav_wekeo_search_page = function(query) {
  resp = httr::POST(
    paste0(.dav_wekeo_api, "/dataaccess/search"),
    .dav_wekeo_auth_header(),
    httr::accept_json(),
    httr::content_type_json(),
    body = jsonlite::toJSON(query, auto_unbox = TRUE),
    httr::timeout(60)
  )
  if (httr::http_error(resp)) {
    body = tryCatch(httr::content(resp, as = "text", encoding = "UTF-8"), error = function(e) "")
    cli::cli_abort(c(
      "WEkEO search for {.val {query$dataset_id}} failed (HTTP {httr::status_code(resp)}).",
      "x" = "{body}"
    ))
  }
  httr::content(resp, as = "parsed", type = "application/json")
}

.dav_wekeo_search_hrl_tiles = function(
  spec,
  year,
  region,
  confidence = FALSE,
  resolution = "10m",
  cells = NULL
) {
  empty = tibble::tibble(
    Id = character(),
    Name = character(),
    S3Path = character(),
    source = character(),
    location = character(),
    dataset_id = character()
  )
  if (is.null(spec$wekeo_dataset) || !nzchar(spec$wekeo_dataset)) {
    return(empty)
  }
  product = .dav_wekeo_product_type(spec, confidence)
  if (is.null(product) || !nzchar(product)) {
    return(empty)
  }
  .dav_wekeo_accept_license()
  use_bbox = identical(resolution, "10m") && is.null(cells)
  bbox = if (use_bbox) .dav_wekeo_bbox4326(region) else NULL
  items = 100L
  start = 0L
  rows = list()
  total = NA_integer_
  repeat {
    query = list(
      dataset_id = spec$wekeo_dataset,
      productType = product,
      resolution = resolution,
      year = as.character(year),
      itemsPerPage = items,
      startIndex = start
    )
    if (!is.null(bbox)) {
      query$bbox = bbox
    }
    payload = .dav_wekeo_search_page(query)
    feats = payload$features %||% list()
    total = as.integer(payload$properties$totalResults %||% length(feats))
    for (f in feats) {
      name = f$id %||% f$properties$location
      loc = f$properties$location %||% name
      rows[[length(rows) + 1L]] = tibble::tibble(
        Id = as.character(name),
        Name = as.character(name),
        S3Path = NA_character_,
        source = "wekeo",
        location = as.character(loc),
        dataset_id = spec$wekeo_dataset
      )
    }
    start = start + length(feats)
    if (length(feats) == 0L || start >= total) {
      break
    }
  }
  if (length(rows) == 0L) {
    return(empty)
  }
  out = dplyr::distinct(dplyr::bind_rows(rows), Name, .keep_all = TRUE)
  out = out[!grepl("_Full", out$Name, ignore.case = TRUE), , drop = FALSE]
  if (identical(resolution, "20m") && nrow(out) > 0L) {
    if (is.null(cells)) {
      cells = .dav_clms_eea1000_cells(region)
    }
    keep = Reduce(`|`, lapply(cells, function(cell) grepl(cell, out$Name, fixed = TRUE)))
    out = out[keep, , drop = FALSE]
  }
  if (nrow(out) == 0L) {
    return(empty)
  }
  attr(out, "family") = "WEKEO"
  out
}

.dav_wekeo_is_zip = function(path) {
  if (!file.exists(path) || isTRUE(file.info(path)$size < 4)) {
    return(FALSE)
  }
  con = file(path, "rb")
  on.exit(close(con), add = TRUE)
  magic = readBin(con, "raw", 2L)
  length(magic) == 2L && magic[[1]] == as.raw(0x50) && magic[[2]] == as.raw(0x4b)
}

.dav_wekeo_unzip_tif = function(path) {
  if (!.dav_wekeo_is_zip(path)) {
    return(path)
  }
  td = tempfile("dav_wekeo_zip_")
  dir.create(td)
  on.exit(unlink(td, recursive = TRUE), add = TRUE)
  utils::unzip(path, exdir = td)
  tifs = list.files(
    td,
    pattern = "\\.(tif|tiff)$",
    ignore.case = TRUE,
    recursive = TRUE,
    full.names = TRUE
  )
  tifs = tifs[!grepl("legend|quicklook", basename(tifs), ignore.case = TRUE)]
  if (length(tifs) == 0L) {
    cli::cli_abort("WEkEO zip for {.path {path}} contains no GeoTIFF.")
  }
  src = tifs[[which.max(file.info(tifs)$size)]]
  tmp = paste0(path, ".extract.tif")
  file.copy(src, tmp, overwrite = TRUE)
  file.rename(tmp, path)
  path
}

.dav_wekeo_wait_download = function(download_id, timeout_seconds) {
  url = paste0(.dav_wekeo_api, "/dataaccess/download/", download_id)
  sleep = 1
  deadline = Sys.time() + timeout_seconds
  repeat {
    if (Sys.time() > deadline) {
      cli::cli_abort("WEkEO download {.val {download_id}} timed out.")
    }
    resp = httr::HEAD(url, .dav_wekeo_auth_header(), httr::timeout(30))
    code = httr::status_code(resp)
    if (code == 200L) {
      return(url)
    }
    if (code != 202L) {
      cli::cli_abort("WEkEO download {.val {download_id}} failed (HTTP {code}).")
    }
    Sys.sleep(sleep)
    sleep = min(sleep * 1.1, 30)
  }
}

.dav_wekeo_download_product = function(
  dataset_id,
  name,
  location,
  destfile,
  timeout_seconds,
  verbose
) {
  loc = if (.dav_clms_nz(location)) location else name
  body = list(
    cacheable = TRUE,
    dataset_id = dataset_id,
    product_id = name,
    location = loc
  )
  resp = httr::POST(
    paste0(.dav_wekeo_api, "/dataaccess/download"),
    .dav_wekeo_auth_header(),
    httr::accept_json(),
    httr::content_type_json(),
    body = jsonlite::toJSON(body, auto_unbox = TRUE),
    httr::timeout(60)
  )
  if (httr::status_code(resp) == 401L) {
    .dav_clms_env$wekeo_expires_at = Sys.time() - 1
    resp = httr::POST(
      paste0(.dav_wekeo_api, "/dataaccess/download"),
      .dav_wekeo_auth_header(),
      httr::accept_json(),
      httr::content_type_json(),
      body = jsonlite::toJSON(body, auto_unbox = TRUE),
      httr::timeout(60)
    )
  }
  payload = httr::content(resp, as = "parsed", type = "application/json")
  if (httr::http_error(resp) || is.null(payload$download_id)) {
    detail = payload$detail %||% payload$message %||% httr::content(resp, as = "text", encoding = "UTF-8")
    cli::cli_abort(c(
      "WEkEO order for tile {.val {name}} failed (HTTP {httr::status_code(resp)}).",
      "x" = "{detail}"
    ))
  }
  url = .dav_wekeo_wait_download(payload$download_id, timeout_seconds)
  args = list(
    url,
    .dav_wekeo_auth_header(),
    httr::write_disk(destfile, overwrite = TRUE),
    httr::timeout(timeout_seconds),
    httr::config(followlocation = TRUE)
  )
  if (isTRUE(verbose) && interactive()) {
    args = c(args, list(httr::progress()))
  }
  get_resp = do.call(httr::GET, args)
  if (httr::status_code(get_resp) == 202L) {
    url = .dav_wekeo_wait_download(payload$download_id, timeout_seconds)
    args[[1]] = url
    get_resp = do.call(httr::GET, args)
  }
  if (httr::http_error(get_resp) || !file.exists(destfile) || isTRUE(file.info(destfile)$size < 1000)) {
    cli::cli_abort(
      "WEkEO download of tile {.val {name}} failed (HTTP {httr::status_code(get_resp)})."
    )
  }
  .dav_wekeo_unzip_tif(destfile)
  destfile
}
