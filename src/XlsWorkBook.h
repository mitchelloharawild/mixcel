// Adapted from readxl (https://github.com/tidyverse/readxl), src/XlsWorkBook.h
// Copyright Posit, PBC. MIT licence; see LICENSE.note.

#pragma once

#include <memory>

#include "cpp11/R.hpp"
#include "cpp11/r_string.hpp"
#include "cpp11/strings.hpp"

#include "libxls/xls.h"
#include "libxls/xlsstruct.h"

#include "CellType.h"
#include "Styles.h"

// mixcel: closes a libxls workbook (for std::shared_ptr)
struct XlsWorkBookCloser {
  void operator()(xls::xlsWorkBook* pWB) const {
    if (pWB != NULL) xls::xls_close_WB(pWB);
  }
};

class XlsWorkBook {

  // mixcel: readxl opens the file here for metadata, closes it, and opens it
  // again for each sheet. mixcel keeps the one parsed workbook open for the
  // life of this object (and any copies), so the cell set and the style table
  // use the same xfs/fonts/formats without parsing the file twice.
  std::shared_ptr<xls::xlsWorkBook> pWB_;

  // common to Xls[x]WorkBook
  std::string path_;
  bool is1904_;
  std::set<int> dateFormats_;
  std::vector<std::string> stringTable_;
  // mixcel: the colour palette, icv 0-63 as 6-digit hex (see palette())
  std::vector<std::string> palette_;

  // kept as data + accessor in XlsWorkBook vs. member function in XlsxWorkBook
  int n_sheets_;
  cpp11::writable::strings sheets_;

public:

  XlsWorkBook(const std::string& path):
  stringTable_{"placeholder"}
  {
    // the user's path has probably been translated to UTF-8 by
    // normalizePath() on the R side
    // even if that were not true, cpp11 does this automatically when
    // constructing a std::string
    // but we need to pass the path to libxls in the native encoding
    path_ = std::string(Rf_translateChar(cpp11::r_string(path)));

    xls::xls_error_t error = xls::LIBXLS_OK;
    pWB_.reset(xls::xls_open_file(path_.c_str(), "UTF-8", &error),
               XlsWorkBookCloser());
    if (!pWB_) {
      cpp11::stop(
        "\n  filepath: %s\n  libxls error: %s",
        path_.c_str(),
        xls::xls_getError(error)
      );
    }

    n_sheets_ = pWB_->sheets.count;
    sheets_ = cpp11::writable::strings(n_sheets());
    for (int i = 0; i < n_sheets_; ++i) {
      sheets_[i] = Rf_mkCharCE((char*) pWB_->sheets.sheet[i].name, CE_UTF8);
    }

    is1904_ = pWB_->is1904;
    cacheDateFormats(pWB_.get());
    cachePalette(pWB_.get());
  }

  // mixcel: the open libxls workbook, shared with whoever holds a copy
  const std::shared_ptr<xls::xlsWorkBook>& handle() const {
    return pWB_;
  }

  const std::string& path() const{
    return path_;
  }

  int n_sheets() const {
    return n_sheets_;
  }

  cpp11::strings sheets() const {
    return sheets_;
  }

  bool is1904() const {
    return is1904_;
  }

  const std::set<int>& dateFormats() const {
    return dateFormats_;
  }

  const std::vector<std::string>& stringTable() const {
    return stringTable_;
  }

  // mixcel: palette indices (icv) 0-63 as "RRGGBB". 0-7 are fixed; 8-63
  // come from the PALETTE record if there is one (patched libxls, see
  // libxls/PATCHES.md), else the default BIFF8 palette.
  const std::vector<std::string>& palette() const {
    return palette_;
  }

private:

  void cachePalette(xls::xlsWorkBook* pWB) {
    palette_ = defaultIndexedColors();
    int n = pWB->palette_count;
    for (int k = 0; k < n && 8 + k < (int) palette_.size(); ++k) {
      char buf[8];
      snprintf(buf, sizeof(buf), "%06X", (unsigned int) (pWB->palette[k] & 0xFFFFFF));
      palette_[8 + k] = buf;
    }
  }

  void cacheDateFormats(xls::xlsWorkBook* pWB) {

    // Figure out which custom formats are dates
    // [MS-XLS] 2.4.126 Format p301
    std::set<int> customDateFormats;
    int n_formats = pWB->formats.count;
    if (n_formats > 0) {
      for (int i = 0; i < n_formats; ++i) {
        const xls::st_format::st_format_data format = pWB->formats.format[i];
        if (format.value == nullptr) {
          continue;
        }
        // format.value = format string
        // in xlsx, this is formatCode
        std::string code((char*) format.value);
        if (isDateFormat(code)) {
          // format.index = identifier used by other records
          // in xlsx, this is numFormatId
          customDateFormats.insert(format.index);
        }
      }
    }

    // Cache 0-based indices of the XF records that refer to a
    // number format that is a date format
    int n_xfs = pWB->xfs.count;
    if (n_xfs == 0) {
      return;
    }

    for (int i = 0; i < n_xfs; ++i) {
      const xls::st_xf::st_xf_data xf = pWB->xfs.xf[i];
      int formatId = xf.format;
      if (isDateTime(formatId, customDateFormats)) {
        dateFormats_.insert(i);
      }
    }
  }

};
