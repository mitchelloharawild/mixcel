# Adapted from readxl (https://github.com/tidyverse/readxl), R/read_excel.R
# Copyright Posit, PBC. MIT licence; see LICENSE.note.

#' Read xls and xlsx files, keeping every cell's own type
#'
#' `read_mixcel()` calls [mixcel_format()] to determine if `path` is xls or
#' xlsx, based on the file extension and the file itself, in that order. Use
#' `read_mixcel_xls()` and `read_mixcel_xlsx()` directly if you know better and
#' want to prevent such guessing.
#'
#' Unlike [readxl::read_excel()], mixcel never guesses or coerces column
#' types, and keeps each cell's formatting. Every column is a [mixcel]
#' vector, in which each cell keeps its own value, type and style:
#'
#' * Values are double (numbers), [POSIXct][base::POSIXct] in UTC
#'   (date-formatted numbers), logical, character (text, kept exactly as
#'   stored, so numbers stored as text stay text) or [xl_error] (errors such
#'   as `#N/A`). Blank cells have no value but keep their style.
#' * Styles are [stylish] vectors: the font, number format, fill, borders,
#'   alignment and protection of each cell. Get them with [cell_style()],
#'   [style_table()] or accessors such as [font_bold()].
#' * The column type is the type of the values, marked with `~` if the
#'   cells are styled, e.g. `<chr~>`, or `<vecvec~>` for a column of mixed
#'   types.
#'
#' [cell_value()] drops the styles: a column whose non-blank cells all have
#' one type becomes a plain vector of that type (blank cells are `NA`), a
#' column with no values a logical vector of `NA`, and a column with more than
#' one type a mixed-type [vecvec][vecvec::vecvec].
#'
#' @param path Path to the xls/xlsx file.
#' @param sheet Sheet to read. Either a string (the name of a sheet), or an
#'   integer (the position of the sheet). Ignored if the sheet is specified via
#'   `range`. If neither argument specifies the sheet, defaults to the first
#'   sheet.
#' @param range A cell range to read from, as described in [cell-specification].
#'   Includes typical Excel ranges like "B3:D87", possibly including the sheet
#'   name like "Budget!B2:G14", and more. Interpreted strictly, even if the
#'   range forces the inclusion of leading or trailing empty rows or columns.
#'   Takes precedence over `skip`, `n_max` and `sheet`.
#' @param col_names Where the column names come from: `TRUE` to read them
#'   from the header rows (see `col_rows`), `FALSE` to get default names, a
#'   character vector giving a name for each column, or a nested list giving
#'   names in a hierarchy (see *Multi-row headers* below).
#' @param col_rows The number of header rows at the top of the area read.
#'   They are always used up, whatever `col_names` says: with
#'   `col_names = FALSE` or supplied names they are dropped. The default,
#'   `NULL`, means 1 if `col_names = TRUE` and 0 otherwise. With more than one
#'   header row, the column names form a hierarchy, returned as data frame
#'   columns (see *Multi-row headers* below).
#' @param col_span With more than one header row, which cues say that a
#'   header label covers more than one column. Any of `"merged"` (merged
#'   cells), `"blank"` (blank cells to the right of a label) and `"repeat"`
#'   (the same label repeated in neighbouring cells), or `character()` for
#'   none. Defaults to `"merged"`.
#' @param col_sep `NULL` (the default) to return a hierarchy of column names
#'   as nested data frame columns, or a string to return flat names instead,
#'   each column's labels joined by `col_sep` (e.g. `"Revenue_2020"`).
#' @param na Character vector of strings to interpret as missing values. By
#'   default nothing is treated as missing except blank cells. A cell whose
#'   value (as text, e.g. `"n/a"`, `"-99"`, `"TRUE"` or `"#N/A"`) matches
#'   becomes a blank cell.
#' @param trim_ws Should leading and trailing whitespace be trimmed from text
#'   cells (and before matching `na`)? Defaults to `FALSE`, keeping text
#'   exactly as stored.
#' @param skip Minimum number of rows to skip before reading anything, be it
#'   column names or data. Leading empty rows are automatically skipped, so this
#'   is a lower bound. Ignored if `range` is given.
#' @param n_max Maximum number of data rows to read. Trailing empty rows are
#'   automatically skipped, so this is an upper bound on the number of rows in
#'   the returned tibble. Ignored if `range` is given.
#' @param progress Display a progress spinner? By default, the spinner appears
#'   only in an interactive session, outside the context of knitting a document,
#'   and when the call is likely to run for several seconds or more. See
#'   [mixcel_progress()] for more details.
#' @param .name_repair Handling of column names. Passed along to
#'   [tibble::as_tibble()]. The default is `.name_repair = "unique"`, which
#'   ensures column names are not empty and are unique.
#' @section Multi-row headers:
#' With `col_rows` greater than 1, the header rows are read as a hierarchy.
#' A label in an upper row covers the columns below it that it spans, and
#' those columns are returned together as a data frame column named by the
#' label. For example, with `"Revenue"` merged over three columns above
#' `2020`, `2021` and `2022`, `df$Revenue` is a tibble with those three
#' columns.
#'
#' * A label spans more than one column only by the cues in `col_span`
#'   (merged cells, by default). Spans never cross the edge of the label
#'   above them: a merge that does is clipped, with a warning.
#' * A blank cell below a label means that column has no deeper labels: it
#'   is a plain column at that level. Blank cells are never filled downwards.
#' * The last header row names one column per cell; no span starts there,
#'   so with `col_rows = 1` the names are exactly the first row.
#' * Name repair (`.name_repair`) is applied within each data frame column
#'   separately.
#' * A merge whose top-left cell is outside the area read has no label in the
#'   area; the columns it covers still form a group, with a repaired name.
#'
#' Names can also be given as a nested list in `col_names`: an unnamed string
#' is one column, a named element is a data frame column whose value (a
#' character vector or a list) gives its columns, and an unnamed list is a
#' data frame column without a name. For example
#' `list("Region", Revenue = c("2020", "2021"), Costs = c("2020", "2021"))`.
#'
#' @return A [tibble][tibble::tibble-package].
#' @seealso [cell-specification] for more details on targetting cells with the
#'   `range` argument
#' @export
#' @examples
#' datasets <- mixcel_example("datasets.xlsx")
#' read_mixcel(datasets)
#'
#' # Specify sheet either by position or by name
#' read_mixcel(datasets, 2)
#' read_mixcel(datasets, "mtcars")
#'
#' # Skip rows and use default column names
#' read_mixcel(datasets, skip = 10, col_names = FALSE)
#'
#' # Every cell keeps its own type and style
#' df <- read_mixcel(mixcel_example("clippy.xlsx"))
#' df
#' cell_value(df$value)
#' cell_style(df$value)
#' style_table(df$value)
#'
#' # Numbers stored as text, errors and dates keep their own types
#' read_mixcel(mixcel_example("type-me.xlsx"), sheet = "numeric_coercion")
#'
#' # Treat some values as missing
#' read_mixcel(mixcel_example("deaths.xlsx"), range = "arts!A5:F15", na = "")
#'
#' # Limit the number of data rows read
#' read_mixcel(datasets, n_max = 3)
#'
#' # Read from an Excel range using A1 or R1C1 notation
#' read_mixcel(datasets, range = "C1:E7")
#' read_mixcel(datasets, range = "R1C2:R2C5")
#'
#' # Specify the sheet as part of the range
#' read_mixcel(datasets, range = "mtcars!B1:D5")
#'
#' # Read only specific rows or columns
#' read_mixcel(datasets, range = cell_rows(102:151), col_names = FALSE)
#' read_mixcel(datasets, range = cell_cols("B:D"))
#'
#' # Multi-row headers become data frame columns
#' headers <- mixcel_example("headers.xlsx")
#' df <- read_mixcel(headers, col_rows = 2)
#' df
#' df$Revenue
#'
#' # ... or flat names
#' read_mixcel(headers, col_rows = 2, col_sep = "_")
#'
#' # Supply a hierarchy of names (the header rows are dropped)
#' read_mixcel(
#'   headers,
#'   col_rows = 2,
#'   col_names = list("region", revenue = c("y20", "y21", "y22"), costs = c("y20", "y21"))
#' )
#'
#' # "universal" names are unique and syntactic
#' read_mixcel(
#'   mixcel_example("deaths.xlsx"),
#'   range = "arts!A5:F15",
#'   .name_repair = "universal"
#' )
read_mixcel <- function(
  path,
  sheet = NULL,
  range = NULL,
  col_names = TRUE,
  col_rows = NULL,
  col_span = "merged",
  col_sep = NULL,
  na = character(),
  trim_ws = FALSE,
  skip = 0,
  n_max = Inf,
  progress = mixcel_progress(),
  .name_repair = "unique"
) {
  path <- check_file(path)
  format <- check_format(path)
  read_mixcel_(
    path = path, sheet = sheet, range = range, col_names = col_names,
    col_rows = col_rows, col_span = col_span, col_sep = col_sep,
    na = na, trim_ws = trim_ws, skip = skip, n_max = n_max,
    progress = progress, .name_repair = .name_repair, format = format
  )
}

