# Auszug aus einer Tabelle des Kraftfahrt-Bundesamts als Excel-Datei, etwa "fz28_2026_11":
# je Blatt der Kopf und einige Zeilen, Zellen wie im Original
# © Kraftfahrt-Bundesamt, Flensburg, Datenlizenz Deutschland - Namensnennung - Version 2.0
# https://www.govdata.de/dl-de/by-2-0
kba_datei <- function(tabelle, name = paste0(tabelle, ".xlsx"), env = parent.frame()) {
  skip_if_not_installed("openxlsx")

  zellen <- utils::read.csv(
    test_path("fixtures", paste0("kba_", tabelle, ".csv")),
    colClasses = "character", na.strings = "", encoding = "UTF-8"
  )
  datei <- file.path(withr::local_tempdir(.local_envir = env), name)
  openxlsx::write.xlsx(split(zellen[-1], zellen$blatt), datei, colNames = FALSE)
  datei
}
