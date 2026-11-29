## usage:
## test_sheet("blanks.xls")
test_sheet <- function(fname) testthat::test_path("sheets", fname)

utc <- function(...) as.POSIXct(paste(...), tz = "UTC")

## read_mixcel() returns every column as a styled mixcel vector; these return
## only the cell values (cell_value()), as plain vectors for single-type
## columns and vecvecs for mixed ones, to test the values a sheet holds.
values_only <- function(df) {
  df[] <- lapply(df, cell_value)
  df
}
read_values <- function(...) values_only(read_mixcel(...))
read_values_xls <- function(...) values_only(read_mixcel_xls(...))
read_values_xlsx <- function(...) values_only(read_mixcel_xlsx(...))
