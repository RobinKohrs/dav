# Offene Tabellen von dav_tabelle() hängen an einer Option, damit devtools::load_all() sie nicht vergisst
.onLoad <- function(libname, pkgname) {
  alt <- getOption("davR.tabellen")
  if (is.environment(alt)) {
    assign(".dav_tabellen", alt, envir = topenv())
  } else {
    options(davR.tabellen = .dav_tabellen)
  }
  invisible()
}

# unloadNamespace() und detach(unload = TRUE): Server beenden, sonst bleiben ihre Ports belegt
.onUnload <- function(libpath) {
  try(dav_tabelle_stopp(alle = TRUE), silent = TRUE)
  invisible()
}
