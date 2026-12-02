# Cells: values with their styles, as a vctrs record ---------------------------
#
# read_mixcel() returns every column as a `mixcel` vector, a vctrs record of
# two fields of the same length:
#
#   value  the cell values: a plain vector if the cells share one type, a
#          mixed-type vecvec otherwise, `unspecified` if there are none
#   style  a stylish vector (R/stylish.R), one style per cell, blank cells
#          included
#   comment a `comment` vector (R/comment.R), one comment thread (or NULL)
#          per cell
#
# vctrs slices, combines and proxies the record, so `[`, `c()`, `rep()`,
# sorting and dplyr verbs keep each cell's style with its value. The methods
# here only decide the common type of the values: cells of one type stay that
# type, and cells of different types become a vecvec, so no cell is coerced.

#' Spreadsheet cells: values with their styles
#'
#' A `mixcel` vector holds spreadsheet cells: values, each of its own type
#' (number, date-time, logical, text, [xl_error] or blank), with their
#' formatting attached as a [stylish] vector. [read_mixcel()] returns every
#' column as a `mixcel` vector. `mixcel()` makes one from values and,
#' optionally, styles; combine them with [c()] to mix types.
#'
#' Subsetting, `rep()`, `c()`, sorting, `unique()`, arithmetic and dplyr
#' verbs keep each cell's style with its value. Comparisons, `as.character()`,
#' `as.numeric()`, `paste()` and summaries such as `sum()` act on the values
#' and return plain vectors. For other functions, take the values out with
#' [cell_value()].
#'
#' Combining cells of one type keeps that type; combining cells of different
#' types gives a mixed-type [vecvec][vecvec::vecvec] of values, so cells are
#' never coerced.
#'
#' In a tibble, the column type is the type of the values, as for the plain
#' vector of [cell_value()], marked with `~` if the cells are styled:
#' `<chr~>` for styled text, `<dbl>` for numbers without formatting,
#' `<vecvec~>` for a styled column of mixed types.
#'
#' @param value A vector of cell values, or a [vecvec][vecvec::vecvec] of
#'   values of several types.
#' @param style A [stylish] vector the same length as `value`, or `NULL` for
#'   cells without formatting.
#' @param comment A `comment` vector (see [xl_comment()]) or a character
#'   vector of comments (`NA` for none), the same length as `value`, or `NULL`
#'   for cells without comments. Cells with a comment print with a `*`.
#' @return A `mixcel` vector.
#' @seealso [cell_value()] and [cell_style()] to take a `mixcel` vector
#'   apart, [add_style()] to style cells.
#' @examples
#' x <- c(mixcel(as.Date("2026-11-29")), mixcel("date"), mixcel(42))
#' x
#' tibble::tibble(x)
#'
#' df <- read_mixcel(mixcel_example("clippy.xlsx"))
#' paste(df$name, "(from clippy.xlsx)")
#' @export
mixcel <- function(value = logical(), style = NULL, comment = NULL) {
  if (!is.null(style) && !is_stylish(style)) {
    cli::cli_abort("{.arg style} must be a {.cls stylish} vector or {.code NULL}.")
  }
  if (!is.null(style) && length(style) != vctrs::vec_size(value)) {
    cli::cli_abort(
      "{.arg style} must have one style per value ({vctrs::vec_size(value)}), not {length(style)}."
    )
  }
  if (!is.null(comment)) {
    if (!is_xl_comment(comment)) {
      comment <- xl_comment(comment)
    }
    if (length(comment) != vctrs::vec_size(value)) {
      cli::cli_abort(
        "{.arg comment} must have one comment per value ({vctrs::vec_size(value)}), not {length(comment)}."
      )
    }
  }
  new_mixcel(value, style, comment)
}

#' @rdname mixcel
#' @param x An object.
#' @export
is_mixcel <- function(x) {
  inherits(x, "mixcel")
}

# A mixcel of `value` with `style` (missing styles if NULL) and `comment`
# (no comments if NULL). Values that are all missing are blank cells:
# `unspecified`, so they take the type of the cells they are combined with.
new_mixcel <- function(value = logical(), style = NULL, comment = NULL) {
  if (is_mixcel(value)) {
    value <- cell_values_raw(value)
  }
  if (is_bare_missing(value)) {
    value <- vctrs::unspecified(length(value))
  }
  n <- vctrs::vec_size(value)
  if (is.null(style)) {
    style <- stylish_na(n)
  }
  if (is.null(comment)) {
    comment <- new_xl_comment(vector("list", n))
  }
  vctrs::new_rcrd(list(value = value, style = style, comment = comment), class = "mixcel")
}

