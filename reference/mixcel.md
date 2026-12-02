# Spreadsheet cells: values with their styles

A `mixcel` vector holds spreadsheet cells: values, each of its own type
(number, date-time, logical, text,
[xl_error](https://pkg.mitchelloharawild.com/mixcel/reference/xl_error.md)
or blank), with their formatting attached as a
[stylish](https://pkg.mitchelloharawild.com/mixcel/reference/stylish.md)
vector.
[`read_mixcel()`](https://pkg.mitchelloharawild.com/mixcel/reference/read_mixcel.md)
returns every column as a `mixcel` vector. `mixcel()` makes one from
values and, optionally, styles; combine them with
[`c()`](https://rdrr.io/r/base/c.html) to mix types.

## Usage

``` r
mixcel(value = logical(), style = NULL, comment = NULL)

is_mixcel(x)
```

## Arguments

- value:

  A vector of cell values, or a
  [vecvec](https://pkg.mitchelloharawild.com/vecvec/reference/vecvec.html)
  of values of several types.

- style:

  A
  [stylish](https://pkg.mitchelloharawild.com/mixcel/reference/stylish.md)
  vector the same length as `value`, or `NULL` for cells without
  formatting.

- comment:

  A `comment` vector (see
  [`xl_comment()`](https://pkg.mitchelloharawild.com/mixcel/reference/xl_comment.md))
  or a character vector of comments (`NA` for none), the same length as
  `value`, or `NULL` for cells without comments. Cells with a comment
  print with a `*`.

- x:

  An object.

## Value

A `mixcel` vector.

## Details

Subsetting, [`rep()`](https://rdrr.io/r/base/rep.html),
[`c()`](https://rdrr.io/r/base/c.html), sorting,
[`unique()`](https://rdrr.io/r/base/unique.html), arithmetic and dplyr
verbs keep each cell's style with its value. Comparisons,
[`as.character()`](https://rdrr.io/r/base/character.html),
[`as.numeric()`](https://rdrr.io/r/base/numeric.html),
[`paste()`](https://rdrr.io/r/base/paste.html) and summaries such as
[`sum()`](https://rdrr.io/r/base/sum.html) act on the values and return
plain vectors. For other functions, take the values out with
[`cell_value()`](https://pkg.mitchelloharawild.com/mixcel/reference/cell_value.md).

Combining cells of one type keeps that type; combining cells of
different types gives a mixed-type
[vecvec](https://pkg.mitchelloharawild.com/vecvec/reference/vecvec.html)
of values, so cells are never coerced.

In a tibble, the column type is the type of the values, as for the plain
vector of
[`cell_value()`](https://pkg.mitchelloharawild.com/mixcel/reference/cell_value.md),
marked with `~` if the cells are styled: `<chr~>` for styled text,
`<dbl>` for numbers without formatting, `<vecvec~>` for a styled column
of mixed types.

## See also

[`cell_value()`](https://pkg.mitchelloharawild.com/mixcel/reference/cell_value.md)
and
[`cell_style()`](https://pkg.mitchelloharawild.com/mixcel/reference/cell_value.md)
to take a `mixcel` vector apart,
[`add_style()`](https://pkg.mitchelloharawild.com/mixcel/reference/add_style.md)
to style cells.

## Examples

``` r
x <- c(mixcel(as.Date("2026-11-29")), mixcel("date"), mixcel(42))
x
#> <vecvec[3]>
#> [1] 2026-11-29 date       42        
tibble::tibble(x)
#> # A tibble: 3 × 1
#>   x         
#>   <vecvec>  
#> 1 2026-11-29
#> 2 date      
#> 3 42        

df <- read_mixcel(mixcel_example("clippy.xlsx"))
paste(df$name, "(from clippy.xlsx)")
#> [1] "Name (from clippy.xlsx)"                
#> [2] "Species (from clippy.xlsx)"             
#> [3] "Approx date of death (from clippy.xlsx)"
#> [4] "Weight in grams (from clippy.xlsx)"     
```