#' @rdname read_mixcel
#' @export
read_mixcel_xls <- function(
  path,
  sheet = NULL,
  range = NULL,
  col_names = TRUE,
  col_rows = NULL,
  col_span = "merged",
  col_sep = NULL,
  na = character(),
  trim_ws = FALSE,
  skip = 0,
  n_max = Inf,
  progress = mixcel_progress(),
  .name_repair = "unique"
) {
  path <- check_file(path)
  read_mixcel_(
    path = path, sheet = sheet, range = range, col_names = col_names,
    col_rows = col_rows, col_span = col_span, col_sep = col_sep,
    na = na, trim_ws = trim_ws, skip = skip, n_max = n_max,
    progress = progress, .name_repair = .name_repair, format = "xls"
  )
}

#' @rdname read_mixcel
#' @export
read_mixcel_xlsx <- function(
  path,
  sheet = NULL,
  range = NULL,
  col_names = TRUE,
  col_rows = NULL,
  col_span = "merged",
  col_sep = NULL,
  na = character(),
  trim_ws = FALSE,
  skip = 0,
  n_max = Inf,
  progress = mixcel_progress(),
  .name_repair = "unique"
) {
  path <- check_file(path)
  if (!identical(format_from_signature(path), "xlsx")) {
    cli::cli_abort(c(
      "This {.arg path} does not appear to be an xlsx file:",
      " " = "{.path {path}}",
      "i" = if (identical(format_from_signature(path), "xls")) {
        "Did you mean to call {.fun read_mixcel_xls}?"
      }
    ))
  }
  read_mixcel_(
    path = path, sheet = sheet, range = range, col_names = col_names,
    col_rows = col_rows, col_span = col_span, col_sep = col_sep,
    na = na, trim_ws = trim_ws, skip = skip, n_max = n_max,
    progress = progress, .name_repair = .name_repair, format = "xlsx"
  )
}

