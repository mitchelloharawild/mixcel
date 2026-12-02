# Cell values and styles

`cell_value()` returns the values of a
[mixcel](https://pkg.mitchelloharawild.com/mixcel/reference/mixcel.md)
vector without their styles: a plain vector if all non-blank cells share
one type (blank cells are `NA`), a logical vector of `NA` if there are
no values, and otherwise a mixed-type
[vecvec](https://pkg.mitchelloharawild.com/vecvec/reference/vecvec.html).
`cell_style()` returns their formatting as a
[stylish](https://pkg.mitchelloharawild.com/mixcel/reference/stylish.md)
vector (missing styles for cells without formatting). `cell_comment()`
returns their comments as a `comment` vector (`NULL` for cells without a
comment).

## Usage

``` r
cell_value(x)

cell_style(x)

cell_comment(x)
```

## Arguments

- x:

  A
  [mixcel](https://pkg.mitchelloharawild.com/mixcel/reference/mixcel.md)
  vector.

## Value

`cell_value()`: a vector of `length(x)`. `cell_style()`: a
[stylish](https://pkg.mitchelloharawild.com/mixcel/reference/stylish.md)
vector of `length(x)`. `cell_comment()`: a `comment` vector of
`length(x)`.

## Examples

``` r
df <- read_mixcel(mixcel_example("clippy.xlsx"))
cell_value(df$value)
#> <vecvec[4]>
#> [1] Clippy     paperclip  2007-01-01 0.9       
cell_style(df$value)
#> <stylish[4]>
#> [1] Calibri 12 Calibri 12 Calibri 12 Calibri 12
```
