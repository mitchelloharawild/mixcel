# Cell styles as a vecvec ------------------------------------------------------
#
# A cell's style is a row of the style table (R/styles.R): the reader gives
# every cell a style id, a 1-based row of `raw$styles`.
#
# * `xl_style` is the inner type: a vctrs vector of style ids, carrying the
#   style table they point into as the `styles` attribute (like the levels of
#   a factor). All cells read from one sheet share one table.
# * `stylish` is the vecvec container (S7 subclass of `vecvec::class_vecvec`).
#   vecvec stores vectors of the same type together, and two `xl_style`s are
#   the same type only when their tables are identical, so styles from
#   different tables (e.g. different workbooks) sit side by side in one vector.
#
# Everything a user sees (printing, `==`, `unique()`, `style_table()` and the
# accessors) works on the decoded style table, so it doesn't matter which
# table a cell's style id points into.

# Inner type -------------------------------------------------------------------

new_xl_style <- function(x = integer(), styles = empty_style_table()) {
  x <- vctrs::vec_cast(x, integer())
  if (any(x < 1L | x > nrow(styles), na.rm = TRUE)) {
    cli::cli_abort("Style ids must be rows of the style table.", call = NULL)
  }
  vctrs::new_vctr(x, styles = styles, class = "xl_style", inherit_base_type = FALSE)
}

xl_style_table <- function(x) attr(x, "styles", exact = TRUE)

# One row of the style table per element (all `NA` for missing styles).
xl_style_rows <- function(x) {
  vctrs::vec_slice(xl_style_table(x), vctrs::vec_data(x))
}

