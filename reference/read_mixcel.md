# Read xls and xlsx files, keeping every cell's own type

`read_mixcel()` calls
[`mixcel_format()`](https://pkg.mitchelloharawild.com/mixcel/reference/mixcel_format.md)
to determine if `path` is xls or xlsx, based on the file extension and
the file itself, in that order. Use `read_mixcel_xls()` and
`read_mixcel_xlsx()` directly if you know better and want to prevent
such guessing.

## Usage

``` r
read_mixcel(
  path,
  sheet = NULL,
  range = NULL,
  col_names = TRUE,
  col_rows = NULL,
  col_span = "merged",
  col_sep = NULL,
  na = character(),
  trim_ws = FALSE,
  skip = 0,
  n_max = Inf,
  progress = mixcel_progress(),
  .name_repair = "unique"
)

read_mixcel_xls(
  path,
  sheet = NULL,
  range = NULL,
  col_names = TRUE,
  col_rows = NULL,
  col_span = "merged",
  col_sep = NULL,
  na = character(),
  trim_ws = FALSE,
  skip = 0,
  n_max = Inf,
  progress = mixcel_progress(),
  .name_repair = "unique"
)

read_mixcel_xlsx(
  path,
  sheet = NULL,
  range = NULL,
  col_names = TRUE,
  col_rows = NULL,
  col_span = "merged",
  col_sep = NULL,
  na = character(),
  trim_ws = FALSE,
  skip = 0,
  n_max = Inf,
  progress = mixcel_progress(),
  .name_repair = "unique"
)
```

## Arguments

- path:

  Path to the xls/xlsx file.

- sheet:

  Sheet to read. Either a string (the name of a sheet), or an integer
  (the position of the sheet). Ignored if the sheet is specified via
  `range`. If neither argument specifies the sheet, defaults to the
  first sheet.

- range:

  A cell range to read from, as described in
  [cell-specification](https://pkg.mitchelloharawild.com/mixcel/reference/cell-specification.md).
  Includes typical Excel ranges like "B3:D87", possibly including the
  sheet name like "Budget!B2:G14", and more. Interpreted strictly, even
  if the range forces the inclusion of leading or trailing empty rows or
  columns. Takes precedence over `skip`, `n_max` and `sheet`.

- col_names:

  Where the column names come from: `TRUE` to read them from the header
  rows (see `col_rows`), `FALSE` to get default names, a character
  vector giving a name for each column, or a nested list giving names in
  a hierarchy (see *Multi-row headers* below).

- col_rows:

  The number of header rows at the top of the area read. They are always
  used up, whatever `col_names` says: with `col_names = FALSE` or
  supplied names they are dropped. The default, `NULL`, means 1 if
  `col_names = TRUE` and 0 otherwise. With more than one header row, the
  column names form a hierarchy, returned as data frame columns (see
  *Multi-row headers* below).

- col_span:

  With more than one header row, which cues say that a header label
  covers more than one column. Any of `"merged"` (merged cells),
  `"blank"` (blank cells to the right of a label) and `"repeat"` (the
  same label repeated in neighbouring cells), or
  [`character()`](https://rdrr.io/r/base/character.html) for none.
  Defaults to `"merged"`.

- col_sep:

  `NULL` (the default) to return a hierarchy of column names as nested
  data frame columns, or a string to return flat names instead, each
  column's labels joined by `col_sep` (e.g. `"Revenue_2020"`).

- na:

  Character vector of strings to interpret as missing values. By default
  nothing is treated as missing except blank cells. A cell whose value
  (as text, e.g. `"n/a"`, `"-99"`, `"TRUE"` or `"#N/A"`) matches becomes
  a blank cell.

- trim_ws:

  Should leading and trailing whitespace be trimmed from text cells (and
  before matching `na`)? Defaults to `FALSE`, keeping text exactly as
  stored.

- skip:

  Minimum number of rows to skip before reading anything, be it column
  names or data. Leading empty rows are automatically skipped, so this
  is a lower bound. Ignored if `range` is given.

- n_max:

  Maximum number of data rows to read. Trailing empty rows are
  automatically skipped, so this is an upper bound on the number of rows
  in the returned tibble. Ignored if `range` is given.

- progress:

  Display a progress spinner? By default, the spinner appears only in an
  interactive session, outside the context of knitting a document, and
  when the call is likely to run for several seconds or more. See
  [`mixcel_progress()`](https://pkg.mitchelloharawild.com/mixcel/reference/mixcel_progress.md)
  for more details.

- .name_repair:

  Handling of column names. Passed along to
  [`tibble::as_tibble()`](https://tibble.tidyverse.org/reference/as_tibble.html).
  The default is `.name_repair = "unique"`, which ensures column names
  are not empty and are unique.

## Value

A [tibble](https://tibble.tidyverse.org/reference/tibble-package.html).

## Details

Unlike `readxl::read_excel()`, mixcel never guesses or coerces column
types, and keeps each cell's formatting. Every column is a
[mixcel](https://pkg.mitchelloharawild.com/mixcel/reference/mixcel.md)
vector, in which each cell keeps its own value, type and style:

- Values are double (numbers),
  [POSIXct](https://rdrr.io/r/base/DateTimeClasses.html) in UTC
  (date-formatted numbers), logical, character (text, kept exactly as
  stored, so numbers stored as text stay text) or
  [xl_error](https://pkg.mitchelloharawild.com/mixcel/reference/xl_error.md)
  (errors such as `#N/A`). Blank cells have no value but keep their
  style.

- Styles are
  [stylish](https://pkg.mitchelloharawild.com/mixcel/reference/stylish.md)
  vectors: the font, number format, fill, borders, alignment and
  protection of each cell. Get them with
  [`cell_style()`](https://pkg.mitchelloharawild.com/mixcel/reference/cell_value.md),
  [`style_table()`](https://pkg.mitchelloharawild.com/mixcel/reference/style_table.md)
  or accessors such as
  [`font_bold()`](https://pkg.mitchelloharawild.com/mixcel/reference/style_table.md).

- The column type is the type of the values, marked with `~` if the
  cells are styled, e.g. `<chr~>`, or `<vecvec~>` for a column of mixed
  types.

[`cell_value()`](https://pkg.mitchelloharawild.com/mixcel/reference/cell_value.md)
drops the styles: a column whose non-blank cells all have one type
becomes a plain vector of that type (blank cells are `NA`), a column
with no values a logical vector of `NA`, and a column with more than one
type a mixed-type
[vecvec](https://pkg.mitchelloharawild.com/vecvec/reference/vecvec.html).

## Multi-row headers

With `col_rows` greater than 1, the header rows are read as a hierarchy.
A label in an upper row covers the columns below it that it spans, and
those columns are returned together as a data frame column named by the
label. For example, with `"Revenue"` merged over three columns above
`2020`, `2021` and `2022`, `df$Revenue` is a tibble with those three
columns.

- A label spans more than one column only by the cues in `col_span`
  (merged cells, by default). Spans never cross the edge of the label
  above them: a merge that does is clipped, with a warning.

- A blank cell below a label means that column has no deeper labels: it
  is a plain column at that level. Blank cells are never filled
  downwards.

- The last header row names one column per cell; no span starts there,
  so with `col_rows = 1` the names are exactly the first row.

- Name repair (`.name_repair`) is applied within each data frame column
  separately.

- A merge whose top-left cell is outside the area read has no label in
  the area; the columns it covers still form a group, with a repaired
  name.

Names can also be given as a nested list in `col_names`: an unnamed
string is one column, a named element is a data frame column whose value
(a character vector or a list) gives its columns, and an unnamed list is
a data frame column without a name. For example
`list("Region", Revenue = c("2020", "2021"), Costs = c("2020", "2021"))`.

## See also

[cell-specification](https://pkg.mitchelloharawild.com/mixcel/reference/cell-specification.md)
for more details on targetting cells with the `range` argument

## Examples

``` r
datasets <- mixcel_example("datasets.xlsx")
read_mixcel(datasets)
#> # A tibble: 32 × 11
#>       mpg    cyl   disp     hp   drat     wt   qsec     vs     am   gear   carb
#>    <dbl~> <dbl~> <dbl~> <dbl~> <dbl~> <dbl~> <dbl~> <dbl~> <dbl~> <dbl~> <dbl~>
#>  1   21        6   160     110   3.9    2.62   16.5      0      1      4      4
#>  2   21        6   160     110   3.9    2.88   17.0      0      1      4      4
#>  3   22.8      4   108      93   3.85   2.32   18.6      1      1      4      1
#>  4   21.4      6   258     110   3.08   3.22   19.4      1      0      3      1
#>  5   18.7      8   360     175   3.15   3.44   17.0      0      0      3      2
#>  6   18.1      6   225     105   2.76   3.46   20.2      1      0      3      1
#>  7   14.3      8   360     245   3.21   3.57   15.8      0      0      3      4
#>  8   24.4      4   147.     62   3.69   3.19   20        1      0      4      2
#>  9   22.8      4   141.     95   3.92   3.15   22.9      1      0      4      2
#> 10   19.2      6   168.    123   3.92   3.44   18.3      1      0      4      4
#> # ℹ 22 more rows

# Specify sheet either by position or by name
read_mixcel(datasets, 2)
#> # A tibble: 71 × 2
#>    weight feed     
#>    <dbl~> <chr~>   
#>  1    179 horsebean
#>  2    160 horsebean
#>  3    136 horsebean
#>  4    227 horsebean
#>  5    217 horsebean
#>  6    168 horsebean
#>  7    108 horsebean
#>  8    124 horsebean
#>  9    143 horsebean
#> 10    140 horsebean
#> # ℹ 61 more rows
read_mixcel(datasets, "mtcars")
#> # A tibble: 32 × 11
#>       mpg    cyl   disp     hp   drat     wt   qsec     vs     am   gear   carb
#>    <dbl~> <dbl~> <dbl~> <dbl~> <dbl~> <dbl~> <dbl~> <dbl~> <dbl~> <dbl~> <dbl~>
#>  1   21        6   160     110   3.9    2.62   16.5      0      1      4      4
#>  2   21        6   160     110   3.9    2.88   17.0      0      1      4      4
#>  3   22.8      4   108      93   3.85   2.32   18.6      1      1      4      1
#>  4   21.4      6   258     110   3.08   3.22   19.4      1      0      3      1
#>  5   18.7      8   360     175   3.15   3.44   17.0      0      0      3      2
#>  6   18.1      6   225     105   2.76   3.46   20.2      1      0      3      1
#>  7   14.3      8   360     245   3.21   3.57   15.8      0      0      3      4
#>  8   24.4      4   147.     62   3.69   3.19   20        1      0      4      2
#>  9   22.8      4   141.     95   3.92   3.15   22.9      1      0      4      2
#> 10   19.2      6   168.    123   3.92   3.44   18.3      1      0      4      4
#> # ℹ 22 more rows

# Skip rows and use default column names
read_mixcel(datasets, skip = 10, col_names = FALSE)
#> New names:
#> • `` -> `...1`
#> • `` -> `...2`
#> • `` -> `...3`
#> • `` -> `...4`
#> • `` -> `...5`
#> • `` -> `...6`
#> • `` -> `...7`
#> • `` -> `...8`
#> • `` -> `...9`
#> • `` -> `...10`
#> • `` -> `...11`
#> # A tibble: 23 × 11
#>      ...1   ...2   ...3   ...4   ...5   ...6   ...7   ...8   ...9  ...10  ...11
#>    <dbl~> <dbl~> <dbl~> <dbl~> <dbl~> <dbl~> <dbl~> <dbl~> <dbl~> <dbl~> <dbl~>
#>  1   19.2      6  168.     123   3.92   3.44   18.3      1      0      4      4
#>  2   17.8      6  168.     123   3.92   3.44   18.9      1      0      4      4
#>  3   16.4      8  276.     180   3.07   4.07   17.4      0      0      3      3
#>  4   17.3      8  276.     180   3.07   3.73   17.6      0      0      3      3
#>  5   15.2      8  276.     180   3.07   3.78   18        0      0      3      3
#>  6   10.4      8  472      205   2.93   5.25   18.0      0      0      3      4
#>  7   10.4      8  460      215   3      5.42   17.8      0      0      3      4
#>  8   14.7      8  440      230   3.23   5.34   17.4      0      0      3      4
#>  9   32.4      4   78.7     66   4.08   2.2    19.5      1      1      4      1
#> 10   30.4      4   75.7     52   4.93   1.62   18.5      1      1      4      2
#> # ℹ 13 more rows

# Every cell keeps its own type and style
df <- read_mixcel(mixcel_example("clippy.xlsx"))
df
#> # A tibble: 4 × 2
#>   name                 value     
#>   <chr~>               <vecvec~> 
#> 1 Name                 Clippy    
#> 2 Species              paperclip 
#> 3 Approx date of death 2007-01-01
#> 4 Weight in grams      0.9       
cell_value(df$value)
#> <vecvec[4]>
#> [1] Clippy     paperclip  2007-01-01 0.9       
cell_style(df$value)
#> <stylish[4]>
#> [1] Calibri 12 Calibri 12 Calibri 12 Calibri 12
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

# Numbers stored as text, errors and dates keep their own types
read_mixcel(mixcel_example("type-me.xlsx"), sheet = "numeric_coercion")
#> # A tibble: 7 × 2
#>   `maybe numeric?` explanation            
#>   <vecvec~>        <chr~>                 
#> 1 NA               "empty"                
#> 2  TRUE            "boolean true"         
#> 3 FALSE            "boolean false"        
#> 4 2014-12-23       "datetime"             
#> 5 123456           "the string \"123456\""
#> 6 123456           "the number 123456"    
#> 7 cabbage          "\"cabbage\""          

# Treat some values as missing
read_mixcel(mixcel_example("deaths.xlsx"), range = "arts!A5:F15", na = "")
#> # A tibble: 10 × 6
#>    Name      Profession   Age `Has kids` `Date of birth`     `Date of death`    
#>    <chr~>    <chr~>     <dbl> <lgl~>     <dttm~>             <dttm~>            
#>  1 David Bo… musician      69 TRUE       1947-01-08 00:00:00 2016-01-10 00:00:00
#>  2 Carrie F… actor         60 TRUE       1956-10-21 00:00:00 2016-12-27 00:00:00
#>  3 Chuck Be… musician      90 TRUE       1926-10-18 00:00:00 2017-03-18 00:00:00
#>  4 Bill Pax… actor         61 TRUE       1955-05-17 00:00:00 2017-02-25 00:00:00
#>  5 Prince    musician      57 TRUE       1958-06-07 00:00:00 2016-04-21 00:00:00
#>  6 Alan Ric… actor         69 FALSE      1946-02-21 00:00:00 2016-01-14 00:00:00
#>  7 Florence… actor         82 TRUE       1934-02-14 00:00:00 2016-11-24 00:00:00
#>  8 Harper L… author        89 FALSE      1926-04-28 00:00:00 2016-02-19 00:00:00
#>  9 Zsa Zsa … actor         99 TRUE       1917-02-06 00:00:00 2016-12-18 00:00:00
#> 10 George M… musician      53 FALSE      1963-06-25 00:00:00 2016-12-25 00:00:00

# Limit the number of data rows read
read_mixcel(datasets, n_max = 3)
#> # A tibble: 3 × 11
#>      mpg    cyl   disp     hp   drat     wt   qsec     vs     am   gear   carb
#>   <dbl~> <dbl~> <dbl~> <dbl~> <dbl~> <dbl~> <dbl~> <dbl~> <dbl~> <dbl~> <dbl~>
#> 1   21        6    160    110   3.9    2.62   16.5      0      1      4      4
#> 2   21        6    160    110   3.9    2.88   17.0      0      1      4      4
#> 3   22.8      4    108     93   3.85   2.32   18.6      1      1      4      1

# Read from an Excel range using A1 or R1C1 notation
read_mixcel(datasets, range = "C1:E7")
#> # A tibble: 6 × 3
#>     disp     hp   drat
#>   <dbl~> <dbl~> <dbl~>
#> 1    160    110   3.9 
#> 2    160    110   3.9 
#> 3    108     93   3.85
#> 4    258    110   3.08
#> 5    360    175   3.15
#> 6    225    105   2.76
read_mixcel(datasets, range = "R1C2:R2C5")
#> # A tibble: 1 × 4
#>      cyl   disp     hp   drat
#>   <dbl~> <dbl~> <dbl~> <dbl~>
#> 1      6    160    110    3.9

# Specify the sheet as part of the range
read_mixcel(datasets, range = "mtcars!B1:D5")
#> # A tibble: 4 × 3
#>      cyl   disp     hp
#>   <dbl~> <dbl~> <dbl~>
#> 1      6    160    110
#> 2      6    160    110
#> 3      4    108     93
#> 4      6    258    110

# Read only specific rows or columns
read_mixcel(datasets, range = cell_rows(102:151), col_names = FALSE)
#> # A tibble: 0 × 0
read_mixcel(datasets, range = cell_cols("B:D"))
#> # A tibble: 32 × 3
#>       cyl   disp     hp
#>    <dbl~> <dbl~> <dbl~>
#>  1      6   160     110
#>  2      6   160     110
#>  3      4   108      93
#>  4      6   258     110
#>  5      8   360     175
#>  6      6   225     105
#>  7      8   360     245
#>  8      4   147.     62
#>  9      4   141.     95
#> 10      6   168.    123
#> # ℹ 22 more rows

# Multi-row headers become data frame columns
headers <- mixcel_example("headers.xlsx")
df <- read_mixcel(headers, col_rows = 2)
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

# ... or flat names
read_mixcel(headers, col_rows = 2, col_sep = "_")
#> # A tibble: 2 × 6
#>   Region Revenue_2020 Revenue_2021 Revenue_2022 Costs_2020 Costs_2021
#>   <chr>         <dbl>        <dbl>        <dbl>      <dbl>      <dbl>
#> 1 North            10           12           13          5          6
#> 2 South             8            9           11          4          4

# Supply a hierarchy of names (the header rows are dropped)
read_mixcel(
  headers,
  col_rows = 2,
  col_names = list("region", revenue = c("y20", "y21", "y22"), costs = c("y20", "y21"))
)
#> # A tibble: 2 × 3
#>   region revenue$y20  $y21  $y22 costs$y20  $y21
#>   <chr>        <dbl> <dbl> <dbl>     <dbl> <dbl>
#> 1 North           10    12    13         5     6
#> 2 South            8     9    11         4     4

# "universal" names are unique and syntactic
read_mixcel(
  mixcel_example("deaths.xlsx"),
  range = "arts!A5:F15",
  .name_repair = "universal"
)
#> New names:
#> • `Has kids` -> `Has.kids`
#> • `Date of birth` -> `Date.of.birth`
#> • `Date of death` -> `Date.of.death`
#> # A tibble: 10 × 6
#>    Name        Profession   Age Has.kids Date.of.birth       Date.of.death      
#>    <chr~>      <chr~>     <dbl> <lgl~>   <dttm~>             <dttm~>            
#>  1 David Bowie musician      69 TRUE     1947-01-08 00:00:00 2016-01-10 00:00:00
#>  2 Carrie Fis… actor         60 TRUE     1956-10-21 00:00:00 2016-12-27 00:00:00
#>  3 Chuck Berry musician      90 TRUE     1926-10-18 00:00:00 2017-03-18 00:00:00
#>  4 Bill Paxton actor         61 TRUE     1955-05-17 00:00:00 2017-02-25 00:00:00
#>  5 Prince      musician      57 TRUE     1958-06-07 00:00:00 2016-04-21 00:00:00
#>  6 Alan Rickm… actor         69 FALSE    1946-02-21 00:00:00 2016-01-14 00:00:00
#>  7 Florence H… actor         82 TRUE     1934-02-14 00:00:00 2016-11-24 00:00:00
#>  8 Harper Lee  author        89 FALSE    1926-04-28 00:00:00 2016-02-19 00:00:00
#>  9 Zsa Zsa Gá… actor         99 TRUE     1917-02-06 00:00:00 2016-12-18 00:00:00
#> 10 George Mic… musician      53 FALSE    1963-06-25 00:00:00 2016-12-25 00:00:00
```
