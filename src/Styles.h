// mixcel: the workbook style table (see _dev/readxl.md section 3).
//
// One StyleRow per cell format record (xlsx: styles.xml <cellXfs>/<xf>; xls:
// XF records). StyleTable::toList() returns the rows as a named list of
// columns, which R coerces to the schema in R/styles.R (style_table_schema()).
// Keep the column names here in sync with that function.
//
// The format-independent pieces (built-in number formats, the default
// indexed colour palette, theme tints) live here so the xls reader can share
// them.

#pragma once

#include <algorithm>
#include <cctype>
#include <cmath>
#include <cstdio>
#include <string>
#include <vector>

#include "cpp11/R.hpp"
#include "cpp11/doubles.hpp"
#include "cpp11/integers.hpp"
#include "cpp11/list.hpp"
#include "cpp11/logicals.hpp"
#include "cpp11/strings.hpp"

// A string that may be missing (NA in R)
struct OptString {
  bool na;
  std::string value;
  OptString() : na(true) {}
  OptString(const std::string& x) : na(false), value(x) {}
  OptString(const char* x) : na(false), value(x) {}
};

// A resolved colour ("#RRGGBB", NA if unknown) plus the raw reference it was
// resolved from (e.g. "rgb:FFFF0000", "indexed:10", "theme:4,tint:-0.25",
// "auto"; NA if no colour was given).
struct StyleColor {
  OptString rgb;
  OptString ref;
};

struct StyleFont {
  OptString name;
  double size;
  int bold, italic, strike;   // R logicals
  OptString underline;        // "none", "single", "double", ...
  OptString vertalign;        // "baseline", "superscript", "subscript"
  StyleColor color;
  StyleFont()
    : size(NA_REAL), bold(0), italic(0), strike(0),
      underline("none"), vertalign("baseline") {}
};

struct StyleFill {
  OptString pattern;          // "none", "solid", "gray125", ..., "gradient"
  StyleColor fg, bg;
  StyleFill() : pattern("none") {}
};

struct StyleBorderSide {
  OptString style;            // "none", "thin", "medium", ...
  StyleColor color;
  StyleBorderSide() : style("none") {}
};

struct StyleBorder {
  StyleBorderSide left, right, top, bottom;
};

struct StyleRow {
  int num_format_id;
  OptString num_format;
  StyleFont font;
  StyleFill fill;
  StyleBorder border;
  OptString h_align, v_align;
  int wrap, indent, rotation, shrink;
  int locked, hidden;
  StyleRow()
    : num_format_id(NA_INTEGER),
      h_align("general"), v_align("bottom"),
      wrap(0), indent(0), rotation(0), shrink(0),
      locked(1), hidden(0) {}
};

class StyleTable {
  std::vector<StyleRow> rows_;

  template <typename F>
  static cpp11::writable::strings strCol(const std::vector<StyleRow>& rows, F f) {
    cpp11::writable::strings out(rows.size());
    for (size_t i = 0; i < rows.size(); ++i) {
      const OptString& x = f(rows[i]);
      SET_STRING_ELT(out, i, x.na ? NA_STRING :
                       Rf_mkCharLenCE(x.value.c_str(), x.value.size(), CE_UTF8));
    }
    return out;
  }

  template <typename F>
  static cpp11::writable::integers intCol(const std::vector<StyleRow>& rows, F f) {
    cpp11::writable::integers out(rows.size());
    for (size_t i = 0; i < rows.size(); ++i) INTEGER(out)[i] = f(rows[i]);
    return out;
  }

  template <typename F>
  static cpp11::writable::logicals lglCol(const std::vector<StyleRow>& rows, F f) {
    cpp11::writable::logicals out(rows.size());
    for (size_t i = 0; i < rows.size(); ++i) LOGICAL(out)[i] = f(rows[i]);
    return out;
  }

public:
  void push_back(const StyleRow& row) { rows_.push_back(row); }
  size_t size() const { return rows_.size(); }
  bool empty() const { return rows_.empty(); }

