# Styling cells from R ---------------------------------------------------------
#
# add_style() sets style properties (columns of the style table, R/styles.R)
# on cells. The arguments group the properties as Excel's Format Cells
# dialog does (font, fill, border, alignment, protection, number format) and
# map onto the flat style table columns, e.g. `font = list(bold = TRUE)` sets
# `font_bold`.

# Argument name -> style table column, per group.
style_arg_columns <- list(
  font = c(
    name = "font_name", size = "font_size", bold = "font_bold",
    italic = "font_italic", underline = "font_underline",
    strike = "font_strike", vertalign = "font_vertalign", color = "font_color"
  ),
  fill = c(
    pattern = "fill_pattern", color = "fill_fg_color",
    fg_color = "fill_fg_color", bg_color = "fill_bg_color"
  ),
  align = c(
    horizontal = "h_align", vertical = "v_align", wrap = "wrap",
    indent = "indent", rotation = "rotation", shrink = "shrink"
  ),
  protection = c(locked = "locked", hidden = "hidden")
)
border_sides <- c("left", "right", "top", "bottom")

#' Style cells
#'
#' `add_style()` sets the formatting of cells. Given plain values, it returns
#' them as styled [mixcel] cells; given a [mixcel] vector (e.g. a column read
#' by [read_mixcel()]), it changes only the properties given and keeps the
#' rest of each cell's style. Use it in `dplyr::mutate()` like any vector
#' function.
#'
#' Every property is vectorised: give one value for all cells, or one per
#' cell. Properties not given are unchanged (`NA`, unknown, for plain values).
#' See [style_table()] for what each property means. Colours are
#' `"#RRGGBB"` strings or R colour names (e.g. `"red"`).
#'
#' @param x A vector of values, or a [mixcel] vector.
#' @param font A list of font properties: `name`, `size` (points), `bold`,
#'   `italic`, `strike` (logical), `underline` (`TRUE`/`FALSE`, or `"none"`,
#'   `"single"`, `"double"`, ...), `vertalign` (`"baseline"`,
#'   `"superscript"`, `"subscript"`), `color`.
#' @param fill A list of fill properties: `color` (the colour of a solid
#'   fill; sets `pattern` to `"solid"` unless given), `pattern` (`"none"`,
#'   `"solid"`, `"gray125"`, ...), `fg_color`, `bg_color`.
#' @param border A list of border properties: `style` (`"none"`, `"thin"`,
#'   `"medium"`, `"thick"`, `"dashed"`, ...) and `color` for all four sides,
#'   and/or `left`, `right`, `top`, `bottom`, each a list of `style` and
#'   `color` for that side.
#' @param align A list of alignment properties: `horizontal` (`"general"`,
#'   `"left"`, `"center"`, `"right"`, ...), `vertical` (`"top"`, `"center"`,
#'   `"bottom"`, ...), `wrap`, `shrink` (logical), `indent`, `rotation`
#'   (integer, degrees).
#' @param protection A list of `locked` and `hidden` (logical).
#' @param num_format A number format code, e.g. `"0.00%"` or `"yyyy-mm-dd"`.
#' @return A [mixcel] vector of the values in `x` with the styles set.
#' @examples
#' add_style("hello", font = list(bold = TRUE))
#' add_style(c(1, 2, 3), fill = list(color = c("yellow", NA, "#FF0000")))
#'
#' # Change one property of cells read from a file, keeping the rest
#' df <- read_mixcel(mixcel_example("clippy.xlsx"))
#' df$value <- add_style(df$value, font = list(bold = TRUE))
#' df
#' style_table(df$value)[c("font_name", "font_size", "font_bold")]
#' @export
add_style <- function(x, font = NULL, fill = NULL, border = NULL, align = NULL,
                      protection = NULL, num_format = NULL) {
  props <- style_props(
    font = font, fill = fill, border = border, align = align,
    protection = protection, num_format = num_format
  )
  cells <- if (is_mixcel(x)) x else new_mixcel(x)
  n <- length(cells)
  rows <- style_table(cells)
  for (col in names(props)) {
    arg <- style_arg_label(col)
    value <- vctrs::vec_recycle(props[[col]], n, x_arg = arg)
    rows[[col]] <- vctrs::vec_cast(value, rows[[col]], x_arg = arg)
  }
  # A solid fill unless a pattern is given
  if (!is.null(props$fill_fg_color) && is.null(props$fill_pattern)) {
    solid <- !is.na(rows$fill_fg_color) & (is.na(rows$fill_pattern) | rows$fill_pattern == "none")
    rows$fill_pattern[solid] <- "solid"
  }
  mixcel_set_style(cells, stylish_from_rows(rows))
}

