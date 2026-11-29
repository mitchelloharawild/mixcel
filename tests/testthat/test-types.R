# Adapted from readxl's tests (test-coercion.R, test-col-types.R).
# mixcel never coerces: every cell keeps its own type, without warnings.

test_that("values of single-type columns are plain vectors [xls, xlsx]", {
  for (path in test_sheet(c("types.xls", "types.xlsx"))) {
    expect_no_warning(df <- read_values(path, sheet = "guess_me"))
    expect_identical(df$blank, rep(NA, 5))
    expect_identical(df$boolean, c(TRUE, FALSE, NA, TRUE, FALSE))
    expect_identical(df$numeric, c(1, 2, NA, 3, 6))
    expect_identical(df$text, c("hello", "world", NA, "HELLO", "wor"))
    expect_s3_class(df$date, "POSIXct")
    expect_identical(attr(df$date, "tzone"), "UTC")
    expect_equal(df$date[1], utc("2017-02-27"))
  }
})

test_that("xls and xlsx give identical results", {
  for (sheet in mixcel_sheets(test_sheet("types.xlsx"))) {
    expect_identical(
      read_values(test_sheet("types.xls"), sheet = sheet),
      read_values(test_sheet("types.xlsx"), sheet = sheet)
    )
  }
})

test_that("values of mixed columns are vecvecs that keep every cell's type", {
  for (path in test_sheet(c("types.xls", "types.xlsx"))) {
    expect_no_warning(
      df <- read_values(path, sheet = "numeric_coercion")
    )
    x <- df$numeric
    expect_true(vecvec::is_vecvec(x))
    expect_length(x, 7)
    # "Number stored as text" stays text
    expect_identical(x[[2]], "72")
    expect_identical(x[[1]], 1)
    expect_true(is.na(x[3]))
    expect_identical(x[[4]], TRUE)
    expect_s3_class(x[[5]], "POSIXct")
    expect_identical(x[[6]], "cabbage")
  }
})

test_that("a mixed num/text column keeps numbers and text apart [xls, xlsx]", {
  for (path in test_sheet(c("big-texty-numbers-xls.xls", "big-texty-numbers-xlsx.xlsx"))) {
    df <- read_values(path)
    expect_true(vecvec::is_vecvec(df$number))
    expect_identical(df$number[[1]], "blah blah")
    expect_identical(df$number[[2]], 2^31 - 1)
    expect_identical(df$number[[6]], -1 * (2^31 + 1))
    # numbers stored as text are not converted
    expect_identical(
      df[["number as text"]][-1],
      c("2147483647", "2147483648", "2147483649", "-2147483648", "-2147483649")
    )
  }
})

test_that("text is kept exactly as stored", {
  for (path in test_sheet(c("types.xls", "types.xlsx"))) {
    df <- read_values(path, sheet = "text_coercion")
    expect_identical(df$text[[1]], "cabbage")
    expect_identical(df$text[[3]], "F")
    expect_identical(df$text[[4]], TRUE)
    expect_identical(df$text[[5]], 1.3)
    expect_identical(df$text[[8]], 36436153)
  }
})

test_that("booleans are logical, strings that look logical are text", {
  for (path in test_sheet(c("types.xls", "types.xlsx"))) {
    df <- read_values(path, sheet = "logical_coercion")
    x <- df$logical
    expect_identical(x[[1]], TRUE)
    expect_identical(x[[2]], FALSE)
    expect_identical(x[[3]], TRUE)
    expect_identical(x[[4]], FALSE)
    expect_identical(x[[5]], "true")
    expect_identical(x[[13]], "cabbage")
    expect_true(is.na(x[14]))
    expect_identical(x[[15]], 0)
  }
})

test_that("an all-blank column is logical NA", {
  for (path in test_sheet(c("types.xls", "types.xlsx"))) {
    df <- read_values(path, sheet = "guess_me")
    expect_identical(df$blank, rep(NA, 5))
  }
  out <- read_values(test_sheet("empty-sheets.xlsx"), "header_only")
  expect_identical(out, tibble::tibble(var1 = logical(), var2 = logical()))
})

