# Multi-row headers in the raw reader: read_mixcel_raw_(col_rows = ).
#
# metadata.xlsx (see sheets/make-metadata-xlsx.R): Sheet1 has values in A1:E8,
# row 1 the names a..e, row r (2..8) the values r, 10r, "c<r>", -r, r / 10.
# geometry.xlsx: var1..var3 in B3:D3, then aa..ii in B4:D6.
# iris-excel-xlsx.xlsx: the names of iris in row 1, then its 150 rows.

meta_path <- function(ext) test_sheet(paste0("metadata.", ext))
geom_path <- function(ext) test_sheet(paste0("geometry.", ext))
iris_path <- function(ext) test_sheet(paste0("iris-excel-", ext, ".", ext))

col_lengths <- function(raw) lengths(lapply(raw$columns, `[[`, "type"))

# columns 1:4 of the metadata header, rows 1..k (column 5 holds decimals,
# whose text differs between xls and xlsx)
meta_header <- function(k) {
  rows <- list(
    c("a", "b", "c", "d"),
    c("2", "20", "c2", "-2"),
    c("3", "30", "c3", "-3")
  )
  do.call(rbind, rows[seq_len(k)])
}

test_that("col_rows header rows are read as matrices", {
  for (ext in c("xlsx", "xls")) {
    for (k in 0:3) {
      raw <- read_mixcel_raw_(meta_path(ext), col_names = k == 1, col_rows = k)
      expect_true(is.matrix(raw$col_names))
      expect_type(raw$col_names, "character")
      expect_identical(dim(raw$col_names), c(k, 5L))
      expect_true(is.matrix(raw$header_style))
      expect_type(raw$header_style, "integer")
      expect_identical(dim(raw$header_style), c(k, 5L))
      expect_identical(unname(raw$col_names[, 1:4, drop = FALSE]),
                       if (k == 0) matrix(character(), 0, 4) else meta_header(k))
      expect_identical(raw$sheet$header_rows, seq_len(k))
      # data starts after the header rows
      expect_identical(raw$sheet$rows, seq(k + 1L, 8L))
      expect_identical(col_lengths(raw), rep(8L - k, 5))
      first <- raw$columns[[1]]
      if (k == 0) {
        expect_identical(first$slots$chr[first$pos[1]], "a")
      } else {
        expect_identical(first$slots$num[first$pos[1]], k + 1)
      }
    }
  }
})

test_that("col_rows defaults follow col_names", {
  for (ext in c("xlsx", "xls")) {
    raw <- read_mixcel_raw_(meta_path(ext))
    expect_identical(dim(raw$col_names), c(1L, 5L))
    expect_identical(raw$sheet$header_rows, 1L)
    raw <- read_mixcel_raw_(meta_path(ext), col_names = FALSE)
    expect_identical(dim(raw$col_names), c(0L, 5L))
    expect_identical(raw$sheet$header_rows, integer(0))
    expect_identical(raw$sheet$rows, 1:8)
    raw <- read_mixcel_raw_(meta_path(ext), col_names = letters[1:5])
    expect_identical(dim(raw$col_names), c(0L, 5L))
    # header rows are read whatever col_names is
    raw <- read_mixcel_raw_(meta_path(ext), col_names = FALSE, col_rows = 2)
    expect_identical(unname(raw$col_names[, 1:4]), meta_header(2))
  }
})

test_that("header metadata covers all header rows", {
  for (ext in c("xlsx", "xls")) {
    raw <- read_mixcel_raw_(meta_path(ext), col_rows = 3)
    expect_identical(raw$sheet$row_heights$row, 1:8)
    # A2 (a header row) keeps its comment
    expect_true(any(raw$comments$row == 2L & raw$comments$col == 1L))
    # row 4 is hidden: the first data row
    expect_identical(raw$sheet$hidden_rows, 4L)
  }
})

test_that("skip and col_rows", {
  for (ext in c("xlsx", "xls")) {
    raw <- read_mixcel_raw_(meta_path(ext), skip = 2, col_rows = 2)
    expect_identical(raw$sheet$header_rows, 3:4)
    expect_identical(unname(raw$col_names[, 1:4]),
                     rbind(c("3", "30", "c3", "-3"), c("4", "40", "c4", "-4")))
    expect_identical(raw$sheet$rows, 5:8)
    expect_identical(col_lengths(raw), rep(4L, 5))
  }
})

