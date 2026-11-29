# Cell styles as a vecvec ------------------------------------------------------
#
# Modelled on mixtime (time.R / 00_classes.R / mixtime.R):
#
# * `xl_style` is the S7 *inner* class: a vector of 1-based indices into a
#   decoded style table held in the `@styles` property (cf. mixtime's
#   `mt_time` with its `@chronon`). Backends subclass it (`xl_style_xls`,
#   later `xl_style_xlsx`) so behaviour can dispatch on where styles came from.
# * `class_stylish` is the vecvec *container*. vecvec merges adjacent parts
#   only when `identical(x[0], y[0])`, so cells from the same workbook share
#   one part while cells from different workbooks/backends sit side by side.
#
# What libxls gives us (xlsWorkBook / xlsWorkSheet)
# -------------------------------------------------
# * pWB->xfs.xf[]         font, format, type, align, rotation, ident,
#                         usedattr, linestyle, linecolor, groundcolor
# * pWB->fonts.font[]     height (twips), flag, color, bold, escapement,
#                         underline, family, charset, name
# * pWB->formats.format[] index, value (custom formats only, index >= 164)
# * cell->xf / colspan / rowspan / isHidden, row->height, colinfo widths
#
# What libxls does NOT keep (ignored, or only printed in debug mode):
# * NOTE / OBJ / TXO -> cell notes/comments
# * PALETTE          -> custom colours (default palette assumed below)
# * STYLE            -> named styles ("Good", "Heading 1")
# * HYPERREF         -> hyperlinks

# Inner class ------------------------------------------------------------------

# Lightweight S3 carrier for the index data, so S7 objects can be subset
# (S7 base-type parents are not subsettable). Mirrors mixtime's `mt_data`.
xl_style_data <- S7::new_S3_class(
  "xl_style_data",
  constructor = function(.data = integer()) {
    structure(as.integer(.data), class = "xl_style_data")
  },
  validator = function(self) {
    if (!is.integer(self)) "must be an integer vector of style indices"
  }
)

style_data <- function(x = integer()) {
  structure(as.integer(x), class = "xl_style_data")
}

#' Cell style vector classes
#'
#' `xl_style` is the base S7 class for the parts of a [stylish] vector: an
#' integer index for each cell into the decoded style table `@styles` (one row
#' per distinct cell format in the workbook). `xl_style_xls` holds styles read
#' from `.xls` files with libxls.
#'
#' @param .data Integer (1-based) row indices into `styles`.
#' @param styles A data frame with one row per distinct cell format.
#'
#' @name xl_style-class
#' @export
xl_style <- S7::new_class(
  "xl_style",
  parent = xl_style_data,
  properties = list(
    styles = S7::class_data.frame
  ),
  validator = function(self) {
    i <- unclass(S7::S7_data(self))
    if (any(i < 1L | i > nrow(self@styles), na.rm = TRUE)) {
      "indices must refer to rows of @styles"
    }
  }
)

#' @rdname xl_style-class
#' @export
xl_style_xls <- S7::new_class("xl_style_xls", parent = xl_style)

# Keep `@styles` when vctrs/vecvec slice and rebuild the parts.

#' @importFrom vctrs vec_restore
#' @export
S7::method(vec_restore, xl_style) <- function(x, to, ...) {
  attributes(x) <- attributes(to)
  x
}

#' @export
S7::method(`[`, xl_style) <- function(x, i, ...) {
  S7::S7_data(x) <- S7::S7_data(x)[i]
  x
}

#' @export
S7::method(`[[`, xl_style) <- function(x, i, ...) {
  S7::S7_data(x) <- S7::S7_data(x)[[i]]
  x
}

#' @method [<- mixcel::xl_style
#' @export
`[<-.mixcel::xl_style` <- function(x, i, value) {
  check_same_styles(x, value)
  data <- S7::S7_data(x)
  data[i] <- S7::S7_data(value)
  S7::S7_data(x) <- data
  x
}

#' @method [[<- mixcel::xl_style
#' @export
`[[<-.mixcel::xl_style` <- function(x, i, value) {
  check_same_styles(x, value)
  data <- S7::S7_data(x)
  data[[i]] <- S7::S7_data(value)
  S7::S7_data(x) <- data
  x
}

#' @export
S7::method(rep, xl_style) <- function(x, ...) {
  S7::S7_data(x) <- rep(S7::S7_data(x), ...)
  x
}

