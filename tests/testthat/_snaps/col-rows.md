# invalid col_* arguments are errors

    Code
      read_mixcel(path, col_rows = 0)
    Condition
      Error:
      ! `col_names = TRUE` needs at least one header row, not `col_rows = 0`.
    Code
      read_mixcel(path, col_rows = -1)
    Condition
      Error:
      ! `col_rows` must be a single non-negative whole number.
    Code
      read_mixcel(path, col_span = "merge")
    Condition
      Error:
      ! `col_span` must be a character vector of "merged", "blank", or "repeat".
    Code
      read_mixcel(path, col_sep = c("_", "."))
    Condition
      Error:
      ! `col_sep` must be `NULL` or a single string.
    Code
      read_mixcel(path, range = "A1:F2", col_rows = 3)
    Condition
      Error:
      ! `col_rows` is 3, but `range` has only 2 rows.
    Code
      read_mixcel(path, col_rows = 2, col_names = list("a", b = c("x", "y")))
    Condition
      Error:
      ! Sheet has 6 columns, but `col_names` has 3 names.
    Code
      read_mixcel(path, col_names = list("a", b = 1))
    Condition
      Error:
      ! Each element of `col_names` must be a character vector or a non-empty list.
      x Element b is a number.
    Code
      read_mixcel(path, col_names = data.frame(a = 1))
    Condition
      Error:
      ! `col_names` must be `TRUE`, `FALSE`, a character vector or a list.