# `x` with its values replaced by `value` (of the same size), keeping each
# cell's style and comment.
mixcel_set_value <- function(x, value) {
  if (is_bare_missing(value)) {
    value <- vctrs::unspecified(length(value))
  }
  vctrs::field(x, "value") <- value
  x
}

is_bare_missing <- function(x) {
  is.logical(x) && !is.object(x) && length(x) > 0L && all(is.na(x))
}

cell_values_raw <- function(x) vctrs::field(x, "value")

#' Cell values and styles
#'
#' `cell_value()` returns the values of a [mixcel] vector without their
#' styles: a plain vector if all non-blank cells share one type (blank cells
#' are `NA`), a logical vector of `NA` if there are no values, and otherwise a
#' mixed-type [vecvec][vecvec::vecvec]. `cell_style()` returns their
#' formatting as a [stylish] vector (missing styles for cells without
#' formatting). `cell_comment()` returns their comments as a `comment`
#' vector (`NULL` for cells without a comment).
#'
#' @param x A [mixcel] vector.
#' @return `cell_value()`: a vector of `length(x)`. `cell_style()`: a
#'   [stylish] vector of `length(x)`. `cell_comment()`: a `comment`
#'   vector of `length(x)`.
#' @examples
#' df <- read_mixcel(mixcel_example("clippy.xlsx"))
#' cell_value(df$value)
#' cell_style(df$value)
#' @export
cell_value <- function(x) {
  check_mixcel(x)
  value <- cell_values_raw(x)
  if (inherits(value, "vctrs_unspecified")) {
    return(rep(NA, length(value)))
  }
  # a vecvec left with values of one type (e.g. after subsetting) or none
  if (vecvec::is_vecvec(value) && length(value@x) <= 1L) {
    if (length(value@x) == 0L) {
      return(rep(NA, length(value)))
    }
    return(vecvec::unvecvec(value))
  }
  value
}

#' @rdname cell_value
#' @export
cell_style <- function(x) {
  check_mixcel(x)
  vctrs::field(x, "style")
}

#' @rdname cell_value
#' @export
cell_comment <- function(x) {
  check_mixcel(x)
  vctrs::field(x, "comment")
}

check_mixcel <- function(x, arg = rlang::caller_arg(x), call = rlang::caller_env()) {
  if (!is_mixcel(x)) {
    cli::cli_abort("{.arg {arg}} must be a {.cls mixcel} vector.", call = call)
  }
}

# Does any cell have a style?
mixcel_is_styled <- function(x) {
  any(!is.na(cell_style(x)))
}

# Printing ---------------------------------------------------------------------

# The values formatted as for a plain vector, then styled with each cell's
# font colour, fill, bold, italic, underline and strikethrough (in consoles
# with colours).
#' @export
format.mixcel <- function(x, ...) {
  style_text(format(cell_value(x), ...), cell_style(x))
}

# Printed as print() lays out a plain vector, with "[i]" indices, but laid
# out by the width of the unstyled text so the ANSI codes don't misalign it.
#' @export
obj_print_data.mixcel <- function(x, ...) {
  if (length(x) == 0L) {
    return(invisible(x))
  }
  commented <- mixcel_has_comments(x)
  styled <- crayon::has_color() && mixcel_is_styled(x)
  if ((!styled && !commented) || !is.null(names(x))) {
    vctrs::obj_print_data(cell_value(x), ...)
    return(invisible(x))
  }
  plain <- format(cell_value(x), ...)
  plain[is.na(plain)] <- "NA"
  plain <- format(plain)
  text <- style_text(plain, cell_style(x))
  width <- max(nchar(plain, "width"))
  # cells with a comment are marked with "*", as Excel marks them with a
  # red triangle
  if (commented) {
    text <- paste0(text, comment_marker(has_comment(cell_comment(x))))
    width <- width + 1L
  }
  n <- length(x)
  idx_width <- nchar(n) + 2L
  per_line <- max(1L, (getOption("width") - idx_width) %/% (width + 1L))
  for (start in seq(1L, n, by = per_line)) {
    i <- start:min(n, start + per_line - 1L)
    idx <- formatC(paste0("[", start, "]"), width = idx_width)
    cat(idx, " ", paste(text[i], collapse = " "), "\n", sep = "")
  }
  invisible(x)
}