#' @export
S7::method(c, xl_style) <- function(...) {
  dots <- list(...)
  x <- dots[[1L]]
  lapply(dots[-1L], check_same_styles, x = x)
  S7::S7_data(x) <- style_data(unlist(lapply(dots, function(d) unclass(S7::S7_data(d)))))
  x
}

check_same_styles <- function(x, value) {
  if (!identical(x@styles, value@styles)) {
    cli::cli_abort("Can't combine cell styles from different style tables.", call. = NULL)
  }
}

# Styles support only (in)equality, compared on decoded attributes so equal
# formatting from different workbooks is equal. vecvec's Ops pairs up parts
# and calls this on each pair.
#' @method Ops mixcel::xl_style
#' @export
`Ops.mixcel::xl_style` <- function(e1, e2) {
  if (!.Generic %in% c("==", "!=")) {
    cli::cli_abort("{.fn {(.Generic)}} is not supported for cell styles.", call = NULL)
  }
  eq <- vctrs::vec_equal(style_table(e1), style_table(e2), na_equal = TRUE)
  if (.Generic == "==") eq else !eq
}

#' @export
S7::method(format, xl_style) <- function(x, ...) {
  s <- style_table(x)
  flags <- paste0(
    ifelse(s$font_bold %in% TRUE, "b", ""),
    ifelse(s$font_italic %in% TRUE, "i", ""),
    ifelse(s$font_underline %in% TRUE, "u", "")
  )
  out <- paste0(s$font_name, " ", s$font_size, ifelse(nzchar(flags), paste0(" ", flags), ""))
  out <- ifelse(is.na(s$fill_colour), out, paste0(out, " [", s$fill_colour, "]"))
  out[is.na(unclass(S7::S7_data(x)))] <- NA_character_
  out
}

#' Decoded style table for each cell
#'
#' Returns one row per element of `x`, with a column for each style
#' attribute (font, number format, alignment, borders, fill).
#'
#' @param x A [stylish] vector (or one of its `xl_style` parts).
#' @param ... Unused.
#'
#' @return A data frame with `length(x)` rows.
#' @export
style_table <- S7::new_generic("style_table", "x")

S7::method(style_table, xl_style) <- function(x, ...) {
  vctrs::vec_slice(x@styles, unclass(S7::S7_data(x)))
}

# Container --------------------------------------------------------------------

#' Base S7 class for stylish vectors
#'
#' `class_stylish` inherits from [vecvec::class_vecvec]; its parts are
#' [xl_style] vectors. End users should prefer [new_stylish()] or a reader
#' function.
#'
#' @importFrom vecvec class_vecvec
#' @usage NULL
#' @export
class_stylish <- S7::new_class(
  "stylish",
  parent = class_vecvec
)

#' Constructor for stylish vectors
#'
#' @param x An [xl_style] vector to wrap.
#' @return A `stylish` vector.
#' @export
new_stylish <- function(x = xl_style()) {
  stopifnot(S7::S7_inherits(x, xl_style))
  class_stylish(list(x))
}

#' Check if an object is a stylish vector
#' @param x An object to test.
#' @export
is_stylish <- function(x) {
  S7::S7_inherits(x, class_stylish)
}

S7::method(style_table, class_stylish) <- function(x, ...) {
  parts <- lapply(x@x, style_table)
  vctrs::vec_slice(vctrs::vec_rbind(!!!parts), S7::S7_data(x))
}

#' Style attribute accessors
#'
#' @param x A [stylish] vector.
#' @name style-accessors
NULL

style_field <- function(x, field) style_table(x)[[field]]

#' @rdname style-accessors
#' @export
font_name <- function(x) style_field(x, "font_name")
#' @rdname style-accessors
#' @export
font_size <- function(x) style_field(x, "font_size")
#' @rdname style-accessors
#' @export
font_bold <- function(x) style_field(x, "font_bold")
#' @rdname style-accessors
#' @export
font_italic <- function(x) style_field(x, "font_italic")
#' @rdname style-accessors
#' @export
font_colour <- function(x) style_field(x, "font_colour")
#' @rdname style-accessors
#' @export
fill_colour <- function(x) style_field(x, "fill_colour")
#' @rdname style-accessors
#' @export
num_format <- function(x) style_field(x, "num_format")

# vctrs ------------------------------------------------------------------------

#' @importFrom vctrs vec_ptype_full
#' @export
S7::method(vec_ptype_full, class_stylish) <- function(x, ...) "stylish"

