# Palestinian and Israeli fatalities in the West Bank and Israel
# Source: https://www.ochaopt.org/data/casualties
#
# Pulls OCHA Protection of Civilians fatalities (since 2008) for both
# nationalities, restricted to incidents in the West Bank and Israel.
# Gaza is excluded. OCHA also does not include casualties from the Gaza
# hostilities that began on 7 October 2023 in this dashboard.

library(tidyverse)
library(glue)
library(davR)
library(DatawRappr)

# ++++++++++++++++++++++++++++++
# config ----
# ++++++++++++++++++++++++++++++
dw_id <- "lWUH0"  # Datawrapper chart id

# ++++++++++++++++++++++++++++++
# fetch ----
# ++++++++++++++++++++++++++++++
pal_raw <- un_ocha_fatalities(
  "pal_fatalities",
  group_by = "Date",
  filters = list(Area = c("West Bank", "Israel"))
)

isr_raw <- un_ocha_fatalities(
  "isr_fatalities",
  group_by = "Date",
  filters = list(Region = c("West Bank", "Israel"))
)

# ++++++++++++++++++++++++++++++
# yearly table for Datawrapper ----
# ++++++++++++++++++++++++++++++
to_yearly <- function(df, value_name) {
  df %>%
    rename(date = 1, n = 2) %>%
    mutate(Year = lubridate::year(as.Date(date))) %>%
    group_by(Year) %>%
    summarise(!!value_name := sum(as.numeric(n), na.rm = TRUE), .groups = "drop")
}

latest_date <- max(
  as.Date(pal_raw[[1]]),
  as.Date(isr_raw[[1]]),
  na.rm = TRUE
)

df_chart <- full_join(
  to_yearly(pal_raw, "palestinians"),
  to_yearly(isr_raw, "israeli"),
  by = "Year"
) %>%
  mutate(
    palestinians = replace_na(palestinians, 0),
    israeli = replace_na(israeli, 0)
  ) %>%
  arrange(Year)

# ++++++++++++++++++++++++++++++
# Datawrapper ----
# ++++++++++++++++++++++++++++++
if (!nzchar(dw_id)) {
  cli::cli_alert_warning("No Datawrapper chart id set — skipping upload.")
  print(df_chart, n = Inf)
  cli::cli_alert_info("Latest incident date in the pull: {latest_date}")
} else {
  dw_data_to_chart(df_chart, dw_id)
  dw_edit_chart(
    dw_id,
    annotate = glue(
      "Daten zuletzt aktualisiert am: {dw_timestamp(latest_date, format = 'de_date')}"
    )
  )
}
