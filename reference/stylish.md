# Cell style vectors

A `stylish` vector holds the formatting of spreadsheet cells: one style
(font, number format, fill, borders, alignment, protection) per element.
[`read_mixcel()`](https://pkg.mitchelloharawild.com/mixcel/reference/read_mixcel.md)
attaches one to every cell; get them with
[`cell_style()`](https://pkg.mitchelloharawild.com/mixcel/reference/cell_value.md).
Styles print as their font, size, flags (`b`old, `i`talic, `u`nderline,
`s`trikethrough) and solid fill colour, e.g. `Calibri 11 b [#FFFF00]`.

## Usage

``` r
is_stylish(x)
```

## Arguments

- x:

  An object.

## Details

Styles compare equal when all of their properties are. Cells without
formatting information have missing styles (every property `NA`).

## See also

[`style_table()`](https://pkg.mitchelloharawild.com/mixcel/reference/style_table.md)
and its accessors to get style properties.
