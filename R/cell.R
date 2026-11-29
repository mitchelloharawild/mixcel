# Cells: values with their styles, as a vecvec ---------------------------------
#
# A column of cells mixes value types (e.g. a date, some text, a number), so
# it is a vecvec whose parts are the different types. Each part is a
# `mixcel_cell` record of `{value, style}`:
#
#   column x                      parts (x@x)
#   ------------------------      ---------------------------------------
#   2026-11-29  Arial 10          mixcel_cell{value = <Date>, style = <stylish>}
#   "date"      Calibri 12 bu     mixcel_cell{value = <chr>,  style = <stylish>}
#   42          Times 14 b        mixcel_cell{value = <dbl>,  style = <stylish>}
#
# vecvec slices, reps and combines whole parts, so each value keeps its style.
# Parts merge when their prototypes are identical (same value type); the empty
# style prototype has no parts, so values of one type from different
# workbooks merge too, and their styles combine into a multi-part stylish.

# Inner type -------------------------------------------------------------------

#' Construct a cell record
#'
#' @param value A vector of cell values of a single type.
#' @param style A [stylish] vector the same length as `value`, or `NULL` for
#'   missing styles.
#' @noRd
new_mixcel_cell <- function(value = logical(), style = NULL) {
  if (is.null(style)) style <- stylish_na(vctrs::vec_size(value))
  if (!is_stylish(style)) {
    cli::cli_abort("{.arg style} must be a {.cls stylish} vector.", call = NULL)
  }
  vctrs::vec_assert(style, size = vctrs::vec_size(value))
  vctrs::new_rcrd(list(value = value, style = style), class = "mixcel_cell")
}

# Missing styles, for values that have no formatting information.
stylish_na <- function(n) {
  vec_cast_to_stylish(rep(NA, n), to = class_stylish())
}

# Registered against base::format explicitly: S7::method(format, ...) in
# stylish.R binds `format` inside the namespace, so a plain `@export` would
# register on that binding and vctrs would never find this method.
#' @exportS3Method base::format
format.mixcel_cell <- function(x, ...) {
  format(vctrs::field(x, "value"), ...)
}

#' @exportS3Method vctrs::vec_ptype_abbr
vec_ptype_abbr.mixcel_cell <- function(x, ...) {
  vctrs::vec_ptype_abbr(vctrs::field(x, "value"))
}

#' @importFrom vctrs vec_ptype2
#' @export
vec_ptype2.mixcel_cell.mixcel_cell <- function(x, y, ...) {
  new_mixcel_cell(
    vctrs::vec_ptype2(vctrs::field(x, "value"), vctrs::field(y, "value"), ...),
    vctrs::vec_ptype2(vctrs::field(x, "style"), vctrs::field(y, "style"))
  )
}

#' @importFrom vctrs vec_cast
#' @export
vec_cast.mixcel_cell.mixcel_cell <- function(x, to, ...) {
  new_mixcel_cell(
    vctrs::vec_cast(vctrs::field(x, "value"), vctrs::field(to, "value"), ...),
    vctrs::vec_cast(vctrs::field(x, "style"), vctrs::field(to, "style"))
  )
}

# Operations act on the values. Comparisons return plain logicals; other
# results stay cells and keep the style of the first cell operand.
#' @export
Ops.mixcel_cell <- function(e1, e2) {
  unwrap <- function(e) if (inherits(e, "mixcel_cell")) vctrs::field(e, "value") else e
  if (missing(e2)) {
    res <- get(.Generic)(unwrap(e1))
  } else {
    res <- get(.Generic)(unwrap(e1), unwrap(e2))
  }
  if (.Generic %in% c("==", "!=", "<", ">", "<=", ">=", "&", "|", "!")) {
    return(res)
  }
  styled <- if (inherits(e1, "mixcel_cell")) e1 else e2
  style <- vctrs::field(styled, "style")
  new_mixcel_cell(res, vctrs::vec_recycle(style, vctrs::vec_size(res)))
}

# Container --------------------------------------------------------------------

#' Base S7 class for mixcel vectors
#'
#' `class_mixcel` inherits from [vecvec::class_vecvec]. Its parts are cell
#' records holding values of one type with their [stylish] formatting, so a
#' single vector can hold e.g. dates, text and numbers, each with its style.
#'
#' @usage NULL
#' @export
class_mixcel <- S7::new_class(
  "mixcel",
  parent = class_vecvec
)

#' Create a mixcel vector
#'
#' @param value A vector of cell values of a single type.
#' @param style A [stylish] vector the same length as `value`, or `NULL` for
#'   no formatting information.
#'
#' @return A `mixcel` vector.
#'
#' @examples
#' c(mixcel(as.Date("2026-11-29")), mixcel("date"), mixcel(42))
#' @export
mixcel <- function(value = logical(), style = NULL) {
  new_mixcel(new_mixcel_cell(value, style))
}

#' @rdname mixcel
#' @param x A cell record.
#' @export
new_mixcel <- function(x = new_mixcel_cell()) {
  stopifnot(inherits(x, "mixcel_cell"))
  class_mixcel(list(x))
}

#' Check if an object is a mixcel vector
#' @param x An object to test.
#' @export
is_mixcel <- function(x) {
  S7::S7_inherits(x, class_mixcel)
}

#' Cell values and styles
#'
#' `cell_value()` returns the values of a [mixcel] vector as a plain
#' [vecvec::vecvec] (it may still mix types; use [vecvec::unvecvec()] to
#' simplify). `cell_style()` returns their formatting as a [stylish] vector.
#'
#' @param x A [mixcel] vector.
#' @export
cell_value <- function(x) {
  vecvec::class_vecvec(
    x = lapply(x@x, vctrs::field, "value"),
    i = S7::S7_data(x)
  )
}

#' @rdname cell_value
#' @export
cell_style <- function(x) {
  styles <- lapply(x@x, vctrs::field, "style")
  vctrs::vec_slice(vctrs::vec_c(!!!styles), S7::S7_data(x))
}

# vctrs ------------------------------------------------------------------------

#' @export
S7::method(vec_ptype_full, class_mixcel) <- function(x, ...) "mixcel"

#' @export
S7::method(vec_ptype_abbr, class_mixcel) <- function(x, ...) "mixcel"

vec_ptype2_mixcel <- function(x, y, ...) {
  if (is_mixcel(x) && is_mixcel(y)) {
    return(class_mixcel(x = c(x@x, y@x), i = integer()))
  }
  class_mixcel()
}

# Plain vectors become cells without formatting information.
vec_cast_to_mixcel <- function(x, to, ...) {
  if (is_mixcel(x)) return(x)
  if (vecvec::is_vecvec(x)) {
    return(class_mixcel(x = lapply(x@x, new_mixcel_cell), i = S7::S7_data(x)))
  }
  mixcel(x)
}

# vecvec stores non-vecvec inputs as new parts unchanged, so cast them first.
S7::method(c, class_mixcel) <- function(...) {
  dots <- unname(rlang::list2(...))
  dots <- lapply(dots, vec_cast_to_mixcel)
  do.call(utils::getS3method("c", "vecvec::vecvec"), dots)
}

#' @export
`[<-.mixcel::mixcel` <- function(x, i, ..., value) {
  value <- vec_cast_to_mixcel(value)
  NextMethod()
}

#' @export
`[[<-.mixcel::mixcel` <- function(x, i, ..., value) {
  value <- vec_cast_to_mixcel(value)
  NextMethod()
}
