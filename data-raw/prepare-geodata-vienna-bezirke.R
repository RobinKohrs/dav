## Prepare geodata_vienna_bezirke
##
## Filters Statistik Austria Gemeinde boundaries (2026-01-01) to Vienna's
## 23 Gemeindebezirke (GKZ 90101–92301).

library(sf)
library(dplyr)

year <- 2026L
url <- paste0(
  "https://www.statistik.gv.at/gs-open/GEODATA/ows?",
  "service=WFS&version=1.0.0&request=GetFeature&",
  "typeName=GEODATA:STATISTIK_AUSTRIA_GEM_", year, "0101&",
  "outputFormat=SHAPE-ZIP&format_options=CHARSET:UTF-8"
)

temp_zip <- tempfile(fileext = ".zip")
temp_dir <- tempfile()
dir.create(temp_dir)

utils::download.file(url, destfile = temp_zip, mode = "wb")
unzipped <- utils::unzip(temp_zip, exdir = temp_dir)
shp_file <- unzipped[grepl("\\.shp$", unzipped, ignore.case = TRUE)][1]
if (is.na(shp_file)) {
  stop("No shapefile found in ", url)
}

geo <- sf::st_read(shp_file, quiet = TRUE)
cat("Shapefile columns:", paste(names(geo), collapse = ", "), "\n")

nms <- names(geo)
id_col <- intersect(c("gkz", "id", "g_id", "GKZ", "ID", "gkz_neu"), nms)[1]
name_col <- intersect(c("name", "g_name", "NAME", "gemname", "g_name1"), nms)[1]
if (is.na(id_col) || is.na(name_col)) {
  stop(
    "Could not find id/name columns. Available: ",
    paste(nms, collapse = ", ")
  )
}

gkz_all <- gsub("[^0-9]", "", as.character(geo[[id_col]]))
keep <- nchar(gkz_all) >= 5L & gkz_all >= "90101" & gkz_all <= "92301"

geo_vie <- geo[keep, , drop = FALSE]
gkz_vie <- gkz_all[keep]
name_vie <- sub("^Wien-?", "", as.character(geo_vie[[name_col]]))

geodata_vienna_bezirke <- geo_vie |>
  dplyr::mutate(
    gkz = gkz_vie,
    bezirk = as.integer(substr(gkz_vie, 2L, 3L)),
    name = name_vie,
    year = year
  ) |>
  dplyr::select(bezirk, name, gkz, year) |>
  sf::st_transform(4326) |>
  dplyr::arrange(bezirk)

geom_col <- attr(geodata_vienna_bezirke, "sf_column")
if (!identical(geom_col, "geometry")) {
  geodata_vienna_bezirke <- dplyr::rename(
    geodata_vienna_bezirke,
    geometry = dplyr::all_of(geom_col)
  )
  sf::st_geometry(geodata_vienna_bezirke) <- "geometry"
}

if (nrow(geodata_vienna_bezirke) != 23L) {
  stop(
    "Expected 23 Vienna districts, got ",
    nrow(geodata_vienna_bezirke)
  )
}

cat(
  "geodata_vienna_bezirke: ", nrow(geodata_vienna_bezirke), " districts | ",
  paste(geodata_vienna_bezirke$name, collapse = ", "), "\n",
  sep = ""
)

usethis::use_data(geodata_vienna_bezirke, overwrite = TRUE)

unlink(temp_zip)
unlink(temp_dir, recursive = TRUE)
rm(
  year, url, temp_zip, temp_dir, unzipped, shp_file, geo, nms, id_col,
  name_col, gkz_all, keep, geo_vie, gkz_vie, name_vie, geom_col
)
