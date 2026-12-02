# Cell comments

`xl_comment()` creates a vector of cell comments, one element per cell.
[`read_mixcel()`](https://pkg.mitchelloharawild.com/mixcel/reference/read_mixcel.md)
attaches one to every cell; get them with
[`cell_comment()`](https://pkg.mitchelloharawild.com/mixcel/reference/cell_value.md).

## Usage

``` r
xl_comment(text = character(), author = NA_character_)

is_xl_comment(x)
```

## Arguments

- text:

  A character vector of comments, one per cell (`NA` for none), or a
  list with one element per cell: `NULL` for none, or a data frame of
  the thread with columns `text` and, optionally, `author` and `time`.

- author:

  A character vector of authors of the comments in `text` (when `text`
  is a character vector), recycled to its length. `NA` if unknown.

- x:

  An object.

## Value

A `comment` vector.

## Details

Each element is `NULL` for a cell without a comment, or the cell's
comment thread: a tibble with one row per post (the comment first, then
its replies) and columns `author`, `text` and `time` (when it was
written, in UTC; `NA` if unknown). In Excel a cell has at most one
comment, which can have replies if it is a threaded comment.

Comments print as their first post, with the number of replies, e.g.
`Carol: Is this right? (+1 reply)`.

## See also

[`cell_comment()`](https://pkg.mitchelloharawild.com/mixcel/reference/cell_value.md)
to get the comments of cells.

## Examples

``` r
xl_comment(c(NA, "Check this", "Estimated"), author = "Alice")
#> <comment[3]>
#> [1] <none>            Alice: Check this Alice: Estimated 

# A threaded comment with a reply
xl_comment(list(
  NULL,
  data.frame(author = c("Carol", "Dave"), text = c("Is this right?", "Yes"))
))
#> <comment[2]>
#> [1] <none>                           Carol: Is this right? (+1 reply)
```
