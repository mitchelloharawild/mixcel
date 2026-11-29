# Cells: values with their styles attached, as a vecvec ------------------------
#
# read_mixcel() returns every column as a `mixcel` vector: a vecvec of the
# cell values (one part per value type) with the cells' styles attached as
# the `style` property, a stylish vector of the same length.
#
#   column              data (vecvec of values)    @style (stylish)
#   ------------------  -------------------------  ----------------
#   2017-02-27  <style> <POSIXct> part             one style per cell,
#   "hello"     <style> <chr> part                 blank cells
#   42          <style> <dbl> part                 included
#   (blank)     <style> NA
#
# Because the values are stored as an ordinary vecvec, a column of one type is
# stored as the plain vector of that type (vecvec >= 2.0.0), so base R sees its
# values: paste(), toupper(), nchar(), grepl(), ifelse(), as.numeric(), ...
# work as for the plain vector. Those that keep attributes (toupper(), gsub())
# keep the styles; those that build new vectors (paste()) return plain ones.
# The methods below that move elements (`[`, `[[<-`, rep(), c(), and vctrs
# slicing and combining) move the styles with them.

# Container --------------------------------------------------------------------

new_class_mixcel <- function() {
  S7::new_class(
    "mixcel",
    parent = vecvec::class_vecvec,
    package = "mixcel",
    properties = list(
      # NULL: no formatting information
      style = S7::new_property(S7::class_any, default = NULL)
    ),
    validator = function(self) {
      style <- self@style
      if (!is.null(style) && !is_stylish(style)) {
        return("@style must be a <stylish> vector or NULL")
      }
      if (!is.null(style) && length(style) != length(self)) {
        return("@style must have one style per element")
      }
    }
  )
}

#' Spreadsheet cells: values with their styles
#'
#' A `mixcel` vector holds spreadsheet cells: values, each of its own type
#' (number, date-time, logical, text, [xl_error] or blank), with their
#' formatting attached as a [stylish] vector. [read_mixcel()] returns every
#' column as a `mixcel` vector. `mixcel()` makes one from values and,
#' optionally, styles; combine them with [c()] to mix types.
#'
#' The values are stored as an ordinary [vecvec][vecvec::vecvec], so a column
#' of one type is stored as the plain vector of that type and base R
#' functions work on it: `paste()`, `toupper()`, `nchar()`, `as.numeric()`,
#' `ifelse()`, ... Those that keep a vector's attributes, such as `toupper()`,
#' `substr()` and `gsub()`, keep the styles too; those that build a new
#' vector, such as `paste()`, return a plain vector. Subsetting, `rep()`,
#' `c()`, sorting, `unique()`, arithmetic and dplyr verbs keep each cell's
#' style with its value.
#'
#' In a tibble, the column type is the type of the values, as for the plain
#' vector of [cell_value()], marked with `~` if the cells are styled:
#' `<chr~>` for styled text, `<dbl>` for numbers without formatting,
#' `<vecvec~>` for a styled column of mixed types.
#'
#' `class_mixcel` is the S7 class, a subclass of [vecvec::class_vecvec] with
#' a `style` property.
#'
#' @param value A vector of cell values, or a [vecvec][vecvec::vecvec] of
#'   values of several types.
#' @param style A [stylish] vector the same length as `value`, or `NULL` for
#'   cells without formatting.
#' @return A `mixcel` vector.
#' @seealso [cell_value()] and [cell_style()] to take a `mixcel` vector
#'   apart, [add_style()] to style cells.
#' @examples
#' x <- c(mixcel(as.Date("2026-11-29")), mixcel("date"), mixcel(42))
#' x
#' tibble::tibble(x)
#'
#' # Base R sees the values of a single-type column
#' df <- read_mixcel(mixcel_example("clippy.xlsx"))
#' paste(df$name, "(from clippy.xlsx)")
#' @export
mixcel <- function(value = logical(), style = NULL) {
  if (!is.null(style) && !is_stylish(style)) {
    cli::cli_abort("{.arg style} must be a {.cls stylish} vector or {.code NULL}.")
  }
  if (!is.null(style) && length(style) != vctrs::vec_size(value)) {
    cli::cli_abort(
      "{.arg style} must have one style per value ({vctrs::vec_size(value)}), not {length(style)}."
    )
  }
  new_mixcel(value, style)
}

#' @rdname mixcel
#' @usage NULL
#' @export
class_mixcel <- new_class_mixcel()

#' @rdname mixcel
#' @param x An object.
#' @export
is_mixcel <- function(x) {
  S7::S7_inherits(x, class_mixcel)
}

# A mixcel of `values` (a vector, a vecvec or a mixcel) with `style`.
new_mixcel <- function(values = logical(), style = NULL) {
  if (vecvec::is_vecvec(values)) {
    values <- mixcel_values(values)
    parts <- values@x
    i <- vecvec_positions(values)
  } else {
    parts <- list(values)
    i <- seq_len(vctrs::vec_size(values))
  }
  class_mixcel(x = parts, i = i, style = style)
}

