#' @keywords internal
"_PACKAGE"

## usethis namespace: start
#' @useDynLib mixcel, .registration = TRUE
## usethis namespace: end

## mockable bindings: start
## mockable bindings: end
NULL

#' @importFrom vctrs obj_print_data vec_ptype_abbr vec_ptype_full vec_ptype2 vec_cast
NULL

# The constructors of vecvec subclasses (class_stylish, class_mixcel) are
# copied from vecvec::class_vecvec by S7, and their default `i` argument calls
# `list_sizes()` in this namespace.
#' @importFrom vctrs list_sizes
NULL
