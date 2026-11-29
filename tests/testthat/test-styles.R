# styles.xlsx and styles-palette.xlsx are built by sheets/make-styles-xlsx.R,
# which documents their layout.

read_styles <- function(...) {
  read_mixcel_raw_(test_sheet("styles.xlsx"), ...)
}

style_ids <- function(raw) lapply(raw$columns, `[[`, "style")

# style row of cell (row i of column j); i = 0 is the header
cell_style <- function(raw, i, j) {
  id <- if (i == 0) raw$header_style[[j]] else raw$columns[[j]]$style[[i]]
  vctrs::vec_slice(raw$styles, id)
}

test_that("style table has the schema, in order", {
  raw <- read_styles()
  schema <- style_table_schema()
  expect_s3_class(raw$styles, "tbl_df")
  expect_named(raw$styles, names(schema))
  expect_identical(
    lapply(raw$styles, vctrs::vec_ptype),
    lapply(schema, vctrs::vec_ptype)
  )
  expect_identical(
    lapply(empty_style_table(), vctrs::vec_ptype),
    lapply(schema, vctrs::vec_ptype)
  )
  expect_equal(nrow(empty_style_table()), 0)
})

test_that("as_style_table() fills missing columns and rejects unknown ones", {
  st <- as_style_table(list(font_bold = c(TRUE, FALSE), num_format_id = 1:2))
  expect_named(st, names(style_table_schema()))
  expect_equal(nrow(st), 2)
  expect_identical(st$font_bold, c(TRUE, FALSE))
  expect_identical(st$font_name, c(NA_character_, NA_character_))
  expect_error(as_style_table(list(nope = 1)), "nope")
  expect_equal(nrow(as_style_table(list())), 0)
})

test_that("unused styles are dropped and ids renumbered", {
  raw <- read_styles()
  # 12 cellXfs, xf 10 is used by no cell in the area
  expect_equal(nrow(raw$styles), 11)
  expect_identical(raw$header_style, c(2L, 3L, 4L))
  expect_identical(
    style_ids(raw),
    list(c(5L, 8L, 1L, 11L), c(6L, 3L, 9L, NA), c(7L, 1L, 9L, 10L))
  )
  ids <- c(unlist(style_ids(raw)), raw$header_style)
  expect_setequal(ids[!is.na(ids)], seq_len(nrow(raw$styles)))

  raw <- read_mixcel_raw_(test_sheet("styles-palette.xlsx"))
  # only xf 3 (header) and 5 (data) of 6 are used
  expect_equal(nrow(raw$styles), 2)
  expect_identical(raw$header_style, 1L)
  expect_identical(style_ids(raw), list(2L))

  raw <- read_mixcel_raw_(test_sheet("styles-palette.xlsx"), col_names = FALSE)
  expect_identical(raw$header_style, NA_integer_)
  expect_identical(style_ids(raw), list(c(1L, 2L)))
})

test_that("font properties are decoded", {
  raw <- read_styles()
  bold <- cell_style(raw, 0, 1)
  expect_true(bold$font_bold)
  expect_false(bold$font_italic)
  expect_identical(bold$font_name, "Calibri")
  expect_identical(bold$font_size, 11)

  red <- cell_style(raw, 1, 1)
  expect_false(red$font_bold)
  expect_true(red$font_italic)
  expect_true(red$font_strike)
  expect_identical(red$font_underline, "double")
  expect_identical(red$font_vertalign, "superscript")
  expect_identical(red$font_name, "Arial")
  expect_identical(red$font_size, 10)
  expect_identical(red$font_color, "#FF0000")
  expect_identical(red$font_color_ref, "rgb:FFFF0000")

  plain <- cell_style(raw, 3, 1)
  expect_false(plain$font_bold)
  expect_identical(plain$font_underline, "none")
  expect_identical(plain$font_vertalign, "baseline")
  expect_identical(plain$font_color, "#000000")
  expect_identical(plain$font_color_ref, "theme:1")

  # an xf without fontId takes its parent cell style's font (bold)
  expect_true(cell_style(raw, 4, 1)$font_bold)
})

