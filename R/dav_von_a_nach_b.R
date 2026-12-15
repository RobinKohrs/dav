#' Route via VOR AnachB (Von A nach B)
#'
#' Queries the unofficial HAFAS/VAO JSON API behind
#' [anachb.vor.at](https://anachb.vor.at). Public transport, car, and bike
#' each require a separate request; pass `mode = "all"` (or a vector) to
#' query several modes.
#'
#' `starting_point` / `ending_point` may be a length-2 `c(lat, lon)` vector
#' **or** an `sf` object. Polygons (e.g. [geodata_vienna_bezirke]) are
#' replaced by centroids. Length-1 sides are recycled, so 23 district
#' polygons to one destination is a single call.
#'
#' This is not a public SDK. Auth IDs and client strings are taken from
#' the web frontend and can change without notice.
#'
#' @param starting_point Numeric `c(lat, lon)`, a named `lat`/`lon` (or
#'   `y`/`x`) vector, or `sf`/`sfc`/`sfg`. Attribute columns on `sf`
#'   inputs (e.g. `bezirk`, `name`) are copied onto `geodata`.
#' @param ending_point Same format as `starting_point`. Recycled to the
#'   length of `starting_point` when it has one feature / one coordinate
#'   pair, and vice versa.
#' @param mode Character. One or more of `"oeffi"` (public transport),
#'   `"car"`, `"bike"`. `"all"` is short for all three. Aliases:
#'   `"public"`, `"transit"`, `"auto"`, `"fahrrad"`.
#' @param starting_time Date-time of the search. `POSIXct`, `Date` (clock
#'   time defaults to 09:00), or a character string parsed in `tz`.
#'   Defaults to `Sys.time()`. With `search = "departure"` this is the
#'   start time. For comparable times across many pairs, pass a **fixed**
#'   date and time.
#' @param search `"departure"` (default) searches trips leaving at
#'   `starting_time`; `"arrival"` searches trips arriving by
#'   `starting_time`.
#' @param n Integer. Maximum number of alternative trips to keep in
#'   `$trips` **per pair and mode**. `NULL` keeps every connection.
#'   `$geodata` / `$mins` always use the first trip.
#' @param tz Timezone for `starting_time` and returned timestamps.
#'   Defaults to `"Europe/Vienna"`.
#' @param polyline Logical. If `TRUE` (default), request and decode the
#'   HAFAS polyline into `LINESTRING` geometry. If decoding fails, a
#'   straight line between origin and destination is used.
#' @param passlist Logical. Forwarded to the API (`getPasslist`).
#' @param timeout Request timeout in seconds.
#' @param sleep Seconds to pause between API requests (throttling).
#' @param verbose If `TRUE`, print progress via **cli**.
#' @param return_raw If `TRUE`, include parsed JSON as `$raw` (a list,
#'   one element per origin–destination pair).
#'
#' @return A named list, one element per requested `mode`. Each element
#'   is a list with:
#' \describe{
#'   \item{`mins`}{Numeric vector of first-trip durations in minutes
#'     (`NA` if no route). Parallel to `geodata` rows.}
#'   \item{`geodata`}{`sf` `LINESTRING`s (EPSG:4326), one row per
#'     origin–destination pair, with duration, distance, summary, and
#'     any attribute columns from the `sf` inputs.}
#'   \item{`trips`}{Tibble of parsed connections (possibly several per
#'     pair when `n` is `NULL` or greater than 1).}
#' }
#'
#' @export
#' @importFrom httr POST add_headers user_agent timeout content status_code http_error
#' @importFrom jsonlite toJSON fromJSON
#' @importFrom tibble tibble as_tibble
#' @importFrom cli cli_abort cli_alert_info cli_alert_warning cli_alert_success
#'
#' @examples
#' \dontrun{
#' # One pair
#' res = dav_von_a_nach_b(
#'   starting_point = c(48.2083, 16.3732),
#'   ending_point   = c(48.1847, 16.3129),
#'   mode = "car",
#'   starting_time = as.POSIXct("2026-08-21 09:00:00", tz = "Europe/Vienna")
#' )
#' res$car$mins
#' res$car$geodata
#'
#' # 23 Vienna districts -> Seestadt
#' res = dav_von_a_nach_b(
#'   starting_point = geodata_vienna_bezirke,
#'   ending_point   = c(48.2256, 16.5081),
#'   mode = "car",
#'   starting_time = as.POSIXct("2026-08-21 09:00:00", tz = "Europe/Vienna")
#' )
#' plot(res$car$geodata["duration_min"])
#' }
dav_von_a_nach_b = function(
  starting_point,
  ending_point,
  mode = "oeffi",
  starting_time = Sys.time(),
  search = c("departure", "arrival"),
  n = 1L,
  tz = "Europe/Vienna",
  polyline = TRUE,
  passlist = FALSE,
  timeout = 30,
  sleep = 0.5,
  verbose = FALSE,
  return_raw = FALSE
) {
  search = match.arg(search)
  modes = .anachb_normalize_mode(mode)
  pairs = .anachb_od_pairs(starting_point, ending_point)
  when = .anachb_parse_when(starting_time, tz = tz)

  if (!is.null(n)) {
    if (!is.numeric(n) || length(n) != 1L || is.na(n) || n < 1) {
      cli::cli_abort("{.arg n} must be a positive integer or NULL.")
    }
    n = as.integer(n)
  }

  out_date = format(when, "%Y%m%d")
  out_time = format(when, "%H%M%S")
  out_frwd = identical(search, "departure")
  n_pairs = length(pairs$start_lon)
  request_i = 0L
  n_requests = n_pairs * length(modes)

  result = list()
  for (m in modes) {
    trip_rows = list()
    line_geoms = vector("list", n_pairs)
    duration_min = rep(NA_real_, n_pairs)
    duration_s = rep(NA_integer_, n_pairs)
    distance_m = rep(NA_real_, n_pairs)
    transfers = rep(NA_integer_, n_pairs)
    co2 = rep(NA_real_, n_pairs)
    fare = rep(NA_real_, n_pairs)
    currency = rep(NA_character_, n_pairs)
    summary = rep(NA_character_, n_pairs)
    departure = rep(as.POSIXct(NA, tz = tz), n_pairs)
    arrival = rep(as.POSIXct(NA, tz = tz), n_pairs)
    raw_list = vector("list", n_pairs)

    for (i in seq_len(n_pairs)) {
      request_i = request_i + 1L
      if (request_i > 1L && is.finite(sleep) && sleep > 0) {
        Sys.sleep(sleep)
      }

      start = c(lat = pairs$start_lat[[i]], lon = pairs$start_lon[[i]])
      end = c(lat = pairs$end_lat[[i]], lon = pairs$end_lon[[i]])
      label = pairs$label[[i]]
      if (verbose) {
        cli::cli_alert_info(
          "{request_i}/{n_requests} {m}: {label}"
        )
      }

      payload = .anachb_trip_payload(
        start = start,
        end = end,
        mode = m,
        out_date = out_date,
        out_time = out_time,
        out_frwd = out_frwd,
        polyline = polyline,
        passlist = passlist
      )

      parsed = tryCatch(
        .anachb_post(payload, timeout = timeout),
        error = function(e) {
          cli::cli_alert_warning("Request failed for {label}: {e$message}")
          NULL
        }
      )
      if (isTRUE(return_raw)) {
        raw_list[[i]] = parsed
      }

      trip_tbl = if (is.null(parsed)) {
        .anachb_empty_trips()
      } else {
        .anachb_parse_trips(parsed, mode = m, tz = tz, n = n)
      }
      if (nrow(trip_tbl) > 0L) {
        trip_tbl$pair_id = i
        trip_rows[[i]] = trip_tbl
        first = trip_tbl[1L, ]
        duration_min[[i]] = first$duration_min
        duration_s[[i]] = first$duration_s
        distance_m[[i]] = first$distance_m
        if (is.na(distance_m[[i]]) && length(first$legs) >= 1L) {
          leg_dist = sum(first$legs[[1L]]$distance_m, na.rm = TRUE)
          if (is.finite(leg_dist) && leg_dist > 0) {
            distance_m[[i]] = leg_dist
          }
        }
        transfers[[i]] = first$transfers
        co2[[i]] = first$co2
        fare[[i]] = first$fare
        currency[[i]] = first$currency
        summary[[i]] = first$summary
        departure[[i]] = first$departure
        arrival[[i]] = first$arrival
      }

      line_coords = NULL
      if (isTRUE(polyline) && !is.null(parsed)) {
        line_coords = .anachb_decode_trip_polyline(parsed, trip = 1L)
      }
      if (is.null(line_coords) || nrow(line_coords) < 2L) {
        line_coords = cbind(
          lon = c(start[["lon"]], end[["lon"]]),
          lat = c(start[["lat"]], end[["lat"]])
        )
      }
      line_geoms[[i]] = sf::st_linestring(line_coords)
    }

    trips = if (length(trip_rows)) {
      dplyr::bind_rows(trip_rows)
    } else {
      dplyr::mutate(.anachb_empty_trips(), pair_id = integer())
    }

    attrs = pairs$attrs
    if (is.null(attrs) || ncol(attrs) == 0L) {
      attrs = data.frame(row.names = seq_len(n_pairs))
    }
    geodata = cbind(
      attrs,
      data.frame(
        mode = m,
        duration_min = duration_min,
        duration_s = duration_s,
        distance_m = distance_m,
        distance_km = distance_m / 1000,
        transfers = transfers,
        co2 = co2,
        fare = fare,
        currency = currency,
        summary = summary,
        departure = departure,
        arrival = arrival,
        starting_time = when,
        stringsAsFactors = FALSE
      )
    )
    geodata = sf::st_sf(
      geodata,
      geometry = sf::st_sfc(line_geoms, crs = 4326)
    )

    mode_res = list(
      mins = duration_min,
      geodata = geodata,
      trips = trips
    )
    if (isTRUE(return_raw)) {
      mode_res$raw = raw_list
    }
    result[[m]] = mode_res
  }

  class(result) = c("dav_anachb", "list")
  result
}