# The values as a plain vecvec, without styles. Only the style and the class
# change: vecvec's own attributes (e.g. the mark vecvec_cast() leaves on a
# single-type vecvec cast to a mixed type) are kept.
mixcel_values <- function(x) {
  if (!is_mixcel(x)) {
    return(x)
  }
  attr(x, "style") <- NULL
  attr(x, "S7_class") <- vecvec::class_vecvec
  class(x) <- c("vecvec::vecvec", "S7_object")
  x
}

#' Cell values and styles
#'
#' `cell_value()` returns the values of a [mixcel] vector without their
#' styles: a plain vector if all non-blank cells share one type (blank cells
#' are `NA`), a logical vector of `NA` if there are no values, and otherwise a
#' mixed-type [vecvec][vecvec::vecvec]. `cell_style()` returns their
#' formatting as a [stylish] vector (missing styles for cells without
#' formatting).
#'
#' @param x A [mixcel] vector.
#' @return `cell_value()`: a vector of `length(x)`. `cell_style()`: a
#'   [stylish] vector of `length(x)`.
#' @examples
#' df <- read_mixcel(mixcel_example("clippy.xlsx"))
#' cell_value(df$value)
#' cell_style(df$value)
#' @export
cell_value <- function(x) {
  check_mixcel(x)
  values <- mixcel_values(x)
  if (length(values@x) == 0L) {
    return(rep(NA, length(x)))
  }
  if (length(values@x) == 1L) {
    return(vecvec::unvecvec(values))
  }
  values
}

#' @rdname cell_value
#' @export
cell_style <- function(x) {
  check_mixcel(x)
  style <- x@style
  if (is.null(style)) {
    return(stylish_na(length(x)))
  }
  if (length(style) != length(x)) {
    cli::cli_abort(
      c(
        "The styles of {.arg x} are out of step with its values.",
        "i" = "This is a bug in mixcel: an operation moved the values but not the styles."
      )
    )
  }
  style
}

check_mixcel <- function(x, arg = rlang::caller_arg(x), call = rlang::caller_env()) {
  if (!is_mixcel(x)) {
    cli::cli_abort("{.arg {arg}} must be a {.cls mixcel} vector.", call = call)
  }
}

# Values and styles of any vector, for combining: other vectors are values
# without formatting.
as_cells <- function(x) {
  if (is_mixcel(x)) {
    return(list(values = mixcel_values(x), style = cell_style(x)))
  }
  list(values = vecvec::vecvec(x), style = stylish_na(vctrs::vec_size(x)))
}

# Moving elements: styles move with their values -------------------------------

#' @exportS3Method base::`[` "mixcel::mixcel"
`[.mixcel::mixcel` <- function(x, i, ...) {
  if (missing(i)) {
    return(x)
  }
  style <- if (is.null(x@style)) NULL else cell_style(x)[i]
  new_mixcel(mixcel_values(x)[i], style)
}

# A single cell's value, as `[[` of a plain vector.
#' @exportS3Method base::`[[` "mixcel::mixcel"
`[[.mixcel::mixcel` <- function(x, i, ...) {
  mixcel_values(x)[[i]]
}

#' @exportS3Method base::`[<-` "mixcel::mixcel"
`[<-.mixcel::mixcel` <- function(x, i, ..., value) {
  cells <- as_cells(value)
  values <- mixcel_values(x)
  style <- cell_style(x)
  values[i] <- cells$values
  style[i] <- cells$style
  new_mixcel(values, style)
}

#' @exportS3Method base::`[[<-` "mixcel::mixcel"
`[[<-.mixcel::mixcel` <- function(x, i, ..., value) {
  cells <- as_cells(value)
  values <- mixcel_values(x)
  style <- cell_style(x)
  values[[i]] <- cells$values
  style[[i]] <- cells$style
  new_mixcel(values, style)
}

#' @exportS3Method base::rep "mixcel::mixcel"
`rep.mixcel::mixcel` <- function(x, ...) {
  style <- if (is.null(x@style)) NULL else rep(cell_style(x), ...)
  new_mixcel(rep(mixcel_values(x), ...), style)
}

#' @exportS3Method base::c "mixcel::mixcel"
`c.mixcel::mixcel` <- function(...) {
  cells <- lapply(unname(rlang::list2(...)), as_cells)
  new_mixcel(
    vctrs::vec_c(!!!lapply(cells, `[[`, "values")),
    vctrs::vec_c(!!!lapply(cells, `[[`, "style"))
  )
}

