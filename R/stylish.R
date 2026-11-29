# Cell styles -------------------------------------------------------------------
#
# A `stylish` vector is a vctrs record of the style table (R/styles.R): one
# field per style property, one element per cell. The reader gives every cell
# a style id, a row of `raw$styles`; build_values() decodes the ids into the
# rows they point to, so styles from different sheets or workbooks combine
# without any bookkeeping.

#' Cell style vectors
#'
#' A `stylish` vector holds the formatting of spreadsheet cells: one style
#' (font, number format, fill, borders, alignment, protection) per element.
#' [read_mixcel()] attaches one to every cell; get them with [cell_style()].
#' Styles print as their font, size, flags (`b`old, `i`talic, `u`nderline,
#' `s`trikethrough) and solid fill colour, e.g. `Calibri 11 b [#FFFF00]`.
#'
#' Styles compare equal when all of their properties are. Cells without
#' formatting information have missing styles (every property `NA`).
#'
#' @param x An object.
#' @seealso [style_table()] and its accessors to get style properties.
#' @name stylish
#' @export
is_stylish <- function(x) {
  inherits(x, "mixcel_stylish")
}

# A stylish vector of `rows`, a style table (one row per element).
new_stylish <- function(rows = empty_style_table()) {
  vctrs::new_rcrd(as.list(rows), class = "mixcel_stylish")
}

# The styles of style ids `ids`, rows of the style table `styles`.
stylish_from_ids <- function(ids, styles = empty_style_table()) {
  if (any(ids < 1L | ids > nrow(styles), na.rm = TRUE)) {
    cli::cli_abort("Style ids must be rows of the style table.", call = NULL)
  }
  new_stylish(vctrs::vec_slice(styles, ids))
}

# Missing styles, for cells without formatting information.
stylish_na <- function(n) {
  vctrs::vec_init(new_stylish(), n)
}

#' Style tables and style properties
#'
#' `style_table()` returns the formatting of each cell as a tibble, one row
#' per element of `x` and one column per style property (see Details). The
#' accessors return a single property.
#'
#' Properties:
#' * `num_format_id`, `num_format`: the number format, e.g. `"General"`,
#'   `"0.00%"`, `"yyyy-mm-dd"`.
#' * `font_name`, `font_size` (points), `font_bold`, `font_italic`,
#'   `font_strike`, `font_underline` (`"none"`, `"single"`, `"double"`, ...),
#'   `font_vertalign`, `font_color`.
#' * `fill_pattern` (`"none"`, `"solid"`, ...), `fill_fg_color`,
#'   `fill_bg_color`. A solid fill's colour is `fill_fg_color`.
#' * `border_{left,right,top,bottom}_style` and `_color`.
#' * `h_align`, `v_align`, `wrap`, `indent`, `rotation`, `shrink`.
#' * `locked`, `hidden`.
#' * `*_color_ref`: the raw colour references the colours were resolved from.
#'
#' Colours are `"#RRGGBB"`, or `NA` when unknown or automatic. Cells without
#' formatting information have `NA` for every property.
#'
#' @param x A [stylish] vector, or a [mixcel] vector (its [cell_style()]).
#' @return `style_table()`: a tibble with `length(x)` rows. The accessors: a
#'   vector of length `length(x)`.
#' @examples
#' df <- read_mixcel(mixcel_example("clippy.xlsx"))
#' style_table(df$value)
#' font_name(df$value)
#' @export
style_table <- function(x) {
  if (is_mixcel(x)) {
    x <- cell_style(x)
  }
  if (!is_stylish(x)) {
    cli::cli_abort("{.arg x} must be a {.cls stylish} or {.cls mixcel} vector.")
  }
  tibble::new_tibble(vctrs::vec_data(x))
}

style_field <- function(field) {
  force(field)
  function(x) style_table(x)[[field]]
}

#' @rdname style_table
#' @export
num_format <- style_field("num_format")
#' @rdname style_table
#' @export
font_name <- style_field("font_name")
#' @rdname style_table
#' @export
font_size <- style_field("font_size")
#' @rdname style_table
#' @export
font_bold <- style_field("font_bold")
#' @rdname style_table
#' @export
font_italic <- style_field("font_italic")
#' @rdname style_table
#' @export
font_underline <- style_field("font_underline")
#' @rdname style_table
#' @export
font_strike <- style_field("font_strike")
#' @rdname style_table
#' @export
font_color <- style_field("font_color")
#' @rdname style_table
#' @export
fill_pattern <- style_field("fill_pattern")
#' @rdname style_table
#' @export
fill_fg_color <- style_field("fill_fg_color")
#' @rdname style_table
#' @export
fill_bg_color <- style_field("fill_bg_color")

