# Adapted from readxl's test-geometry.R, test-n-max.R, test-skipping.R and
# test-empty.R

limitize <- function(x) {
  stats::setNames(as.integer(x), c("min_row", "max_row", "min_col", "max_col"))
}

test_that("standardise_limits() handles n_max and col_rows", {
  l <- standardise_limits(range = NULL, skip = 0, n_max = 0, col_rows = 0)
  expect_identical(l, limitize(c(-2, -1, -1, -1)))
  l <- standardise_limits(range = NULL, skip = 3, n_max = 0, col_rows = 1)
  expect_identical(l, limitize(c(3, 3, -1, -1)))
  l <- standardise_limits(range = NULL, skip = 3, n_max = 5, col_rows = 0)
  expect_identical(l, limitize(c(3, 7, -1, -1)))
  l <- standardise_limits(range = NULL, skip = 3, n_max = 5, col_rows = 3)
  expect_identical(l, limitize(c(3, 10, -1, -1)))
  l <- standardise_limits(range = NULL, skip = 3, n_max = 0, col_rows = 2)
  expect_identical(l, limitize(c(3, 4, -1, -1)))
  l <- standardise_limits(range = NULL, skip = 3, n_max = Inf, col_rows = 2)
  expect_identical(l, limitize(c(3, -1, -1, -1)))
})

ref_geometry <- tibble::tibble(
  var1 = c("aa", "dd", "gg"),
  var2 = c("bb", "ee", "hh"),
  var3 = c("cc", "ff", "ii")
)

test_that("geometry sheet is identical in xls and xlsx and shrink wraps", {
  xls <- read_mixcel(test_sheet("geometry.xls"))
  xlsx <- read_mixcel(test_sheet("geometry.xlsx"))
  expect_identical(xls, xlsx)
  expect_identical(xls, ref_geometry)
})

test_that("range requests work", {
  for (r in c("B3:D6", "B3:C4", "A2:E7", "B2:C3", "C4:E5", "A4:E5", "A6:B7")) {
    expect_identical(
      read_mixcel(test_sheet("geometry.xls"), range = r),
      read_mixcel(test_sheet("geometry.xlsx"), range = r)
    )
  }
  expect_identical(read_mixcel(test_sheet("geometry.xls"), range = "B3:D6"), ref_geometry)
  expect_identical(
    read_mixcel(test_sheet("geometry.xlsx"), range = "B3:C4"),
    ref_geometry[1, 1:2]
  )
  expect_identical(dim(read_mixcel(test_sheet("geometry.xlsx"), range = "A2:E7")), c(5L, 5L))
  out <- read_mixcel(test_sheet("geometry.xlsx"), range = "A4:E5")
  expect_identical(dim(out), c(1L, 5L))
  expect_identical(out[[1]], NA)
})

test_that("cell_rows(), cell_cols() and open rectangles work", {
  cases <- list(
    list(cell_rows(2:3), c(1L, 3L)),
    list(cell_rows(3:7), c(4L, 3L)),
    list(cell_rows(1:7), c(6L, 3L)),
    list(cell_cols(2:3), c(3L, 2L)),
    list(cell_cols(1:5), c(3L, 5L)),
    list(cell_limits(c(5, 3), c(NA, 5)), c(1L, 3L)),
    list(cell_limits(c(3, 3), c(5, NA)), c(2L, 2L)),
    list(cell_limits(c(4, 3), c(NA, NA)), c(2L, 2L))
  )
  for (case in cases) {
    xls <- read_mixcel(test_sheet("geometry.xls"), range = case[[1]])
    xlsx <- read_mixcel(test_sheet("geometry.xlsx"), range = case[[1]])
    expect_identical(xls, xlsx)
    expect_identical(dim(xls), case[[2]])
  }
})

test_that("raw output records the sheet-absolute area", {
  raw <- read_mixcel_raw_(test_sheet("geometry.xlsx"), range = "A2:E7")
  expect_identical(raw$sheet$header_rows, 2L)
  expect_identical(raw$sheet$rows, 3:7)
  expect_identical(raw$sheet$cols, 1:5)
  # shim cells have no style
  expect_true(is.na(raw$columns[[1]]$style[1]))
})

