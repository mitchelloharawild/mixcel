# Style tables and style properties

`style_table()` returns the formatting of each cell as a tibble, one row
per element of `x` and one column per style property (see Details). The
accessors return a single property.

## Usage

``` r
style_table(x)

num_format(x)

font_name(x)

font_size(x)

font_bold(x)

font_italic(x)

font_underline(x)

font_strike(x)

font_color(x)

fill_pattern(x)

fill_fg_color(x)

fill_bg_color(x)
```

## Arguments

- x:

  A
  [stylish](https://pkg.mitchelloharawild.com/mixcel/reference/stylish.md)
  vector, or a
  [mixcel](https://pkg.mitchelloharawild.com/mixcel/reference/mixcel.md)
  vector (its
  [`cell_style()`](https://pkg.mitchelloharawild.com/mixcel/reference/cell_value.md)).

## Value

`style_table()`: a tibble with `length(x)` rows. The accessors: a vector
of length `length(x)`.

## Details

Properties:

- `num_format_id`, `num_format`: the number format, e.g. `"General"`,
  `"0.00%"`, `"yyyy-mm-dd"`.

- `font_name`, `font_size` (points), `font_bold`, `font_italic`,
  `font_strike`, `font_underline` (`"none"`, `"single"`, `"double"`,
  ...), `font_vertalign`, `font_color`.

- `fill_pattern` (`"none"`, `"solid"`, ...), `fill_fg_color`,
  `fill_bg_color`. A solid fill's colour is `fill_fg_color`.

- `border_{left,right,top,bottom}_style` and `_color`.

- `h_align`, `v_align`, `wrap`, `indent`, `rotation`, `shrink`.

- `locked`, `hidden`.

- `*_color_ref`: the raw colour references the colours were resolved
  from.

Colours are `"#RRGGBB"`, or `NA` when unknown or automatic. Cells
without formatting information have `NA` for every property.

## Examples

``` r
df <- read_mixcel(mixcel_example("clippy.xlsx"))
style_table(df$value)
#> # A tibble: 4 × 36
#>   num_format_id num_format font_name font_size font_bold font_italic
#>           <int> <chr>      <chr>         <dbl> <lgl>     <lgl>      
#> 1             0 General    Calibri          12 FALSE     FALSE      
#> 2             0 General    Calibri          12 FALSE     FALSE      
#> 3            14 mm-dd-yy   Calibri          12 FALSE     FALSE      
#> 4             0 General    Calibri          12 FALSE     FALSE      
#> # ℹ 30 more variables: font_underline <chr>, font_strike <lgl>,
#> #   font_vertalign <chr>, font_color <chr>, fill_pattern <chr>,
#> #   fill_fg_color <chr>, fill_bg_color <chr>, border_left_style <chr>,
#> #   border_left_color <chr>, border_right_style <chr>,
#> #   border_right_color <chr>, border_top_style <chr>, border_top_color <chr>,
#> #   border_bottom_style <chr>, border_bottom_color <chr>, h_align <chr>,
#> #   v_align <chr>, wrap <lgl>, indent <int>, rotation <int>, shrink <lgl>, …
font_name(df$value)
#> [1] "Calibri" "Calibri" "Calibri" "Calibri"
```
