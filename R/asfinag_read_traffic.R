# Austrian month names (including ä/ae variants) mapped to integer month numbers
.ASFINAG_AT_MONTHS <- c(
  "j\u00e4nner" = 1L, "jaenner" = 1L, "januar" = 1L,
  "februar"     = 2L,
  "m\u00e4rz"   = 3L, "maerz" = 3L,
  "april"       = 4L,
  "mai"         = 5L,
  "juni"        = 6L,
  "juli"        = 7L,
  "august"      = 8L,
  "september"   = 9L,
  "oktober"     = 10L,
  "november"    = 11L,
  "dezember"    = 12L
)

.ASFINAG_MONTH_REGEX <- paste(names(.ASFINAG_AT_MONTHS), collapse = "|")


# Scan the first 20 rows of an Excel file to locate the header row.
# Returns the number of rows to pass to readxl::read_excel(skip = ...).
.asfinag_detect_skip <- function(file_path) {
  raw <- suppressMessages(
    readxl::read_excel(file_path, col_names = FALSE, col_types = "text", n_max = 20)
  )

  for (i in seq_len(nrow(raw))) {
    cells <- trimws(na.omit(as.character(unlist(raw[i, ]))))
    if (length(cells) < 6L) next

    # Day-number header: trailing cells form the integer sequence 1, 2, ..., N (N >= 25)
    trailing_ints <- suppressWarnings(as.integer(tail(cells, 31L)))
    valid_ints    <- trailing_ints[!is.na(trailing_ints)]
    if (length(valid_ints) >= 25L && identical(valid_ints, seq_along(valid_ints))) {
      return(i - 1L)
    }

    # Road-code in first cell, or ASFINAG-specific keyword anywhere in the row
    row_text <- paste(tolower(cells), collapse = " ")
    if (grepl("^[aAbBsSeE][0-9]", cells[1]) ||
        grepl("z\u00e4hlstelle|zaehlstelle|fahrtrichtung|fahrzeugart|bundesstra\u00dfe", row_text)) {
      return(i - 1L)
    }
  }

  cli::cli_warn("Could not auto-detect header row in {.file {basename(file_path)}}; using skip_rows = 5.")
  5L
}