#' @export
print.dav_anachb = function(x, ...) {
  modes = names(x)
  n_pair = if (length(x)) nrow(x[[1L]]$geodata) else 0L
  cat("AnachB routes:", n_pair, "pair(s), mode(s):", paste(modes, collapse = ", "), "\n")
  for (m in modes) {
    mins = x[[m]]$mins
    ok = sum(!is.na(mins))
    if (ok == 0L) {
      cat("  ", m, ": 0/", n_pair, " routes\n", sep = "")
    } else {
      cat(
        "  ", m, ": ", ok, "/", n_pair, " routes, ",
        round(min(mins, na.rm = TRUE), 1), "–",
        round(max(mins, na.rm = TRUE), 1), " min\n",
        sep = ""
      )
    }
  }
  invisible(x)
}

# ---- internals ----------------------------------------------------------

.anachb_endpoint = "https://anachb.vor.at/hamm/gate"
.anachb_aid = "wf7mcf9bv3nv8g5f"
.anachb_ua = "Mozilla/5.0"

.anachb_normalize_mode = function(mode) {
  if (!is.character(mode) || length(mode) < 1L) {
    cli::cli_abort("{.arg mode} must be a non-empty character vector.")
  }
  aliases = c(
    oeffi = "oeffi",
    oepnv = "oeffi",
    public = "oeffi",
    transit = "oeffi",
    ov = "oeffi",
    car = "car",
    auto = "car",
    bike = "bike",
    fahrrad = "bike",
    bicycle = "bike",
    all = "all"
  )
  mapped = unname(aliases[tolower(mode)])
  unknown = mode[is.na(mapped)]
  if (length(unknown)) {
    cli::cli_abort(c(
      "Unknown {.arg mode}: {.val {unknown}}.",
      "i" = "Use {.val oeffi}, {.val car}, {.val bike}, or {.val all}."
    ))
  }
  if ("all" %in% mapped) {
    return(c("oeffi", "car", "bike"))
  }
  unique(mapped)
}

