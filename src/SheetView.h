// Adapted from readxl (https://github.com/tidyverse/readxl), src/SheetView.h
// Copyright Posit, PBC. MIT licence; see LICENSE.note.

#include <algorithm>
#include <string>
#include <sys/time.h>
#include <unistd.h>
#include <vector>

#include "cpp11/R.hpp"
#include "cpp11/strings.hpp"

#include "CellLimits.h"
#include "CellType.h"
#include "StringSet.h"
#include "XlsCell.h"
#include "XlsCellSet.h"
#include "XlsWorkBook.h"
#include "XlsxCell.h"
#include "XlsxCellSet.h"
#include "XlsxWorkBook.h"

class Xls {
public:
 typedef XlsWorkBook Book;
 typedef XlsCellSet  CellSet;
 typedef XlsCell     Cell;
};

class Xlsx {
public:
  typedef XlsxWorkBook Book;
  typedef XlsxCellSet  CellSet;
  typedef XlsxCell     Cell;
};

template <typename T>
class SheetView {

  Spinner spinner_;
  typename T::Book wb_;
  typename T::CellSet cs_;

public:
  SheetView(const std::string& path,
            int sheet_i, cpp11::integers limits, bool shim, bool progress)
    : spinner_(progress),
      wb_(path),
      cs_(wb_, sheet_i, limits, shim, spinner_)
  {
  }

  int ncol() const { return cs_.ncol(); }
  int nrow() const { return cs_.nrow(); }

  cpp11::strings colNames(const StringSet &na, const bool trimWs) {
    cpp11::writable::strings out(cs_.ncol());
    typename std::vector<typename T::Cell>::iterator xcell = cs_.cells_.begin();
    int base = xcell->row();

    while(xcell != cs_.cells_.end() && xcell->row() == base) {
      xcell->inferType(na, trimWs, wb_.dateFormats(), wb_.stringTable());
      int position = xcell->col() - cs_.startCol();
      out[position] = cpp11::r_string(xcell->asCharSxp(trimWs, wb_.stringTable()));
      xcell++;
    }
    return out;
  }

};
