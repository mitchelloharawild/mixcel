test_that("add_style() styles plain values", {
  x <- add_style("hello", font = list(bold = TRUE))
  expect_true(is_mixcel(x))
  expect_identical(cell_value(x), "hello")
  expect_identical(font_bold(x), TRUE)
  # properties not given are unknown
  expect_identical(font_name(x), NA_character_)
  expect_identical(pillar::type_sum(x), "chr~")
  expect_identical(pillar::type_sum(mixcel(42)), "dbl")
})

test_that("every property is vectorised and only distinct styles are stored", {
  x <- add_style(c(1, 2, 3), font = list(bold = c(TRUE, FALSE, TRUE), size = 12))
  expect_identical(font_bold(x), c(TRUE, FALSE, TRUE))
  expect_identical(font_size(x), c(12, 12, 12))
  st <- attr(cell_style(x)@x[[1]], "styles")
  expect_equal(nrow(st), 2)
  expect_error(add_style(1:3, font = list(bold = c(TRUE, FALSE))), "font$bold", fixed = TRUE)
})

test_that("arguments map onto the style table", {
  x <- add_style(
    1,
    font = list(name = "Arial", size = 9, italic = TRUE, strike = FALSE,
                underline = TRUE, vertalign = "subscript", color = "red"),
    fill = list(color = "#ff0"),
    border = list(style = "thin", color = "black", top = list(style = "thick")),
    align = list(horizontal = "center", vertical = "top", wrap = TRUE, indent = 2L,
                 rotation = 45L, shrink = FALSE),
    protection = list(locked = FALSE, hidden = TRUE),
    num_format = "0.00%"
  )
  st <- style_table(x)
  expect_identical(st$font_name, "Arial")
  expect_identical(st$font_size, 9)
  expect_identical(st$font_italic, TRUE)
  expect_identical(st$font_underline, "single")
  expect_identical(st$font_vertalign, "subscript")
  expect_identical(st$font_color, "#FF0000")
  expect_identical(st$font_color_ref, "rgb:FFFF0000")
  expect_identical(st$fill_pattern, "solid")
  expect_identical(st$fill_fg_color, "#FFFF00")
  expect_identical(st$border_top_style, "thick")
  expect_identical(st$border_left_style, "thin")
  expect_identical(st$border_bottom_color, "#000000")
  expect_identical(st$h_align, "center")
  expect_identical(st$v_align, "top")
  expect_identical(st$wrap, TRUE)
  expect_identical(st$indent, 2L)
  expect_identical(st$rotation, 45L)
  expect_identical(st$locked, FALSE)
  expect_identical(st$hidden, TRUE)
  expect_identical(st$num_format, "0.00%")
  expect_identical(st$num_format_id, NA_integer_)
  # an explicit pattern is kept
  expect_identical(
    fill_pattern(add_style(1, fill = list(color = "red", pattern = "gray125"))),
    "gray125"
  )
})

test_that("add_style() on read cells changes only the properties given", {
  df <- read_mixcel(mixcel_example("clippy.xlsx"))
  before <- style_table(df$value)
  x <- add_style(df$value, font = list(bold = TRUE), fill = list(color = "yellow"))
  after <- style_table(x)
  expect_identical(cell_value(x), cell_value(df$value))
  expect_true(all(after$font_bold))
  expect_identical(after$fill_fg_color, rep("#FFFF00", 4))
  changed <- c("font_bold", "fill_pattern", "fill_fg_color", "fill_fg_color_ref")
  expect_identical(after[setdiff(names(after), changed)], before[setdiff(names(before), changed)])
})

test_that("cells that share a stored value can be styled apart", {
  df <- read_mixcel(mixcel_example("clippy.xlsx"))
  r <- rep(df$name[1], 3)
  x <- add_style(r, font = list(italic = c(TRUE, FALSE, TRUE)))
  expect_identical(cell_value(x), rep("Name", 3))
  expect_identical(font_italic(x), c(TRUE, FALSE, TRUE))
  expect_identical(font_name(x), font_name(r))
})

test_that("missing values become styled blank cells", {
  x <- add_style(c(1, NA), fill = list(color = "red"))
  expect_identical(cell_value(x), c(1, NA))
  expect_identical(fill_fg_color(x), c("#FF0000", "#FF0000"))
})

test_that("add_style() works in a data frame", {
  df <- tibble::tibble(x = c("a", "b"))
  df$y <- add_style(df$x, font = list(bold = c(TRUE, FALSE)))
  df$z <- add_style("total", align = list(horizontal = "right"))[c(1, 1)]
  expect_identical(vapply(df, pillar::type_sum, ""), c(x = "chr", y = "chr~", z = "chr~"))
  expect_identical(font_bold(df$y), c(TRUE, FALSE))
})

test_that("bad arguments are errors", {
  expect_error(add_style(1, font = list(bolt = TRUE)), "bolt")
  expect_error(add_style(1, font = "bold"), "named list")
  expect_error(add_style(1, fill = list(TRUE)), "named list")
  expect_error(add_style(1, font = list(color = "notacolour")), "font$color", fixed = TRUE)
  expect_error(add_style(1, font = list(color = 1)), "colour string")
  expect_error(add_style(1, font = list(size = "big")), "font$size", fixed = TRUE)
  expect_error(add_style(1, border = list(top = list(width = 1))), "width")
})
