# Cell comments: xl_comment vectors, the comment field of mixcel cells, and
# reading them from metadata.xlsx (built by sheets/make-metadata-xlsx.R) and
# metadata.xls (its LibreOffice conversion).

read_meta <- function(ext = "xlsx", ...) {
  read_mixcel(test_sheet(paste0("metadata.", ext)), ...)
}

# the thread of cell `i` of column `col`
thread <- function(df, col, i) vctrs::vec_data(cell_comment(df[[col]]))[[i]]

test_that("xlsx comments are read as threads", {
  df <- read_meta()
  # A2: plain note
  a <- thread(df, "a", 1)
  expect_s3_class(a, "tbl_df")
  expect_named(a, c("author", "text", "time"))
  expect_identical(a$author, "Alice")
  expect_identical(a$text, "Plain note")
  expect_true(is.na(a$time))
  expect_s3_class(a$time, "POSIXct")
  expect_identical(attr(a$time, "tzone"), "UTC")
  # C4: rich text is joined
  expect_identical(thread(df, "c", 3)$author, "Bob")
  expect_identical(thread(df, "c", 3)$text, "Bob:\nrich & text")
  # B5: a threaded comment, the comment then its reply
  b <- thread(df, "b", 4)
  expect_identical(nrow(b), 2L)
  expect_identical(b$author, c("Carol", "Dave"))
  expect_identical(b$text, c("Is this right?", "Yes"))
  expect_true(all(is.na(b$time)))
})

test_that("cells without a comment have NULL", {
  df <- read_meta()
  has <- lapply(df, function(col) !vapply(vctrs::vec_data(cell_comment(col)), is.null, logical(1)))
  expect_identical(which(has$a), 1L)
  expect_identical(which(has$b), 4L)
  expect_identical(which(has$c), 3L)
  expect_false(any(has$d))
  expect_false(any(has$e))
  expect_null(thread(df, "a", 2))
})

test_that("xls comments are read as threads", {
  df <- read_meta("xls")
  a <- thread(df, "a", 1)
  expect_identical(a$text, "Plain note")
  expect_identical(a$author, "Unknown Author")
  expect_identical(thread(df, "c", 3)$text, "Bob:\nrich & text")
  # the threaded comment is a single post with the replies in its text
  b <- thread(df, "b", 4)
  expect_identical(nrow(b), 1L)
  expect_match(b$text, "^\\[Threaded comment\\]")
  expect_null(thread(df, "d", 1))
  expect_identical(
    lengths(lapply(df, function(col) Filter(Negate(is.null), vctrs::vec_data(cell_comment(col))))),
    c(a = 1L, b = 1L, c = 1L, d = 0L, e = 0L)
  )
})

test_that("comments follow the range", {
  for (ext in c("xlsx", "xls")) {
    df <- read_meta(ext, range = "A4:E8", col_names = FALSE)
    expect_identical(nrow(df), 5L)
    # A2 is outside the range
    expect_true(all(vapply(vctrs::vec_data(cell_comment(df[[1]])), is.null, logical(1))))
    # C4 is the first row of column 3, B5 the second of column 2
    expect_identical(thread(df, 3, 1)$text, "Bob:\nrich & text")
    expect_identical(nrow(thread(df, 2, 2)), if (ext == "xlsx") 2L else 1L)
    expect_null(thread(df, 2, 1))
  }
})

test_that("cell_comment() returns an xl_comment", {
  df <- read_meta()
  cmt <- cell_comment(df$a)
  expect_true(is_xl_comment(cmt))
  expect_length(cmt, length(df$a))
  expect_length(cell_comment(mixcel(1:3)), 3L)
  expect_error(cell_comment(1:3), "mixcel")
  expect_error(cell_comment(xl_comment("a")), "mixcel")
})

test_that("xl_comment() takes a character vector", {
  x <- xl_comment(c("a", NA, "b"), author = c("Ann", NA, "Bo"))
  expect_true(is_xl_comment(x))
  expect_length(x, 3L)
  expect_identical(vctrs::vec_data(x)[[1]]$text, "a")
  expect_identical(vctrs::vec_data(x)[[1]]$author, "Ann")
  expect_null(vctrs::vec_data(x)[[2]])
  expect_identical(vctrs::vec_data(x)[[3]]$author, "Bo")
  expect_true(is.na(vctrs::vec_data(x)[[1]]$time))
  # author is recycled
  y <- xl_comment(c("a", "b", NA), author = "Zed")
  expect_identical(vctrs::vec_data(y)[[2]]$author, "Zed")
  expect_identical(vctrs::vec_data(y)[[1]]$author, "Zed")
  expect_null(vctrs::vec_data(y)[[3]])
  # the default author is NA
  expect_true(is.na(vctrs::vec_data(xl_comment("a"))[[1]]$author))
  expect_length(xl_comment(), 0L)
  expect_error(xl_comment(c("a", "b", "c"), author = c("x", "y")))
  expect_error(xl_comment(1:2), class = "vctrs_error_cast")
})

