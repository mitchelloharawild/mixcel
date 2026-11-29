test_that("mixcel_sheets() lists sheets in both formats", {
  expect_identical(
    mixcel_sheets(mixcel_example("datasets.xlsx")),
    c("mtcars", "chickwts", "quakes")
  )
  expect_identical(
    mixcel_sheets(mixcel_example("datasets.xls")),
    c("mtcars", "chickwts", "quakes")
  )
})

test_that("sheet can be given by position or name", {
  path <- mixcel_example("datasets.xlsx")
  expect_identical(read_mixcel(path, 2), read_mixcel(path, "chickwts"))
  expect_identical(names(read_mixcel(path, "chickwts")), c("weight", "feed"))
})

test_that("sheet given in range takes precedence", {
  path <- mixcel_example("datasets.xlsx")
  expect_message(
    out <- read_mixcel(path, sheet = 1, range = "chickwts!A1:B3"),
    "Two values given"
  )
  expect_identical(names(out), c("weight", "feed"))
})

test_that("invalid sheet is rejected", {
  path <- test_sheet("iris-excel-xls.xls")
  expect_error(read_mixcel(path, sheet = TRUE), "integer or a string")
  expect_error(read_mixcel(path, sheet = NA), "must not be `NA`")
  expect_error(read_mixcel(path, sheet = 0), "positive")
  expect_error(read_mixcel(path, sheet = "nope"), "not found")
  expect_error(read_mixcel(path, sheet = 10), "only 1 sheet")
})