.anachb_parse_point = function(x, arg) {
  if (inherits(x, c("sf", "sfc", "sfg"))) {
    geom = sf::st_geometry(x)
    geom = sf::st_transform(geom, 4326)
    coords = sf::st_coordinates(geom)
    if (nrow(coords) < 1L) {
      cli::cli_abort("{.arg {arg}} has no coordinates.")
    }
    return(c(lat = unname(coords[1L, "Y"]), lon = unname(coords[1L, "X"])))
  }

  x = unlist(x, use.names = TRUE)
  if (length(x) != 2L || !is.numeric(x) || anyNA(x)) {
    cli::cli_abort("{.arg {arg}} must be a numeric length-2 vector {.code c(lat, lon)}.")
  }

  nms = tolower(names(x))
  if (!is.null(nms) && all(c("lat", "lon") %in% nms)) {
    lat = unname(x[match("lat", nms)])
    lon = unname(x[match("lon", nms)])
  } else if (!is.null(nms) && all(c("y", "x") %in% nms)) {
    lat = unname(x[match("y", nms)])
    lon = unname(x[match("x", nms)])
  } else {
    lat = unname(x[[1L]])
    lon = unname(x[[2L]])
  }

  if (lat < -90 || lat > 90 || lon < -180 || lon > 180) {
    cli::cli_abort(c(
      "{.arg {arg}} is outside valid WGS84 range.",
      "i" = "Expected {.code c(lat, lon)}; got lat = {lat}, lon = {lon}."
    ))
  }

  c(lat = as.numeric(lat), lon = as.numeric(lon))
}

