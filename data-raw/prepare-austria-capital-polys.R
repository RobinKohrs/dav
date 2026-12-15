library(tidyverse)
library(here)
library(glue)
library(sf)
library(rajudas)
library(jsonlite)

# -------------------------------------------------------------------------
# Read Gemeinden
# -------------------------------------------------------------------------
read_sf("/Users/rk/Library/Mobile Documents/com~apple~CloudDocs/geodata/österreich/landeshauptstädte/at_landeshauptstaedte.gpkg") -> geodata_austria_capitals
usethis::use_data(geodata_austria_capitals, overwrite = TRUE)