test_that("colours resolve via rgb, indexed palette and theme + tint", {
  raw <- read_styles()
  tinted <- cell_style(raw, 2, 1)
  expect_identical(tinted$font_color, "#95B3D7")
  expect_identical(tinted$font_color_ref, "theme:4,tint:0.39997558519241921")

  yellow <- cell_style(raw, 0, 2)
  expect_identical(yellow$fill_pattern, "solid")
  expect_identical(yellow$fill_fg_color, "#FFFF00")
  expect_identical(yellow$fill_bg_color, "#000000")
  expect_identical(yellow$fill_bg_color_ref, "indexed:64")

  grey <- cell_style(raw, 0, 3)
  expect_identical(grey$fill_fg_color, "#D9D9D9")
  expect_identical(grey$fill_fg_color_ref, "theme:0,tint:-0.14999847407452621")

  # default palette
  row_style <- cell_style(raw, 3, 2)
  expect_identical(row_style$font_color, "#FF0000")
  expect_identical(row_style$font_color_ref, "indexed:10")
  expect_identical(row_style$font_underline, "single")

  # custom palette, no theme part
  raw <- read_mixcel_raw_(test_sheet("styles-palette.xlsx"))
  st <- cell_style(raw, 0, 1)
  expect_identical(st$font_color, "#123456")
  expect_identical(st$fill_bg_color, "#ABCDEF")
  expect_identical(st$fill_fg_color, NA_character_)
  expect_identical(st$fill_fg_color_ref, "theme:4")
  # no colour given
  expect_identical(cell_style(raw, 1, 1)$font_color, NA_character_)
  expect_identical(cell_style(raw, 1, 1)$font_color_ref, NA_character_)
})

test_that("number formats: built-in and custom", {
  raw <- read_styles()
  expect_identical(cell_style(raw, 1, 2)$num_format_id, 10L)
  expect_identical(cell_style(raw, 1, 2)$num_format, "0.00%")
  expect_identical(cell_style(raw, 1, 3)$num_format_id, 164L)
  expect_identical(cell_style(raw, 1, 3)$num_format, "yyyy-mm-dd")
  expect_identical(cell_style(raw, 2, 3)$num_format, "General")
  expect_identical(cell_style(raw, 4, 3)$num_format, "#,##0.00")
  raw <- read_mixcel_raw_(test_sheet("styles-palette.xlsx"))
  expect_identical(cell_style(raw, 1, 1)$num_format, "0.0")
})

test_that("borders, alignment and protection are decoded", {
  st <- cell_style(read_styles(), 0, 3)
  expect_identical(st$border_left_style, "thin")
  expect_identical(st$border_left_color, "#000000")
  expect_identical(st$border_right_style, "dashed")
  expect_identical(st$border_right_color, NA_character_)
  expect_identical(st$border_top_style, "none")
  expect_identical(st$border_bottom_style, "medium")
  expect_identical(st$border_bottom_color, "#00FF00")
  expect_identical(st$border_bottom_color_ref, "rgb:FF00FF00")
  expect_identical(st$h_align, "center")
  expect_identical(st$v_align, "top")
  expect_true(st$wrap)
  expect_identical(st$indent, 2L)
  expect_identical(st$rotation, 45L)
  expect_true(st$shrink)
  expect_false(st$locked)
  expect_true(st$hidden)

  st <- cell_style(read_styles(), 1, 1)
  expect_identical(st$h_align, "general")
  expect_identical(st$v_align, "bottom")
  expect_false(st$wrap)
  expect_true(st$locked)
  expect_false(st$hidden)
})

