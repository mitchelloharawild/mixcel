
<!-- README.md is generated from README.Rmd. Please edit that file -->

# mixcel <a href="https://pkg.mitchelloharawild.com/mixcel"><img src="man/figures/logo.svg" align="right" height="139" alt="mixcel website" /></a>

<!-- badges: start -->

[![Lifecycle:
experimental](https://img.shields.io/badge/lifecycle-experimental-orange.svg)](https://lifecycle.r-lib.org/articles/stages.html#experimental)
[![R-CMD-check](https://github.com/mitchelloharawild/mixcel/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/mitchelloharawild/mixcel/actions/workflows/R-CMD-check.yaml)
<!-- badges: end -->

mixcel reads spreadsheets into R and keeps *everything*: the numbers,
the text pretending to be numbers, the errors, the blanks, the fills,
the fonts, and the comment from someone who left in 2019. Cells are
stored in mixed-type
[vecvec](https://github.com/mitchelloharawild/vecvec) vectors, so each
one keeps its original value, type and formatting for you to inspect and
clean reproducibly in R.

mixcel is in early development, started at [OceaniaR
2026](https://github.com/StatSocAus/oceaniar-2026/issues/12).

## Installation

You can install the development version of mixcel from
[GitHub](https://github.com/mitchelloharawild/mixcel) with:

``` r
# install.packages("pak")
pak::pak("mitchelloharawild/mixcel")
```

## Example

mixcel reads a sheet like readxl, but never coerces a cell to its
column’s type, and keeps its formatting. Every column is a `mixcel`
vector of cells, so the text, numbers and dates of a messy column stay
as they were, each with its style. The column type shows the type of the
values, marked with `~` if they are styled:

``` r
library(mixcel)
df <- read_mixcel(mixcel_example("clippy.xlsx"))
df
#> # A tibble: 4 × 2
#>   name                 value     
#>   <chr~>               <vecvec~> 
#> 1 Name                 Clippy    
#> 2 Species              paperclip 
#> 3 Approx date of death 2007-01-01
#> 4 Weight in grams      0.9
```

`cell_value()` and `cell_style()` take the cells apart, and
`style_table()` gives every style property of each cell:

``` r
cell_value(df$value)
#> <vecvec[4]>
#> [1] Clippy     paperclip  2007-01-01 0.9
cell_style(df$value)
#> <stylish[4]>
#> [1] Calibri 12 Calibri 12 Calibri 12 Calibri 12
style_table(df$value)[c("font_name", "font_size", "font_bold", "num_format")]
#> # A tibble: 4 × 4
#>   font_name font_size font_bold num_format
#>   <chr>         <dbl> <lgl>     <chr>     
#> 1 Calibri          12 FALSE     General   
#> 2 Calibri          12 FALSE     General   
#> 3 Calibri          12 FALSE     mm-dd-yy  
#> 4 Calibri          12 FALSE     General
```

`add_style()` styles cells, in `dplyr::mutate()` or anywhere else. Cells
read from a file keep the rest of their style, and new values can be
styled too:

``` r
styled <- df |>
  dplyr::mutate(
    value = add_style(value, font = list(bold = TRUE)),
    note = add_style("checked", fill = list(color = "yellow"))
  )
styled
#> # A tibble: 4 × 3
#>   name                 value      note   
#>   <chr~>               <vecvec~>  <chr~> 
#> 1 Name                 Clippy     checked
#> 2 Species              paperclip  checked
#> 3 Approx date of death 2007-01-01 checked
#> 4 Weight in grams      0.9        checked
```

The tibble prints the values; the styles are attached to them:

``` r
font_bold(df$value)
#> [1] FALSE FALSE FALSE FALSE
font_bold(styled$value)
#> [1] TRUE TRUE TRUE TRUE
cell_style(styled$value)
#> <stylish[4]>
#> [1] Calibri 12 b Calibri 12 b Calibri 12 b Calibri 12 b
cell_style(styled$note)
#> <stylish[4]>
#> [1] [#FFFF00] [#FFFF00] [#FFFF00] [#FFFF00]
```

Coercions such as `paste()` and `as.numeric()` act on the values; for
other functions, take the values out with `cell_value()`:

``` r
df |> dplyr::mutate(chars = nchar(cell_value(name)), name = paste(name, "(Clippy)"))
#> # A tibble: 4 × 3
#>   name                          value      chars
#>   <chr>                         <vecvec~>  <int>
#> 1 Name (Clippy)                 Clippy         4
#> 2 Species (Clippy)              paperclip      7
#> 3 Approx date of death (Clippy) 2007-01-01    20
#> 4 Weight in grams (Clippy)      0.9           15
```

Errors are kept as `xl_error` values rather than becoming `NA`:

``` r
xl_error(c("#N/A", "#DIV/0!"))
#> <xl_error[2]>
#> [1] #N/A    #DIV/0!
```

Headers that span several rows, with labels merged over the columns they
cover, are read as a hierarchy of nested data frame columns:

``` r
df <- read_mixcel(mixcel_example("headers.xlsx"), col_rows = 2)
df
#> # A tibble: 2 × 3
#>   Region Revenue$`2020` $`2021` $`2022` Costs$`2020` $`2021`
#>   <chr>           <dbl>   <dbl>   <dbl>        <dbl>   <dbl>
#> 1 North              10      12      13            5       6
#> 2 South               8       9      11            4       4
df$Revenue
#> # A tibble: 2 × 3
#>   `2020` `2021` `2022`
#>    <dbl>  <dbl>  <dbl>
#> 1     10     12     13
#> 2      8      9     11
```
