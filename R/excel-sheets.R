# Adapted from readxl (https://github.com/tidyverse/readxl), R/excel-sheets.R
# Copyright Posit, PBC. MIT licence; see LICENSE.note.
#' List all sheets in an Excel spreadsheet
#'
#' The list of sheet names is especially useful when you want to iterate over
#' all of the sheets in a workbook, for example with [lapply()].
#'
#' @param path Path to the xls/xlsx file(s).
#' @return A character vector of sheet names.
#' @export
#' @examples
#' mixcel_sheets(mixcel_example("datasets.xlsx"))
#' mixcel_sheets(mixcel_example("datasets.xls"))
#'
#' # To load all sheets in a workbook, use lapply()
#' path <- mixcel_example("datasets.xls")
#' lapply(mixcel_sheets(path), read_mixcel, path = path)
mixcel_sheets <- function(path) {
  path <- check_file(path)
  format <- check_format(path)
  switch(format, xls = xls_sheets(path), xlsx = xlsx_sheets(path))
}