read_mixcel_ <- function(
  path,
  sheet = NULL,
  range = NULL,
  col_names = TRUE,
  col_rows = NULL,
  col_span = "merged",
  col_sep = NULL,
  na = character(),
  trim_ws = FALSE,
  skip = 0,
  n_max = Inf,
  progress = mixcel_progress(),
  .name_repair = "unique",
  format
) {
  col_span <- check_col_span(col_span)
  col_sep <- check_col_sep(col_sep)
  raw <- read_mixcel_raw_(
    path = path, sheet = sheet, range = range, col_names = col_names,
    col_rows = col_rows, na = na, trim_ws = trim_ws, skip = skip,
    n_max = n_max, progress = progress, format = format
  )
  mixcel_tibble(
    raw, col_names = col_names, col_span = col_span, col_sep = col_sep,
    .name_repair = .name_repair
  )
}

#' Read the raw cell data and metadata of a sheet
#'
#' Internal. Returns the list produced by the C++ reader:
#'
#' * `columns`: one element per column, each a list with
#'   * `slots`: `list(num = <dbl>, dttm = <POSIXct>, lgl = <lgl>,
#'     chr = <chr>, err = <int>)`, the cell values of each type in row order
#'     (`err` holds [xl_error] codes);
#'   * `type`: integer, per row, the slot holding the value (`0` = blank,
#'     `1` num, `2` dttm, `3` lgl, `4` chr, `5` err);
#'   * `pos`: integer, per row, 1-based position within that slot (`NA` for
#'     blanks);
#'   * `style`: integer, per row, the cell's style id: a 1-based row of
#'     `styles`. Blank cells inside the area take the style of their
#'     style-only cell record, else their row's, else their column's default
#'     style, else `NA`.
#'   * `is_formula`: logical, per row.
#' * `col_names`: character matrix, `col_rows` by the number of columns, the
#'   header rows as text (row `r` is header row `r`; `NA` if blank). Zero rows
#'   if `col_rows = 0`; zero columns if the area is empty. The header rows are
#'   read whatever `col_names` is: deciding what to do with them is left to
#'   the caller.
#' * `header_style`: integer matrix, the same shape as `col_names`, the
#'   header cells' style ids (as `style`).
#' * `styles`: the style table (see `style_table_schema()` in R/styles.R),
#'   only the rows used by the cells read, in order of their original index.
#' * `comments`: tibble `row, col, author, text, threaded`, one row per
#'   comment on a cell of the area (sheet-absolute, 1-based), ordered by
#'   cell. Zero rows (same columns) if there are none. `author` is `NA` if
#'   unknown. xlsx: legacy comments (`xl/commentsN.xml`, rich-text runs
#'   concatenated) and threaded comments (`threaded = TRUE`, one row per
#'   comment and reply, root first, authors from the persons part). A cell
#'   with a threaded comment drops its legacy placeholder comment. xls
#'   (BIFF8): NOTE records (cell, author) joined to the TXO text of their
#'   comment object, via a libxls patch; never threaded. BIFF5 files give
#'   zero rows.
#' * `sheet`: a list describing the sheet and the area read. All row and
#'   column numbers are sheet-absolute and 1-based. "The area" is
#'   `header_rows` plus `rows`, by `cols`; metadata is returned only where it
#'   meets the area.
#'   * `name`: the sheet name;
#'   * `header_rows`: integer, the `col_rows` header rows: consecutive rows
#'     from the first row of the area, whether or not they hold cells
#'     (`integer(0)` if `col_rows = 0` or the area is empty);
#'   * `rows`, `cols`: integer, the data rows (after the header rows) and the
#'     columns read;
#'   * `merges`: tibble `first_row, first_col, last_row, last_col`, one row
#'     per merged range that overlaps the area (the range is given whole,
#'     even where it extends beyond the area);
#'   * `hidden_rows`, `hidden_cols`: integer, the hidden rows and columns of
#'     the area;
#'   * `col_widths`: tibble `col, width, custom`, one row per column of the
#'     area. `width` is in Excel character widths, padding included (xlsx
#'     `<col width>`, xls COLINFO / 256), so 9.140625 is Excel's default
#'     64-pixel column. Columns with no width of their own get the sheet
#'     default (xlsx `defaultColWidth`, else computed from `baseColWidth`;
#'     xls DEFCOLWIDTH), computed with a 7-pixel maximum digit width.
#'     `custom` is `TRUE` if the width was set by hand (xlsx `customWidth`,
#'     xls `fUserSet`);
#'   * `row_heights`: tibble `row, height, custom`, one row per row of the
#'     area, `height` in points (xlsx `<row ht>`, xls ROW twips / 20; else the
#'     sheet default). `custom` is `TRUE` if the height was set by hand (xlsx
#'     `customHeight`, xls `fUnsynced`).
#'
#' @inheritParams read_mixcel
#' @param col_rows The number of header rows (0 or more), read from the first
#'   row of the area. `NULL` means 1 if `col_names = TRUE`, else 0 (see
#'   `check_col_rows()`).
#' @param format `"xls"` or `"xlsx"`.
#' @keywords internal
#' @noRd
read_mixcel_raw_ <- function(
  path,
  sheet = NULL,
  range = NULL,
  col_names = TRUE,
  col_rows = NULL,
  na = character(),
  trim_ws = FALSE,
  skip = 0,
  n_max = Inf,
  progress = mixcel_progress(),
  format = NULL
) {
  if (is.null(format)) {
    path <- check_file(path)
    format <- check_format(path)
  }
  if (format == "xls") {
    sheets_fun <- xls_sheets
    read_fun <- read_xls_raw_
  } else {
    sheets_fun <- xlsx_sheets
    read_fun <- read_xlsx_raw_
  }
  check_col_names(col_names)
  col_rows <- check_col_rows(col_rows, col_names)
  sheet <- standardise_sheet(sheet, range, sheets_fun(path))
  shim <- !is.null(range)
  limits <- standardise_limits(
    range,
    skip,
    n_max,
    col_rows = col_rows
  )
  check_col_rows_in_range(col_rows, limits, shim)
  na <- check_na(na)
  trim_ws <- check_bool(trim_ws, "trim_ws")
  progress <- check_bool(progress, "progress")
  raw <- read_fun(
    path = path,
    sheet_i = sheet,
    limits = limits,
    shim = shim,
    col_rows = col_rows,
    na = na,
    trim_ws = trim_ws,
    progress = progress
  )
  finalise_metadata(finalise_styles(raw))
}

