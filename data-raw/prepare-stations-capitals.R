library(tidyverse)
library(here)
library(glue)
library(sf)
library(davR)
library(jsonlite)

# get stations  ------------------------------------------------------
stations = geosphere_get_stations()

stations_ids_to_filter = c(
  5925,
  105,
  30,
  56,
  131,
  48,
  7704,
  11803,
  15,
  93
  )


geodata_austria_capital_stations = stations %>%
  filter(
    id %in% stations_ids_to_filter
  )

usethis::use_data(geodata_austria_capital_stations, overwrite = TRUE)
