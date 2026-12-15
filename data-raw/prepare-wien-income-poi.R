## Prepare bundled poles-of-inaccessibility for Vienna Zählbezirke
## Source: computed from Statistik Austria Zählbezirk polygons (EPSG:3857)

library(sf)

geodata_vienna_zaehlbezirke_poi <- sf::st_read(
    here::here("data-raw", "wien_income_poi.geojson"),
    quiet = TRUE
)

usethis::use_data(geodata_vienna_zaehlbezirke_poi, overwrite = TRUE)
