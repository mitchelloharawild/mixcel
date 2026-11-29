// Adapted from readxl (https://github.com/tidyverse/readxl), src/XlsWorkBook.h
// Copyright Posit, PBC. MIT licence; see LICENSE.note.

#pragma once

#include <map>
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
  // mixcel: one row per XF record (see buildStyleTable())
  StyleTable styleTable_;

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
    buildStyleTable(pWB_.get());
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

  const StyleTable& styleTable() const {
    return styleTable_;
  }

private:

  // mixcel: the style table, one StyleRow per XF record, in XF order (a
  // cell's style id is its xf + 1). See _dev/libxls.md section 3 for the
  // bitfields ([MS-XLS] 2.4.353 XF, 2.4.122 Font).
  //
  // Colour references are palette indices: "indexed:N" (N = icv; 64 and 65
  // are the system foreground and background colours), or "auto" for an
  // automatic colour (font icv 0x7FFF, or 0x7F in a 7-bit field). Fill
  // colours are NA when there is no fill pattern, and border colours are NA
  // when the side has no border, as in xlsx where they are not written.
  //
  // BIFF5 XFs (libxls keeps only font, format, type, align and the pattern
  // colours) give NA for the fill pattern, borders, rotation, indent and
  // shrink.
  void buildStyleTable(xls::xlsWorkBook* pWB) {
    std::map<int, std::string> formats;
    for (int i = 0; i < (int) pWB->formats.count; ++i) {
      const xls::st_format::st_format_data& f = pWB->formats.format[i];
      if (f.value != NULL) formats[f.index] = std::string((char*) f.value);
    }

    const bool biff5 = pWB->is5ver;
    for (int i = 0; i < (int) pWB->xfs.count; ++i) {
      const xls::st_xf::st_xf_data& xf = pWB->xfs.xf[i];
      StyleRow row;

      // number format: the file's FORMAT record, else the built-in
      row.num_format_id = xf.format;
      std::map<int, std::string>::const_iterator fmt = formats.find(xf.format);
      row.num_format = fmt != formats.end() ? OptString(fmt->second) :
        builtinNumFormat(xf.format);

      // font: BIFF never writes font index 4
      int ifnt = xf.font < 4 ? xf.font : xf.font - 1;
      if (ifnt >= 0 && ifnt < (int) pWB->fonts.count) {
        const xls::st_font::st_font_data& f = pWB->fonts.font[ifnt];
        StyleFont& font = row.font;
        if (f.name != NULL) font.name = OptString((char*) f.name);
        font.size = f.height / 20.0;
        font.bold = f.bold >= 600;
        font.italic = (f.flag & 0x02) != 0;
        font.strike = (f.flag & 0x08) != 0;
        font.underline = underlineName(f.underline);
        font.vertalign = f.escapement == 1 ? OptString("superscript") :
          f.escapement == 2 ? OptString("subscript") : OptString("baseline");
        font.color = f.color == 0x7FFF ? autoColor() : icvColor(f.color);
      } else {
        row.font = StyleFont();
        row.font.bold = row.font.italic = row.font.strike = NA_LOGICAL;
        row.font.underline = row.font.vertalign = OptString();
      }

      // alignment (same low byte in BIFF5 and BIFF8)
      row.h_align = hAlignName(xf.align & 0x07);
      row.v_align = vAlignName((xf.align >> 4) & 0x07);
      row.wrap = (xf.align & 0x08) != 0;

      // protection
      row.locked = (xf.type & 0x01) != 0;
      row.hidden = (xf.type & 0x02) != 0;

      if (biff5) {
        row.fill.pattern = OptString();
        row.fill.fg = icvColor(xf.groundcolor & 0x7F);
        row.fill.bg = icvColor((xf.groundcolor >> 7) & 0x7F);
        StyleBorderSide unknown;
        unknown.style = OptString();
        row.border.left = row.border.right = row.border.top =
          row.border.bottom = unknown;
        row.rotation = row.indent = row.shrink = NA_INTEGER;
      } else {
        row.rotation = xf.rotation;
        row.indent = xf.ident & 0x0F;
        row.shrink = (xf.ident & 0x10) != 0;

        int fls = (xf.linecolor >> 26) & 0x3F;
        row.fill.pattern = fillName(fls);
        if (fls != 0) {
          row.fill.fg = icvColor(xf.groundcolor & 0x7F);
          row.fill.bg = icvColor((xf.groundcolor >> 7) & 0x7F);
        }

        row.border.left = borderSide(xf.linestyle & 0x0F, (xf.linestyle >> 16) & 0x7F);
        row.border.right = borderSide((xf.linestyle >> 4) & 0x0F, (xf.linestyle >> 23) & 0x7F);
        row.border.top = borderSide((xf.linestyle >> 8) & 0x0F, xf.linecolor & 0x7F);
        row.border.bottom = borderSide((xf.linestyle >> 12) & 0x0F, (xf.linecolor >> 7) & 0x7F);
      }

      styleTable_.push_back(row);
    }
  }

  static StyleColor autoColor() {
    StyleColor out;
    out.ref = OptString("auto");
    return out;
  }

  StyleColor icvColor(int icv) const {
    if (icv == 0x7F) return autoColor();
    StyleColor out;
    char buf[24];
    snprintf(buf, sizeof(buf), "indexed:%d", icv);
    out.ref = OptString(buf);
    out.rgb = indexedColor(icv, palette_);
    return out;
  }

  StyleBorderSide borderSide(int style, int icv) const {
    static const char* names[] = {
      "none", "thin", "medium", "dashed", "dotted", "thick", "double", "hair",
      "mediumDashed", "dashDot", "mediumDashDot", "dashDotDot",
      "mediumDashDotDot", "slantDashDot"
    };
    StyleBorderSide out;
    if (style >= 14) {
      out.style = OptString();
      return out;
    }
    out.style = OptString(names[style]);
    if (style != 0) out.color = icvColor(icv);
    return out;
  }

  static OptString fillName(int fls) {
    static const char* names[] = {
      "none", "solid", "mediumGray", "darkGray", "lightGray",
      "darkHorizontal", "darkVertical", "darkDown", "darkUp", "darkGrid",
      "darkTrellis", "lightHorizontal", "lightVertical", "lightDown",
      "lightUp", "lightGrid", "lightTrellis", "gray125", "gray0625"
    };
    return fls < 19 ? OptString(names[fls]) : OptString();
  }

  static OptString hAlignName(int x) {
    static const char* names[] = {
      "general", "left", "center", "right", "fill", "justify",
      "centerContinuous", "distributed"
    };
    return OptString(names[x & 0x07]);
  }

  static OptString vAlignName(int x) {
    static const char* names[] = {
      "top", "center", "bottom", "justify", "distributed"
    };
    return x < 5 ? OptString(names[x]) : OptString();
  }

  static OptString underlineName(int x) {
    switch (x) {
    case 0x00: return "none";
    case 0x01: return "single";
    case 0x02: return "double";
    case 0x21: return "singleAccounting";
    case 0x22: return "doubleAccounting";
    default: return OptString();
    }
  }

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