# Printing ---------------------------------------------------------------------

#' @export
format.mixcel_stylish <- function(x, ...) {
  format_style_rows(vctrs::vec_data(x))
}

# "Calibri 11 b [#FFFF00]": font, size, b(old) i(talic) u(nderline)
# s(trikethrough), and the fill colour of a solid fill.
format_style_rows <- function(s) {
  flags <- paste0(
    ifelse(s$font_bold %in% TRUE, "b", ""),
    ifelse(s$font_italic %in% TRUE, "i", ""),
    ifelse(!is.na(s$font_underline) & s$font_underline != "none", "u", ""),
    ifelse(s$font_strike %in% TRUE, "s", "")
  )
  out <- paste0(
    ifelse(is.na(s$font_name), "", s$font_name),
    ifelse(is.na(s$font_size), "", paste0(" ", format(s$font_size, trim = TRUE))),
    ifelse(nzchar(flags), paste0(" ", flags), "")
  )
  fill <- s$fill_pattern %in% "solid" & !is.na(s$fill_fg_color)
  out[fill] <- paste0(out[fill], " [", s$fill_fg_color[fill], "]")
  out <- trimws(out)
  out[!nzchar(out)] <- "<style>"
  out[rowSums(!is.na(as.data.frame(s))) == 0L] <- NA_character_
  out
}

# Apply each cell's style to its text with crayon: font colour, solid fill as
# the background colour, bold, italic, underline and strikethrough. A no-op
# where the console has no colours (crayon::has_color()), e.g. in tests.
# Black text without a fill is left in the console's colour, as Excel's
# default black font would be unreadable on a dark background.
style_text <- function(text, style) {
  if (!crayon::has_color() || length(text) == 0L) {
    return(text)
  }
  s <- vctrs::vec_data(style)
  fill <- !is.na(s$fill_pattern) & s$fill_pattern != "none" & !is.na(s$fill_fg_color)
  color <- !is.na(s$font_color) & (toupper(s$font_color) != "#000000" | fill)
  underline <- !is.na(s$font_underline) & s$font_underline != "none"
  for (i in seq_along(text)) {
    if (is.na(text[[i]])) next
    out <- text[[i]]
    if (color[[i]]) out <- ansi_color(s$font_color[[i]])(out)
    if (fill[[i]]) out <- ansi_color(s$fill_fg_color[[i]], bg = TRUE)(out)
    if (s$font_bold[[i]] %in% TRUE) out <- crayon::bold(out)
    if (s$font_italic[[i]] %in% TRUE) out <- crayon::italic(out)
    if (underline[[i]]) out <- crayon::underline(out)
    if (s$font_strike[[i]] %in% TRUE) out <- crayon::strikethrough(out)
    text[[i]] <- out
  }
  text
}

# A crayon style for a "#RRGGBB" colour, ignoring colours crayon can't use.
ansi_color <- function(color, bg = FALSE) {
  tryCatch(crayon::make_style(color, bg = bg), error = function(e) identity)
}

#' @export
vec_ptype_full.mixcel_stylish <- function(x, ...) "stylish"

#' @export
vec_ptype_abbr.mixcel_stylish <- function(x, ...) "style"

#' @export
obj_str_data.mixcel_stylish <- function(x, ...) {
  shown <- format(x)
  shown[is.na(shown)] <- "<NA>"
  cat(" ", paste(shown, collapse = ", "), "\n", sep = "")
  invisible(x)
}

# vctrs ------------------------------------------------------------------------

#' @export
vec_ptype2.mixcel_stylish.mixcel_stylish <- function(x, y, ...) new_stylish()

#' @export
vec_cast.mixcel_stylish.mixcel_stylish <- function(x, to, ...) x

# Styles are equal when their properties are, so `==`, `vec_equal()`,
# `unique()` and joins compare formatting. They have no order.
#' @export
vec_proxy_equal.mixcel_stylish <- function(x, ...) {
  style_key(vctrs::vec_data(x))
}

#' @export
vec_proxy_compare.mixcel_stylish <- function(x, ...) {
  cli::cli_abort("Ordering is not supported for cell styles.", call = NULL)
}

# One string per style row, for equality: properties that are NA (e.g. an
# unset colour) compare equal, and only missing styles (every property NA)
# are NA.
style_key <- function(rows) {
  missing <- rowSums(!is.na(as.data.frame(rows))) == 0L
  cols <- lapply(rows, function(col) {
    col <- as.character(col)
    col[is.na(col)] <- "\u2205"
    col
  })
  key <- do.call(paste, c(unname(cols), sep = "\u001f"))
  key[missing] <- NA_character_
  key
}