#' @export
format.xl_style <- function(x, ...) {
  format_style_rows(xl_style_rows(x))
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

#' @export
vec_ptype_abbr.xl_style <- function(x, ...) "xl_style"

# Styles of one table combine; styles of different tables don't (they are
# kept apart by `stylish`).
#' @export
vec_ptype2.xl_style.xl_style <- function(x, y, ..., x_arg = "", y_arg = "") {
  if (!identical(xl_style_table(x), xl_style_table(y))) {
    vctrs::stop_incompatible_type(
      x, y, x_arg = x_arg, y_arg = y_arg,
      details = "Their style tables differ; combine them as `stylish` vectors."
    )
  }
  new_xl_style(styles = xl_style_table(x))
}

#' @export
vec_cast.xl_style.xl_style <- function(x, to, ..., x_arg = "", to_arg = "") {
  if (!identical(xl_style_table(x), xl_style_table(to))) {
    vctrs::stop_incompatible_cast(x, to, x_arg = x_arg, to_arg = to_arg)
  }
  x
}

# Styles only support (in)equality, compared on their decoded properties, so
# equal formatting is equal whichever table it comes from. vecvec's Ops pairs
# up the parts of two stylish vectors and calls this on each pair.
#' @export
Ops.xl_style <- function(e1, e2) {
  if (!.Generic %in% c("==", "!=")) {
    cli::cli_abort("{.code {(.Generic)}} is not supported for cell styles.", call = NULL)
  }
  eq <- vctrs::vec_equal(xl_style_rows(e1), xl_style_rows(e2), na_equal = TRUE)
  eq[is.na(vctrs::vec_data(e1)) | is.na(vctrs::vec_data(e2))] <- NA
  if (.Generic == "==") eq else !eq
}

# Styles aren't numbers: no maths, but is.nan()/is.finite()/is.infinite()
# answer as for any non-numeric vector (waldo and testthat call is.nan()).
#' @exportS3Method vctrs::vec_math
vec_math.xl_style <- function(.fn, .x, ...) {
  switch(.fn,
    is.nan = ,
    is.infinite = rep(FALSE, length(.x)),
    is.finite = !is.na(vctrs::vec_data(.x)),
    cli::cli_abort("{.fn {(.fn)}} is not supported for cell styles.", call = NULL)
  )
}

# Container --------------------------------------------------------------------

#' Cell style vectors
#'
#' A `stylish` vector holds the formatting of spreadsheet cells: one style
#' (font, number format, fill, borders, alignment, protection) per element.
#' [read_mixcel()] attaches one to every cell; get them with [cell_style()].
#' Styles print as their font, size, flags (`b`old, `i`talic, `u`nderline,
#' `s`trikethrough) and solid fill colour, e.g. `Calibri 11 b [#FFFF00]`.
#'
#' `class_stylish` is the S7 class, a subclass of [vecvec::class_vecvec].
#'
#' @seealso [style_table()] and its accessors to get style properties.
#' @name stylish
#' @usage NULL
#' @export
class_stylish <- S7::new_class("stylish", parent = vecvec::class_vecvec)

# A stylish vector of style ids into `styles`.
new_stylish <- function(x = integer(), styles = empty_style_table()) {
  class_stylish(list(new_xl_style(x, styles)))
}

#' @rdname stylish
#' @param x An object.
#' @export
is_stylish <- function(x) {
  S7::S7_inherits(x, class_stylish)
}

# Missing styles, for cells without formatting information.
stylish_na <- function(n) {
  new_stylish(rep(NA_integer_, n))
}

# The position of each element of a vecvec in `vctrs::vec_c(!!!x@x)` (`NA`
# for elements without a value). vecvec applies `.f` to `x@x` in order.
vecvec_positions <- function(x) {
  if (length(x) == 0L) {
    return(integer())
  }
  offset <- 0L
  pos <- vecvec::vecvec_apply(x, function(part) {
    n <- vctrs::vec_size(part)
    out <- offset + seq_len(n)
    offset <<- offset + n
    out
  })
  vecvec::unvecvec(pos, ptype = integer())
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
  rows <- lapply(x@x, xl_style_rows)
  vctrs::vec_slice(
    vctrs::vec_rbind(empty_style_table(), !!!rows),
    vecvec_positions(x)
  )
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

#' @exportS3Method vctrs::vec_ptype_full "mixcel::stylish"
`vec_ptype_full.mixcel::stylish` <- function(x, ...) "stylish"

#' @exportS3Method vctrs::vec_ptype_abbr "mixcel::stylish"
`vec_ptype_abbr.mixcel::stylish` <- function(x, ...) "style"

# One entry per cell, shown as printed, instead of vecvec's internal parts.
#' @exportS3Method utils::str "mixcel::stylish"
`str.mixcel::stylish` <- function(object, ..., indent.str = " ", list.len = 99L) {
  n <- length(object)
  cat("<stylish> List of ", n, "\n", sep = "")
  shown <- format(object[seq_len(min(n, list.len))])
  shown[is.na(shown)] <- "<NA>"
  if (length(shown)) cat(paste0(indent.str, "$ : ", shown, "\n"), sep = "")
  if (n > list.len) cat(indent.str, " [list output truncated]\n", sep = "")
  invisible()
}

# vctrs ------------------------------------------------------------------------

# Registered in .onLoad() with vecvec::vecvec_register(). An empty container
# holds no types and means "styles of any table".
vec_ptype2_stylish <- function(x, y, ...) class_stylish()

# Missing values become missing styles.
vec_cast_to_stylish <- function(x, to, ...) {
  if (is_stylish(x)) {
    return(x)
  }
  if (is_bare_missing(x)) {
    return(stylish_na(length(x)))
  }
  vctrs::stop_incompatible_cast(x, to, x_arg = "", to_arg = "")
}

is_bare_missing <- function(x) is.logical(x) && !is.object(x) && all(is.na(x))

# A single table's styles can join a stylish vector.
#' @exportS3Method vctrs::vec_ptype2 "mixcel::stylish.xl_style"
`vec_ptype2.mixcel::stylish.xl_style` <- function(x, y, ...) class_stylish()

#' @exportS3Method vctrs::vec_ptype2 "xl_style.mixcel::stylish"
`vec_ptype2.xl_style.mixcel::stylish` <- function(x, y, ...) class_stylish()

#' @exportS3Method vctrs::vec_cast "mixcel::stylish.xl_style"
`vec_cast.mixcel::stylish.xl_style` <- function(x, to, ...) {
  vecvec::vecvec_cast(class_stylish(list(x)), to)
}

# Styles are equal when their decoded properties are, whichever table they
# point into, so `vec_equal()`, `vec_match()`, `unique()` and joins compare
# formatting.
#' @exportS3Method vctrs::vec_proxy_equal "mixcel::stylish"
`vec_proxy_equal.mixcel::stylish` <- function(x, ...) {
  style_key(style_table(x))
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

#' @exportS3Method base::duplicated "mixcel::stylish"
`duplicated.mixcel::stylish` <- function(x, incomparables = FALSE, ...) {
  duplicated(style_table(x), incomparables = incomparables, ...)
}

# vecvec stores other inputs to c() as parts unchanged, so cast them first.
# A single style is a length-1 stylish vector.
#' @exportS3Method base::`[[` "mixcel::stylish"
`[[.mixcel::stylish` <- function(x, i, ...) {
  vctrs::vec_slice(x, vctrs::vec_as_location2(i, length(x), names(x)))
}

#' @exportS3Method base::c "mixcel::stylish"
`c.mixcel::stylish` <- function(...) {
  dots <- lapply(unname(rlang::list2(...)), vec_cast_to_stylish, to = class_stylish())
  vctrs::vec_c(!!!dots)
}