.anachb_as_sf_points = function(x, arg) {
  if (inherits(x, c("sf", "sfc", "sfg"))) {
    if (inherits(x, "sfg")) {
      x = sf::st_sf(geometry = sf::st_sfc(x, crs = sf::st_crs(x)))
    } else if (inherits(x, "sfc")) {
      x = sf::st_sf(geometry = x)
    }
    if (is.na(sf::st_crs(x))) {
      sf::st_crs(x) = 4326
    }
    geom = sf::st_zm(sf::st_geometry(x), drop = TRUE, what = "ZM")
    types = unique(as.character(sf::st_geometry_type(geom, by_geometry = TRUE)))
    if (!all(types %in% "POINT")) {
      geom = suppressWarnings(
        sf::st_centroid(sf::st_transform(geom, 31287))
      )
    }
    geom = sf::st_transform(geom, 4326)
    if (any(sf::st_geometry_type(geom, by_geometry = TRUE) != "POINT")) {
      geom = sf::st_cast(geom, "POINT")
    }
    sf::st_geometry(x) = geom
    coords = sf::st_coordinates(x)
    if (nrow(coords) != nrow(x)) {
      cli::cli_abort("{.arg {arg}} could not be reduced to one point per row.")
    }
    x$`.anachb_lon` = coords[, "X"]
    x$`.anachb_lat` = coords[, "Y"]
    return(x)
  }

  pt = .anachb_parse_point(x, arg)
  sf::st_sf(
    `.anachb_lon` = pt[["lon"]],
    `.anachb_lat` = pt[["lat"]],
    geometry = sf::st_sfc(sf::st_point(c(pt[["lon"]], pt[["lat"]])), crs = 4326)
  )
}

