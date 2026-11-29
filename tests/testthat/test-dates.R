# Adapted from readxl's test-dates.R

test_that("dates respect worksheet date setting (1900 vs 1904)", {
  nms <- paste0("X", 1:5)
  d1900 <- read_values_xls(test_sheet("dates-1900.xls"), col_names = nms)
  d1904 <- read_values_xls(test_sheet("dates-1904.xls"), col_names = nms)
  d1900loo <- read_values_xlsx(
    test_sheet("dates-1900-LibreOffice.xlsx"),
    col_names = nms
  )
  expect_equal(d1900, d1904)
  expect_equal(d1900, d1900loo)
  expect_equal(d1900$X1, ISOdate(2000, 01, 01, 0, tz = "UTC"))
})

test_that("date subsecond rounding works [xls, xlsx]", {
  for (path in test_sheet(c("datetime-rounding.xls", "datetime-rounding.xlsx"))) {
    df <- read_values(path)
    expect_s3_class(df$dttm, "POSIXct")
    expect_identical(as.character(df$dttm), df$dttm_string)
  }
})

test_that("dates prior to March 1, 1900 are correct in 1900 date system", {
  for (path in test_sheet(c("dates-leap-year-1900-xls.xls", "dates-leap-year-1900-xlsx.xlsx"))) {
    expect_warning(df <- read_values(path), "1900-02-29")
    dttms <- as.POSIXct(df$dttm_string, format = "%Y-%m-%d %H:%M:%S", tz = "UTC")
    leap_day <- df$dttm_string == "1900-02-29 08:00:00"
    expect_identical(df$dttm[!leap_day], dttms[!leap_day])
    expect_true(is.na(df$dttm[leap_day]))
  }
})