#' Read ASFINAG Traffic Count Data
#'
#' Reads ASFINAG Zählstellen traffic data from a `.zip` archive, a single
#' `.xlsx`/`.xls` file, or a directory of Excel files.  All inputs are combined
#' into one tidy tibble with `source_file`, `year`, `month_name`, and
#' `month` columns appended.
#'
#' When `path` is a `.zip` file and `year` is `NULL`, the year is inferred from
#' a `20XX` pattern in the filename.  The same inference applies to single
#' Excel files and directories (using the directory name).
#'
#' @param path Character. Path to a `.zip` file, a single `.xlsx`/`.xls` file,
#'   or a directory containing Excel files.
#' @param year Integer or `NULL`. Reference year.  If `NULL` (default), parsed
#'   from a `20XX` pattern in `basename(path)`.
#' @param skip_rows Integer or `NULL`. Rows to skip before the header in each
#'   Excel sheet.  `NULL` (default) auto-detects the correct value per file by
#'   scanning the first 20 rows for day-number columns or ASFINAG-specific
#'   keywords; supply an explicit integer to override (e.g. `skip_rows = 5`).
#'
#' @return A tibble combining all parsed sheets with additional columns:
#'   \describe{
#'     \item{`source_file`}{Basename of the originating Excel file.}
#'     \item{`year`}{Integer year, or `NA` if not detectable.}
#'     \item{`month_name`}{Lower-case German month name extracted from the
#'       filename (e.g. `"j\u00e4nner"`), or `NA`.}
#'     \item{`month`}{Integer month number (1–12), or `NA`.}
#'     \item{`year_month`}{Character `"YYYY-MM"`, or `NA` when year or month
#'       could not be determined.}
#'   }
#'
#' @export
asfinag_read_traffic <- function(path, year = NULL, skip_rows = NULL) {
  if (is.null(year)) {
    year_match <- stringr::str_extract(basename(path), "20[0-9]{2}")
    year <- if (!is.na(year_match)) as.integer(year_match) else NA_integer_
  }

  # Parse a single Excel file into a tibble with temporal metadata columns
  .parse_excel <- function(file_path) {
    file_name    <- basename(file_path)
    rows_to_skip <- if (is.null(skip_rows)) .asfinag_detect_skip(file_path) else skip_rows

    # col_names = FALSE so we can merge the multi-row header ourselves
    raw <- suppressMessages(
      readxl::read_excel(file_path, skip = rows_to_skip, col_names = FALSE, col_types = "text")
    )

    # Count consecutive sub-header rows after row 1 (first cell NA = still header info)
    n_sub <- 0L
    for (r in seq(2L, min(nrow(raw), 5L))) {
      if (is.na(raw[[1L]][r])) n_sub <- n_sub + 1L else break
    }

    # Collapse non-empty values across header + sub-header rows into one label per column
    hdr_block  <- raw[seq_len(1L + n_sub), , drop = FALSE]
    col_labels <- vapply(seq_len(ncol(raw)), function(j) {
      parts <- trimws(na.omit(as.character(unlist(hdr_block[, j]))))
      parts <- parts[nchar(parts) > 0L]
      if (length(parts) == 0L) paste0("col_", j) else paste(parts, collapse = "_")
    }, character(1L))

    df         <- raw[seq(2L + n_sub, nrow(raw)), ]
    names(df)  <- col_labels
    df         <- janitor::clean_names(df)

    # German month name first; fall back to YYMM numeric prefix (e.g. "1201" → month 01)
    month_name <- stringr::str_extract(tolower(file_name), .ASFINAG_MONTH_REGEX)
    month_int  <- .ASFINAG_AT_MONTHS[month_name]
    if (is.na(month_int)) {
      mm <- stringr::str_match(file_name, "^[0-9]{2}(0[1-9]|1[0-2])")
      if (!is.na(mm[1L, 1L])) month_int <- as.integer(mm[1L, 2L])
    }

    df$source_file <- file_name
    df$year        <- year
    df$month_name  <- month_name
    df$month       <- as.integer(month_int)
    df$year_month  <- if (!is.na(year) && !is.na(as.integer(month_int))) {
      sprintf("%d-%02d", year, as.integer(month_int))
    } else {
      NA_character_
    }
    df
  }

  if (stringr::str_ends(tolower(path), "\\.zip$")) {

    temp_dir <- file.path(tempdir(), paste0("asfinag_", as.integer(Sys.time())))
    dir.create(temp_dir, showWarnings = FALSE)
    on.exit(unlink(temp_dir, recursive = TRUE), add = TRUE)

    utils::unzip(path, exdir = temp_dir)
    excel_files <- list.files(temp_dir, pattern = "\\.xlsx?$",
                              full.names = TRUE, recursive = TRUE)
    if (length(excel_files) == 0L) stop("No Excel files found in the ZIP archive.")

  } else if (stringr::str_ends(tolower(path), "\\.xlsx?$")) {

    excel_files <- path

  } else if (dir.exists(path)) {

    excel_files <- list.files(path, pattern = "\\.xlsx?$", full.names = TRUE)
    if (length(excel_files) == 0L) stop("No Excel files found in directory.")

  } else {
    stop("'path' must be a .zip file, an Excel file, or a directory.")
  }

  purrr::map_dfr(excel_files, .parse_excel)
}


#' Check ASFINAG Counting-Station Consistency Across Time Periods
#'
#' Identifies which Zählstellen appear in every month/year combination present
#' in the data returned by [asfinag_read_traffic()].
#'
#' @param df Tibble returned by [asfinag_read_traffic()] (must contain `year`
#'   and `month_name` columns).
#' @param id_col Character. Column that identifies a counting station.  After
#'   [janitor::clean_names()], this is typically `"zaehlstelle"` or
#'   `"zaehlstellen_nr"` (default: `"zaehlstelle"`).
#'
#' @return A named list:
#'   \describe{
#'     \item{`total_periods`}{Number of distinct year–month combinations in
#'       `df`.}
#'     \item{`summary`}{Tibble with one row per station: `periods_present` and
#'       a logical `is_consistent` flag.}
#'     \item{`consistent_ids`}{Character vector of station IDs present in every
#'       period.}
#'   }
#'
#' @export
asfinag_station_consistency <- function(df, id_col = "zaehlstelle") {
  if (!id_col %in% names(df)) {
    stop(sprintf(
      "Column '%s' not found. Available columns: %s",
      id_col, paste(names(df), collapse = ", ")
    ))
  }

  df$time_period <- paste(df$year, df$month_name, sep = "_")

  total_periods <- dplyr::n_distinct(df$time_period)

  summary_tbl <- df |>
    dplyr::group_by(.data[[id_col]]) |>
    dplyr::summarise(
      periods_present = dplyr::n_distinct(.data$time_period),
      .groups = "drop"
    ) |>
    dplyr::mutate(is_consistent = periods_present == total_periods) |>
    dplyr::arrange(dplyr::desc(.data$periods_present), .data[[id_col]])

  consistent_ids <- summary_tbl[[id_col]][summary_tbl$is_consistent]

  list(
    total_periods  = total_periods,
    summary        = summary_tbl,
    consistent_ids = consistent_ids
  )
}