.anachb_od_pairs = function(starting_point, ending_point) {
  start_sf = .anachb_as_sf_points(starting_point, "starting_point")
  end_sf = .anachb_as_sf_points(ending_point, "ending_point")
  n_start = nrow(start_sf)
  n_end = nrow(end_sf)

  if (n_start == 1L && n_end > 1L) {
    start_sf = start_sf[rep(1L, n_end), ]
  } else if (n_end == 1L && n_start > 1L) {
    end_sf = end_sf[rep(1L, n_start), ]
  } else if (n_start != n_end) {
    cli::cli_abort(c(
      "{.arg starting_point} and {.arg ending_point} have different lengths ({n_start} vs {n_end}).",
      "i" = "One side must have a single point/feature so it can be recycled."
    ))
  }

  start_attr = sf::st_drop_geometry(start_sf)
  end_attr = sf::st_drop_geometry(end_sf)
  start_attr$`.anachb_lon` = NULL
  start_attr$`.anachb_lat` = NULL
  end_attr$`.anachb_lon` = NULL
  end_attr$`.anachb_lat` = NULL

  clash = intersect(names(start_attr), names(end_attr))
  if (length(clash) && ncol(end_attr) > 0L) {
    names(end_attr)[names(end_attr) %in% clash] = paste0(
      "end_", names(end_attr)[names(end_attr) %in% clash]
    )
  }

  attrs = start_attr
  if (n_end > 1L && ncol(end_attr) > 0L) {
    attrs = cbind(attrs, end_attr)
  }

  label = if ("name" %in% names(start_sf)) {
    as.character(start_sf$name)
  } else {
    paste0(
      round(start_sf$`.anachb_lat`, 5), ",", round(start_sf$`.anachb_lon`, 5),
      " -> ",
      round(end_sf$`.anachb_lat`, 5), ",", round(end_sf$`.anachb_lon`, 5)
    )
  }

  list(
    attrs = attrs,
    start_lon = as.numeric(start_sf$`.anachb_lon`),
    start_lat = as.numeric(start_sf$`.anachb_lat`),
    end_lon = as.numeric(end_sf$`.anachb_lon`),
    end_lat = as.numeric(end_sf$`.anachb_lat`),
    label = label
  )
}

.anachb_decode_polyline_yx = function(encoded) {
  if (is.null(encoded) || !nzchar(encoded)) {
    return(cbind(lon = numeric(), lat = numeric()))
  }

  bytes = as.integer(charToRaw(encoded))
  n_bytes = length(bytes)
  i = 1L
  lat_e5 = 0L
  lon_e5 = 0L
  cap = 256L
  out_lat = integer(cap)
  out_lon = integer(cap)
  n = 0L

  while (i <= n_bytes) {
    shift = 0L
    result = 0L
    b = 32L
    while (b >= 32L) {
      if (i > n_bytes) {
        break
      }
      b = bytes[[i]] - 63L
      i = i + 1L
      result = bitwOr(result, bitwShiftL(bitwAnd(b, 31L), shift))
      shift = shift + 5L
    }
    dlat = if (bitwAnd(result, 1L) != 0L) {
      -bitwShiftR(result + 1L, 1L)
    } else {
      bitwShiftR(result, 1L)
    }
    lat_e5 = lat_e5 + as.integer(dlat)

    shift = 0L
    result = 0L
    b = 32L
    while (b >= 32L) {
      if (i > n_bytes) {
        break
      }
      b = bytes[[i]] - 63L
      i = i + 1L
      result = bitwOr(result, bitwShiftL(bitwAnd(b, 31L), shift))
      shift = shift + 5L
    }
    dlon = if (bitwAnd(result, 1L) != 0L) {
      -bitwShiftR(result + 1L, 1L)
    } else {
      bitwShiftR(result, 1L)
    }
    lon_e5 = lon_e5 + as.integer(dlon)

    n = n + 1L
    if (n > cap) {
      cap = cap * 2L
      length(out_lat) = cap
      length(out_lon) = cap
    }
    out_lat[[n]] = lat_e5
    out_lon[[n]] = lon_e5
  }

  cbind(lon = out_lon[seq_len(n)] / 1e5, lat = out_lat[seq_len(n)] / 1e5)
}

.anachb_polyxl = function(node) {
  if (is.null(node)) {
    return(integer())
  }
  found = integer()
  if (is.list(node)) {
    nms = names(node)
    if (!is.null(nms) && "polyXL" %in% nms) {
      found = c(found, as.integer(unlist(node$polyXL, use.names = FALSE)))
    }
    if (!is.null(nms) && "polyG" %in% nms) {
      found = c(found, .anachb_polyxl(node$polyG))
    }
    kids = c("gis", "jny", "secL")
    for (k in kids) {
      if (!is.null(node[[k]])) {
        found = c(found, .anachb_polyxl(node[[k]]))
      }
    }
    if (is.null(nms)) {
      for (elt in node) {
        found = c(found, .anachb_polyxl(elt))
      }
    }
  }
  found[!is.na(found)]
}

