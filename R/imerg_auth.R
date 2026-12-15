.imerg_env <- new.env(parent = emptyenv())

#' NASA PPS credentials for IMERG
#'
#' PPS uses HTTP Basic Auth. NASA's usual convention is that **username and
#' password are both the email address** you registered at
#' <https://registration.pps.eosdis.nasa.gov/> (enable near-real-time access
#' for Early/Late on jsimpsonhttps, and production/research access for Final
#' on arthurhouhttps).
#'
#' Credentials are read from, in order:
#' 1. Arguments to [imerg_set_credentials()]
#' 2. Environment variables `PPS_USER` and `PPS_PASS`
#' 3. `PPS_EMAIL` (used as both username and password)
#'
#' Never put credentials in source code. A typical `~/.Renviron` is:
#'
#' ```
#' PPS_USER=you@example.com
#' PPS_PASS=you@example.com
#' ```
#'
#' @param user PPS username (usually your registered email).
#' @param password PPS password (usually the same email). If `NULL` and `user`
#'   looks like an email, `user` is reused.
#'
#' @return For [imerg_set_credentials()], the username (invisibly).
#'   For [imerg_has_auth()], `TRUE`/`FALSE`.
#' @export
#' @examples
#' \dontrun{
#' imerg_set_credentials("you@example.com")
#' imerg_has_auth()
#' }
imerg_set_credentials <- function(user, password = NULL) {
  if (missing(user) || !is.character(user) || length(user) != 1L || !nzchar(trimws(user))) {
    cli::cli_abort("{.arg user} must be a non-empty string (usually your PPS email).")
  }
  user <- trimws(user)
  if (is.null(password) || !nzchar(trimws(password))) {
    password <- user
  } else {
    password <- trimws(password)
  }
  .imerg_env$user <- user
  .imerg_env$password <- password
  Sys.setenv(PPS_USER = user, PPS_PASS = password)
  cli::cli_alert_success("PPS credentials set for this R session (not written to disk).")
  invisible(user)
}

#' @rdname imerg_set_credentials
#' @export
imerg_has_auth <- function() {
  cred <- tryCatch(.imerg_credentials(error = FALSE), error = function(e) NULL)
  is.list(cred) && nzchar(cred$user) && nzchar(cred$password)
}

.imerg_credentials <- function(error = TRUE) {
  user <- .imerg_env$user
  password <- .imerg_env$password
  if (is.null(user) || !nzchar(user)) {
    user <- Sys.getenv("PPS_USER", unset = "")
  }
  if (is.null(password) || !nzchar(password)) {
    password <- Sys.getenv("PPS_PASS", unset = "")
  }
  email <- Sys.getenv("PPS_EMAIL", unset = "")
  if (!nzchar(user) && nzchar(email)) {
    user <- email
  }
  if (!nzchar(password) && nzchar(user) && grepl("@", user, fixed = TRUE)) {
    password <- user
  }
  if (!nzchar(user) || !nzchar(password)) {
    if (!error) {
      return(NULL)
    }
    cli::cli_abort(c(
      "NASA PPS credentials are not set.",
      "i" = "Register at {.url https://registration.pps.eosdis.nasa.gov/} (tick near-real-time for Early/Late).",
      "i" = "Then call {.fn imerg_set_credentials} or add {.code PPS_USER} / {.code PPS_PASS} to {.path ~/.Renviron}.",
      "i" = "NASA expects the registered email as both username and password."
    ))
  }
  list(user = user, password = password)
}