#' @export
obj_print_footer.mixcel <- function(x, ...) {
  if (mixcel_has_comments(x)) {
    cat(pillar::style_subtle("# * has a comment: see `cell_comment()`"), "\n", sep = "")
  }
  invisible(x)
}

# Does any cell have a comment?
mixcel_has_comments <- function(x) {
  any(has_comment(cell_comment(x)))
}

# "*" (red, with colours) for cells with a comment, " " for the others.
comment_marker <- function(has) {
  out <- rep(" ", length(has))
  out[has] <- if (crayon::has_color()) crayon::red("*") else "*"
  out
}

#' @export
obj_str_data.mixcel <- function(x, ...) {
  vctrs::obj_str_data(cell_value(x), ...)
  invisible(x)
}

# The column type in a tibble is the type of the values (as pillar shows
# them), marked with "~" if any cell is styled: `<chr~>`, `<dbl>`.
#' @exportS3Method pillar::type_sum
type_sum.mixcel <- function(x) {
  paste0(pillar::type_sum(cell_value(x)), if (mixcel_is_styled(x)) "~")
}

# In a tibble, cells are shown as pillar shows their values, then styled as
# format() styles them (font colour, fill, emphasis). The shaft of the values
# is subclassed so its own format() method lays out (and pads) the cells
# first; the styles are applied to the padded text, so a fill spans the cell.
#' @exportS3Method pillar::pillar_shaft
pillar_shaft.mixcel <- function(x, ...) {
  shaft <- pillar::pillar_shaft(cell_value(x), ...)
  styled <- mixcel_is_styled(x)
  commented <- mixcel_has_comments(x)
  if (!styled && !commented) {
    return(shaft)
  }
  if (styled) {
    attr(shaft, "mixcel_style") <- cell_style(x)
  }
  # cells with a comment are marked with "*", one more character
  if (commented) {
    attr(shaft, "mixcel_comment") <- has_comment(cell_comment(x))
    attr(shaft, "width") <- attr(shaft, "width") + 1L
    attr(shaft, "min_width") <- attr(shaft, "min_width") + 1L
  }
  class(shaft) <- c("pillar_shaft_mixcel", class(shaft))
  shaft
}

#' @export
format.pillar_shaft_mixcel <- function(x, width, ...) {
  commented <- attr(x, "mixcel_comment")
  inner <- x
  class(inner) <- setdiff(class(x), "pillar_shaft_mixcel")
  out <- format(inner, width = if (is.null(commented)) width else width - 1L, ...)
  # pad (as pillar would later) before styling, so a fill spans the cell
  text <- pillar::align(as.character(out), attr(out, "width"), rlang::`%||%`(attr(out, "align"), "left"))
  style <- attr(x, "mixcel_style")
  if (!is.null(style)) {
    text <- style_text(text, style)
  }
  if (!is.null(commented)) {
    text <- paste0(text, comment_marker(commented))
    attr(out, "width") <- attr(out, "width") + 1L
  }
  out[] <- text
  out
}

#' @export
vec_ptype_abbr.mixcel <- function(x, ...) {
  paste0(vctrs::vec_ptype_abbr(cell_value(x)), if (mixcel_is_styled(x)) "~")
}

# The printed header: the full type of the values, prefixed with "stylish"
# if any cell is styled: `<stylish character[4]>`, `<double[1]>`.
#' @export
vec_ptype_full.mixcel <- function(x, ...) {
  paste0(if (mixcel_is_styled(x)) "stylish ", vctrs::vec_ptype_full(cell_value(x)))
}

# Values -----------------------------------------------------------------------

# A single cell's value, as `[[` of a plain vector.
#' @export
`[[.mixcel` <- function(x, i, ...) {
  cell_value(x)[[i]]
}

# Assigning cells of another type widens the values (to a vecvec) rather
# than coercing the new cells.
#' @export
`[<-.mixcel` <- function(x, i, value) {
  ptype <- vctrs::vec_ptype2(x, value)
  x <- vctrs::vec_cast(x, ptype)
  if (missing(i)) {
    i <- seq_along(x)
  }
  vctrs::vec_assign(x, i, vctrs::vec_cast(value, ptype))
}

#' @export
`[[<-.mixcel` <- function(x, i, value) {
  x[i] <- value
  x
}

#' @export
as.character.mixcel <- function(x, ...) as.character(cell_value(x), ...)