.anachb_decode_trip_polyline = function(parsed, trip = 1L) {
  res = parsed$svcResL[[1L]]$res
  if (is.null(res)) {
    return(NULL)
  }
  polyL = res$common$polyL
  cons = res$outConL
  if (is.null(polyL) || !length(polyL) || is.null(cons) || length(cons) < trip) {
    return(NULL)
  }
  idxs = .anachb_polyxl(cons[[trip]])
  idxs = idxs[!duplicated(idxs)]
  if (!length(idxs)) {
    return(NULL)
  }

  chunks = list()
  for (idx in idxs) {
    poly = .anachb_idx(polyL, idx)
    enc = poly$crdEncYX
    if (is.null(enc) || !nzchar(enc)) {
      next
    }
    xy = .anachb_decode_polyline_yx(enc)
    if (nrow(xy) >= 1L) {
      chunks[[length(chunks) + 1L]] = xy
    }
  }
  if (!length(chunks)) {
    return(NULL)
  }
  do.call(rbind, chunks)
}

.anachb_parse_when = function(starting_time, tz) {
  if (inherits(starting_time, "POSIXt")) {
    return(as.POSIXct(starting_time, tz = tz))
  }
  if (inherits(starting_time, "Date")) {
    return(as.POSIXct(paste(format(starting_time, "%Y-%m-%d"), "09:00:00"), tz = tz))
  }
  if (is.character(starting_time) && length(starting_time) == 1L && nzchar(starting_time)) {
    parsed = as.POSIXct(starting_time, tz = tz)
    if (is.na(parsed)) {
      cli::cli_abort("Could not parse {.arg starting_time}: {.val {starting_time}}.")
    }
    return(parsed)
  }
  cli::cli_abort("{.arg starting_time} must be POSIXct, Date, or a datetime string.")
}

.anachb_lid = function(lon, lat) {
  sprintf("A=16@X=%d@Y=%d@", as.integer(round(lon * 1e6)), as.integer(round(lat * 1e6)))
}

.anachb_filters = function(mode) {
  switch(
    mode,
    oeffi = list(list(type = "PROD", mode = "INC", value = 1023L)),
    car = list(
      list(type = "GROUP", mode = "INC", value = "CAR"),
      list(type = "META", mode = "INC", meta = "car_speed_normal")
    ),
    bike = list(
      list(type = "GROUP", mode = "INC", value = "BIKE"),
      list(type = "META", mode = "INC", meta = "bike_speed_normal")
    ),
    cli::cli_abort("Internal error: unknown mode {.val {mode}}.")
  )
}

.anachb_trip_payload = function(start, end, mode, out_date, out_time, out_frwd, polyline, passlist) {
  list(
    id = "1|custom_search|1",
    ver = "1.59",
    lang = "deu",
    auth = list(type = "AID", aid = .anachb_aid),
    client = list(
      id = "VAO",
      type = "WEB",
      name = "webapp",
      l = "vs_anachb",
      v = 10014L
    ),
    formatted = TRUE,
    ext = "VAO.22",
    svcReqL = list(list(
      meth = "TripSearch",
      req = list(
        outDate = out_date,
        outTime = out_time,
        outFrwd = isTRUE(out_frwd),
        getPolyline = isTRUE(polyline),
        getPasslist = isTRUE(passlist),
        depLocL = list(list(lid = .anachb_lid(start[["lon"]], start[["lat"]]))),
        arrLocL = list(list(lid = .anachb_lid(end[["lon"]], end[["lat"]]))),
        jnyFltrL = .anachb_filters(mode)
      )
    ))
  )
}

.anachb_post = function(payload, timeout) {
  body = jsonlite::toJSON(payload, auto_unbox = TRUE, null = "null")
  resp = tryCatch(
    httr::POST(
      .anachb_endpoint,
      httr::user_agent(.anachb_ua),
      httr::add_headers(`Content-Type` = "application/json"),
      httr::timeout(timeout),
      body = body,
      encode = "raw"
    ),
    error = function(e) {
      cli::cli_abort(c(
        "AnachB request failed.",
        "x" = e$message
      ))
    }
  )

  if (httr::http_error(resp)) {
    cli::cli_abort(c(
      "AnachB HTTP {httr::status_code(resp)}.",
      "i" = "The unofficial API may have changed; check anachb.vor.at."
    ))
  }

  txt = httr::content(resp, as = "text", encoding = "UTF-8")
  jsonlite::fromJSON(txt, simplifyVector = FALSE)
}