test_that("xl_comment() takes a list of threads", {
  x <- xl_comment(list(
    NULL,
    data.frame(author = c("Carol", "Dave"), text = c("Is this right?", "Yes")),
    data.frame(text = "no author"),
    data.frame(author = character(), text = character()),
    data.frame(text = "timed", time = utc("2024-01-02 03:04:05"))
  ))
  expect_length(x, 5L)
  th <- vctrs::vec_data(x)
  expect_null(th[[1]])
  expect_identical(th[[2]]$author, c("Carol", "Dave"))
  expect_identical(th[[2]]$text, c("Is this right?", "Yes"))
  expect_s3_class(th[[2]], "tbl_df")
  # a missing author column is NA
  expect_identical(th[[3]]$author, NA_character_)
  expect_identical(th[[3]]$text, "no author")
  # a 0-row data frame is no comment
  expect_null(th[[4]])
  expect_identical(th[[5]]$time, utc("2024-01-02 03:04:05"))
  expect_true(is.na(th[[5]]$author))
})

test_that("xl_comment() checks a list of threads", {
  expect_error(xl_comment(list("a")), "data frame")
  expect_error(xl_comment(list(NULL, 1)), "Element 2")
  expect_error(xl_comment(list(data.frame(author = "a"))), "text")
  expect_error(xl_comment(list(data.frame(text = "a", extra = 1))), "extra")
})

test_that("is_xl_comment() recognises comments", {
  expect_true(is_xl_comment(xl_comment("a")))
  expect_true(is_xl_comment(xl_comment()))
  expect_false(is_xl_comment("a"))
  expect_false(is_xl_comment(list(NULL)))
  expect_false(is_xl_comment(mixcel(1)))
})

test_that("comments format as their first post and reply count", {
  x <- xl_comment(list(
    NULL,
    data.frame(author = "Alice", text = "Plain note"),
    data.frame(author = c("Carol", "Dave"), text = c("Is this right?", "Yes")),
    data.frame(author = c("A", "B", "C"), text = c("one", "two", "three")),
    data.frame(text = "anonymous"),
    data.frame(text = "two\nlines")
  ))
  expect_identical(
    format(x),
    c(
      NA,
      "Alice: Plain note",
      "Carol: Is this right? (+1 reply)",
      "A: one (+2 replies)",
      "anonymous",
      "two lines"
    )
  )
  out <- utils::capture.output(print(x))
  expect_match(paste(out, collapse = "\n"), "<none>", fixed = TRUE)
  expect_match(paste(out, collapse = "\n"), "Carol: Is this right? (+1 reply)", fixed = TRUE)
  expect_identical(vctrs::vec_ptype_abbr(x), "comment")
})

test_that("mixcel() takes comments", {
  x <- mixcel(c(1, 2, 3), comment = c(NA, "c", NA))
  expect_s3_class(cell_comment(x), "comment")
  expect_identical(format(cell_comment(x)), c(NA, "c", NA))
  # an xl_comment
  y <- mixcel(1:2, comment = xl_comment(c("a", NA), author = "Ann"))
  expect_identical(format(cell_comment(y)), c("Ann: a", NA))
  # no comments by default
  z <- mixcel(1:3)
  expect_true(is_xl_comment(cell_comment(z)))
  expect_true(all(vapply(vctrs::vec_data(cell_comment(z)), is.null, logical(1))))
  expect_error(mixcel(1:3, comment = c("a", "b")), "one comment per value")
  expect_error(mixcel(1:3, comment = xl_comment("a")), "one comment per value")
})

