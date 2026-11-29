xl_error_strings <- c(
  "#NULL!", "#DIV/0!", "#VALUE!", "#REF!", "#NAME?", "#NUM!", "#N/A",
  "#GETTING_DATA", "#SPILL!", "#CONNECT!", "#BLOCKED!", "#UNKNOWN!",
  "#FIELD!", "#CALC!"
)

#' Spreadsheet error values
#'
#' `xl_error()` creates a vector of spreadsheet errors, such as `#N/A` or
#' `#DIV/0!`. [read_mixcel()] returns error cells as `xl_error` values, rather
#' than turning them into `NA`, so you can see where a spreadsheet's formulas
#' failed.
#'
#' Errors are stored as the numbers returned by Excel's `ERROR.TYPE()`
#' function:
#'
#' | code | error |
#' |---:|:---|
#' | 1 | `#NULL!` |
#' | 2 | `#DIV/0!` |
#' | 3 | `#VALUE!` |
#' | 4 | `#REF!` |
#' | 5 | `#NAME?` |
#' | 6 | `#NUM!` |
#' | 7 | `#N/A` |
#' | 8 | `#GETTING_DATA` |
#' | 9 | `#SPILL!` |
#' | 10 | `#CONNECT!` |
#' | 11 | `#BLOCKED!` |
#' | 12 | `#UNKNOWN!` |
#' | 13 | `#FIELD!` |
#' | 14 | `#CALC!` |
#'
#' @param x A character vector of error strings (e.g. `"#N/A"`), or an integer
#'   vector of `ERROR.TYPE()` codes. `NA` gives a missing value.
#' @return An `xl_error` vector.
#' @export
#' @examples
#' xl_error(c("#N/A", "#DIV/0!", NA))
#' xl_error(7L)
#'
#' # Error cells read from a spreadsheet
#' df <- read_mixcel(mixcel_example("clippy.xlsx"))
#' is_xl_error(df$value)
xl_error <- function(x = character()) {
  if (is.character(x)) {
    code <- match(x, xl_error_strings)
    bad <- is.na(code) & !is.na(x)
  } else {
    code <- vctrs::vec_cast(x, integer())
    bad <- !is.na(code) & (code < 1L | code > length(xl_error_strings))
  }
  if (any(bad)) {
    cli::cli_abort(
      "Unknown spreadsheet error value{?s}: {.val {unique(x[bad])}}."
    )
  }
  new_xl_error(code)
}

new_xl_error <- function(x = integer()) {
  vctrs::new_vctr(as.integer(x), class = "xl_error", inherit_base_type = FALSE)
}

#' @rdname xl_error
#' @export
is_xl_error <- function(x) {
  inherits(x, "xl_error")
}

#' @export
format.xl_error <- function(x, ...) {
  out <- xl_error_strings[vctrs::vec_data(x)]
  out[is.na(out)] <- NA_character_
  out
}

#' @export
as.character.xl_error <- function(x, ...) {
  format(x)
}

#' @export
obj_print_data.xl_error <- function(x, ...) {
  if (length(x) == 0) {
    return(invisible(x))
  }
  out <- format(x)
  names(out) <- names(x)
  print(out, quote = FALSE)
  invisible(x)
}

#' @export
vec_ptype_abbr.xl_error <- function(x, ...) {
  "xl_err"
}

#' @export
vec_ptype_full.xl_error <- function(x, ...) {
  "xl_error"
}

#' @export
vec_ptype2.xl_error.xl_error <- function(x, y, ...) new_xl_error()

#' @export
vec_cast.xl_error.xl_error <- function(x, to, ...) x

#' @export
vec_cast.character.xl_error <- function(x, to, ...) format(x)