  cpp11::writable::list toList() const {
    using namespace cpp11::literals;
    const std::vector<StyleRow>& r = rows_;
    typedef const StyleRow& R;

    cpp11::writable::doubles font_size(r.size());
    for (size_t i = 0; i < r.size(); ++i) REAL(font_size)[i] = r[i].font.size;

    return cpp11::writable::list({
      "num_format_id"_nm = intCol(r, [](R x) { return x.num_format_id; }),
      "num_format"_nm = strCol(r, [](R x) -> const OptString& { return x.num_format; }),
      "font_name"_nm = strCol(r, [](R x) -> const OptString& { return x.font.name; }),
      "font_size"_nm = font_size,
      "font_bold"_nm = lglCol(r, [](R x) { return x.font.bold; }),
      "font_italic"_nm = lglCol(r, [](R x) { return x.font.italic; }),
      "font_underline"_nm = strCol(r, [](R x) -> const OptString& { return x.font.underline; }),
      "font_strike"_nm = lglCol(r, [](R x) { return x.font.strike; }),
      "font_vertalign"_nm = strCol(r, [](R x) -> const OptString& { return x.font.vertalign; }),
      "font_color"_nm = strCol(r, [](R x) -> const OptString& { return x.font.color.rgb; }),
      "fill_pattern"_nm = strCol(r, [](R x) -> const OptString& { return x.fill.pattern; }),
      "fill_fg_color"_nm = strCol(r, [](R x) -> const OptString& { return x.fill.fg.rgb; }),
      "fill_bg_color"_nm = strCol(r, [](R x) -> const OptString& { return x.fill.bg.rgb; }),
      "border_left_style"_nm = strCol(r, [](R x) -> const OptString& { return x.border.left.style; }),
      "border_left_color"_nm = strCol(r, [](R x) -> const OptString& { return x.border.left.color.rgb; }),
      "border_right_style"_nm = strCol(r, [](R x) -> const OptString& { return x.border.right.style; }),
      "border_right_color"_nm = strCol(r, [](R x) -> const OptString& { return x.border.right.color.rgb; }),
      "border_top_style"_nm = strCol(r, [](R x) -> const OptString& { return x.border.top.style; }),
      "border_top_color"_nm = strCol(r, [](R x) -> const OptString& { return x.border.top.color.rgb; }),
      "border_bottom_style"_nm = strCol(r, [](R x) -> const OptString& { return x.border.bottom.style; }),
      "border_bottom_color"_nm = strCol(r, [](R x) -> const OptString& { return x.border.bottom.color.rgb; }),
      "h_align"_nm = strCol(r, [](R x) -> const OptString& { return x.h_align; }),
      "v_align"_nm = strCol(r, [](R x) -> const OptString& { return x.v_align; }),
      "wrap"_nm = lglCol(r, [](R x) { return x.wrap; }),
      "indent"_nm = intCol(r, [](R x) { return x.indent; }),
      "rotation"_nm = intCol(r, [](R x) { return x.rotation; }),
      "shrink"_nm = lglCol(r, [](R x) { return x.shrink; }),
      "locked"_nm = lglCol(r, [](R x) { return x.locked; }),
      "hidden"_nm = lglCol(r, [](R x) { return x.hidden; }),
      "font_color_ref"_nm = strCol(r, [](R x) -> const OptString& { return x.font.color.ref; }),
      "fill_fg_color_ref"_nm = strCol(r, [](R x) -> const OptString& { return x.fill.fg.ref; }),
      "fill_bg_color_ref"_nm = strCol(r, [](R x) -> const OptString& { return x.fill.bg.ref; }),
      "border_left_color_ref"_nm = strCol(r, [](R x) -> const OptString& { return x.border.left.color.ref; }),
      "border_right_color_ref"_nm = strCol(r, [](R x) -> const OptString& { return x.border.right.color.ref; }),
      "border_top_color_ref"_nm = strCol(r, [](R x) -> const OptString& { return x.border.top.color.ref; }),
      "border_bottom_color_ref"_nm = strCol(r, [](R x) -> const OptString& { return x.border.bottom.color.ref; })
    });
  }
};

// Built-in number formats ---------------------------------------------------
// ECMA-376 Part 1, 18.8.30 numFmt. Ids 5-8, 23-36 and 41-44 (plus 50-81)
// are locale dependent and not listed; they give NA.
inline OptString builtinNumFormat(int id) {
  switch (id) {
  case 0: return "General";
  case 1: return "0";
  case 2: return "0.00";
  case 3: return "#,##0";
  case 4: return "#,##0.00";
  case 9: return "0%";
  case 10: return "0.00%";
  case 11: return "0.00E+00";
  case 12: return "# ?/?";
  case 13: return "# ?\?/??";
  case 14: return "mm-dd-yy";
  case 15: return "d-mmm-yy";
  case 16: return "d-mmm";
  case 17: return "mmm-yy";
  case 18: return "h:mm AM/PM";
  case 19: return "h:mm:ss AM/PM";
  case 20: return "h:mm";
  case 21: return "h:mm:ss";
  case 22: return "m/d/yy h:mm";
  case 37: return "#,##0 ;(#,##0)";
  case 38: return "#,##0 ;[Red](#,##0)";
  case 39: return "#,##0.00;(#,##0.00)";
  case 40: return "#,##0.00;[Red](#,##0.00)";
  case 45: return "mm:ss";
  case 46: return "[h]:mm:ss";
  case 47: return "mmss.0";
  case 48: return "##0.0E+0";
  case 49: return "@";
  default: return OptString();
  }
}