#' @importFrom vctrs vec_ptype_abbr
#' @export
S7::method(vec_ptype_abbr, class_stylish) <- function(x, ...) "style"

# Two stylish vectors keep every part type side by side.
vec_ptype2_stylish <- function(x, y, ...) {
  if (is_stylish(x) && is_stylish(y)) {
    return(class_stylish(x = c(x@x, y@x), i = integer()))
  }
  if (is_stylish(x) && is_all_na(y)) return(x[0])
  if (is_stylish(y) && is_all_na(x)) return(y[0])
  vctrs::stop_incompatible_type(x, y, x_arg = "", y_arg = "")
}

# Only stylish vectors and missing values can become stylish; missing values
# take the first part type of `to` (or an empty style table) with NA indices.
vec_cast_to_stylish <- function(x, to, ...) {
  if (is_stylish(x)) return(x)
  if (is_all_na(x)) {
    part <- if (length(to@x)) to@x[[1L]][0] else xl_style()
    S7::S7_data(part) <- style_data(rep(NA_integer_, length(x)))
    return(new_stylish(part))
  }
  vctrs::stop_incompatible_cast(x, to, x_arg = "", to_arg = "")
}

is_all_na <- function(x) is.logical(x) && !is.object(x) && all(is.na(x))

# Equal styles compare equal across workbooks (by decoded attributes, not by
# index), so `==`, `unique()` and `vec_match()` group identical formatting.
#' @importFrom vctrs vec_proxy_equal
S7::method(vec_proxy_equal, class_stylish) <- function(x, ...) {
  style_table(x)
}


# vecvec's unique() is `x[!duplicated(x)]` but base duplicated() would see the
# raw part indices, so compare decoded styles instead.
#' @method duplicated mixcel::stylish
#' @export
`duplicated.mixcel::stylish` <- function(x, incomparables = FALSE, ...) {
  duplicated(style_table(x), incomparables = incomparables, ...)
}

# vecvec stores non-vecvec inputs as new parts unchanged, so cast them first.
S7::method(c, class_stylish) <- function(...) {
  dots <- unname(rlang::list2(...))
  is_st <- vapply(dots, is_stylish, logical(1L))
  to <- vctrs::vec_ptype_common(!!!dots[is_st])
  dots[!is_st] <- lapply(dots[!is_st], vec_cast_to_stylish, to = to)
  do.call(utils::getS3method("c", "vecvec::vecvec"), dots)
}

#' @export
`[<-.mixcel::stylish` <- function(x, i, ..., value) {
  if (!is_stylish(value)) value <- vec_cast_to_stylish(value, to = vctrs::vec_ptype(x))
  NextMethod()
}

#' @export
`[[<-.mixcel::stylish` <- function(x, i, ..., value) {
  if (!is_stylish(value)) value <- vec_cast_to_stylish(value, to = vctrs::vec_ptype(x))
  NextMethod()
}

# libxls decoding --------------------------------------------------------------

#' Construct a stylish vector from libxls tables
#'
#' @param xf Integer XF index for each cell (0-based, as in libxls `cell->xf`).
#' @param xf_table,font_table,format_table Data frames of the raw libxls
#'   `st_xf_data`, `st_font_data` and `st_format_data` structs, with columns
#'   named after the struct fields.
#' @noRd
stylish_xls <- function(xf, xf_table, font_table, format_table) {
  styles <- decode_xls_styles(xf_table, font_table, format_table)
  new_stylish(xl_style_xls(style_data(xf + 1L), styles = styles))
}

# DWORD fields can exceed .Machine$integer.max, so work in doubles.
xls_bits <- function(x, from, n) {
  (as.double(x) %/% 2^from) %% 2^n
}

# Default BIFF8 palette (indices 8-63); 0-7 duplicate 8-15.
xls_default_palette <- c(
  "#000000", "#FFFFFF", "#FF0000", "#00FF00", "#0000FF", "#FFFF00", "#FF00FF", "#00FFFF",
  "#800000", "#008000", "#000080", "#808000", "#800080", "#008080", "#C0C0C0", "#808080",
  "#9999FF", "#993366", "#FFFFCC", "#CCFFFF", "#660066", "#FF8080", "#0066CC", "#CCCCFF",
  "#000080", "#FF00FF", "#FFFF00", "#00FFFF", "#800080", "#800000", "#008080", "#0000FF",
  "#00CCFF", "#CCFFFF", "#CCFFCC", "#FFFF99", "#99CCFF", "#FF99CC", "#CC99FF", "#FFCC99",
  "#3366FF", "#33CCCC", "#99CC00", "#FFCC00", "#FF9900", "#FF6600", "#666699", "#969696",
  "#003366", "#339966", "#003300", "#333300", "#993300", "#993366", "#333399", "#333333"
)

