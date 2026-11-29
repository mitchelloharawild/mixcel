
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
column’s type. A column of one type is a plain vector; a column of mixed
types is a vecvec, so the text, numbers and dates of a messy column stay
as they were:

``` r
library(mixcel)
read_mixcel(mixcel_example("clippy.xlsx"))
#> # A tibble: 4 × 2
#>   name                 value     
#>   <chr>                <vecvec>  
#> 1 Name                 Clippy    
#> 2 Species              paperclip 
#> 3 Approx date of death 2007-01-01
#> 4 Weight in grams      0.9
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