test_that("n_max and col_rows", {
  for (ext in c("xlsx", "xls")) {
    raw <- read_mixcel_raw_(meta_path(ext), n_max = 3, col_rows = 2)
    expect_identical(raw$sheet$header_rows, 1:2)
    expect_identical(raw$sheet$rows, 3:5)
    expect_identical(col_lengths(raw), rep(3L, 5))

    raw <- read_mixcel_raw_(meta_path(ext), n_max = 0, col_rows = 2)
    expect_identical(unname(raw$col_names[, 1:4]), meta_header(2))
    expect_identical(raw$sheet$rows, integer(0))
    expect_identical(col_lengths(raw), rep(0L, 5))

    # n_max = 0 and no header rows reads nothing
    raw <- read_mixcel_raw_(meta_path(ext), n_max = 0, col_rows = 0, col_names = FALSE)
    expect_length(raw$columns, 0)
    expect_true(is.matrix(raw$col_names))
    expect_identical(dim(raw$col_names), c(0L, 0L))
    expect_identical(raw$sheet$header_rows, integer(0))
  }
})

test_that("range and col_rows: the header rows are the range's first rows", {
  for (ext in c("xlsx", "xls")) {
    raw <- read_mixcel_raw_(geom_path(ext), range = "A2:E7", col_rows = 2)
    expect_identical(raw$sheet$header_rows, 2:3)
    expect_identical(
      raw$col_names,
      rbind(rep(NA_character_, 5), c(NA, "var1", "var2", "var3", NA))
    )
    expect_identical(raw$sheet$rows, 4:7)
    expect_identical(raw$sheet$cols, 1:5)
    expect_identical(col_lengths(raw), rep(4L, 5))

    raw <- read_mixcel_raw_(geom_path(ext), range = "B3:D6", col_rows = 3)
    expect_identical(raw$sheet$header_rows, 3:5)
    expect_identical(
      raw$col_names,
      rbind(c("var1", "var2", "var3"), c("aa", "bb", "cc"), c("dd", "ee", "ff"))
    )
    expect_identical(raw$sheet$rows, 6L)
    expect_identical(raw$columns[[1]]$slots$chr, "gg")
  }
})

test_that("col_rows beyond the rows available gives blank header rows", {
  for (ext in c("xlsx", "xls")) {
    raw <- read_mixcel_raw_(geom_path(ext), col_rows = 6)
    expect_identical(raw$sheet$header_rows, 3:8)
    expect_identical(dim(raw$col_names), c(6L, 3L))
    expect_identical(raw$col_names[4, ], c("gg", "hh", "ii"))
    expect_true(all(is.na(raw$col_names[5:6, ])))
    expect_identical(raw$sheet$rows, integer(0))
    expect_identical(col_lengths(raw), rep(0L, 3))
    expect_identical(raw$sheet$row_heights$row, 3:8)

    raw <- read_mixcel_raw_(iris_path(ext), col_rows = 200)
    expect_identical(dim(raw$col_names), c(200L, 5L))
    expect_identical(raw$col_names[1, ], names(iris))
    expect_identical(raw$col_names[151, 5], "virginica")
    expect_true(all(is.na(raw$col_names[152:200, ])))
    expect_identical(dim(raw$header_style), c(200L, 5L))
    expect_identical(raw$sheet$header_rows, 1:200)
    expect_identical(col_lengths(raw), rep(0L, 5))

    # n_max on top
    raw <- read_mixcel_raw_(iris_path(ext), col_rows = 160, n_max = 5)
    expect_identical(raw$sheet$header_rows, 1:160)
    expect_identical(col_lengths(raw), rep(0L, 5))
  }
})

test_that("single header row output is unchanged in mixcel_tibble()", {
  for (ext in c("xlsx", "xls")) {
    df <- read_mixcel(iris_path(ext))
    expect_named(df, names(iris))
    expect_identical(nrow(df), 150L)
  }
})

test_that("check_col_rows() resolves and validates col_rows", {
  expect_identical(check_col_rows(NULL, TRUE), 1L)
  expect_identical(check_col_rows(NULL, FALSE), 0L)
  expect_identical(check_col_rows(NULL, c("a", "b")), 0L)
  expect_identical(check_col_rows(3, TRUE), 3L)
  expect_identical(check_col_rows(0, FALSE), 0L)
  expect_identical(check_col_rows(2L, "a"), 2L)
  expect_error(check_col_rows(0, TRUE), "at least one header row")
  expect_error(check_col_rows(-1, FALSE), "non-negative whole number")
  expect_error(check_col_rows(1.5, FALSE), "non-negative whole number")
  expect_error(check_col_rows(NA, FALSE), "non-negative whole number")
  expect_error(check_col_rows(NA_integer_, FALSE), "non-negative whole number")
  expect_error(check_col_rows(c(1, 2), FALSE), "non-negative whole number")
  expect_error(check_col_rows("1", FALSE), "non-negative whole number")
  expect_error(check_col_rows(Inf, FALSE), "non-negative whole number")
  expect_error(
    read_mixcel_raw_(test_sheet("metadata.xlsx"), col_rows = 0),
    "at least one header row"
  )
})
