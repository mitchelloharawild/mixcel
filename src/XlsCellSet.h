// Adapted from readxl (https://github.com/tidyverse/readxl), src/XlsCellSet.h
// Copyright Posit, PBC. MIT licence; see LICENSE.note.

#pragma once

#include "cpp11/as.hpp"
#include "cpp11/integers.hpp"
#include "cpp11/list.hpp"
#include "cpp11/protect.hpp"
#include "cpp11/R.hpp"
#include "cpp11/sexp.hpp"
#include "cpp11/strings.hpp"

#include "libxls/xls.h"
#include "libxls/xlsstruct.h"

#include "CellLimits.h"
#include "SheetMeta.h"
#include "Spinner.h"
#include "XlsCell.h"
#include "XlsWorkBook.h"

// mixcel: BIFF5/8 files start with 15 style XFs, and XF 15 is the default
// cell format ([MS-XLS] 2.4.353 XF)
#define XLS_DEFAULT_CELL_XF 15

class XlsCellSet {
  // xls specifics
  // mixcel: the workbook's open libxls handle (shared with XlsWorkBook), and
  // the parsed sheet, closed by the unique_ptr even if the constructor throws
  struct SheetCloser {
    void operator()(xls::xlsWorkSheet* pWS) const {
      if (pWS != NULL) xls::xls_close_WS(pWS);
    }
  };
  std::shared_ptr<xls::xlsWorkBook> pWB_;
  std::unique_ptr<xls::xlsWorkSheet, SheetCloser> pWS_owner_;
  xls::xlsWorkSheet* pWS_;

  // common to xls[x]
  std::string sheetName_;
  CellLimits nominal_, actual_;
  int ncol_, nrow_;

public:

  std::vector<XlsCell> cells_;

  // mixcel: wb by reference (readxl copies it), and its open libxls workbook
  // is used directly instead of opening the file a second time. pWB_ is
  // shared, so it stays open while this cell set (which points into it) lives.
  XlsCellSet(const XlsWorkBook& wb, int sheet_i,
             cpp11::integers limits, bool shim, Spinner spinner_)
    : pWB_(wb.handle()), pWS_(NULL), nominal_(limits)
  {
    if (sheet_i >= wb.n_sheets()) {
      cpp11::stop("Can't retrieve sheet in position %d, only %d sheet(s) found.",
                  sheet_i + 1, wb.n_sheets());
    }
    sheetName_ = wb.sheets()[sheet_i];

    xls::xls_error_t error = xls::LIBXLS_OK;
    spinner_.spin();

    pWS_ = xls::xls_getWorkSheet(pWB_.get(), sheet_i);
    pWS_owner_.reset(pWS_);
    if (!pWS_) {
      cpp11::stop("Sheet '%s' (position %d): cannot be opened",
                  sheetName_.c_str(), sheet_i + 1);
    }
    error = xls::xls_parseWorkSheet(pWS_);
    if (error != xls::LIBXLS_OK) {
      cpp11::stop(
        "\n  filepath: %s\n  sheet: %s\n  libxls error: %s",
        wb.path().c_str(),
        sheetName_.c_str(),
        xls::xls_getError(error)
      );
    }
    spinner_.spin();

    // shim = TRUE when user specifies geometry via `range`
    // shim = FALSE when user specifies no geometry or uses `skip` and `n_max`
    // nominal_ holds user's geometry request, where -1 means "unspecified"
    loadCells(shim, spinner_);
    // nominal_ may have been shifted (case of implicit skipping and n_max)
    // actual_ reports populated cells inside the nominal_ rectangle

    // When shim = FALSE, we shrink-wrap the data that falls inside
    // the nominal_ rectangle.
    //
    // When shim = TRUE, we may need to insert dummy cells to fill out
    // the nominal_rectangle.
    // actual_ is updated to reflect the insertions.
    if (shim) insertShims(cells_, nominal_, actual_);

    nrow_ = (actual_.minRow() < 0) ? 0 : actual_.maxRow() - actual_.minRow() + 1;
    ncol_ = (actual_.minCol() < 0) ? 0 : actual_.maxCol() - actual_.minCol() + 1;
  }

