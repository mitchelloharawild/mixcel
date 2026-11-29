# metadata.xlsx is built by sheets/make-metadata-xlsx.R, which documents its
# layout. metadata.xls is metadata.xlsx converted by LibreOffice (see the
# same script).

read_meta <- function(..., ext = "xlsx") {
  read_mixcel_raw_(test_sheet(paste0("metadata.", ext)), ...)
}

merges_df <- function(...) {
  m <- rbind(...)
  tibble::tibble(
    first_row = m[, 1], first_col = m[, 2],
    last_row = m[, 3], last_col = m[, 4]
  )
}

test_that("sheet metadata has its structure, also when empty", {
  for (ext in c("xlsx", "xls")) {
    sheet <- read_meta(ext = ext)$sheet
    expect_named(sheet, c(
      "name", "header_rows", "rows", "cols", "merges", "hidden_rows",
      "hidden_cols", "col_widths", "row_heights"
    ))
    expect_named(sheet$merges, c("first_row", "first_col", "last_row", "last_col"))
    expect_named(sheet$col_widths, c("col", "width", "custom"))
    expect_named(sheet$row_heights, c("row", "height", "custom"))

    empty <- read_mixcel_raw_(test_sheet(paste0("empty-sheets.", ext)))$sheet
    expect_identical(lapply(empty$merges, vctrs::vec_ptype), lapply(sheet$merges, vctrs::vec_ptype))
    expect_equal(nrow(empty$merges), 0)
    expect_equal(nrow(empty$col_widths), 0)
    expect_equal(nrow(empty$row_heights), 0)
    expect_identical(empty$hidden_rows, integer())
    expect_identical(empty$hidden_cols, integer())
  }
})

test_that("merges overlapping the area are returned, sheet-absolute", {
  for (ext in c("xlsx", "xls")) {
    sheet <- read_meta(ext = ext)$sheet
    # A11:B12 lies outside A1:E8; D8:F9 overlaps its edge
    expect_identical(sheet$merges, merges_df(c(2L, 2L, 3L, 3L), c(8L, 4L, 9L, 6L)))

    sheet <- read_meta(range = "B2:C3", ext = ext)$sheet
    expect_identical(sheet$merges, merges_df(c(2L, 2L, 3L, 3L)))

    sheet <- read_meta(range = "E7:E9", ext = ext)$sheet
    expect_identical(sheet$merges, merges_df(c(8L, 4L, 9L, 6L)))

    sheet <- read_meta(range = "A4:E6", ext = ext)$sheet
    expect_equal(nrow(sheet$merges), 0)
  }
})

test_that("hidden rows and columns inside the area are returned", {
  for (ext in c("xlsx", "xls")) {
    sheet <- read_meta(ext = ext)$sheet
    # row 12 and column G are hidden too, but outside the area
    expect_identical(sheet$hidden_rows, 4L)
    expect_identical(sheet$hidden_cols, 4L)

    sheet <- read_meta(range = "A5:C8", ext = ext)$sheet
    expect_identical(sheet$hidden_rows, integer())
    expect_identical(sheet$hidden_cols, integer())

    sheet <- read_meta(range = "A1:H13", ext = ext)$sheet
    expect_identical(sheet$hidden_rows, c(4L, 12L))
    expect_identical(sheet$hidden_cols, c(4L, 7L))
  }
})

test_that("widths and heights cover the area, header row included", {
  sheet <- read_meta()$sheet
  expect_identical(sheet$col_widths$col, 1:5)
  expect_equal(sheet$col_widths$width, c(9.140625, 20, 5, 9.140625, 9.140625))
  expect_identical(sheet$col_widths$custom, c(FALSE, TRUE, FALSE, FALSE, FALSE))
  expect_identical(sheet$row_heights$row, 1:8)
  expect_equal(sheet$row_heights$height, c(15, 15, 30, 15, 20, 15, 15, 15))
  expect_identical(sheet$row_heights$custom, c(FALSE, FALSE, TRUE, rep(FALSE, 5)))

  sheet <- read_meta(range = "C3:D4", col_names = FALSE)$sheet
  expect_identical(sheet$col_widths$col, 3:4)
  expect_identical(sheet$row_heights$row, 3:4)
  expect_identical(sheet$header_rows, integer(0))

  # LibreOffice rounds widths to its own pixel metrics, and recomputes
  # heights that were not set by hand (row 5)
  sheet <- read_meta(ext = "xls")$sheet
  expect_identical(sheet$col_widths$col, 1:5)
  expect_equal(sheet$col_widths$width, c(9.14, 20, 5, 9.14, 9.14), tolerance = 0.05)
  expect_identical(sheet$row_heights$row, 1:8)
  expect_equal(sheet$row_heights$height, c(15, 15, 30, 15, 15, 15, 15, 15))
  expect_identical(sheet$row_heights$custom, c(FALSE, FALSE, TRUE, rep(FALSE, 5)))
})

