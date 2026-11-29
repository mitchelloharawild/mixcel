// Adapted from readxl (https://github.com/tidyverse/readxl), src/SheetView.h
// Copyright Posit, PBC. MIT licence; see LICENSE.note.
//
// mixcel: readxl's column typing (colTypes() and the coercing readCols()) is
// replaced by readRaw(), which keeps every cell's own type.

#pragma once

#include <algorithm>
#include <string>
#include <sys/time.h>
#include <unistd.h>
#include <vector>

#include "cpp11/R.hpp"
#include "cpp11/doubles.hpp"
#include "cpp11/integers.hpp"
#include "cpp11/list.hpp"
#include "cpp11/logicals.hpp"
#include "cpp11/strings.hpp"

#include "CellLimits.h"
#include "CellType.h"
#include "SheetMeta.h"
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
  std::string sheetName() const { return cs_.sheetName(); }
  const typename T::Book& workbook() const { return wb_; }

  // Header row: names (as text, NA if blank) and style ids (xf + 1). A header
  // cell with no value takes its blank-cell style (CellSet::blankStyle()),
  // else NA.
  cpp11::list colNames(const StringSet &na, const bool trimWs) {
    cpp11::writable::strings out(cs_.ncol());
    cpp11::writable::integers style(cs_.ncol());
    for (int j = 0; j < cs_.ncol(); ++j) {
      out[j] = NA_STRING;
      style[j] = NA_INTEGER;
    }
    typename std::vector<typename T::Cell>::iterator xcell = cs_.cells_.begin();
    int base = xcell->row();

    while(xcell != cs_.cells_.end() && xcell->row() == base) {
      xcell->inferType(na, trimWs, wb_.dateFormats(), wb_.stringTable());
      int position = xcell->col() - cs_.startCol();
      out[position] = cpp11::r_string(xcell->asCharSxp(trimWs, wb_.stringTable()));
      int s = xcell->style();
      style[position] = s < 0 ? NA_INTEGER : s + 1;
      xcell++;
    }
    for (int j = 0; j < cs_.ncol(); ++j) {
      if (style[j] == NA_INTEGER) {
        int s = cs_.blankStyle(base, cs_.startCol() + j);
        style[j] = s < 0 ? NA_INTEGER : s + 1;
      }
    }
    using namespace cpp11::literals;
    return cpp11::writable::list({"names"_nm = out, "style"_nm = style});
  }

  // Values, one buffer per type, per column (see _dev/readxl.md section 4).
  //
  // type codes (0 = blank, otherwise the position of the slot):
  //   0 blank, 1 num, 2 dttm, 3 lgl, 4 chr, 5 err
  // pos is the 1-based position within that slot (NA for blanks).
  // style is the cell's xf/cellXfs index + 1. A cell with no value and no
  // record of its own takes its blank-cell style (CellSet::blankStyle():
  // row/column defaults), else NA.
  cpp11::list readRaw(const StringSet &na, const bool trimWs,
                      bool has_col_names = false) {

    struct ColBuilder {
      std::vector<double>      num;
      std::vector<double>      dttm;
      std::vector<int>         lgl;
      std::vector<std::string> chr;
      std::vector<int>         err;
      std::vector<int>         type;
      std::vector<int>         pos;
      std::vector<int>         style;
      std::vector<int>         is_formula;
    };

    typename std::vector<typename T::Cell>::iterator xcell;
    xcell = has_col_names ? advance_row(cs_.cells_) : cs_.cells_.begin();

    // base is row the data starts on **in the spreadsheet**
    int base = cs_.cells_.begin()->row() + has_col_names;
    int n = (xcell == cs_.cells_.end()) ? 0 : cs_.lastRow() - base + 1;
    int p = cs_.ncol();

    std::vector<ColBuilder> cols(p);
    for (int j = 0; j < p; ++j) {
      cols[j].type.assign(n, 0);
      cols[j].pos.assign(n, NA_INTEGER);
      cols[j].style.assign(n, NA_INTEGER);
      cols[j].is_formula.assign(n, 0);
    }

    // count is for spinner and checking for interrupt
    int count = 0;
    while (xcell != cs_.cells_.end()) {

      int i = xcell->row();
      int j = xcell->col();
      // col to write into
      int col = j - cs_.startCol();
      // row to write into
      int row = i - base;

      count++;
      if (count % PROGRESS_TICK == 0) {
        spinner_.spin();
        cpp11::check_user_interrupt();
      }

      xcell->inferType(na, trimWs, wb_.dateFormats(), wb_.stringTable());
      ColBuilder& cb = cols[col];
      int s = xcell->style();
      cb.style[row] = s < 0 ? NA_INTEGER : s + 1;
      cb.is_formula[row] = xcell->isFormula();

      switch(xcell->type()) {
      case CELL_UNKNOWN:
      case CELL_BLANK:
        break;
      case CELL_NUMERIC:
        cb.num.push_back(xcell->asDouble());
        cb.type[row] = 1;
        cb.pos[row] = cb.num.size();
        break;
      case CELL_DATE:
        cb.dttm.push_back(xcell->asDate(wb_.is1904()));
        cb.type[row] = 2;
        cb.pos[row] = cb.dttm.size();
        break;
      case CELL_LOGICAL:
        cb.lgl.push_back(xcell->asLogical());
        cb.type[row] = 3;
        cb.pos[row] = cb.lgl.size();
        break;
      case CELL_TEXT:
        cb.chr.push_back(xcell->asStdString(trimWs, wb_.stringTable()));
        cb.type[row] = 4;
        cb.pos[row] = cb.chr.size();
        break;
      case CELL_ERROR:
        cb.err.push_back(xcell->asErrorCode());
        cb.type[row] = 5;
        cb.pos[row] = cb.err.size();
        break;
      }
      xcell++;
    }

    // blank cells inside the area
    for (int j = 0; j < p; ++j) {
      std::vector<int>& style = cols[j].style;
      for (int r = 0; r < n; ++r) {
        if (style[r] == NA_INTEGER) {
          int s = cs_.blankStyle(base + r, cs_.startCol() + j);
          style[r] = s < 0 ? NA_INTEGER : s + 1;
        }
      }
    }

    using namespace cpp11::literals;
    cpp11::writable::list out(p);
    for (int j = 0; j < p; ++j) {
      ColBuilder& cb = cols[j];

      cpp11::writable::doubles num(cb.num.begin(), cb.num.end());
      cpp11::writable::doubles dttm(cb.dttm.begin(), cb.dttm.end());
      dttm.attr("class") = {"POSIXct", "POSIXt"};
      dttm.attr("tzone") = "UTC";
      cpp11::writable::logicals lgl(cb.lgl.size());
      for (size_t k = 0; k < cb.lgl.size(); ++k) {
        LOGICAL(lgl)[k] = cb.lgl[k];
      }
      cpp11::writable::strings chr(cb.chr.size());
      for (size_t k = 0; k < cb.chr.size(); ++k) {
        SET_STRING_ELT(chr, k, Rf_mkCharLenCE(cb.chr[k].c_str(),
                                              cb.chr[k].size(), CE_UTF8));
      }
      cpp11::writable::integers err(cb.err.begin(), cb.err.end());

      cpp11::writable::logicals is_formula(n);
      for (int k = 0; k < n; ++k) {
        LOGICAL(is_formula)[k] = cb.is_formula[k];
      }

      out[j] = cpp11::writable::list({
        "slots"_nm = cpp11::writable::list({
          "num"_nm = num, "dttm"_nm = dttm, "lgl"_nm = lgl,
          "chr"_nm = chr, "err"_nm = err
        }),
        "type"_nm = cpp11::writable::integers(cb.type.begin(), cb.type.end()),
        "pos"_nm = cpp11::writable::integers(cb.pos.begin(), cb.pos.end()),
        "style"_nm = cpp11::writable::integers(cb.style.begin(), cb.style.end()),
        "is_formula"_nm = is_formula
      });
    }

    return out;
  }

  // mixcel: comments on cells of the area (see SheetComments)
  cpp11::list comments() const {
    return cs_.comments(metaArea(), wb_).toList();
  }

  // mixcel: the area read, header row included (0-based, see SheetMeta.h)
  SheetArea metaArea() const {
    SheetArea a = {-1, -1, -1, -1};
    if (cs_.cells_.empty() || cs_.ncol() == 0) return a;
    a.firstRow = cs_.cells_.begin()->row();
    a.lastRow = cs_.lastRow();
    a.firstCol = cs_.startCol();
    a.lastCol = cs_.startCol() + cs_.ncol() - 1;
    return a;
  }

  // Sheet-absolute (1-based) positions of the area that was read, and its
  // metadata (SheetMeta)
  cpp11::list area(bool has_col_names) const {
    using namespace cpp11::literals;
    int p = cs_.ncol();
    int first = cs_.cells_.empty() ? NA_INTEGER : cs_.cells_.begin()->row();
    int base = cs_.cells_.empty() ? 0 : first + has_col_names;
    int n = (cs_.cells_.empty()) ? 0 : cs_.lastRow() - base + 1;
    if (n < 0) n = 0;
    cpp11::writable::integers rows(n), cols(p);
    for (int i = 0; i < n; ++i) rows[i] = base + i + 1;
    for (int j = 0; j < p; ++j) cols[j] = cs_.startCol() + j + 1;
    int header_row = (has_col_names && first != NA_INTEGER) ? first + 1 : NA_INTEGER;
    cpp11::list meta = cs_.meta(metaArea()).toList();
    return cpp11::writable::list({
      "name"_nm = sheetName(),
      "header_row"_nm = header_row,
      "rows"_nm = rows,
      "cols"_nm = cols,
      "merges"_nm = meta["merges"],
      "hidden_rows"_nm = meta["hidden_rows"],
      "hidden_cols"_nm = meta["hidden_cols"],
      "col_widths"_nm = meta["col_widths"],
      "row_heights"_nm = meta["row_heights"]
    });
  }

};
