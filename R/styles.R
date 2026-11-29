# The style table (see _dev/readxl.md section 3) ------------------------------
#
# One row per cell format (xlsx: styles.xml <cellXfs>; xls: XF records), with
# the same flat schema for both formats. A cell's style id is a 1-based row of
# this table. The C++ readers return a named list of columns (src/Styles.h,
# StyleTable::toList()); as_style_table() coerces it to this schema, so a
# reader may leave out properties it doesn't know (they become NA).
#
# Colours are resolved to "#RRGGBB" (NA if unknown or "auto"). The raw
# reference each was resolved from is kept in the matching `*_ref` column:
# "rgb:FFFF0000", "indexed:10", "theme:4", "theme:4,tint:-0.25" or "auto".
# xls colours are palette indices, so their references are "indexed:N" (64
# and 65 are the system foreground and background) or "auto".

#' The schema of the style table
#'
#' Internal. A zero-row prototype of every column, in order. This is the one
#' place the schema is defined; keep `StyleTable::toList()` in src/Styles.h in
#' step.
#'
#' * `num_format_id` (int), `num_format` (chr: the format code, e.g.
#'   `"General"`, `"0.00%"`, `"yyyy-mm-dd"`; `NA` for unknown built-ins).
#' * `font_name` (chr), `font_size` (dbl, points), `font_bold`, `font_italic`,
#'   `font_strike` (lgl), `font_underline` (chr: `"none"`, `"single"`,
#'   `"double"`, `"singleAccounting"`, `"doubleAccounting"`), `font_vertalign`
#'   (chr: `"baseline"`, `"superscript"`, `"subscript"`), `font_color` (chr).
#' * `fill_pattern` (chr: `"none"`, `"solid"`, `"gray125"`, ...,
#'   `"gradient"`), `fill_fg_color`, `fill_bg_color` (chr). For a solid fill
#'   the cell colour is `fill_fg_color`.
#' * `border_{left,right,top,bottom}_style` (chr: `"none"`, `"thin"`, ...),
#'   `border_{left,right,top,bottom}_color` (chr).
#' * `h_align` (chr, default `"general"`), `v_align` (chr, default
#'   `"bottom"`), `wrap` (lgl), `indent` (int), `rotation` (int, degrees;
#'   255 = vertical text), `shrink` (lgl).
#' * `locked` (lgl, default `TRUE`), `hidden` (lgl).
#' * `*_color_ref` (chr): the raw colour references, one per colour column.
#'
#' @return A named list of zero-length vectors.
#' @keywords internal
#' @noRd
style_table_schema <- function() {
  chr <- character()
  lgl <- logical()
  list(
    num_format_id = integer(),
    num_format = chr,
    font_name = chr,
    font_size = double(),
    font_bold = lgl,
    font_italic = lgl,
    font_underline = chr,
    font_strike = lgl,
    font_vertalign = chr,
    font_color = chr,
    fill_pattern = chr,
    fill_fg_color = chr,
    fill_bg_color = chr,
    border_left_style = chr,
    border_left_color = chr,
    border_right_style = chr,
    border_right_color = chr,
    border_top_style = chr,
    border_top_color = chr,
    border_bottom_style = chr,
    border_bottom_color = chr,
    h_align = chr,
    v_align = chr,
    wrap = lgl,
    indent = integer(),
    rotation = integer(),
    shrink = lgl,
    locked = lgl,
    hidden = lgl,
    font_color_ref = chr,
    fill_fg_color_ref = chr,
    fill_bg_color_ref = chr,
    border_left_color_ref = chr,
    border_right_color_ref = chr,
    border_top_color_ref = chr,
    border_bottom_color_ref = chr
  )
}

# A zero-row style table
empty_style_table <- function() {
  tibble::new_tibble(style_table_schema(), nrow = 0L)
}

# Coerce a named list of columns (from C++) to the style table schema:
# columns in schema order and type, missing ones filled with NA. Unknown
# columns are an error, to catch drift between C++ and R.
as_style_table <- function(x) {
  schema <- style_table_schema()
  extra <- setdiff(names(x), names(schema))
  if (length(extra) > 0L) {
    cli::cli_abort("Unknown style table column{?s}: {.field {extra}}.")
  }
  n <- if (length(x) == 0L) 0L else vctrs::vec_size_common(!!!unname(x))
  cols <- lapply(names(schema), function(nm) {
    if (is.null(x[[nm]])) {
      vctrs::vec_init(schema[[nm]], n)
    } else {
      vctrs::vec_cast(x[[nm]], schema[[nm]], x_arg = nm)
    }
  })
  names(cols) <- names(schema)
  tibble::new_tibble(cols, nrow = n)
}

# Coerce the reader's style table to the schema, keep only the styles used by
# cells in the area read (values, blanks and header cells), and renumber every
# style id to its 1-based row in the result. If the reader returned no style
# table the raw ids are left as they are.
finalise_styles <- function(raw) {
  if (is.null(raw$styles)) {
    return(raw)
  }
  styles <- as_style_table(raw$styles)
  ids <- c(
    unlist(lapply(raw$columns, `[[`, "style"), use.names = FALSE),
    raw$header_style
  )
  used <- sort(unique(ids[!is.na(ids)]))
  # an id beyond the table (a malformed file) has no style
  used <- used[used >= 1L & used <= nrow(styles)]
  renumber <- function(x) match(x, used)
  raw$columns <- lapply(raw$columns, function(col) {
    col$style <- renumber(col$style)
    col
  })
  if (!is.null(raw$header_style)) {
    # keeps its dim
    raw$header_style[] <- renumber(raw$header_style)
  }
  raw$styles <- vctrs::vec_slice(styles, used)
  raw
}
