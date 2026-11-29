test_that("mixcel_example() lists and locates example files", {
  files <- mixcel_example()
  expect_true(all(c("datasets.xls", "datasets.xlsx", "clippy.xlsx") %in% files))
  expect_true(file.exists(mixcel_example("datasets.xlsx")))
  expect_error(mixcel_example("nope.xlsx"))
})