# The reader returns its metadata tables as plain lists of columns; make
# them tibbles (zero rows when empty, with the same columns).
finalise_metadata <- function(raw) {
  as_tbl <- function(x) tibble::new_tibble(x, nrow = vctrs::vec_size_common(!!!unname(x)))
  sheet <- raw$sheet
  for (nm in c("merges", "col_widths", "row_heights")) {
    sheet[[nm]] <- as_tbl(sheet[[nm]])
  }
  raw$sheet <- sheet
  comments <- as_tbl(raw$comments)
  # by cell; a thread keeps its order (root comment first)
  raw$comments <- vctrs::vec_slice(comments, order(comments$row, comments$col, method = "radix"))
  raw
}

# Building the tibble ----------------------------------------------------------

mixcel_tibble <- function(raw, col_names = TRUE, col_span = "merged",
                          col_sep = NULL, .name_repair = "unique") {
  styles <- if (is.null(raw$styles)) empty_style_table() else raw$styles
  cols <- lapply(seq_along(raw$columns), function(j) {
    build_values(raw$columns[[j]], styles = styles, comment = column_comments(raw, j))
  })
  p <- length(cols)
  if (p == 0L) {
    return(tibble::tibble())
  }
  tree <- if (is.list(col_names)) {
    col_names_tree(col_names, p)
  } else if (is.character(col_names)) {
    if (length(col_names) != p) {
      cli::cli_abort(
        "Sheet has {p} column{?s}, but {.arg col_names} has length {length(col_names)}.",
        call = NULL
      )
    }
    flat_tree(p, col_names)
  } else if (isTRUE(col_names)) {
    header_names_tree(raw, col_span)
  } else {
    flat_tree(p)
  }
  if (!is.null(col_sep)) {
    tree <- flat_tree(p, flatten_tree_names(tree, col_sep))
  }
  nest_columns(cols, tree, .name_repair = .name_repair)
}

