test_that("mixcel_format() works by extension and signature", {
  expect_identical(
    mixcel_format(c("a.xlsx", "b.xls", "c.xlsm", "d.png"), guess = FALSE),
    c("xlsx", "xls", "xlsx", NA)
  )
  noext_xls <- withr::local_tempfile()
  noext_xlsx <- withr::local_tempfile()
  file.copy(mixcel_example("datasets.xls"), noext_xls)
  file.copy(mixcel_example("datasets.xlsx"), noext_xlsx)
  expect_identical(mixcel_format(c(noext_xls, noext_xlsx)), c("xls", "xlsx"))
  expect_identical(mixcel_format(noext_xls, guess = FALSE), NA_character_)
})

test_that("files with and without an extension read the same [xls]", {
  noext <- withr::local_tempfile()
  file.copy(test_sheet("iris-excel-xls.xls"), noext)
  ref <- read_values(test_sheet("iris-excel-xls.xls"))
  expect_equal(read_values(noext), ref)
  expect_equal(read_values_xls(noext), ref)
})

test_that("xlsx is not read as xls and vice versa", {
  expect_error(read_values_xls(test_sheet("iris-excel-xlsx.xlsx")))
  expect_error(
    read_values_xlsx(test_sheet("iris-excel-xls.xls")),
    "does not appear to be an xlsx file"
  )
})

test_that("non-existent file throws error", {
  expect_error(read_values("foo"), "does not exist")
})