  int ncol() const { return ncol_; }
  int nrow() const { return nrow_; }
  std::string sheetName() const {return sheetName_; }
  int startCol() const { return actual_.minCol(); }
  int lastRow() const { return actual_.maxRow(); }

  // mixcel: style (0-based XF index) of a cell at (i, j) (0-based sheet
  // coordinates) that has no value, or -1 if it has none. Called for blanks
  // inside the area read (see _dev/readxl.md section 2.1):
  // * an explicit BLANK/MULBLANK record has its own XF. libxls sets str = ""
  //   for MULBLANK but leaves str = NULL for BLANK, so a record is recognised
  //   by a non-NULL str or a non-zero xf: a hole with no record is calloc-ed
  //   (xf = 0), and XF 0 is a style XF, which a cell can't refer to;
  // * a hole with no record takes the row's default XF if the ROW record says
  //   it has one (flags & 0x80), else the XF of a COLINFO covering column j,
  //   unless that is XF 15, the default cell XF, which COLINFO records carry
  //   when they only set a width (as xlsx <col> with no style, it gives NA).
  int blankStyle(int i, int j) const {
    if (pWS_->rows.row != NULL && i >= 0 && i <= pWS_->rows.lastrow) {
      const xls::xlsRow& row = pWS_->rows.row[i];
      if (j >= 0 && j < (int) row.cells.count) {
        const xls::xlsCell& cell = row.cells.cell[j];
        if (cell.str != NULL || cell.xf != 0) return cell.xf;
      }
      if (row.flags & 0x80) return row.xf;
    }
    for (int k = 0; k < (int) pWS_->colinfo.count; ++k) {
      const xls::st_colinfo::st_colinfo_data& col = pWS_->colinfo.col[k];
      if (j >= col.first && j <= col.last) {
        return col.xf == XLS_DEFAULT_CELL_XF ? -1 : col.xf;
      }
    }
    return -1;
  }

  // mixcel: merges, hidden rows/columns, widths and heights for the area
  // (see SheetMeta.h for units)
  // * merges: libxls keeps only the spans, on each merge's top-left cell
  //   (MERGEDCELLS ranges are checked to lie inside the cell table);
  // * columns: COLINFO coldx is in 1/256 of a character; flags bit 0 is
  //   fHidden and bit 1 fUserSet. Other columns get the DEFCOLWIDTH default
  //   (libxls stores cchDefColWidth * 256), 8 if there is none;
  // * rows: ROW miyRw is in twips; flags 0x20 is fDyZero (hidden) and 0x40
  //   fUnsynced (height set by hand). A row with no ROW record (height 0)
  //   gets the DEFAULTROWHEIGHT record (patched libxls), else 255 twips.
  SheetMeta meta(const SheetArea& area) const {
    SheetMeta out;
    if (area.empty()) return out;

    if (pWS_->rows.row != NULL) {
      for (int i = 0; i <= pWS_->rows.lastrow; ++i) {
        const xls::xlsRow& row = pWS_->rows.row[i];
        for (int j = 0; j < (int) row.cells.count; ++j) {
          const xls::xlsCell& cell = row.cells.cell[j];
          if (cell.colspan > 0 || cell.rowspan > 0) {
            int rs = cell.rowspan > 0 ? cell.rowspan : 1;
            int cs = cell.colspan > 0 ? cell.colspan : 1;
            out.addMerge(i, j, i + rs - 1, j + cs - 1, area);
          }
        }
      }
    }

    int cch = pWS_->defcolwidth / 256;
    double defColWidth = defaultColWidth(cch > 0 ? cch : 8);
    for (int j = area.firstCol; j <= area.lastCol; ++j) {
      bool found = false;
      for (int k = 0; k < (int) pWS_->colinfo.count; ++k) {
        const xls::st_colinfo::st_colinfo_data& col = pWS_->colinfo.col[k];
        if (j >= col.first && j <= col.last) {
          out.addCol(j, col.width / 256.0, (col.flags & 0x02) != 0,
                     (col.flags & 0x01) != 0);
          found = true;
          break;
        }
      }
      if (!found) out.addCol(j, defColWidth, false, false);
    }

    double defRowHeight = pWS_->has_defrowheight ?
      pWS_->defrowheight / 20.0 : 12.75;
    bool defHidden = pWS_->has_defrowheight && (pWS_->defrowflags & 0x02);
    for (int i = area.firstRow; i <= area.lastRow; ++i) {
      if (pWS_->rows.row != NULL && i <= pWS_->rows.lastrow &&
          pWS_->rows.row[i].height != 0) {
        const xls::xlsRow& row = pWS_->rows.row[i];
        out.addRow(i, (row.height & 0x7FFF) / 20.0, (row.flags & 0x40) != 0,
                   (row.flags & 0x20) != 0);
      } else {
        out.addRow(i, defRowHeight, false, defHidden);
      }
    }
    return out;
  }