# The tree of column names in the header rows. One header row gives flat
# names; more are inferred from merges and the other `col_span` cues (see
# R/col-headers.R).
header_names_tree <- function(raw, col_span) {
  labels <- raw$col_names
  if (nrow(labels) == 1L) {
    return(flat_tree(ncol(labels), labels[1L, ]))
  }
  sheet <- raw$sheet
  origin <- c(sheet$header_rows[[1]], sheet$cols[[1]])
  m <- sheet$merges
  merges <- data.frame(
    first_row = m$first_row - origin[[1]] + 1L,
    first_col = m$first_col - origin[[2]] + 1L,
    last_row = m$last_row - origin[[1]] + 1L,
    last_col = m$last_col - origin[[2]] + 1L
  )
  nodes <- header_nodes(labels, merges, span = col_span, origin = origin)
  header_tree(nodes$nodes, nodes$labels)
}

# The comments on the data cells of column `j` of the area, as an
# `comment` vector (R/comment.R), one element per data row. The reader gives
# one row per post, sheet-absolute and ordered by cell, a thread's posts in
# order (root first).
column_comments <- function(raw, j) {
  n <- length(raw$columns[[j]]$type)
  threads <- vector("list", n)
  cm <- raw$comments
  rows <- raw$sheet$rows
  if (!is.null(cm) && nrow(cm) > 0L && length(rows) == n) {
    cm <- cm[cm$col == raw$sheet$cols[[j]], , drop = FALSE]
    pos <- match(cm$row, rows)
    keep <- !is.na(pos)
    cm <- cm[keep, , drop = FALSE]
    pos <- pos[keep]
    for (p in unique(pos)) {
      post <- pos == p
      threads[[p]] <- tibble::tibble(
        author = cm$author[post],
        text = cm$text[post],
        time = as.POSIXct(rep(NA_real_, sum(post)), tz = "UTC")
      )
    }
  }
  new_xl_comment(threads)
}

