# Adapted from readxl's test-missing-values.R and test-trim-ws.R

test_that("by default nothing but blank cells is missing", {
  for (path in test_sheet(c("missing-values-xls.xls", "missing-values-xlsx.xlsx"))) {
    df <- read_mixcel(path)
    expect_true(vecvec::is_vecvec(df$x))
    expect_identical(df$x[[1]], "NA")
    expect_identical(df$x[[2]], 1)
  }
})

test_that("na strings become blanks and keep their style id", {
  for (path in test_sheet(c("missing-values-xls.xls", "missing-values-xlsx.xlsx"))) {
    df <- read_mixcel(path, na = "NA")
    expect_identical(df$x, c(NA, 1, 2))
    df <- read_mixcel(path, na = c("NA", "1"))
    expect_identical(df$x, c(NA, NA, 2))
    raw <- read_mixcel_raw_(path, na = c("NA", "1"))
    expect_identical(raw$columns[[1]]$type, c(0L, 0L, 1L))
    expect_false(anyNA(raw$columns[[1]]$style))
  }
})

test_that("na can match errors and booleans", {
  for (path in test_sheet(c("types.xls", "types.xlsx"))) {
    df <- read_mixcel(path, sheet = "smorgasbord", na = c("#N/A", "TRUE"))
    expect_true(is.na(df[[2]][12]))
    expect_true(is.na(df[[2]][13]))
    expect_true(is.na(df[[2]][6]))
    expect_identical(df[[2]][[7]], FALSE)
  }
})

test_that("whitespace is kept unless trim_ws = TRUE", {
  for (path in test_sheet(c("whitespace-xls.xls", "whitespace-xlsx.xlsx"))) {
    df <- read_mixcel(path)
    expect_identical(names(df), " <-space, space-> ")
    expect_identical(df[[1]][1:2], c(" <-space", "space-> "))
    df <- read_mixcel(path, trim_ws = TRUE)
    expect_identical(names(df), "<-space, space->")
    expect_identical(df[[1]][-3], c("<-space", "space->", "<-tab, tab->", "<-tab", "tab->"))
  }
  expect_error(read_mixcel(test_sheet("whitespace-xls.xls"), trim_ws = "yes"), "TRUE or FALSE")
})
