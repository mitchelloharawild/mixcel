# stylish (cell styles) and mixcel (values with their styles) vectors, using
# the fixtures of test-styles.R: styles.xlsx (built by
# sheets/make-styles-xlsx.R) and styles.xls (its LibreOffice conversion).

read_styled <- function(ext = "xlsx", ...) {
  read_mixcel(test_sheet(paste0("styles.", ext)), .name_repair = "unique_quiet", ...)
}

test_that("column types are the value type, marked ~ if styled", {
  df <- read_styled()
  expect_true(all(vapply(df, is_mixcel, logical(1))))
  expect_identical(
    vapply(df, pillar::type_sum, character(1), USE.NAMES = FALSE),
    c("chr~", "dbl~", "vecvec~")
  )
  expect_identical(
    vapply(df, vctrs::vec_ptype_abbr, character(1), USE.NAMES = FALSE),
    c("chr~", "dbl~", "vecvec~")
  )
  expect_identical(vctrs::vec_ptype_full(df$name), "mixcel<chr~>")
  expect_identical(pillar::type_sum(mixcel(42)), "dbl")
  expect_identical(pillar::type_sum(mixcel(NA)), "lgl")
  expect_identical(pillar::type_sum(mixcel(xl_error("#N/A"))), "xl_err")
  # the header shows the column types
  out <- utils::capture.output(print(df))
  expect_match(out[[3]], "<chr~>", fixed = TRUE)
})

test_that("cell_value() and cell_style() take a column apart", {
  df <- read_styled()
  x <- df$name
  expect_identical(cell_value(x), c("a", "b", "c", "d"))
  s <- cell_style(x)
  expect_true(is_stylish(s))
  expect_length(s, 4)
  expect_identical(format(s), c("Arial 10 ius", "Calibri 11", "Calibri 11", "Calibri 11 b"))
  expect_identical(font_bold(x), font_bold(s))
  expect_identical(font_bold(x), c(FALSE, FALSE, FALSE, TRUE))
  expect_identical(font_name(x)[1], "Arial")
  expect_identical(font_color(x)[1], "#FF0000")
  expect_identical(num_format(df$value)[1], "0.00%")
  expect_identical(fill_fg_color(df$value)[2], "#FFFF00")
})

test_that("formatted blank cells keep their style", {
  df <- read_styled()
  raw <- read_mixcel_raw_(test_sheet("styles.xlsx"))
  # column 2 rows 2:4 are blank, rows 2 and 3 formatted
  expect_identical(cell_value(df$value), c(0.5, NA, NA, NA))
  ids <- raw$columns[[2]]$style
  expect_false(anyNA(ids[2:3]))
  expect_identical(style_table(df$value), vctrs::vec_slice(raw$styles, ids))
})

test_that("subsetting, rep() and row binding keep each cell's style", {
  xlsx <- read_styled()
  xls <- read_styled("xls")
  x <- xlsx$name
  expect_identical(style_table(x[c(3, 1)]), style_table(x)[c(3, 1), ])
  expect_identical(style_table(rep(x[1], 3)), style_table(x)[c(1, 1, 1), ])
  expect_identical(cell_value(x[[2]]), "b")
  expect_identical(style_table(x[[2]]), style_table(x)[2, ])

  both <- vctrs::vec_rbind(xlsx, xls)
  expect_identical(cell_value(both$name), rep(c("a", "b", "c", "d"), 2))
  expect_identical(
    style_table(both$name),
    vctrs::vec_rbind(style_table(xlsx$name), style_table(xls$name))
  )
})

test_that("styles from different style tables combine", {
  a <- cell_style(read_styled()$name)
  b <- cell_style(read_styled("xls")$name)
  s <- c(a, b)
  expect_length(s, 8)
  # one part per style table
  expect_length(s@x, 2)
  expect_identical(style_table(s), vctrs::vec_rbind(style_table(a), style_table(b)))
  expect_identical(format(s[5:8]), format(b))
})

test_that("styles compare on their properties, whatever their table", {
  # the four cells of the first column have four different styles, though
  # rows 2 and 3 print alike (they differ in properties not printed)
  s <- cell_style(read_styled()$name)
  expect_identical(s == s[2], c(FALSE, TRUE, FALSE, FALSE))
  expect_identical(s != s[2], c(TRUE, FALSE, TRUE, TRUE))
  expect_length(unique(s), 4)
  expect_length(unique(s[c(1, 2, 1, 2)]), 2)
  expect_identical(vctrs::vec_equal(s, s[c(1, 1, 3, 3)]), c(TRUE, FALSE, TRUE, FALSE))
  expect_identical(vctrs::vec_equal(s[1], c(s[1], NA)), c(TRUE, NA))
  # an identical style table read again is equal, part for part
  expect_true(all(s == cell_style(read_styled()$name)))
  expect_error(s < s, "not supported")
})

test_that("cells without formatting have missing styles", {
  x <- c(read_styled()$name, mixcel(42), NA)
  expect_identical(pillar::type_sum(x), "vecvec~")
  expect_length(x, 6)
  expect_identical(format(cell_style(x))[5:6], c(NA_character_, NA_character_))
  expect_true(all(is.na(style_table(x)[5:6, ])))
  expect_identical(cell_value(x)[[5]], 42)
  expect_true(is.na(cell_value(x)[6]))
})

test_that("mixcel() makes cells of one type, styled or not", {
  x <- mixcel(c(1, 2))
  expect_identical(cell_value(x), c(1, 2))
  expect_true(all(is.na(font_name(x))))
  s <- cell_style(read_styled()$name)
  y <- mixcel(c("p", "q"), style = s[c(4, 1)])
  expect_identical(format(cell_style(y)), c("Calibri 11 b", "Arial 10 ius"))
  expect_error(mixcel(1:2, style = s[1]), "style")
  expect_error(mixcel(1, style = "bold"), "stylish")
})

test_that("operations act on values and keep styles", {
  v <- read_styled()$value
  doubled <- v * 2
  expect_identical(cell_value(doubled), c(1, NA, NA, NA))
  expect_identical(style_table(doubled), style_table(v))
  expect_identical(cell_value(read_styled()$name) == "a", c(TRUE, FALSE, FALSE, FALSE))
})

test_that("str() lists one style per cell", {
  s <- cell_style(read_styled()$name)
  expect_identical(
    utils::capture.output(str(s)),
    c(
      "<stylish> List of 4",
      " $ : Arial 10 ius", " $ : Calibri 11", " $ : Calibri 11", " $ : Calibri 11 b"
    )
  )
})

test_that("zero-row and empty reads give empty columns", {
  df <- read_styled(n_max = 0)
  expect_identical(nrow(df), 0L)
  expect_true(all(vapply(df, is_mixcel, logical(1))))
  expect_length(cell_style(df$name), 0)
  expect_identical(cell_value(df$name), logical())
})

test_that("files without a styles part give unstyled cells", {
  df <- read_mixcel(test_sheet("no-styles-or-sharedStrings-parts.xlsx"))
  expect_false(any(grepl("~", vapply(df, pillar::type_sum, character(1)), fixed = TRUE)))
})