# Turn one raw column into a mixcel vector (R/cell.R): its values (a plain
# vector if all non-blank cells share one type, a vecvec otherwise, none if
# all are blank) with every cell's style and comment attached. `styles` is
# the style table the column's style ids point into; `comment` is from
# column_comments().
build_values <- function(col, styles = empty_style_table(), comment = NULL) {
  slots <- col$slots
  slots$err <- new_xl_error(slots$err)
  keep <- lengths(slots) > 0L
  type <- col$type
  type[type == 0L] <- NA_integer_

  ids <- col$style
  if (is.null(ids) || nrow(styles) == 0L) {
    ids <- rep(NA_integer_, length(type))
  }
  style <- stylish_from_ids(ids, styles)

  if (!any(keep)) {
    return(new_mixcel(vctrs::unspecified(length(type)), style, comment))
  }
  if (sum(keep) == 1L) {
    return(new_mixcel(vctrs::vec_slice(slots[[which(keep)]], col$pos), style, comment))
  }
  slots <- unname(slots[keep])
  offs <- c(0L, cumsum(lengths(slots)))[seq_along(slots)]
  remap <- rep(NA_integer_, length(keep))
  remap[keep] <- seq_along(slots)
  i <- offs[remap[type]] + col$pos
  new_mixcel(vecvec::class_vecvec(x = slots, i = i), style, comment)
}

set_mixcel_names <- function(l, .name_repair = "unique") {
  if (is.null(.name_repair)) {
    tibble::as_tibble(l)
  } else {
    tibble::as_tibble(l, .name_repair = .name_repair)
  }
}

# Helper functions -------------------------------------------------------------

## return a zero-indexed sheet number
standardise_sheet <- function(sheet, range, sheet_names) {
  range_sheet <- cellranger::as.cell_limits(range)[["sheet"]]
  if (!is.null(range_sheet) && !is.na(range_sheet)) {
    if (!is.null(sheet)) {
      message(
        "Two values given for `sheet`. ",
        "Using the `sheet` found in `range`:\n",
        range_sheet
      )
    }
    sheet <- range_sheet
  }

  if (is.null(sheet)) {
    sheet <- 1L
  }

  if (length(sheet) != 1) {
    stop("`sheet` must have length 1", call. = FALSE)
  }
  if (is.na(sheet)) {
    stop("`sheet` must not be `NA`", call. = FALSE)
  }

  if (is.numeric(sheet)) {
    if (!is.finite(sheet) || !is_integerish(sheet)) {
      stop("`sheet` must be a finite whole number", call. = FALSE)
    }
    if (sheet < 1) {
      stop("`sheet` must be positive", call. = FALSE)
    }
    sheet <- suppressWarnings(as.integer(sheet))
    if (is.na(sheet)) {
      stop(
        "`sheet` is too large to be represented as an integer",
        call. = FALSE
      )
    }
    sheet - 1L
  } else if (is.character(sheet)) {
    if (!(sheet %in% sheet_names)) {
      stop("Sheet '", sheet, "' not found", call. = FALSE)
    }
    match(sheet, sheet_names) - 1L
  } else {
    stop("`sheet` must be either an integer or a string.", call. = FALSE)
  }
}