ref_skipping <- tibble::tibble(
  var1 = c(NA, NA, "v2,1", NA, "v4,1"),
  var2 = c(NA, NA, "v2,2", NA, "v4,2")
)[-1, ]

test_that("leading blank rows are skipped implicitly and explicitly", {
  for (path in test_sheet(c("skipping.xls", "skipping.xlsx"))) {
    expect_identical(read_mixcel(path, sheet = "two_blank_rows"), ref_skipping)
    expect_identical(read_mixcel(path, sheet = "two_blank_rows", skip = 1), ref_skipping)
    expect_identical(read_mixcel(path, sheet = "two_blank_rows", skip = 2), ref_skipping)
    expect_identical(
      read_mixcel(path, sheet = "occupied_row_and_blank_row", skip = 1),
      ref_skipping
    )
    expect_identical(read_mixcel(path, sheet = "two_occupied_rows", skip = 2), ref_skipping)
  }
})

test_that("failure to skip junk gives garbage but no error", {
  for (path in test_sheet(c("skipping.xls", "skipping.xlsx"))) {
    out <- read_mixcel(path, sheet = "two_occupied_rows")
    expect_identical(out$`blah blah`, c(NA, "var1", NA, "v2,1", NA, "v4,1"))
    expect_identical(out[[2]], c("yada yada", "var2", NA, "v2,2", NA, "v4,2"))
  }
})

test_that("n_max works and does not affect column names", {
  for (path in test_sheet(c("iris-excel-xls.xls", "iris-excel-xlsx.xlsx"))) {
    expect_identical(nrow(read_mixcel(path, n_max = 1)), 1L)
    df <- read_mixcel(path, n_max = 0)
    expect_identical(dim(df), c(0L, 5L))
    expect_identical(names(df), names(iris))
    expect_identical(nrow(read_mixcel(path, n_max = 18, col_names = FALSE)), 18L)
  }
  for (path in test_sheet(c("skipping.xls", "skipping.xlsx"))) {
    expect_identical(
      read_mixcel(path, sheet = "two_occupied_rows", n_max = 0, col_names = FALSE),
      tibble::tibble()
    )
    expect_identical(nrow(read_mixcel(path, sheet = "two_occupied_rows", n_max = 3)), 2L)
  }
})

test_that("n_max survives implicit skipping of empty rows", {
  for (path in test_sheet(c("geometry.xls", "geometry.xlsx"))) {
    explicit <- read_mixcel(path, skip = 2, n_max = 1)
    expect_identical(explicit, read_mixcel(path, n_max = 1))
    expect_identical(explicit, read_mixcel(path, skip = 1, n_max = 1))
  }
})

test_that("invalid skip and n_max are rejected", {
  path <- test_sheet("iris-excel-xlsx.xlsx")
  expect_error(read_mixcel(path, n_max = NA), "positive integer")
  expect_error(read_mixcel(path, n_max = -1), "positive integer")
  expect_error(read_mixcel(path, skip = 1:2), "positive integer")
  expect_error(read_mixcel(path, n_max = 1e10), "too large")
})

test_that("empty sheets and empty ranges are handled", {
  for (path in test_sheet(c("empty-sheets.xls", "empty-sheets.xlsx"))) {
    expect_identical(read_mixcel(path, "empty"), tibble::tibble())
    expect_identical(read_mixcel(path, "empty", skip = 3), tibble::tibble())
    expect_identical(read_mixcel(path, "empty", col_names = "a"), tibble::tibble())
    expect_identical(read_mixcel(path, "empty", col_names = FALSE), tibble::tibble())
    expect_identical(
      read_mixcel(path, "empty", range = "B2:C4"),
      tibble::tibble(...1 = rep(NA, 2), ...2 = rep(NA, 2))
    )
    expect_identical(
      read_mixcel(path, "empty", range = "A1:C1", col_names = c("a", "b", "c")),
      tibble::tibble(a = NA, b = NA, c = NA)
    )
  }
  expect_identical(read_mixcel(test_sheet("skipping.xlsx"), skip = 10), tibble::tibble())
})
