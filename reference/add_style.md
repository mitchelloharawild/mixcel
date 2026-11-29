# Style cells

`add_style()` sets the formatting of cells. Given plain values, it
returns them as styled
[mixcel](https://pkg.mitchelloharawild.com/mixcel/reference/mixcel.md)
cells; given a
[mixcel](https://pkg.mitchelloharawild.com/mixcel/reference/mixcel.md)
vector (e.g. a column read by
[`read_mixcel()`](https://pkg.mitchelloharawild.com/mixcel/reference/read_mixcel.md)),
it changes only the properties given and keeps the rest of each cell's
style. Use it in
[`dplyr::mutate()`](https://dplyr.tidyverse.org/reference/mutate.html)
like any vector function.

## Usage

``` r
add_style(
  x,
  font = NULL,
  fill = NULL,
  border = NULL,
  align = NULL,
  protection = NULL,
  num_format = NULL
)
```

## Arguments

- x:

  A vector of values, or a
  [mixcel](https://pkg.mitchelloharawild.com/mixcel/reference/mixcel.md)
  vector.

- font:

  A list of font properties: `name`, `size` (points), `bold`, `italic`,
  `strike` (logical), `underline` (`TRUE`/`FALSE`, or `"none"`,
  `"single"`, `"double"`, ...), `vertalign` (`"baseline"`,
  `"superscript"`, `"subscript"`), `color`.

- fill:

  A list of fill properties: `color` (the colour of a solid fill; sets
  `pattern` to `"solid"` unless given), `pattern` (`"none"`, `"solid"`,
  `"gray125"`, ...), `fg_color`, `bg_color`.

- border:

  A list of border properties: `style` (`"none"`, `"thin"`, `"medium"`,
  `"thick"`, `"dashed"`, ...) and `color` for all four sides, and/or
  `left`, `right`, `top`, `bottom`, each a list of `style` and `color`
  for that side.

- align:

  A list of alignment properties: `horizontal` (`"general"`, `"left"`,
  `"center"`, `"right"`, ...), `vertical` (`"top"`, `"center"`,
  `"bottom"`, ...), `wrap`, `shrink` (logical), `indent`, `rotation`
  (integer, degrees).

- protection:

  A list of `locked` and `hidden` (logical).

- num_format:

  A number format code, e.g. `"0.00%"` or `"yyyy-mm-dd"`.

## Value

A [mixcel](https://pkg.mitchelloharawild.com/mixcel/reference/mixcel.md)
vector of the values in `x` with the styles set.

## Details

Every property is vectorised: give one value for all cells, or one per
cell. Properties not given are unchanged (`NA`, unknown, for plain
values). See
[`style_table()`](https://pkg.mitchelloharawild.com/mixcel/reference/style_table.md)
for what each property means. Colours are `"#RRGGBB"` strings or R
colour names (e.g. `"red"`).

## Examples

``` r
add_style("hello", font = list(bold = TRUE))
#> <stylish character[1]>
#> [1] hello
add_style(c(1, 2, 3), fill = list(color = c("yellow", NA, "#FF0000")))
#> <stylish double[3]>
#> [1] 1 2 3

# Change one property of cells read from a file, keeping the rest
df <- read_mixcel(mixcel_example("clippy.xlsx"))
df$value <- add_style(df$value, font = list(bold = TRUE))
df
#> # A tibble: 4 × 2
#>   name                 value     
#>   <chr~>               <vecvec~> 
#> 1 Name                 Clippy    
#> 2 Species              paperclip 
#> 3 Approx date of death 2007-01-01
#> 4 Weight in grams      0.9       
style_table(df$value)[c("font_name", "font_size", "font_bold")]
#> # A tibble: 4 × 3
#>   font_name font_size font_bold
#>   <chr>         <dbl> <lgl>    
#> 1 Calibri          12 TRUE     
#> 2 Calibri          12 TRUE     
#> 3 Calibri          12 TRUE     
#> 4 Calibri          12 TRUE     
```