  // mixcel: comments on cells inside the area, from the patched libxls
  // (pWS_->notes and pWS_->txos, BIFF8 only: a BIFF5 file has none). A NOTE
  // record gives the cell, the author and the id of its comment object; the
  // text is that object's TXO record ("" if it has none). xls comments are
  // never threaded (Excel saves threaded comments as their legacy
  // placeholder).
  SheetComments comments(const SheetArea& area, const XlsWorkBook&) const {
    SheetComments out;
    if (area.empty()) return out;
    for (xls::DWORD k = 0; k < pWS_->notes.count; ++k) {
      const xls::st_note::st_note_data& note = pWS_->notes.note[k];
      if (!area.contains(note.row, note.col)) continue;
      const char* text = "";
      for (xls::DWORD t = 0; t < pWS_->txos.count; ++t) {
        if (pWS_->txos.txo[t].id == note.id) {
          text = pWS_->txos.txo[t].text;
          break;
        }
      }
      bool hasAuthor = note.author != NULL;
      out.add(note.row, note.col, hasAuthor ? note.author : "", hasAuthor,
              text, false);
    }
    return out;
  }

private:

  void loadCells(const bool shim, Spinner spinner_) {
    // by convention, min_row = -2 means 'read no data'
    if (nominal_.minRow() < -1) {
      return;
    }

    // count is for spinner and checking for interrupt
    int count = 0;

    int nominal_ncol = pWS_->rows.lastcol;
    int nominal_nrow = pWS_->rows.lastrow;

    xls::xlsCell* cell;
    bool nominal_needs_checking = !shim && nominal_.maxRow() >= 0;
    for (int i = 0; i <= nominal_nrow; ++i) {

      if (i < nominal_.minRow() ||
          (!nominal_needs_checking && !nominal_.contains(i))) {
        continue;
      }

      for (xls::WORD j = 0; j <= nominal_ncol; ++j) {
        count++;
        if (count % PROGRESS_TICK == 0) {
          spinner_.spin();
          cpp11::check_user_interrupt();
        }

        if (nominal_needs_checking) {
          cell = xls_cell(pWS_, (xls::WORD) i, j);
          if (cell_is_readable(cell)) {
            if (i > nominal_.minRow()) { // implicit skip
              nominal_.update(
                i, i + nominal_.maxRow() - nominal_.minRow(),
                nominal_.minCol(), nominal_.maxCol()
              );
            }
            nominal_needs_checking = false;
          }
        }

        if (nominal_.contains(i, j)) {
          cell = xls_cell(pWS_, (xls::WORD) i, j);
          if (cell_is_readable(cell)) {
            cells_.push_back(cell);
            actual_.update(i, j);
          }
        }
      }
    }
  }

  // Dimensions reported by xls and cells contained in xls include blank cells
  // that have formatting, therefore we test explicitly for non-blank cell types
  // and only load those cells.
  // 2.4.90 Dimensions p273 of [MS-XLS]
  bool cell_is_readable(const xls::xlsCell* cell) {
    return cell && (
        cell->id == XLS_RECORD_MULRK ||
        cell->id == XLS_RECORD_RSTRING ||
        cell->id == XLS_RECORD_NUMBER ||
        cell->id == XLS_RECORD_RK ||
        cell->id == XLS_RECORD_LABELSST ||
        cell->id == XLS_RECORD_LABEL ||
        cell->id == XLS_RECORD_FORMULA ||
        cell->id == XLS_RECORD_FORMULA_ALT ||
        cell->id == XLS_RECORD_BOOLERR
    );
  }

};