test_that("comments move with their cells", {
  x <- mixcel(c(3, 1, 2), comment = c("c3", NA, "c2"))
  cm <- function(v) format(cell_comment(v))
  expect_identical(cm(x[c(3, 1)]), c("c2", "c3"))
  expect_identical(cm(x[2]), NA_character_)
  expect_identical(cm(rev(x)), c("c2", NA, "c3"))
  expect_identical(cm(sort(x)), c(NA, "c2", "c3"))
  expect_identical(cm(c(x, x[1])), c("c3", NA, "c2", "c3"))
  expect_identical(cm(c(x, 1)), c("c3", NA, "c2", NA))
  expect_identical(cm(rep(x[1:2], 2)), c("c3", NA, "c3", NA))
  expect_identical(cm(rep(x[1], 3)), rep("c3", 3))
  # two columns
  y <- mixcel(c(10, 20), comment = c(NA, "y2"))
  expect_identical(cm(c(x, y)), c("c3", NA, "c2", NA, "y2"))
  expect_identical(cell_value(c(x, y)), c(3, 1, 2, 10, 20))
  # values of another type
  s <- mixcel("s", comment = "cs")
  expect_identical(cm(c(x, s)), c("c3", NA, "c2", "cs"))
  # tibbles
  rb <- vctrs::vec_rbind(tibble::tibble(v = x), tibble::tibble(v = y))
  expect_identical(cm(rb$v), c("c3", NA, "c2", NA, "y2"))
})

test_that("styling and arithmetic keep comments", {
  x <- mixcel(c(1, 2, 3), comment = c("a", NA, "c"))
  expect_identical(format(cell_comment(add_style(x, font = list(bold = TRUE)))), c("a", NA, "c"))
  expect_identical(format(cell_comment(x * 2)), c("a", NA, "c"))
  expect_identical(cell_value(x * 2), c(2, 4, 6))
  expect_identical(format(cell_comment(-x)), c("a", NA, "c"))
  expect_identical(format(cell_comment(x + x)), c("a", NA, "c"))
})

test_that("dplyr verbs keep comments", {
  skip_if_not_installed("dplyr")
  x <- mixcel(c(3, 1, 2), comment = c("c3", NA, "c2"))
  df <- tibble::tibble(v = x, id = 1:3)
  cm <- function(v) format(cell_comment(v))
  expect_identical(cm(dplyr::filter(df, id != 2)$v), c("c3", "c2"))
  expect_identical(cm(dplyr::arrange(df, v)$v), c(NA, "c2", "c3"))
  expect_identical(cm(dplyr::arrange(df, dplyr::desc(id))$v), c("c2", NA, "c3"))
  both <- dplyr::bind_rows(df, df)
  expect_identical(cm(both$v), c("c3", NA, "c2", "c3", NA, "c2"))
  # new rows from a plain tibble have no comment
  more <- dplyr::bind_rows(df, tibble::tibble(v = 9, id = 4L))
  expect_identical(cm(more$v), c("c3", NA, "c2", NA))
  expect_identical(cell_value(more$v), c(3, 1, 2, 9))
})

test_that("cells with a comment print with a *", {
  local_reproducible_output()
  x <- mixcel(c(1, 2, 3), comment = c(NA, "c", NA))
  out <- utils::capture.output(print(x))
  expect_identical(out[[2]], "[1] 1  2* 3 ")
  expect_identical(out[[3]], "# * has a comment: see `cell_comment()`")
  # a slice without a comment has no marker
  out <- utils::capture.output(print(x[c(1, 3)]))
  expect_false(any(grepl("*", out, fixed = TRUE)))
})

test_that("tibbles mark cells with a comment", {
  local_reproducible_output()
  df <- tibble::tibble(v = mixcel(c(10, 20, 30), comment = c(NA, "c", NA)), w = 1:3)
  out <- utils::capture.output(print(df))
  expect_match(out[[5]], "20*", fixed = TRUE)
  expect_false(grepl("*", out[[4]], fixed = TRUE))
  expect_false(grepl("*", out[[6]], fixed = TRUE))
  # the real fixture
  out <- utils::capture.output(print(read_meta()))
  expect_match(out[[4]], "2*", fixed = TRUE)
  expect_match(out[[7]], "50*", fixed = TRUE)
  expect_match(out[[6]], "c4*", fixed = TRUE)
})

test_that("nothing is marked without comments", {
  local_reproducible_output()
  x <- mixcel(c(1, 2, 3))
  out <- utils::capture.output(print(x))
  expect_false(any(grepl("*", out, fixed = TRUE)))
  expect_false(any(grepl("cell_comment", out, fixed = TRUE)))
  out <- utils::capture.output(print(tibble::tibble(v = x)))
  expect_false(any(grepl("*", out, fixed = TRUE)))
  # a file without comments
  df <- read_mixcel(test_sheet("iris-excel-xlsx.xlsx"))
  out <- utils::capture.output(print(df))
  expect_false(any(grepl("*", out, fixed = TRUE)))
})
