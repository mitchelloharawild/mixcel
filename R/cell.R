# Cells: values with their styles, as a vecvec ---------------------------------
#
# read_mixcel() returns every column as a `mixcel` vector: a vecvec whose
# parts are the column's value types, each a `mixcel_cell` record of
# `{value, style}`:
#
#   column               parts (x@x)
#   ------------------   ------------------------------------------------
#   2017-02-27  <style>  mixcel_cell{value = <POSIXct>, style = <stylish>}
#   "hello"     <style>  mixcel_cell{value = <chr>,     style = <stylish>}
#   42          <style>  mixcel_cell{value = <dbl>,     style = <stylish>}
#   (blank)     <style>  mixcel_cell{value = <lgl> NA,  style = <stylish>}
#
# Blank cells are a part of their own (logical `NA` values), so a formatted
# blank keeps its style. vecvec slices, reps and combines whole parts, so
# every value keeps its style.

# Inner type -------------------------------------------------------------------

new_mixcel_cell <- function(value = logical(), style = NULL) {
  if (is.null(style)) {
    style <- stylish_na(vctrs::vec_size(value))
  }
  if (!is_stylish(style)) {
    cli::cli_abort("{.arg style} must be a {.cls stylish} vector.", call = NULL)
  }
  vctrs::vec_assert(style, size = vctrs::vec_size(value), arg = "style")
  vctrs::new_rcrd(list(value = value, style = style), class = "mixcel_cell")
}

is_mixcel_cell <- function(x) inherits(x, "mixcel_cell")

cell_part_value <- function(part) vctrs::field(part, "value")
cell_part_style <- function(part) vctrs::field(part, "style")

#' @export
format.mixcel_cell <- function(x, ...) {
  format(cell_part_value(x), ...)
}

#' @export
vec_ptype_abbr.mixcel_cell <- function(x, ...) {
  vctrs::vec_ptype_abbr(cell_part_value(x))
}

#' @export
vec_ptype2.mixcel_cell.mixcel_cell <- function(x, y, ...) {
  new_mixcel_cell(
    vctrs::vec_ptype2(cell_part_value(x), cell_part_value(y), ...),
    vctrs::vec_ptype2(cell_part_style(x), cell_part_style(y))
  )
}

#' @export
vec_cast.mixcel_cell.mixcel_cell <- function(x, to, ...) {
  new_mixcel_cell(
    vctrs::vec_cast(cell_part_value(x), cell_part_value(to), ...),
    vctrs::vec_cast(cell_part_style(x), cell_part_style(to))
  )
}

# Operations act on the values. Comparisons return plain logicals; other
# results stay cells and keep the style of the first cell operand.
#' @export
Ops.mixcel_cell <- function(e1, e2) {
  unwrap <- function(e) if (is_mixcel_cell(e)) cell_part_value(e) else e
  res <- if (missing(e2)) {
    get(.Generic)(unwrap(e1))
  } else {
    get(.Generic)(unwrap(e1), unwrap(e2))
  }
  if (.Generic %in% c("==", "!=", "<", ">", "<=", ">=", "&", "|", "!")) {
    return(res)
  }
  styled <- if (is_mixcel_cell(e1)) e1 else e2
  new_mixcel_cell(res, vctrs::vec_recycle(cell_part_style(styled), vctrs::vec_size(res)))
}

# Container --------------------------------------------------------------------

#' Spreadsheet cells: values with their styles
#'
#' A `mixcel` vector holds spreadsheet cells: each element is a value of its
#' own type (number, date-time, logical, text, [xl_error] or blank) together
#' with its formatting, a [stylish] style. [read_mixcel()] returns every
#' column as a `mixcel` vector. `mixcel()` makes one from a vector of values
#' of one type; combine them with [c()] to mix types.
#'
#' In a tibble, the column type shows the type of the values and whether they
#' are styled: `<chr(sty)>` for styled text, `<dbl(unsty)>` for numbers
#' without formatting, `<mix(sty)>` for a column of mixed types.
#'
#' `class_mixcel` is the S7 class, a subclass of [vecvec::class_vecvec].
#'
#' @param value A vector of cell values of one type.
#' @param style A [stylish] vector the same length as `value`, or `NULL` for
#'   cells without formatting.
#' @return A `mixcel` vector.
#' @seealso [cell_value()] and [cell_style()] to take a `mixcel` vector apart.
#' @examples
#' x <- c(mixcel(as.Date("2026-11-29")), mixcel("date"), mixcel(42))
#' x
#' tibble::tibble(x)
#' @export
mixcel <- function(value = logical(), style = NULL) {
  class_mixcel(list(new_mixcel_cell(value, style)))
}

#' @rdname mixcel
#' @usage NULL
#' @export
class_mixcel <- S7::new_class("mixcel", parent = vecvec::class_vecvec)

#' @rdname mixcel
#' @param x An object.
#' @export
is_mixcel <- function(x) {
  S7::S7_inherits(x, class_mixcel)
}