## return a zero-indexed vector describing the corners of a cell rectangle:
## min_row, max_row, min_col, max_col
## NA becomes -1 and means "unspecified", by convention
## if both min and max are -1, for rows or cols, means "read them all"
## min_row = -2 is a special flag meaning "read no rows"
## without range, col_rows header rows are read on top of the n_max data rows
standardise_limits <- function(range, skip, n_max, col_rows) {
  if (is.null(range)) {
    skip <- check_non_negative_integer(skip, "skip")
    n_max <- check_non_negative_integer(n_max, "n_max")
    n_read <- n_max + col_rows
    limits <- c(
      min_row = if (n_read > 0) skip else -2,
      max_row = if (n_read == Inf || n_read == 0) NA else skip + n_read - 1,
      min_col = NA,
      max_col = NA
    )
  } else {
    limits <- cellranger::as.cell_limits(range)
    limits <- c(
      min_row = limits[["ul"]][1] - 1,
      max_row = limits[["lr"]][1] - 1,
      min_col = limits[["ul"]][2] - 1,
      max_col = limits[["lr"]][2] - 1
    )
  }
  na_limits <- is.na(limits)
  names <- names(limits)
  limits <- suppressWarnings(as.integer(limits))
  too_large <- !na_limits & is.na(limits)
  if (any(too_large)) {
    stop(
      "Row limits implied by `skip` and `n_max` are too large to be ",
      "represented as an integer",
      call. = FALSE
    )
  }
  limits[na_limits] <- -1L
  names(limits) <- names
  limits
}

check_col_names <- function(col_names) {
  ok <- is.character(col_names) || isTRUE(col_names) || isFALSE(col_names) ||
    (is.list(col_names) && !is.data.frame(col_names))
  if (!ok) {
    stop("`col_names` must be `TRUE`, `FALSE`, a character vector or a list.", call. = FALSE)
  }
  invisible(col_names)
}

# The number of header rows: by default 1 if col_names = TRUE, else 0
check_col_rows <- function(col_rows, col_names) {
  if (is.null(col_rows)) {
    return(if (isTRUE(col_names)) 1L else 0L)
  }
  if (
    length(col_rows) != 1 || !is.numeric(col_rows) || is.na(col_rows) ||
      !is_integerish(col_rows) || col_rows < 0 ||
      col_rows > .Machine$integer.max
  ) {
    cli::cli_abort(
      "{.arg col_rows} must be a single non-negative whole number.",
      call = NULL
    )
  }
  col_rows <- as.integer(col_rows)
  if (isTRUE(col_names) && col_rows == 0L) {
    cli::cli_abort(
      "{.code col_names = TRUE} needs at least one header row, not {.code col_rows = 0}.",
      call = NULL
    )
  }
  col_rows
}

# With a range, the header rows must fit inside it
check_col_rows_in_range <- function(col_rows, limits, shim) {
  if (!shim || limits[["min_row"]] < 0L || limits[["max_row"]] < 0L) {
    return(invisible())
  }
  n <- limits[["max_row"]] - limits[["min_row"]] + 1L
  if (col_rows > n) {
    cli::cli_abort(
      "{.arg col_rows} is {col_rows}, but {.arg range} has only {n} row{?s}.",
      call = NULL
    )
  }
  invisible()
}

check_col_span <- function(col_span) {
  cues <- c("merged", "blank", "repeat")
  if (is.null(col_span)) {
    return(character())
  }
  if (!is.character(col_span) || anyNA(col_span) || !all(col_span %in% cues)) {
    cli::cli_abort(
      "{.arg col_span} must be a character vector of {.or {.val {cues}}}.",
      call = NULL
    )
  }
  unique(col_span)
}

check_col_sep <- function(col_sep) {
  if (!is.null(col_sep) && !(rlang::is_string(col_sep) && !is.na(col_sep))) {
    cli::cli_abort("{.arg col_sep} must be {.code NULL} or a single string.", call = NULL)
  }
  col_sep
}

check_na <- function(na) {
  if (is.null(na)) {
    return(character())
  }
  if (!is.character(na)) {
    stop("`na` must be a character vector", call. = FALSE)
  }
  na[!is.na(na)]
}

check_bool <- function(bool, arg_name) {
  if (!isTRUE(bool) && !identical(bool, FALSE)) {
    stop("`", arg_name, "` must be either TRUE or FALSE", call. = FALSE)
  }
  bool
}

check_non_negative_integer <- function(i, arg_name) {
  if (
    length(i) != 1 || !is.numeric(i) || !is_integerish(i) || is.na(i) || i < 0
  ) {
    stop("`", arg_name, "` must be a positive integer", call. = FALSE)
  }
  i
}
