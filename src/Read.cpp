// Adapted from readxl (https://github.com/tidyverse/readxl), src/Read.cpp
// Copyright Posit, PBC. MIT licence; see LICENSE.note.
//
// mixcel: no column types or guessing. The reader returns, per column, one
// vector per cell type plus an index (see SheetView::readRaw()), alongside
// header and sheet metadata. Style table and comments are filled in later.

#include <string>

#include "cpp11/as.hpp"
#include "cpp11/list.hpp"
#include "cpp11/R.hpp"
#include "cpp11/strings.hpp"

#include "SheetView.h"

template <typename T>
cpp11::list read_raw_(
    std::string path,
    int sheet_i,
    cpp11::integers limits,
    bool shim,
    bool has_col_names,
    std::vector<std::string> na,
    bool trim_ws,
    bool progress = true) {
  using namespace cpp11::literals;

  // Construct worksheet ----------------------------------------------
  SheetView<T> ws(path, sheet_i, limits, shim, progress);
  StringSet na_set(na);

  cpp11::writable::list columns;
  cpp11::writable::strings col_names;
  cpp11::writable::integers header_style;

  // empty sheets and sheets where requested rectangle contains no data
  // give zero columns
  if (!(ws.nrow() == 0 && ws.ncol() == 0)) {
    if (has_col_names) {
      cpp11::list header = ws.colNames(na_set, trim_ws);
      col_names = cpp11::writable::strings(static_cast<SEXP>(header["names"]));
      header_style = cpp11::writable::integers(static_cast<SEXP>(header["style"]));
    } else {
      col_names = cpp11::writable::strings(ws.ncol());
      header_style = cpp11::writable::integers(ws.ncol());
      for (int j = 0; j < ws.ncol(); ++j) {
        col_names[j] = NA_STRING;
        header_style[j] = NA_INTEGER;
      }
    }
    columns = ws.readRaw(na_set, trim_ws, has_col_names);
  }

  return cpp11::writable::list({
    "columns"_nm = columns,
    "col_names"_nm = col_names,
    "header_style"_nm = header_style,
    "styles"_nm = R_NilValue,   // style table: later
    "comments"_nm = R_NilValue, // comments: later
    "sheet"_nm = ws.area(has_col_names && ws.ncol() > 0)
  });
}

[[cpp11::register]]
cpp11::list read_xls_raw_(
    std::string path,
    int sheet_i,
    cpp11::integers limits,
    bool shim,
    bool has_col_names,
    std::vector<std::string> na,
    bool trim_ws,
    bool progress = true) {
  return read_raw_<Xls>(path, sheet_i, limits, shim, has_col_names, na, trim_ws, progress);
}

[[cpp11::register]]
cpp11::list read_xlsx_raw_(
    std::string path,
    int sheet_i,
    cpp11::integers limits,
    bool shim,
    bool has_col_names,
    std::vector<std::string> na,
    bool trim_ws,
    bool progress = true) {
  return read_raw_<Xlsx>(path, sheet_i, limits, shim, has_col_names, na, trim_ws, progress);
}
