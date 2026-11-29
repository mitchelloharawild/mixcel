# Adapted from readxl's test-col-names.R

test_that("col_names = FALSE mimics missing column names", {
  for (path in test_sheet(c("no-yes-col-names.xls", "no-yes-col-names.xlsx"))) {
    df1 <- read_values(path, sheet = "no-col-names", col_names = FALSE)
    df2 <- read_values(path, sheet = "yes-col-names", skip = 1, col_names = c("", ""))
    expect_identical(df1, df2)
    expect_identical(names(df1), c("...1", "...2"))
  }
})

test_that("missing column names are populated and de-duplicated", {
  for (path in test_sheet(c("unnamed-duplicated-columns.xls", "unnamed-duplicated-columns.xlsx"))) {
    df <- read_values(path)
    expect_identical(names(df)[c(1, 3)], c("...1", "...3"))
    expect_identical(names(df)[4], "var2...4")
  }
})

test_that("wrong length column names are rejected", {
  expect_error(
    read_values(test_sheet("iris-excel-xlsx.xlsx"), col_names = LETTERS[1:3]),
    "has 5 columns"
  )
  expect_error(
    read_values(test_sheet("iris-excel-xls.xls"), col_names = LETTERS[1:3]),
    "has 5 columns"
  )
  expect_error(
    read_values(test_sheet("iris-excel-xls.xls"), col_names = NA),
    "`TRUE`, `FALSE`, a character vector or a list", fixed = TRUE
  )
})

test_that("character col_names make the first row data", {
  df <- read_values(test_sheet("iris-excel-xlsx.xlsx"), col_names = LETTERS[1:5])
  expect_identical(dim(df), c(151L, 5L))
  expect_true(vecvec::is_vecvec(df$A))
  expect_identical(df$A[[1]], "Sepal.Length")
  expect_identical(df$E[1:2], c("Species", "setosa"))
})

test_that(".name_repair is passed through to tibble", {
  nms <- c("a b...1", "a b...2", "...3", "c%&$")
  expect_identical(names(read_values(test_sheet("names-need-repair-xlsx.xlsx"))), nms)
  expect_identical(names(read_values(test_sheet("names-need-repair-xls.xls"))), nms)

  nms <- c("a.b...1", "a.b...2", "...3", "c...")
  expect_identical(
    names(read_values(test_sheet("names-need-repair-xlsx.xlsx"), .name_repair = "universal")),
    nms
  )

  nms <- c("", "var2", "", "var2")
  expect_identical(
    names(read_values(test_sheet("unnamed-duplicated-columns.xls"), .name_repair = "minimal")),
    nms
  )

  expect_identical(
    names(read_values(test_sheet("iris-excel-xls.xls"), .name_repair = toupper)),
    toupper(names(iris))
  )
  expect_identical(
    names(read_values(
      mixcel_example("datasets.xlsx"),
      sheet = "chickwts",
      .name_repair = ~ substr(.x, start = 1, stop = 3)
    )),
    c("wei", "fee")
  )
})

test_that("header style ids are kept in the raw output", {
  raw <- read_mixcel_raw_(test_sheet("iris-excel-xlsx.xlsx"))
  expect_identical(raw$col_names, matrix(names(iris), nrow = 1))
  expect_true(is.integer(raw$header_style))
  expect_identical(dim(raw$header_style), c(1L, 5L))
  expect_false(anyNA(raw$header_style))

  raw <- read_mixcel_raw_(test_sheet("iris-excel-xls.xls"), col_names = FALSE)
  expect_identical(dim(raw$col_names), c(0L, 5L))
  expect_identical(raw$sheet$rows[1], 1L)
})
