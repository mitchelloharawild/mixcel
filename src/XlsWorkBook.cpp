// Adapted from readxl (https://github.com/tidyverse/readxl), src/XlsWorkBook.cpp
// Copyright Posit, PBC. MIT licence; see LICENSE.note.

#include "XlsWorkBook.h"

[[cpp11::register]]
cpp11::strings xls_sheets(std::string path) {
  XlsWorkBook wb(path);
  return wb.sheets();
}

[[cpp11::register]]
std::set<int> xls_date_formats(std::string path) {
  return XlsWorkBook(path).dateFormats();
}