test_that("sizes are positive in a real file", {
  sheet <- read_mixcel_raw_(mixcel_example("datasets.xlsx"))$sheet
  expect_true(all(sheet$col_widths$width > 0))
  expect_true(all(sheet$row_heights$height > 0))
})

test_that("read_mixcel() output is unaffected by the metadata", {
  df <- read_values(test_sheet("metadata.xlsx"))
  expect_named(df, letters[1:5])
  expect_identical(df$a, as.double(2:8))
  expect_identical(df$c, paste0("c", 2:8))
  expect_null(attributes(df)$sheet)
  expect_identical(df, read_values(test_sheet("metadata.xls")))
})

comments_df <- function(row, col, author, text, threaded) {
  tibble::tibble(
    row = as.integer(row), col = as.integer(col), author = author,
    text = text, threaded = threaded
  )
}

test_that("comments are a zero-row data frame when there are none", {
  for (ext in c("xlsx", "xls")) {
    empty <- comments_df(integer(), integer(), character(), character(), logical())
    expect_identical(read_meta(sheet = 2, ext = ext)$comments, empty)
    expect_identical(read_meta(range = "A3:A8", ext = ext)$comments, empty)
    expect_identical(read_meta(range = "D6:E8", ext = ext)$comments, empty)
    expect_identical(
      read_mixcel_raw_(test_sheet(paste0("empty-sheets.", ext)))$comments,
      empty
    )
  }
  expect_identical(
    read_mixcel_raw_(test_sheet("no-styles-or-sharedStrings-parts.xlsx"))$comments,
    comments_df(integer(), integer(), character(), character(), logical())
  )
})

test_that("xlsx legacy and threaded comments are read for the area", {
  # E11 is outside the area; B5's legacy placeholder gives way to its thread
  expect_identical(
    read_meta()$comments,
    comments_df(
      c(2, 4, 5, 5), c(1, 3, 2, 2),
      c("Alice", "Bob", "Carol", "Dave"),
      c("Plain note", "Bob:\nrich & text", "Is this right?", "Yes"),
      c(FALSE, FALSE, TRUE, TRUE)
    )
  )
  expect_identical(
    read_meta(range = "A4:E11")$comments,
    comments_df(
      c(4, 5, 5, 11), c(3, 2, 2, 5),
      c("Bob", "Carol", "Dave", "Alice"),
      c("Bob:\nrich & text", "Is this right?", "Yes", "Outside"),
      c(FALSE, TRUE, TRUE, FALSE)
    )
  )
  expect_identical(read_meta(range = "C2:C4")$comments$row, 4L)
})

test_that("xls comments are read from NOTE/TXO records", {
  # LibreOffice writes "Unknown Author" for comments imported from xlsx, and
  # turns the threaded comment into its legacy placeholder text
  comments <- read_meta(ext = "xls")$comments
  expect_identical(comments$row, c(2L, 4L, 5L))
  expect_identical(comments$col, c(1L, 3L, 2L))
  expect_identical(comments$author, rep("Unknown Author", 3))
  expect_identical(comments$text[1:2], c("Plain note", "Bob:\nrich & text"))
  expect_match(comments$text[3], "^\\[Threaded comment\\].*Is this right\\?")
  expect_identical(comments$threaded, rep(FALSE, 3))

  expect_identical(read_meta(range = "A4:E11", ext = "xls")$comments$row, c(4L, 5L, 11L))
  expect_identical(read_meta(range = "E11", ext = "xls")$comments$text, "Outside")
})

test_that("comment text is decoded in full: UTF-16 and CONTINUE records", {
  long_text <- paste(sprintf("%04d", 0:1999), collapse = " ")
  for (ext in c("xlsx", "xls")) {
    comments <- read_meta(sheet = 3, col_names = FALSE, ext = ext)$comments
    expect_identical(comments$row, 1:2)
    expect_identical(comments$text[1], "Größe 日本語 ✓")
    expect_identical(comments$text[2], long_text)
  }
  expect_identical(
    read_meta(sheet = 3, ext = "xlsx")$comments$author,
    rep("Ann Örtegren", 2)
  )
})
