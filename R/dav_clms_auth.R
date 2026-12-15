.dav_clms_env = new.env(parent = emptyenv())

.dav_clms_token_url = "https://identity.dataspace.copernicus.eu/auth/realms/CDSE/protocol/openid-connect/token"
.dav_clms_s3_endpoint = "eodata.dataspace.copernicus.eu"

.dav_clms_nz = function(x) {
  is.character(x) && length(x) == 1L && !is.na(x) && nzchar(x)
}

.dav_clms_env_first = function(...) {
  vars = c(...)
  for (nm in vars) {
    val = Sys.getenv(nm, unset = "")
    if (.dav_clms_nz(val)) {
      return(val)
    }
  }
  NULL
}

.dav_clms_renviron_path = function() {
  file.path(Sys.getenv("HOME"), ".Renviron")
}

.dav_clms_store_renviron = function(username, password) {
  path = .dav_clms_renviron_path()
  if (!file.exists(path)) {
    file.create(path)
  }
  lines = readLines(path, warn = FALSE)
  drop = grepl("^(CDSE_USERNAME|CDSE_PASSWORD)=", lines)
  lines = lines[!drop]
  lines = c(
    lines,
    paste0("CDSE_USERNAME='", username, "'"),
    paste0("CDSE_PASSWORD='", password, "'")
  )
  writeLines(lines, path)
  readRenviron(path)
}

.dav_clms_prompt_credentials = function() {
  if (!interactive()) {
    return(list(username = NULL, password = NULL))
  }

  username = if (requireNamespace("rstudioapi", quietly = TRUE) && rstudioapi::isAvailable()) {
    rstudioapi::showPrompt(
      "Copernicus Data Space",
      "CDSE username (email):",
      default = ""
    )
  } else {
    readline("CDSE username (email): ")
  }

  password = if (requireNamespace("rstudioapi", quietly = TRUE) && rstudioapi::isAvailable()) {
    rstudioapi::askForPassword("CDSE password")
  } else {
    readline("CDSE password: ")
  }

  list(username = username, password = password)
}

.dav_clms_token_request = function(body) {
  resp = httr::POST(
    .dav_clms_token_url,
    body = body,
    encode = "form",
    httr::user_agent("davR-cdse-client/1.0"),
    httr::timeout(30)
  )
  payload = httr::content(resp, as = "parsed", type = "application/json")

  if (httr::http_error(resp) || is.null(payload$access_token)) {
    detail = payload$error_description %||% payload$error %||% httr::content(resp, as = "text", encoding = "UTF-8")
    cli::cli_abort(c(
      "CDSE login failed (HTTP {httr::status_code(resp)}).",
      "i" = "Register at {.url https://dataspace.copernicus.eu/} and pass username/password once via {.fn dav_clms_auth}.",
      "x" = "{detail}"
    ))
  }

  .dav_clms_env$access_token = payload$access_token
  .dav_clms_env$refresh_token = payload$refresh_token
  expires_in = as.numeric(payload$expires_in %||% 600)
  .dav_clms_env$expires_at = Sys.time() + expires_in - 30
  payload$access_token
}

.dav_clms_resolve_credentials = function(username = NULL, password = NULL) {
  if (!.dav_clms_nz(username)) {
    username = .dav_clms_env_first("CDSE_USERNAME", "CDSE_API_USERNAME")
  }
  if (!.dav_clms_nz(password)) {
    password = .dav_clms_env_first("CDSE_PASSWORD", "CDSE_API_PASSWORD")
  }
  if (!.dav_clms_nz(username) || !.dav_clms_nz(password)) {
    prompted = .dav_clms_prompt_credentials()
    if (!.dav_clms_nz(username)) username = prompted$username
    if (!.dav_clms_nz(password)) password = prompted$password
  }
  list(username = username, password = password)
}

.dav_clms_s3_ready = function() {
  cached = .dav_clms_env$s3_ready
  if (isTRUE(cached) || identical(cached, FALSE)) {
    return(isTRUE(cached))
  }

  key = Sys.getenv("AWS_ACCESS_KEY_ID", unset = "")
  secret = Sys.getenv("AWS_SECRET_ACCESS_KEY", unset = "")
  if (.dav_clms_nz(key) && .dav_clms_nz(secret)) {
    .dav_clms_env$s3_ready = TRUE
    return(TRUE)
  }

  creds = suppressWarnings(suppressMessages(
    try(cdse_set_credentials(), silent = TRUE)
  ))
  ready = is.list(creds) && .dav_clms_nz(creds$access_key)
  .dav_clms_env$s3_ready = ready
  ready
}

.dav_clms_access_token = function(username = NULL, password = NULL, store = FALSE) {
  token = .dav_clms_env$access_token
  expires_at = .dav_clms_env$expires_at
  if (.dav_clms_nz(token) && inherits(expires_at, "POSIXt") && Sys.time() < expires_at) {
    return(token)
  }

  refresh = .dav_clms_env$refresh_token
  if (.dav_clms_nz(refresh)) {
    refreshed = tryCatch(
      .dav_clms_token_request(list(
        grant_type = "refresh_token",
        refresh_token = refresh,
        client_id = "cdse-public"
      )),
      error = function(e) NULL
    )
    if (.dav_clms_nz(refreshed)) {
      return(refreshed)
    }
  }

  creds = .dav_clms_resolve_credentials(username, password)
  if (!.dav_clms_nz(creds$username) || !.dav_clms_nz(creds$password)) {
    cli::cli_abort(c(
      "No Copernicus Data Space credentials found.",
      "i" = "Call {.code dav_clms_auth(username, password)} once, or set {.envvar CDSE_USERNAME} and {.envvar CDSE_PASSWORD}."
    ))
  }
  if (isTRUE(store)) {
    .dav_clms_store_renviron(creds$username, creds$password)
  }
  .dav_clms_token_request(list(
    grant_type = "password",
    username = creds$username,
    password = creds$password,
    client_id = "cdse-public"
  ))
}

#' Authenticate with the Copernicus Data Space Ecosystem
#'
#' Obtains an OData download token from the CDSE identity service
#' (`client_id = cdse-public`). Credentials are taken from arguments,
#' otherwise from `CDSE_USERNAME` / `CDSE_PASSWORD` (or the
#' CopernicusDataspace aliases `CDSE_API_USERNAME` / `CDSE_API_PASSWORD`).
#' In an interactive session the function prompts if nothing is set.
#'
#' The access token is cached for the current R session and refreshed
#' automatically. Set `store = TRUE` to write username and password to
#' `~/.Renviron` so later sessions pick them up.
#'
#' S3 keys are optional. If `~/.aws/credentials` has a `copernicus` profile,
#' [cdse_set_credentials()] is used as a fallback download route.
#'
#' @param username CDSE account email. Optional if an env var is set.
#' @param password CDSE account password. Optional if an env var is set.
#' @param store If `TRUE`, save username and password in `~/.Renviron`.
#'
#' @return The access token (invisibly).
#' @export
#' @importFrom rlang %||%
#' @importFrom httr POST content http_error status_code user_agent timeout
#'
#' @examples
#' \dontrun{
#' dav_clms_auth("you@example.com", "your-password", store = TRUE)
#' }
dav_clms_auth = function(username = NULL, password = NULL, store = FALSE) {
  token = .dav_clms_access_token(username, password, store = store)
  cli::cli_alert_success("Authenticated with Copernicus Data Space Ecosystem.")
  invisible(token)
}