.anachb_idx = function(lst, idx) {
  if (is.null(lst) || is.null(idx) || length(idx) < 1L || is.na(idx)) {
    return(NULL)
  }
  i = as.integer(idx) + 1L
  if (i < 1L || i > length(lst)) {
    return(NULL)
  }
  lst[[i]]
}

.anachb_dur_to_seconds = function(x) {
  if (is.null(x) || length(x) == 0L || is.na(x) || !nzchar(as.character(x))) {
    return(NA_integer_)
  }
  digits = gsub("[^0-9]", "", as.character(x)[[1L]])
  n = nchar(digits)
  if (n == 6L) {
    hh = as.integer(substr(digits, 1L, 2L))
    mm = as.integer(substr(digits, 3L, 4L))
    ss = as.integer(substr(digits, 5L, 6L))
    return(hh * 3600L + mm * 60L + ss)
  }
  if (n == 8L) {
    dd = as.integer(substr(digits, 1L, 2L))
    hh = as.integer(substr(digits, 3L, 4L))
    mm = as.integer(substr(digits, 5L, 6L))
    ss = as.integer(substr(digits, 7L, 8L))
    return(dd * 86400L + hh * 3600L + mm * 60L + ss)
  }
  NA_integer_
}

.anachb_parse_clock = function(date_yyyymmdd, timestr, tz) {
  if (is.null(date_yyyymmdd) || is.null(timestr) || is.na(date_yyyymmdd) || is.na(timestr)) {
    return(as.POSIXct(NA))
  }
  timestr = gsub("[^0-9]", "", as.character(timestr)[[1L]])
  if (nchar(timestr) < 6L) {
    return(as.POSIXct(NA))
  }
  as.POSIXct(
    paste(date_yyyymmdd, substr(timestr, 1L, 6L)),
    format = "%Y%m%d %H%M%S",
    tz = tz
  )
}

.anachb_loc_name = function(locL, loc_x) {
  loc = .anachb_idx(locL, loc_x)
  if (is.null(loc)) {
    return(NA_character_)
  }
  nm = loc$name
  if (is.null(nm) || !nzchar(nm)) {
    return(NA_character_)
  }
  as.character(nm)
}

.anachb_prod_name = function(prodL, prod_x) {
  prod = .anachb_idx(prodL, prod_x)
  if (is.null(prod)) {
    return(NA_character_)
  }
  nm = prod$name
  if (is.null(nm) || !nzchar(nm)) {
    ctx = prod$prodCtx
    if (is.list(ctx) && !is.null(ctx$name)) {
      nm = ctx$name
    }
  }
  if (is.null(nm) || !nzchar(nm)) {
    return(NA_character_)
  }
  as.character(nm)
}

.anachb_empty_trips = function() {
  tibble::tibble(
    mode = character(),
    trip = integer(),
    departure = as.POSIXct(character()),
    arrival = as.POSIXct(character()),
    duration_min = numeric(),
    duration_s = integer(),
    transfers = integer(),
    distance_m = numeric(),
    co2 = numeric(),
    fare = numeric(),
    currency = character(),
    summary = character(),
    legs = list()
  )
}