#' @export
as.double.mixcel <- function(x, ...) as.double(cell_value(x), ...)

#' @export
as.integer.mixcel <- function(x, ...) as.integer(cell_value(x), ...)

#' @export
as.logical.mixcel <- function(x, ...) as.logical(cell_value(x), ...)

# Operations act on the values: comparisons give plain logicals, other
# results keep the styles of the (first) mixcel operand.
#' @export
Ops.mixcel <- function(e1, e2) {
  unary <- missing(e2)
  styled <- if (is_mixcel(e1)) e1 else e2
  v1 <- if (is_mixcel(e1)) cell_value(e1) else e1
  res <- if (unary) {
    get(.Generic)(v1)
  } else {
    get(.Generic)(v1, if (is_mixcel(e2)) cell_value(e2) else e2)
  }
  if (is.logical(res) || length(res) != length(styled)) {
    return(res)
  }
  mixcel_set_value(styled, res)
}

#' @export
Math.mixcel <- function(x, ...) {
  res <- get(.Generic)(cell_value(x), ...)
  if (length(res) != length(x)) {
    return(res)
  }
  mixcel_set_value(x, res)
}

#' @export
Summary.mixcel <- function(..., na.rm = FALSE) {
  args <- lapply(list(...), function(a) if (is_mixcel(a)) cell_value(a) else a)
  do.call(.Generic, c(args, na.rm = na.rm))
}

#' @export
vec_math.mixcel <- function(.fn, .x, ...) {
  vctrs::vec_math_base(.fn, cell_value(.x), ...)
}

# vctrs ------------------------------------------------------------------------

# Cells are equal and ordered by their values.
#' @export
vec_proxy_equal.mixcel <- function(x, ...) {
  vctrs::vec_proxy_equal(cell_values_raw(x))
}

#' @export
vec_proxy_compare.mixcel <- function(x, ...) {
  vctrs::vec_proxy_compare(cell_values_raw(x))
}

# The common type of two sets of values: blanks take the other type, one
# type stays itself, different types become a vecvec.
value_ptype2 <- function(x, y) {
  x <- vctrs::vec_ptype(x)
  y <- vctrs::vec_ptype(y)
  if (inherits(x, "vctrs_unspecified")) {
    return(y)
  }
  if (inherits(y, "vctrs_unspecified") || identical(x, y)) {
    return(x)
  }
  vecvec::vecvec()
}

value_cast <- function(x, to) {
  if (inherits(x, "vctrs_unspecified")) {
    return(vctrs::vec_init(to, length(x)))
  }
  if (inherits(to, "vctrs_unspecified")) {
    return(x)
  }
  vctrs::vec_cast(x, to)
}

as_mixcel <- function(x) if (is_mixcel(x)) x else new_mixcel(x)

#' @export
vec_ptype2.mixcel.mixcel <- function(x, y, ...) {
  new_mixcel(
    value_ptype2(cell_values_raw(x), cell_values_raw(y)),
    new_stylish(),
    new_xl_comment()
  )
}

# Only the values change type; every other field (style, comment) is kept.
#' @export
vec_cast.mixcel.mixcel <- function(x, to, ...) {
  vctrs::field(x, "value") <- value_cast(cell_values_raw(x), cell_values_raw(to))
  x
}

# Plain vectors combine with cells as cells without formatting. Registered
# in .onLoad() for each type cells hold.
mixcel_plain_ptype2 <- function(x, y, ...) {
  vec_ptype2.mixcel.mixcel(as_mixcel(x), as_mixcel(y))
}

mixcel_plain_cast_to <- function(x, to, ...) {
  vec_cast.mixcel.mixcel(new_mixcel(x), to)
}

mixcel_plain_types <- c(
  "logical", "integer", "double", "character", "Date", "POSIXct", "xl_error",
  "vecvec::vecvec"
)

.onLoad <- function(libname, pkgname) {
  vctrs_ns <- asNamespace("vctrs")
  for (type in mixcel_plain_types) {
    registerS3method("vec_ptype2", paste0("mixcel.", type), mixcel_plain_ptype2, envir = vctrs_ns)
    registerS3method("vec_ptype2", paste0(type, ".mixcel"), mixcel_plain_ptype2, envir = vctrs_ns)
    registerS3method("vec_cast", paste0("mixcel.", type), mixcel_plain_cast_to, envir = vctrs_ns)
  }
  invisible()
}
