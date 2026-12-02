# Cell comments ----------------------------------------------------------------
#
# A `comment` vector (class "comment"; created by xl_comment(), as base R
# has a comment() function) is a classed vctrs `list_of`, one element per cell:
# NULL for a cell without a comment, or the cell's comment thread as a tibble
# with one row per post (the comment first, then its replies, in order):
#
#   author  chr     who wrote it (NA if unknown)
#   text    chr     what they wrote
#   time    dttm    when (UTC; NA if unknown, as the reader doesn't read it yet)
#
# A cell has at most one comment in Excel; a threaded comment can have
# replies. It is a field of the `mixcel` record (R/cell.R), so it moves with
# its cell through slicing, combining, sorting and dplyr verbs.

# The columns of a comment thread.
comment_thread_ptype <- function() {
  tibble::tibble(
    author = character(),
    text = character(),
    time = as.POSIXct(character(), tz = "UTC")
  )
}

new_xl_comment <- function(x = list()) {
  vctrs::new_list_of(x, ptype = comment_thread_ptype(), class = "comment")
}

#' Cell comments
#'
#' `xl_comment()` creates a vector of cell comments, one element per cell.
#' [read_mixcel()] attaches one to every cell; get them with
#' [cell_comment()].
#'
#' Each element is `NULL` for a cell without a comment, or the cell's comment
#' thread: a tibble with one row per post (the comment first, then its
#' replies) and columns `author`, `text` and `time` (when it was written, in
#' UTC; `NA` if unknown). In Excel a cell has at most one comment, which can
#' have replies if it is a threaded comment.
#'
#' Comments print as their first post, with the number of replies, e.g.
#' `Carol: Is this right? (+1 reply)`.
#'
#' @param text A character vector of comments, one per cell (`NA` for none),
#'   or a list with one element per cell: `NULL` for none, or a data frame of
#'   the thread with columns `text` and, optionally, `author` and `time`.
#' @param author A character vector of authors of the comments in `text`
#'   (when `text` is a character vector), recycled to its length. `NA` if
#'   unknown.
#' @return A `comment` vector.
#' @seealso [cell_comment()] to get the comments of cells.
#' @examples
#' xl_comment(c(NA, "Check this", "Estimated"), author = "Alice")
#'
#' # A threaded comment with a reply
#' xl_comment(list(
#'   NULL,
#'   data.frame(author = c("Carol", "Dave"), text = c("Is this right?", "Yes"))
#' ))
#' @export
xl_comment <- function(text = character(), author = NA_character_) {
  if (is.list(text) && !is.data.frame(text)) {
    return(new_xl_comment(lapply(seq_along(text), function(i) as_comment_thread(text[[i]], i))))
  }
  text <- vctrs::vec_cast(text, character(), x_arg = "text")
  author <- vctrs::vec_cast(author, character(), x_arg = "author")
  author <- vctrs::vec_recycle(author, length(text), x_arg = "author")
  threads <- lapply(seq_along(text), function(i) {
    if (is.na(text[[i]])) {
      return(NULL)
    }
    tibble::tibble(
      author = author[[i]],
      text = text[[i]],
      time = as.POSIXct(NA_real_, tz = "UTC")
    )
  })
  new_xl_comment(threads)
}

# A thread (or NULL) from `x`, element `i` of the list given to xl_comment().
as_comment_thread <- function(x, i) {
  if (is.null(x)) {
    return(NULL)
  }
  if (!is.data.frame(x)) {
    cli::cli_abort(
      "Element {i} of {.arg text} must be a data frame or {.code NULL}, not {.obj_type_friendly {x}}.",
      call = rlang::caller_env(2)
    )
  }
  if (!"text" %in% names(x)) {
    cli::cli_abort(
      "Element {i} of {.arg text} must have a {.field text} column.",
      call = rlang::caller_env(2)
    )
  }
  bad <- setdiff(names(x), names(comment_thread_ptype()))
  if (length(bad)) {
    cli::cli_abort(
      "Element {i} of {.arg text} has unknown column{?s} {.field {bad}}; use {.field author}, {.field text} and {.field time}.",
      call = rlang::caller_env(2)
    )
  }
  if (nrow(x) == 0L) {
    return(NULL)
  }
  n <- nrow(x)
  tibble::tibble(
    author = vctrs::vec_cast(if (is.null(x$author)) rep(NA_character_, n) else x$author, character()),
    text = vctrs::vec_cast(x$text, character()),
    time = if (is.null(x$time)) as.POSIXct(rep(NA_real_, n), tz = "UTC") else as.POSIXct(x$time, tz = "UTC")
  )
}

#' @rdname xl_comment
#' @param x An object.
#' @export
is_xl_comment <- function(x) {
  inherits(x, "comment")
}

# Does each cell have a comment?
has_comment <- function(x) {
  !vapply(vctrs::vec_data(x), is.null, logical(1L))
}

# Printing ---------------------------------------------------------------------

# "Carol: Is this right? (+1 reply)": the first post, with its author if
# known, and the number of replies. NA for cells without a comment.
#' @export
format.comment <- function(x, ...) {
  vapply(vctrs::vec_data(x), function(thread) {
    if (is.null(thread)) {
      return(NA_character_)
    }
    first <- gsub("\\s+", " ", thread$text[[1L]])
    who <- thread$author[[1L]]
    out <- if (is.na(who)) first else paste0(who, ": ", first)
    replies <- nrow(thread) - 1L
    if (replies > 0L) {
      out <- paste0(out, " (+", replies, if (replies == 1L) " reply)" else " replies)")
    }
    out
  }, character(1L))
}

#' @export
obj_print_data.comment <- function(x, ...) {
  if (length(x) == 0L) {
    return(invisible(x))
  }
  out <- format(x)
  out[is.na(out)] <- "<none>"
  names(out) <- names(x)
  print(out, quote = FALSE)
  invisible(x)
}

#' @export
vec_ptype_full.comment <- function(x, ...) "comment"

#' @export
vec_ptype_abbr.comment <- function(x, ...) "comment"

# Comments combine with comments; their threads all have the same columns.
#' @export
vec_ptype2.comment.comment <- function(x, y, ...) new_xl_comment()

#' @export
vec_cast.comment.comment <- function(x, to, ...) x

# In a tibble, comments show as their first post (as format()), blank for
# cells without one.
#' @exportS3Method pillar::pillar_shaft
pillar_shaft.comment <- function(x, ...) {
  out <- format(x)
  out[is.na(out)] <- ""
  pillar::new_pillar_shaft_simple(out, align = "left", min_width = 10L)
}
