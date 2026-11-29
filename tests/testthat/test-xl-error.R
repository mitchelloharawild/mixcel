test_that("xl_error() constructs from strings and codes", {
  x <- xl_error(c("#N/A", "#DIV/0!", NA))
  expect_s3_class(x, "xl_error")
  expect_identical(vctrs::vec_data(x), c(7L, 2L, NA))
  expect_identical(format(x), c("#N/A", "#DIV/0!", NA))
  expect_identical(xl_error(c(7L, 2L, NA)), x)
  expect_identical(as.character(x), c("#N/A", "#DIV/0!", NA))
  expect_identical(vctrs::vec_cast(x, character()), c("#N/A", "#DIV/0!", NA))
  expect_error(xl_error("#BOGUS!"), "Unknown")
  expect_error(xl_error(99L), "Unknown")
  expect_true(is_xl_error(x))
  expect_false(is_xl_error("#N/A"))
})

test_that("xl_error combines and slices", {
  x <- vctrs::vec_c(xl_error("#N/A"), xl_error("#REF!"))
  expect_identical(format(x), c("#N/A", "#REF!"))
  expect_identical(format(x[2]), "#REF!")
  expect_identical(vctrs::vec_ptype_abbr(x), "xl_err")
})

test_that("xl_error prints", {
  x <- xl_error(c("#N/A", "#DIV/0!", NA))
  expect_snapshot(print(x))
  expect_snapshot(print(tibble::tibble(x = x)))
  expect_snapshot(print(xl_error()))
})
