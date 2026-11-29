# Adapted from readxl (https://github.com/tidyverse/readxl), R/example.R
# Copyright Posit, PBC. MIT licence; see LICENSE.note.
#' Get path to mixcel example
#'
#' mixcel comes bundled with some example files in its `inst/extdata`
#' directory (the same files as readxl). This function makes them easy to
#' access.
#'
#' @param path Name of file. If `NULL`, the example files will be listed.
#' @return A file path, or a character vector of file names.
#' @export
#' @examples
#' mixcel_example()
#' mixcel_example("datasets.xlsx")
mixcel_example <- function(path = NULL) {
  if (is.null(path)) {
    dir(system.file("extdata", package = "mixcel"))
  } else {
    system.file("extdata", path, package = "mixcel", mustWork = TRUE)
  }
}
