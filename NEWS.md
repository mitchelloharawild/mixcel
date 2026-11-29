# mixcel (development version)

* Initial package skeleton.
* `read_mixcel()`, `read_mixcel_xls()` and `read_mixcel_xlsx()` read xls and
  xlsx files with readxl's reader, keeping every cell's own type: single-type
  columns are plain vectors, mixed columns are vecvecs, and errors are
  `xl_error` values.