// Colours ---------------------------------------------------------------------

// The default indexed colour palette (indices 0-63), shared by xls and xlsx.
// 64 is the system foreground and 65 the system background colour.
inline const std::vector<std::string>& defaultIndexedColors() {
  static const std::vector<std::string> pal = {
    "000000", "FFFFFF", "FF0000", "00FF00", "0000FF", "FFFF00", "FF00FF", "00FFFF",
    "000000", "FFFFFF", "FF0000", "00FF00", "0000FF", "FFFF00", "FF00FF", "00FFFF",
    "800000", "008000", "000080", "808000", "800080", "008080", "C0C0C0", "808080",
    "9999FF", "993366", "FFFFCC", "CCFFFF", "660066", "FF8080", "0066CC", "CCCCFF",
    "000080", "FF00FF", "FFFF00", "00FFFF", "800080", "800000", "008080", "0000FF",
    "00CCFF", "CCFFFF", "CCFFCC", "FFFF99", "99CCFF", "FF99CC", "CC99FF", "FFCC99",
    "3366FF", "33CCCC", "99CC00", "FFCC00", "FF9900", "FF6600", "666699", "969696",
    "003366", "339966", "003300", "333300", "993300", "993366", "333399", "333333"
  };
  return pal;
}

inline std::string upperHex(std::string x) {
  for (size_t i = 0; i < x.size(); ++i) {
    if (x[i] >= 'a' && x[i] <= 'f') x[i] = x[i] - 'a' + 'A';
  }
  return x;
}

// "FFRRGGBB" (ARGB) or "RRGGBB" -> "#RRGGBB"; NA if malformed
inline OptString hexColor(const std::string& x) {
  std::string rgb;
  if (x.size() == 8) {
    rgb = x.substr(2);
  } else if (x.size() == 6) {
    rgb = x;
  } else {
    return OptString();
  }
  for (size_t i = 0; i < rgb.size(); ++i) {
    if (!isxdigit((unsigned char) rgb[i])) return OptString();
  }
  return OptString("#" + upperHex(rgb));
}

// Palette lookup: index into `pal` (6-digit hex), 64/65 = system colours
inline OptString indexedColor(int i, const std::vector<std::string>& pal) {
  if (i >= 0 && i < (int) pal.size()) return hexColor(pal[i]);
  if (i == 64) return OptString("#000000"); // system foreground
  if (i == 65) return OptString("#FFFFFF"); // system background
  return OptString();
}

// Apply an Excel tint (-1 to 1) to "#RRGGBB": shift the HLS luminance
// towards black (tint < 0) or white (tint > 0). ECMA-376 Part 1, 18.8.19.
inline OptString tintColor(const OptString& color, double tint) {
  if (color.na || tint == 0) return color;
  unsigned int r, g, b;
  if (std::sscanf(color.value.c_str(), "#%02x%02x%02x", &r, &g, &b) != 3) {
    return color;
  }
  double rd = r / 255.0, gd = g / 255.0, bd = b / 255.0;
  double mx = std::max(rd, std::max(gd, bd)), mn = std::min(rd, std::min(gd, bd));
  double h = 0, s = 0, l = (mx + mn) / 2;
  if (mx != mn) {
    double d = mx - mn;
    s = l > 0.5 ? d / (2 - mx - mn) : d / (mx + mn);
    if (mx == rd) h = (gd - bd) / d + (gd < bd ? 6 : 0);
    else if (mx == gd) h = (bd - rd) / d + 2;
    else h = (rd - gd) / d + 4;
    h /= 6;
  }
  l = tint < 0 ? l * (1 + tint) : l * (1 - tint) + tint;
  if (l < 0) l = 0;
  if (l > 1) l = 1;

  auto hue2rgb = [](double p, double q, double t) {
    if (t < 0) t += 1;
    if (t > 1) t -= 1;
    if (t < 1.0 / 6) return p + (q - p) * 6 * t;
    if (t < 1.0 / 2) return q;
    if (t < 2.0 / 3) return p + (q - p) * (2.0 / 3 - t) * 6;
    return p;
  };
  if (s == 0) {
    rd = gd = bd = l;
  } else {
    double q = l < 0.5 ? l * (1 + s) : l + s - l * s;
    double p = 2 * l - q;
    rd = hue2rgb(p, q, h + 1.0 / 3);
    gd = hue2rgb(p, q, h);
    bd = hue2rgb(p, q, h - 1.0 / 3);
  }
  char buf[8];
  std::snprintf(buf, sizeof(buf), "#%02X%02X%02X",
                (int) std::lround(rd * 255), (int) std::lround(gd * 255),
                (int) std::lround(bd * 255));
  return OptString(buf);
}
