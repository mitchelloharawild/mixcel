# Get path to mixcel example

mixcel comes bundled with some example files in its `inst/extdata`
directory (the same files as readxl). This function makes them easy to
access.

## Usage

``` r
mixcel_example(path = NULL)
```

## Arguments

- path:

  Name of file. If `NULL`, the example files will be listed.

## Value

A file path, or a character vector of file names.

## Examples

``` r
mixcel_example()
#>  [1] "clippy.xls"    "clippy.xlsx"   "datasets.xls"  "datasets.xlsx"
#>  [5] "deaths.xls"    "deaths.xlsx"   "geometry.xls"  "geometry.xlsx"
#>  [9] "headers.xls"   "headers.xlsx"  "type-me.xls"   "type-me.xlsx" 
mixcel_example("datasets.xlsx")
#> [1] "/home/runner/work/_temp/Library/mixcel/extdata/datasets.xlsx"
```