test_that("errors become xl_error values [xls, xlsx]", {
  codes <- c("#N/A", "#N/A", "#NAME?", "#VALUE!", "#DIV/0!", "#REF!", "#NUM!", "#NULL!")
  for (path in test_sheet(c("types.xls", "types.xlsx"))) {
    df <- read_values(path, sheet = "smorgasbord")
    errs <- df[[2]][12:19]
    expect_identical(as.character(vecvec::unvecvec(errs)), codes)
    expect_true(is_xl_error(df[[2]][[12]]))
    # a column of only errors is a plain xl_error vector
    only_errs <- read_values(path, sheet = "smorgasbord", range = "B13:B20", col_names = FALSE)
    expect_true(is_xl_error(only_errs[[1]]))
    expect_identical(format(only_errs[[1]]), codes)
  }
})

test_that("raw reader returns the documented structure", {
  raw <- read_mixcel_raw_(test_sheet("types.xlsx"), sheet = "smorgasbord")
  expect_named(
    raw,
    c("columns", "col_names", "header_style", "styles", "comments", "sheet")
  )
  expect_identical(raw$col_names, matrix(c("text", "hello world"), nrow = 1))
  expect_identical(dim(raw$header_style), c(1L, 2L))
  col <- raw$columns[[2]]
  expect_named(col, c("slots", "type", "pos", "style", "is_formula"))
  expect_named(col$slots, c("num", "dttm", "lgl", "chr", "err"))
  expect_type(col$slots$err, "integer")
  expect_length(col$type, 19)
  # blank cell: type 0, no position
  expect_identical(col$type[2], 0L)
  expect_true(is.na(col$pos[2]))
  # text formula, then numbers, logicals, dates, errors
  expect_identical(col$type[c(1, 3, 6, 10, 12)], c(4L, 1L, 3L, 2L, 5L))
  expect_identical(col$is_formula[c(1, 3, 5, 12, 13)], c(TRUE, FALSE, TRUE, FALSE, TRUE))
  expect_true(is.integer(col$style))
  expect_identical(raw$sheet$rows, 2:20)
  expect_identical(raw$sheet$cols, 1:2)
  expect_identical(raw$sheet$header_rows, 1L)

  raw_xls <- read_mixcel_raw_(test_sheet("types.xls"), sheet = "smorgasbord")
  expect_identical(raw_xls$columns[[2]]$type, col$type)
  expect_identical(raw_xls$columns[[2]]$is_formula, col$is_formula)
  expect_identical(raw_xls$columns[[2]]$slots$err, col$slots$err)
})

test_that("styles and sharedStrings parts can be absent", {
  expect_no_error(
    df <- read_values_xlsx(test_sheet("no-styles-or-sharedStrings-parts.xlsx"))
  )
  expect_identical(df$Language[1], "german")
  expect_true(all(df$Age > 0))
})

test_that("can read sheets with inlineStr", {
  x <- read_values(test_sheet("inlineStr.xlsx"))
  expect_equal(x$ID, "RQ11610")
})

test_that("colours and currencies in number formats aren't dates", {
  expect_true(is.numeric(read_values(test_sheet("color-date-xlsx.xlsx"), col_names = FALSE)[[1]]))
  expect_true(is.numeric(read_values(test_sheet("color-date-xls.xls"), col_names = FALSE)[[1]]))
  dat <- read_values(test_sheet("currency-formats-xlsx.xlsx"))
  expect_true(is.numeric(dat$cost_EUR))
  expect_true(is.numeric(dat$cost_CHF))
})

test_that("xls formula results that look like markers stay text", {
  # formula-results.xls: converted from formula-results.fods with
  # `soffice --headless --convert-to xls formula-results.fods`
  raw <- read_mixcel_raw_(test_sheet("formula-results.xls"))
  res <- raw$columns[[2]]
  expect_identical(res$type, c(4L, 4L, 4L, 4L, 5L, 5L, 5L, 3L, 1L))
  expect_identical(res$slots$chr, c("error", "errors found", "bool", "boolean"))
  expect_identical(res$slots$err, c(2L, 1L, 7L))
  expect_identical(res$slots$lgl, TRUE)
  expect_identical(res$slots$num, 2)
  expect_true(all(res$is_formula))
  df <- read_values(test_sheet("formula-results.xls"))
  expect_identical(format(df$result[5:7]), c("#DIV/0!", "#NULL!", "#N/A"))
})