.anachb_parse_legs = function(con, locL, prodL, tz) {
  secs = con$secL
  if (is.null(secs) || !length(secs)) {
    return(tibble::tibble(
      leg = integer(),
      type = character(),
      line = character(),
      direction = character(),
      from = character(),
      to = character(),
      departure = as.POSIXct(character()),
      arrival = as.POSIXct(character()),
      duration_min = numeric(),
      distance_m = numeric()
    ))
  }

  date_str = con$date
  purrr::imap_dfr(secs, function(sec, i) {
    type = sec$type %||% NA_character_
    jny = sec$jny
    gis = sec$gis
    prod_x = if (!is.null(jny$prodX)) jny$prodX else gis$prodX
    line = .anachb_prod_name(prodL, prod_x)
    if (is.na(line)) {
      line = switch(
        as.character(type),
        WALK = "Fußweg",
        TRSF = "Umstieg",
        KISS = "Auto",
        BIKE = "Fahrrad",
        NA_character_
      )
    }
    dur_src = jny$durS %||% gis$durS %||% NA_character_
    tibble::tibble(
      leg = as.integer(i),
      type = as.character(type),
      line = line,
      direction = as.character(jny$dirTxt %||% NA_character_),
      from = .anachb_loc_name(locL, sec$dep$locX),
      to = .anachb_loc_name(locL, sec$arr$locX),
      departure = .anachb_parse_clock(date_str, sec$dep$dTimeS, tz),
      arrival = .anachb_parse_clock(date_str, sec$arr$aTimeS, tz),
      duration_min = .anachb_dur_to_seconds(dur_src) / 60,
      distance_m = as.numeric(gis$dist %||% NA_real_)
    )
  })
}

.anachb_trip_summary = function(legs) {
  if (is.null(legs) || nrow(legs) == 0L) {
    return(NA_character_)
  }
  keep = legs$type %in% c("JNY", "KISS", "BIKE")
  lines = legs$line[keep]
  lines = lines[!is.na(lines) & nzchar(lines)]
  if (!length(lines)) {
    lines = legs$line[!is.na(legs$line) & nzchar(legs$line)]
  }
  if (!length(lines)) {
    return(NA_character_)
  }
  paste(unique(lines), collapse = " \u2192 ")
}

.anachb_fare = function(con) {
  price = con$trfRes$totalPrice
  if (is.null(price) || is.null(price$amount)) {
    return(list(fare = NA_real_, currency = NA_character_))
  }
  amount = as.numeric(price$amount)
  currency = as.character(price$currency %||% NA_character_)
  if (!is.na(amount) && !is.na(currency) && toupper(currency) == "EUR" &&
        abs(amount - round(amount)) < 1e-8 && amount >= 10) {
    amount = amount / 100
  }
  list(fare = amount, currency = currency)
}

.anachb_parse_trips = function(parsed, mode, tz, n) {
  svc = parsed$svcResL
  if (is.null(svc) || !length(svc)) {
    cli::cli_alert_warning("AnachB returned no {.field svcResL}.")
    return(.anachb_empty_trips())
  }
  block = svc[[1L]]
  err = block$err %||% parsed$err
  if (!is.null(err) && !identical(err, "OK")) {
    txt = block$errTxt %||% block$errTxtOut %||% parsed$err
    cli::cli_alert_warning("AnachB {mode} error {.val {err}}{if (!is.null(txt) && !identical(txt, err)) paste0(': ', txt) else ''}.")
    return(.anachb_empty_trips())
  }

  res = block$res
  cons = res$outConL
  if (is.null(cons) || !length(cons)) {
    return(.anachb_empty_trips())
  }
  if (!is.null(n)) {
    cons = cons[seq_len(min(n, length(cons)))]
  }

  locL = res$common$locL
  prodL = res$common$prodL

  purrr::imap_dfr(cons, function(con, i) {
    dur_s = .anachb_dur_to_seconds(con$durS %||% con$dur)
    dep = .anachb_parse_clock(con$date, con$dep$dTimeS, tz)
    arr = .anachb_parse_clock(con$date, con$arr$aTimeS, tz)
    if (!is.na(dep) && !is.na(arr) && arr < dep) {
      arr = arr + 86400
    }
    legs = .anachb_parse_legs(con, locL, prodL, tz)
    fare_info = .anachb_fare(con)
    tibble::tibble(
      mode = mode,
      trip = as.integer(i),
      departure = dep,
      arrival = arr,
      duration_min = dur_s / 60,
      duration_s = dur_s,
      transfers = as.integer(con$chg %||% NA_integer_),
      distance_m = as.numeric(con$eco$dist %||% NA_real_),
      co2 = as.numeric(con$eco$co2 %||% NA_real_),
      fare = fare_info$fare,
      currency = fare_info$currency,
      summary = .anachb_trip_summary(legs),
      legs = list(legs)
    )
  })
}
