// Adapted from readxl (https://github.com/tidyverse/readxl), src/Read.cpp
// Copyright Posit, PBC. MIT licence; see LICENSE.note.
//
// mixcel: no column types or guessing. The reader returns, per column, one
// vector per cell type plus an index (see SheetView::readRaw()), alongside
// header, comments and sheet metadata, and the style table.

#include <string>

#include "cpp11/as.hpp"
#include "cpp11/list.hpp"
#include "cpp11/R.hpp"
#include "cpp11/strings.hpp"

#include "SheetView.h"

// The workbook's style table as a named list of columns (see Styles.h). R
// (finalise_styles() in R/styles.R) coerces it to the schema, drops unused
// rows and renumbers the style ids.
template <typename Book>
inline SEXP styleList(const Book& wb) {
  return wb.styleTable().toList();
}

template <typename T>
cpp11::list read_raw_(
    std::string path,
    int sheet_i,
    cpp11::integers limits,
    bool shim,
    int col_rows,
    std::vector<std::string> na,
    bool trim_ws,
    bool progress = true) {
  using namespace cpp11::literals;

  if (col_rows < 0) {
    cpp11::stop("`col_rows` must be non-negative");
  }

  // Construct worksheet ----------------------------------------------
  SheetView<T> ws(path, sheet_i, limits, shim, progress);
  StringSet na_set(na);

  // mixcel: col_rows x p matrices of the header rows' text and style ids
  // (col_rows x 0 when there are no columns)
  cpp11::writable::list columns;
  cpp11::writable::strings col_names(static_cast<R_xlen_t>(0));
  cpp11::writable::integers header_style(static_cast<R_xlen_t>(0));
  col_names.attr("dim") = cpp11::writable::integers({col_rows, 0});
  header_style.attr("dim") = cpp11::writable::integers({col_rows, 0});

  // empty sheets and sheets where requested rectangle contains no data
  // give zero columns
  if (!(ws.nrow() == 0 && ws.ncol() == 0)) {
    cpp11::list header = ws.colNames(na_set, trim_ws, col_rows);
    col_names = cpp11::writable::strings(static_cast<SEXP>(header["names"]));
    header_style = cpp11::writable::integers(static_cast<SEXP>(header["style"]));
    columns = ws.readRaw(na_set, trim_ws, col_rows);
  }

  return cpp11::writable::list({
    "columns"_nm = columns,
    "col_names"_nm = col_names,
    "header_style"_nm = header_style,
    "styles"_nm = styleList(ws.workbook()),
    "comments"_nm = ws.comments(col_rows),
    "sheet"_nm = ws.area(col_rows)
  });
}

[[cpp11::register]]
cpp11::list read_xls_raw_(
    std::string path,
    int sheet_i,
    cpp11::integers limits,
    bool shim,
    int col_rows,
    std::vector<std::string> na,
    bool trim_ws,
    bool progress = true) {
  return read_raw_<Xls>(path, sheet_i, limits, shim, col_rows, na, trim_ws, progress);
}

[[cpp11::register]]
cpp11::list read_xlsx_raw_(
    std::string path,
    int sheet_i,
    cpp11::integers limits,
    bool shim,
    int col_rows,
    std::vector<std::string> na,
    bool trim_ws,
    bool progress = true) {
  return read_raw_<Xlsx>(path, sheet_i, limits, shim, col_rows, na, trim_ws, progress);
}
