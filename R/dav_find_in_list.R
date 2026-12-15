#' Recursively find keys or values in a nested list
#'
#' Searches a nested list for elements whose names or values match a pattern.
#' Character patterns are matched with case-insensitive regular expressions;
#' numeric patterns match values within floating-point tolerance.
#'
#' @param lst A list (possibly nested) to search.
#' @param pattern Character or numeric pattern to match against keys and values.
#' @param path Character vector; reserved for future use (search always starts at the root).
#' @return A data frame with columns `path`, `key`, `value`, and `type`. The
#'   `value` column is a list column preserving original R types. Returns an
#'   empty data frame with a message when no matches are found.
#' @export
#' @examples
#' nested <- list(
#'   meta = list(title = "Report", year = 2024),
#'   data = list(region = "Gaza", count = 42)
#' )
#' dav_find_in_list(nested, "gaza")
#' dav_find_in_list(nested, 2024)
dav_find_in_list <- function(lst, pattern, path = character()) {
  matches <- list()
  recurse <- function(x, current_path) {
    if (is.list(x)) {
      if (!is.null(names(x))) {
        for (name in names(x)) {
          new_path <- if (length(current_path) == 0) name else paste(current_path, name, sep = "$")
          if (is.character(pattern) && grepl(pattern, name, ignore.case = TRUE)) {
            matches <<- c(matches, list(list(path = new_path, key = name, value = x[[name]], type = typeof(x[[name]]))))
          }
          value <- x[[name]]
          if (is.character(pattern) && is.character(value) && grepl(pattern, value, ignore.case = TRUE)) {
            matches <<- c(matches, list(list(path = new_path, key = name, value = value, type = typeof(value))))
          } else if (is.numeric(pattern) && is.numeric(value) && abs(value - pattern) < .Machine$double.eps^0.5) {
            matches <<- c(matches, list(list(path = new_path, key = name, value = value, type = typeof(value))))
          }
          if (is.list(value)) {
            recurse(value, new_path)
          }
        }
      } else {
        for (i in seq_along(x)) {
          new_path <- paste0(current_path, "[[", i, "]]")
          value <- x[[i]]
          if (is.character(pattern) && is.character(value) && grepl(pattern, value, ignore.case = TRUE)) {
            matches <<- c(matches, list(list(path = new_path, key = NA, value = value, type = typeof(value))))
          } else if (is.numeric(pattern) && is.numeric(value) && abs(value - pattern) < .Machine$double.eps^0.5) {
            matches <<- c(matches, list(list(path = new_path, key = NA, value = value, type = typeof(value))))
          }
          if (is.list(value)) {
            recurse(value, new_path)
          }
        }
      }
    } else {
      value <- x
      if (is.character(pattern) && is.character(value) && grepl(pattern, value, ignore.case = TRUE)) {
        matches <<- c(matches, list(list(path = current_path, key = NA, value = value, type = typeof(value))))
      } else if (is.numeric(pattern) && is.numeric(value) && abs(value - pattern) < .Machine$double.eps^0.5) {
        matches <<- c(matches, list(list(path = current_path, key = NA, value = value, type = typeof(value))))
      }
    }
  }

  recurse(lst, "")
  if (length(matches) == 0) {
    message("No matches found for pattern: ", pattern)
    return(data.frame())
  }
  df <- do.call(rbind, lapply(matches, function(m) {
    data.frame(path = m$path, key = m$key %||% NA, value = I(list(m$value)), type = m$type, stringsAsFactors = FALSE)
  }))
  return(df)
}
