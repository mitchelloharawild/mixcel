# mixcel (development version)

* Initial package skeleton.
* `read_mixcel()`, `read_mixcel_xls()` and `read_mixcel_xlsx()` read xls and
  xlsx files with readxl's reader, keeping every cell's own type: single-type
  columns are plain vectors, mixed columns are vecvecs, and errors are
  `xl_error` values.
* `read_mixcel()` reads headers of several rows with `col_rows`. The column
  names form a hierarchy, returned as nested data frame columns: a label
  merged over several columns becomes a data frame column holding them.
  `col_span` also lets blank cells and repeated labels span columns,
  `col_sep` flattens the names instead (`"Revenue_2020"`), and `col_names`
  takes a nested list of names.
* The internal raw reader now decodes the xls style table (XF records,
  fonts, number formats and the file's colour palette) and gives blank xls
  cells inside the area their cell, row or column style, as for xlsx.
* The internal raw reader now returns sheet metadata for the area read, for
  both formats: merged ranges, hidden rows and columns, column widths (in
  characters) and row heights (in points).
* The internal raw reader now returns cell comments: xlsx legacy and
  threaded comments, and xls (BIFF8) comments, read by a patch to the
  embedded libxls.
* `read_mixcel()` now keeps every cell's formatting: each column is a
  `mixcel` vector, a vecvec of the cell values with their styles attached
  (blank cells keep their style too). A column of one type is stored as the
  plain vector of that type, so base R functions such as `paste()`,
  `toupper()` and `as.numeric()` work on it, and subsetting, sorting,
  `c()` and dplyr verbs keep each cell's style with its value. Column types show the type
  of the values, marked with `~` if the cells are styled, e.g. `<chr~>` or
  `<vecvec~>` for mixed types. `cell_value()` gives the values as before (plain vectors for
  single-type columns, vecvecs for mixed ones) and `cell_style()` the styles.
* New `stylish` vectors of cell styles (font, number format, fill, borders,
  alignment, protection), with `style_table()` and accessors such as
  `font_bold()`, `font_color()`, `fill_fg_color()` and `num_format()`.
  Styles from different workbooks combine, and compare equal when their
  properties are.
* New `mixcel()` creates cells from values, with or without styles.
* New `add_style()` sets the formatting of cells: given plain values it
  returns styled cells (e.g. `add_style("hello", font = list(bold = TRUE))`),
  and given cells read from a file it changes only the properties given.
  Font, fill, border, alignment, protection and number format properties are
  vectorised, so it works in `dplyr::mutate()`.