# The style table columns set by add_style()'s arguments, as a named list.
style_props <- function(font, fill, border, align, protection, num_format,
                        call = rlang::caller_env()) {
  props <- list()
  groups <- list(font = font, fill = fill, align = align, protection = protection)
  for (group in names(groups)) {
    props <- c(props, map_style_args(groups[[group]], style_arg_columns[[group]], group, call))
  }
  props <- c(props, border_props(border, call))
  if (!is.null(num_format)) {
    props$num_format <- num_format
    props$num_format_id <- NA_integer_
  }
  # colours: "#RRGGBB" with their raw reference
  for (col in grep("_color$", names(props), value = TRUE)) {
    props[[col]] <- as_style_color(props[[col]], arg = style_arg_label(col), call = call)
    props[[paste0(col, "_ref")]] <- ifelse(
      is.na(props[[col]]), NA_character_, paste0("rgb:FF", substring(props[[col]], 2L))
    )
  }
  if (!is.null(props$font_underline) && is.logical(props$font_underline)) {
    props$font_underline <- ifelse(props$font_underline, "single", "none")
  }
  props
}

# The add_style() argument that sets a style table column, for messages:
# "font_bold" -> "font$bold", "border_top_style" -> "border$top$style".
style_arg_label <- function(col) {
  for (group in names(style_arg_columns)) {
    hit <- match(col, style_arg_columns[[group]])
    if (!is.na(hit)) {
      return(paste0(group, "$", names(style_arg_columns[[group]])[[hit]]))
    }
  }
  if (startsWith(col, "border_")) {
    return(paste0("border$", gsub("_", "$", substring(col, 8L))))
  }
  col
}

map_style_args <- function(args, columns, group, call) {
  if (is.null(args)) {
    return(list())
  }
  check_style_list(args, group, names(columns), call)
  names(args) <- columns[names(args)]
  args
}

border_props <- function(border, call) {
  if (is.null(border)) {
    return(list())
  }
  check_style_list(border, "border", c("style", "color", border_sides), call)
  props <- list()
  for (side in border_sides) {
    for (p in c("style", "color")) {
      if (!is.null(border[[p]])) props[[paste0("border_", side, "_", p)]] <- border[[p]]
    }
  }
  for (side in intersect(names(border), border_sides)) {
    check_style_list(border[[side]], paste0("border$", side), c("style", "color"), call)
    for (p in names(border[[side]])) {
      props[[paste0("border_", side, "_", p)]] <- border[[side]][[p]]
    }
  }
  props
}

check_style_list <- function(x, arg, allowed, call) {
  if (!is.list(x) || (length(x) > 0L && (is.null(names(x)) || any(!nzchar(names(x)))))) {
    cli::cli_abort(
      "{.arg {arg}} must be a named list, e.g. {.code {arg} = list({allowed[[1]]} = ...)}.",
      call = call
    )
  }
  bad <- setdiff(names(x), allowed)
  if (length(bad) > 0L) {
    cli::cli_abort(
      c(
        "Unknown {.arg {arg}} propert{?y/ies}: {.field {bad}}.",
        "i" = "Use {.or {.field {allowed}}}."
      ),
      call = call
    )
  }
}

# "#RRGGBB" from "#RGB", "#RRGGBB", "#RRGGBBAA" or an R colour name.
as_style_color <- function(x, arg, call) {
  if (is.logical(x) && all(is.na(x))) {
    return(rep(NA_character_, length(x)))
  }
  if (!is.character(x)) {
    cli::cli_abort("{.arg {arg}} must be a colour string, e.g. {.val #FF0000} or {.val red}.", call = call)
  }
  out <- rep(NA_character_, length(x))
  ok <- !is.na(x)
  rgb <- tryCatch(
    grDevices::col2rgb(x[ok]),
    error = function(e) {
      cli::cli_abort("{.arg {arg}} has an unknown colour.", parent = e, call = call)
    }
  )
  out[ok] <- sprintf("#%02X%02X%02X", rgb[1L, ], rgb[2L, ], rgb[3L, ])
  out
}

# A stylish vector from one style table row per element: the distinct rows
# become its style table. Rows with no properties are missing styles.
stylish_from_rows <- function(rows) {
  key <- style_key(rows)
  first <- !duplicated(key) & !is.na(key)
  ids <- match(key, key[first])
  new_stylish(ids, vctrs::vec_slice(rows, first))
}

# `x` with its styles replaced by `style` (a stylish vector of the same
# length).
mixcel_set_style <- function(x, style) {
  x@style <- style
  x
}
