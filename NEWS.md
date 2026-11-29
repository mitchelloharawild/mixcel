# mixcel (development version)

* Initial package skeleton.
* `read_mixcel()`, `read_mixcel_xls()` and `read_mixcel_xlsx()` read xls and
  xlsx files with readxl's reader, keeping every cell's own type: single-type
  columns are plain vectors, mixed columns are vecvecs, and errors are
  `xl_error` values.
* The internal raw reader now decodes the xls style table (XF records,
  fonts, number formats and the file's colour palette) and gives blank xls
  cells inside the area their cell, row or column style, as for xlsx.
* The internal raw reader now returns sheet metadata for the area read, for
  both formats: merged ranges, hidden rows and columns, column widths (in
  characters) and row heights (in points).
* The internal raw reader now returns cell comments: xlsx legacy and
  threaded comments, and xls (BIFF8) comments, read by a patch to the
  embedded libxls.
