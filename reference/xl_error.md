# Spreadsheet error values

`xl_error()` creates a vector of spreadsheet errors, such as `#N/A` or
`#DIV/0!`.
[`read_mixcel()`](https://pkg.mitchelloharawild.com/mixcel/reference/read_mixcel.md)
returns error cells as `xl_error` values, rather than turning them into
`NA`, so you can see where a spreadsheet's formulas failed.

## Usage

``` r
xl_error(x = character())

is_xl_error(x)
```

## Arguments

- x:

  A character vector of error strings (e.g. `"#N/A"`), or an integer
  vector of `ERROR.TYPE()` codes. `NA` gives a missing value.

## Value

An `xl_error` vector.

## Details

Errors are stored as the numbers returned by Excel's `ERROR.TYPE()`
function:

|      |                 |
|------|-----------------|
| code | error           |
| 1    | `#NULL!`        |
| 2    | `#DIV/0!`       |
| 3    | `#VALUE!`       |
| 4    | `#REF!`         |
| 5    | `#NAME?`        |
| 6    | `#NUM!`         |
| 7    | `#N/A`          |
| 8    | `#GETTING_DATA` |
| 9    | `#SPILL!`       |
| 10   | `#CONNECT!`     |
| 11   | `#BLOCKED!`     |
| 12   | `#UNKNOWN!`     |
| 13   | `#FIELD!`       |
| 14   | `#CALC!`        |

## Examples

``` r
xl_error(c("#N/A", "#DIV/0!", NA))
#> <xl_error[3]>
#> [1] #N/A    #DIV/0! <NA>   
xl_error(7L)
#> <xl_error[1]>
#> [1] #N/A

# Error cells read from a spreadsheet
df <- read_mixcel(mixcel_example("clippy.xlsx"))
is_xl_error(df$value)
#> [1] FALSE
```