test_that("formatted blanks inside the area keep their style", {
  raw <- read_styles()
  # style-only cell B3
  expect_identical(raw$columns[[2]]$type[[2]], 0L)
  expect_identical(cell_style(raw, 2, 2)$fill_fg_color, "#FFFF00")
  # row 4 has <row s customFormat="1">: holes B4, C4 take it (row before col)
  expect_identical(cell_style(raw, 3, 2)$font_color_ref, "indexed:10")
  expect_identical(cell_style(raw, 3, 3)$font_color_ref, "indexed:10")
  # row 5's s has no customFormat: B5 has no style, C5 takes column C's
  expect_identical(raw$columns[[2]]$style[[4]], NA_integer_)
  expect_identical(cell_style(raw, 4, 3)$num_format, "#,##0.00")
  # header: style-only C1
  expect_identical(raw$col_names[[3]], NA_character_)
  expect_identical(cell_style(raw, 0, 3)$fill_fg_color, "#D9D9D9")
})

test_that("formatted blanks outside the values don't extend the area", {
  raw <- read_styles()
  expect_identical(raw$sheet$rows, 2:5)
  expect_identical(raw$sheet$cols, 1:3)
  df <- read_mixcel(test_sheet("styles.xlsx"))
  expect_equal(dim(df), c(4, 3))
  df <- read_mixcel(test_sheet("styles.xlsx"), skip = 1, col_names = FALSE)
  expect_equal(dim(df), c(4, 3))
})

test_that("blanks inside a `range` take cell, row and column styles", {
  raw <- read_styles(range = "A1:F7")
  expect_identical(raw$sheet$rows, 2:7)
  expect_identical(raw$sheet$cols, 1:6)
  ids <- style_ids(raw)
  fill <- function(id) raw$styles$fill_fg_color[id]
  font <- function(id) raw$styles$font_color_ref[id]
  # E2: style-only cell outside the values, inside the range
  expect_identical(fill(ids[[5]][[1]]), "#FFFF00")
  # columns E:F have a column style; D has none
  expect_identical(fill(ids[[6]][[2]]), "#FFFF00")
  expect_identical(ids[[4]][c(1, 2, 4, 5)], rep(NA_integer_, 4))
  # row 6 doesn't exist: column styles only
  expect_identical(ids[[1]][[5]], NA_integer_)
  expect_identical(raw$styles$num_format[ids[[3]][[5]]], "#,##0.00")
  # row 7: style-only A7, B7, then the row style beats the column style
  expect_identical(fill(ids[[1]][[6]]), "#FFFF00")
  expect_identical(font(ids[[3]][[6]]), "indexed:10")
  expect_identical(font(ids[[4]][[6]]), "indexed:10")
  expect_identical(font(ids[[5]][[6]]), "indexed:10")
  # header row: D1 none, E1 column style
  expect_identical(raw$header_style[[4]], NA_integer_)
  expect_identical(fill(raw$header_style[[5]]), "#FFFF00")
})

test_that("read_mixcel() output carries no style metadata", {
  df <- read_mixcel(test_sheet("styles.xlsx"))
  expect_setequal(names(attributes(df)), c("class", "row.names", "names"))
  expect_identical(df$name, c("a", "b", "c", "d"))
  expect_identical(df$value, c(0.5, NA, NA, NA))
})

test_that("files without a styles part give an empty style table", {
  raw <- read_mixcel_raw_(test_sheet("no-styles-or-sharedStrings-parts.xlsx"))
  expect_equal(nrow(raw$styles), 0)
  expect_named(raw$styles, names(style_table_schema()))
  expect_true(all(is.na(unlist(style_ids(raw)))))
})

test_that("xls has a style table with the same schema", {
  raw <- read_mixcel_raw_(test_sheet("types.xls"))
  expect_named(raw$styles, names(style_table_schema()))
  expect_identical(
    lapply(raw$styles, vctrs::vec_ptype),
    lapply(style_table_schema(), vctrs::vec_ptype)
  )
})