# Operations act on the values: comparisons give plain logicals, other
# results keep the styles of the (first) mixcel operand.
#' @exportS3Method base::Ops "mixcel::mixcel"
`Ops.mixcel::mixcel` <- function(e1, e2) {
  unary <- missing(e2)
  styled <- if (is_mixcel(e1)) e1 else e2
  v1 <- mixcel_values(e1)
  res <- if (unary) get(.Generic)(v1) else get(.Generic)(v1, mixcel_values(e2))
  if (.Generic %in% c("==", "!=", "<", ">", "<=", ">=", "&", "|", "!") || is.logical(res)) {
    return(res)
  }
  style <- if (is.null(styled@style)) NULL else vctrs::vec_recycle(cell_style(styled), length(res))
  new_mixcel(res, style)
}

#' @exportS3Method base::Math "mixcel::mixcel"
`Math.mixcel::mixcel` <- function(x, ...) {
  res <- get(.Generic)(mixcel_values(x), ...)
  if (length(res) != length(x)) {
    return(res)
  }
  new_mixcel(res, x@style)
}

#' @exportS3Method base::Summary "mixcel::mixcel"
`Summary.mixcel::mixcel` <- function(..., na.rm = FALSE) {
  args <- lapply(list(...), mixcel_values)
  do.call(.Generic, c(args, na.rm = na.rm))
}

# Labels -----------------------------------------------------------------------

# Does any cell have a style?
mixcel_is_styled <- function(x) {
  !is.null(x@style) && any(!is.na(x@style))
}

# The column type in a tibble is the type of the values (as pillar shows
# them), marked with "~" if any cell is styled: `<chr~>`, `<dbl>`.
#' @exportS3Method pillar::type_sum "mixcel::mixcel"
`type_sum.mixcel::mixcel` <- function(x, ...) {
  paste0(pillar::type_sum(cell_value(x), ...), if (mixcel_is_styled(x)) "~")
}

#' @exportS3Method vctrs::vec_ptype_abbr "mixcel::mixcel"
`vec_ptype_abbr.mixcel::mixcel` <- function(x, ...) {
  paste0(vctrs::vec_ptype_abbr(cell_value(x)), if (mixcel_is_styled(x)) "~")
}

# The printed header: the full type of the values, prefixed with "stylish"
# if any cell is styled: `<stylish character[4]>`, `<double[1]>`.
#' @exportS3Method vctrs::vec_ptype_full "mixcel::mixcel"
`vec_ptype_full.mixcel::mixcel` <- function(x, ...) {
  paste0(if (mixcel_is_styled(x)) "stylish ", vctrs::vec_ptype_full(cell_value(x)))
}

# vctrs ------------------------------------------------------------------------

# vctrs slices and combines the proxy, a data frame of the values and their
# styles, so dplyr verbs (filter(), arrange(), bind_rows(), joins, ...) keep
# each cell's style.
#' @exportS3Method vctrs::vec_proxy "mixcel::mixcel"
`vec_proxy.mixcel::mixcel` <- function(x, ...) {
  vctrs::new_data_frame(list(value = mixcel_values(x), style = cell_style(x)))
}

#' @exportS3Method vctrs::vec_restore "mixcel::mixcel"
`vec_restore.mixcel::mixcel` <- function(x, to, ...) {
  new_mixcel(x$value, x$style)
}

# Cells are equal and ordered by their values.
#' @exportS3Method vctrs::vec_proxy_equal "mixcel::mixcel"
`vec_proxy_equal.mixcel::mixcel` <- function(x, ...) {
  vctrs::vec_proxy_equal(mixcel_values(x))
}

#' @exportS3Method vctrs::vec_proxy_compare "mixcel::mixcel"
`vec_proxy_compare.mixcel::mixcel` <- function(x, ...) {
  vctrs::vec_proxy_compare(mixcel_values(x))
}

# Registered in .onLoad() with vecvec::vecvec_register(). An empty container
# holds no types and means "cells of any type"; it carries the common type of
# the styles, which vctrs uses to restore the styles of the proxy.
vec_ptype2_mixcel <- function(x, y, ...) {
  style_ptype <- function(v) {
    if (is_mixcel(v)) vctrs::vec_ptype(cell_style(v)) else vctrs::vec_ptype(stylish_na(0L))
  }
  class_mixcel(style = vctrs::vec_ptype2(style_ptype(x), style_ptype(y)))
}

# Other vectors become cells without formatting, with styles of the type
# `to` carries (see vec_ptype2_mixcel()).
vec_cast_to_mixcel <- function(x, to, ...) {
  if (!is_mixcel(x)) {
    x <- new_mixcel(x)
  }
  cast_mixcel_style(x, to)
}

# Casting between mixcels casts the styles too, so the style columns of the
# proxies vctrs combines have one type. Registered in .onLoad(), after
# vecvec::vecvec_register() (which registers vecvec's own cast here).
vec_cast_mixcel_mixcel <- function(x, to, ...) {
  vecvec::vecvec_cast(cast_mixcel_style(x, to), to)
}

cast_mixcel_style <- function(x, to) {
  if (!is.null(to@style)) {
    x@style <- vctrs::vec_cast(cell_style(x), to@style)
  }
  x
}