#' Cell values and styles
#'
#' `cell_value()` returns the values of a [mixcel] vector without their
#' styles: a plain vector if all non-blank cells share one type (blank cells
#' are `NA`), a logical vector of `NA` if there are no values, and otherwise a
#' mixed-type [vecvec][vecvec::vecvec]. `cell_style()` returns their
#' formatting as a [stylish] vector.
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
  values <- lapply(x@x, cell_part_value)
  pos <- vecvec_positions(x)
  if (length(values) == 0L) {
    return(rep(NA, length(x)))
  }
  # Drop the blank cells' part: blanks become NA, as for missing elements.
  sizes <- vctrs::list_sizes(values)
  starts <- c(0L, cumsum(sizes))[seq_along(values)]
  part <- rep(seq_along(values), sizes)[pos]
  blank <- vapply(values, is_bare_missing, logical(1L))
  keep <- values[!blank]
  if (length(keep) == 0L) {
    return(rep(NA, length(x)))
  }
  remap <- rep(NA_integer_, length(values))
  remap[!blank] <- seq_along(keep)
  new_starts <- c(0L, cumsum(sizes[!blank]))[seq_along(keep)]
  i <- new_starts[remap[part]] + (pos - starts[part])
  # Values of one type (e.g. text from cells of several style tables) are a
  # plain vector; types are never coerced to a common type.
  ptypes <- lapply(keep, vctrs::vec_ptype)
  if (all(vapply(ptypes, identical, logical(1L), ptypes[[1L]]))) {
    return(vctrs::vec_slice(vctrs::vec_c(!!!keep), i))
  }
  vecvec::class_vecvec(x = keep, i = i)
}

#' @rdname cell_value
#' @export
cell_style <- function(x) {
  check_mixcel(x)
  if (length(x@x) == 0L) {
    return(stylish_na(length(x)))
  }
  styles <- lapply(x@x, cell_part_style)
  vctrs::vec_slice(vctrs::vec_c(!!!styles), vecvec_positions(x))
}

check_mixcel <- function(x, arg = rlang::caller_arg(x), call = rlang::caller_env()) {
  if (!is_mixcel(x)) {
    cli::cli_abort("{.arg {arg}} must be a {.cls mixcel} vector.", call = call)
  }
}

# Labels -----------------------------------------------------------------------

# "chr(sty)": the type of the values (blank cells aside; "mix" if they have
# several) and whether any cell has a style.
mixcel_label <- function(x) {
  parts <- x@x
  values <- lapply(parts, cell_part_value)
  values <- values[!vapply(values, is_bare_missing, logical(1L))]
  types <- unique(vapply(values, vctrs::vec_ptype_abbr, character(1L)))
  type <- if (length(types) == 0L) "lgl" else if (length(types) == 1L) types else "mix"
  styled <- any(vapply(parts, function(p) any(!is.na(cell_part_style(p))), logical(1L)))
  c(type = type, styled = if (styled) "sty" else "unsty")
}

#' @exportS3Method vctrs::vec_ptype_abbr "mixcel::mixcel"
`vec_ptype_abbr.mixcel::mixcel` <- function(x, ...) {
  lab <- mixcel_label(x)
  paste0(lab[["type"]], "(", lab[["styled"]], ")")
}

#' @exportS3Method vctrs::vec_ptype_full "mixcel::mixcel"
`vec_ptype_full.mixcel::mixcel` <- function(x, ...) {
  lab <- mixcel_label(x)
  paste0("mixcel<", lab[["type"]], ", ", if (lab[["styled"]] == "sty") "styled" else "unstyled", ">")
}

# vctrs ------------------------------------------------------------------------

# Registered in .onLoad() with vecvec::vecvec_register(). An empty container
# holds no types and means "cells of any type".
vec_ptype2_mixcel <- function(x, y, ...) class_mixcel()

# Other vectors become cells without formatting: each type of a vecvec its
# own part, missing values blank cells.
vec_cast_to_mixcel <- function(x, to, ...) {
  if (is_mixcel(x)) {
    return(x)
  }
  if (is_mixcel_cell(x)) {
    return(class_mixcel(list(x)))
  }
  if (vecvec::is_vecvec(x)) {
    return(class_mixcel(x = lapply(x@x, new_mixcel_cell), i = vecvec_positions(x)))
  }
  mixcel(x)
}

#' @exportS3Method vctrs::vec_ptype2 "mixcel::mixcel.mixcel_cell"
`vec_ptype2.mixcel::mixcel.mixcel_cell` <- function(x, y, ...) class_mixcel()

#' @exportS3Method vctrs::vec_ptype2 "mixcel_cell.mixcel::mixcel"
`vec_ptype2.mixcel_cell.mixcel::mixcel` <- function(x, y, ...) class_mixcel()

#' @exportS3Method vctrs::vec_cast "mixcel::mixcel.mixcel_cell"
`vec_cast.mixcel::mixcel.mixcel_cell` <- function(x, to, ...) {
  vecvec::vecvec_cast(class_mixcel(list(x)), to)
}

# vecvec stores other inputs to c() and `[<-` as parts unchanged, so cast them
# to cells first.
#' @exportS3Method base::c "mixcel::mixcel"
`c.mixcel::mixcel` <- function(...) {
  dots <- lapply(unname(rlang::list2(...)), vec_cast_to_mixcel)
  vctrs::vec_c(!!!dots)
}

# A single cell is a length-1 mixcel (value and style), as `[[` of a vctrs
# vector is a length-1 vector of its type, rather than vecvec's inner record.
#' @exportS3Method base::`[[` "mixcel::mixcel"
`[[.mixcel::mixcel` <- function(x, i, ...) {
  vctrs::vec_slice(x, vctrs::vec_as_location2(i, length(x), names(x)))
}

#' @exportS3Method base::`[<-` "mixcel::mixcel"
`[<-.mixcel::mixcel` <- function(x, i, ..., value) {
  value <- vec_cast_to_mixcel(value)
  NextMethod()
}

#' @exportS3Method base::`[[<-` "mixcel::mixcel"
`[[<-.mixcel::mixcel` <- function(x, i, ..., value) {
  value <- vec_cast_to_mixcel(value)
  NextMethod()
}