xls_colour <- function(idx, palette = xls_default_palette) {
  idx <- as.integer(idx)
  out <- rep(NA_character_, length(idx))
  low <- !is.na(idx) & idx < 8L
  idx[low] <- idx[low] + 8L
  ok <- !is.na(idx) & idx >= 8L & idx <= 63L # 64 / 0x7FFF = system/automatic
  out[ok] <- palette[idx[ok] - 7L]
  out
}

# Built-in number formats (not stored as FORMAT records).
xls_builtin_formats <- c(
  `0` = "General", `1` = "0", `2` = "0.00", `3` = "#,##0", `4` = "#,##0.00",
  `9` = "0%", `10` = "0.00%", `11` = "0.00E+00", `12` = "# ?/?", `13` = "# ??/??",
  `14` = "m/d/yy", `15` = "d-mmm-yy", `16` = "d-mmm", `17` = "mmm-yy",
  `18` = "h:mm AM/PM", `19` = "h:mm:ss AM/PM", `20` = "h:mm", `21` = "h:mm:ss",
  `22` = "m/d/yy h:mm", `37` = "#,##0 ;(#,##0)", `38` = "#,##0 ;[Red](#,##0)",
  `39` = "#,##0.00;(#,##0.00)", `40` = "#,##0.00;[Red](#,##0.00)",
  `45` = "mm:ss", `46` = "[h]:mm:ss", `47` = "mmss.0", `48` = "##0.0E+0", `49` = "@"
)

xls_halign <- c("general", "left", "center", "right", "fill", "justify",
                "center_across", "distributed")
xls_valign <- c("top", "center", "bottom", "justify", "distributed")
xls_border <- c("none", "thin", "medium", "dashed", "dotted", "thick", "double",
                "hair", "medium_dashed", "dash_dot", "medium_dash_dot",
                "dash_dot_dot", "medium_dash_dot_dot", "slant_dash_dot")

# One row per XF record.
decode_xls_styles <- function(xf, font, format) {
  # BIFF quirk: font index 4 is never written, so record indices >= 4 are
  # shifted down by one. libxls stores fonts in record order (0-based).
  font_i <- xf$font + ifelse(xf$font >= 4, 0L, 1L)
  f <- font[font_i, , drop = FALSE]

  fmt_lookup <- c(xls_builtin_formats, stats::setNames(format$value, format$index))
  fill_pattern <- xls_bits(xf$linecolor, 26, 6)

  data.frame(
    # font
    font_name      = f$name,
    font_size      = f$height / 20,
    font_bold      = f$bold >= 700,
    font_italic    = xls_bits(f$flag, 1, 1) == 1,
    font_strike    = xls_bits(f$flag, 3, 1) == 1,
    font_underline = f$underline != 0,
    font_colour    = xls_colour(f$color),
    # number format
    num_format     = unname(fmt_lookup[as.character(xf$format)]),
    is_date        = xls_is_date_xf(xf$format, format),
    # protection
    locked         = xls_bits(xf$type, 0, 1) == 1,
    formula_hidden = xls_bits(xf$type, 1, 1) == 1,
    # alignment
    h_align        = xls_halign[xls_bits(xf$align, 0, 3) + 1],
    wrap           = xls_bits(xf$align, 3, 1) == 1,
    v_align        = xls_valign[xls_bits(xf$align, 4, 3) + 1],
    rotation       = as.integer(xf$rotation),
    indent         = as.integer(xls_bits(xf$ident, 0, 4)),
    shrink         = xls_bits(xf$ident, 4, 1) == 1,
    # borders
    border_left    = xls_border[xls_bits(xf$linestyle, 0, 4) + 1],
    border_right   = xls_border[xls_bits(xf$linestyle, 4, 4) + 1],
    border_top     = xls_border[xls_bits(xf$linestyle, 8, 4) + 1],
    border_bottom  = xls_border[xls_bits(xf$linestyle, 12, 4) + 1],
    # fill
    fill_pattern   = as.integer(fill_pattern),
    fill_colour    = ifelse(
      fill_pattern == 0, NA_character_,
      xls_colour(xls_bits(xf$groundcolor, 0, 7))
    ),
    stringsAsFactors = FALSE
  )
}
