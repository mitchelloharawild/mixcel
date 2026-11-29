// mixcel: sheet metadata (merges, hidden rows/columns, sizes) and comments
// for the area read, shared by the xls and xlsx readers.
//
// All positions are 0-based here and 1-based (sheet-absolute) in the lists
// returned to R, which turns them into data frames (finalise_metadata() in
// R/read_mixcel.R).
//
// Units are the same for both formats:
// * column widths in Excel character widths: xlsx <col width>, xls COLINFO
//   coldx / 256. Default widths follow ECMA-376 18.3.1.13 with a maximum
//   digit width of 7 pixels (Calibri 11 / Arial 10).
// * row heights in points: xlsx <row ht>, xls ROW miyRw / 20.

#pragma once

#include <cmath>
#include <string>
#include <vector>

#include "cpp11/doubles.hpp"
#include "cpp11/integers.hpp"
#include "cpp11/list.hpp"
#include "cpp11/logicals.hpp"
#include "cpp11/strings.hpp"

// The area read: rows first..last and columns first..last (0-based,
// inclusive), including the header rows. Empty if first > last.
struct SheetArea {
  int firstRow, lastRow, firstCol, lastCol;
  bool empty() const { return firstRow < 0 || firstCol < 0 ||
    lastRow < firstRow || lastCol < firstCol; }
  bool containsRow(int i) const { return !empty() && i >= firstRow && i <= lastRow; }
  bool containsCol(int j) const { return !empty() && j >= firstCol && j <= lastCol; }
  bool contains(int i, int j) const { return containsRow(i) && containsCol(j); }
  bool overlaps(int r1, int c1, int r2, int c2) const {
    return !empty() && r1 <= lastRow && r2 >= firstRow &&
      c1 <= lastCol && c2 >= firstCol;
  }
};

// The width (characters, padding included) of a column with no explicit
// width, from a base width in characters (xlsx baseColWidth, xls
// DEFCOLWIDTH), as Excel computes it: base * 7 + 5 pixels of padding,
// rounded up to a multiple of 8 pixels, and divided by the maximum digit
// width of 7 pixels, truncated to 1/256 (ECMA-376 18.3.1.81). The usual
// base of 8 gives 9.140625 (64 pixels, shown as 8.43 in Excel).
inline double defaultColWidth(double baseColWidth) {
  double px = std::ceil((baseColWidth * 7 + 5) / 8) * 8;
  return std::floor(px / 7 * 256) / 256;
}

struct SheetMeta {
  struct Merge { int r1, c1, r2, c2; };
  std::vector<Merge> merges;
  std::vector<int> hiddenRows, hiddenCols;
  // one entry per row/column of the area
  std::vector<int> widthCol, heightRow;
  std::vector<double> width, height;
  std::vector<int> widthCustom, heightCustom;

  void addMerge(int r1, int c1, int r2, int c2, const SheetArea& area) {
    if (area.overlaps(r1, c1, r2, c2)) {
      Merge m = {r1, c1, r2, c2};
      merges.push_back(m);
    }
  }
  void addCol(int j, double w, bool custom, bool hidden) {
    widthCol.push_back(j);
    width.push_back(w);
    widthCustom.push_back(custom);
    if (hidden) hiddenCols.push_back(j);
  }
  void addRow(int i, double h, bool custom, bool hidden) {
    heightRow.push_back(i);
    height.push_back(h);
    heightCustom.push_back(custom);
    if (hidden) hiddenRows.push_back(i);
  }

  static cpp11::writable::integers plusOne(const std::vector<int>& x) {
    cpp11::writable::integers out(x.size());
    for (size_t k = 0; k < x.size(); ++k) out[k] = x[k] + 1;
    return out;
  }
  static cpp11::writable::logicals asLogical(const std::vector<int>& x) {
    cpp11::writable::logicals out(x.size());
    for (size_t k = 0; k < x.size(); ++k) LOGICAL(out)[k] = x[k];
    return out;
  }

  cpp11::list toList() const {
    using namespace cpp11::literals;
    size_t n = merges.size();
    cpp11::writable::integers r1(n), c1(n), r2(n), c2(n);
    for (size_t k = 0; k < n; ++k) {
      r1[k] = merges[k].r1 + 1;
      c1[k] = merges[k].c1 + 1;
      r2[k] = merges[k].r2 + 1;
      c2[k] = merges[k].c2 + 1;
    }
    return cpp11::writable::list({
      "merges"_nm = cpp11::writable::list({
        "first_row"_nm = r1, "first_col"_nm = c1,
        "last_row"_nm = r2, "last_col"_nm = c2
      }),
      "hidden_rows"_nm = plusOne(hiddenRows),
      "hidden_cols"_nm = plusOne(hiddenCols),
      "col_widths"_nm = cpp11::writable::list({
        "col"_nm = plusOne(widthCol),
        "width"_nm = cpp11::writable::doubles(width.begin(), width.end()),
        "custom"_nm = asLogical(widthCustom)
      }),
      "row_heights"_nm = cpp11::writable::list({
        "row"_nm = plusOne(heightRow),
        "height"_nm = cpp11::writable::doubles(height.begin(), height.end()),
        "custom"_nm = asLogical(heightCustom)
      })
    });
  }
};

// Cell comments: one entry per comment (or threaded comment/reply)
struct SheetComments {
  std::vector<int> row, col, threaded;
  std::vector<std::string> author, text;
  std::vector<int> hasAuthor;

  void add(int i, int j, const std::string& a, bool has_a,
           const std::string& t, bool is_threaded) {
    row.push_back(i);
    col.push_back(j);
    author.push_back(a);
    hasAuthor.push_back(has_a);
    text.push_back(t);
    threaded.push_back(is_threaded);
  }

  cpp11::list toList() const {
    using namespace cpp11::literals;
    size_t n = row.size();
    cpp11::writable::strings a(n), t(n);
    for (size_t k = 0; k < n; ++k) {
      SET_STRING_ELT(a, k, hasAuthor[k] ?
        Rf_mkCharLenCE(author[k].c_str(), author[k].size(), CE_UTF8) : NA_STRING);
      SET_STRING_ELT(t, k, Rf_mkCharLenCE(text[k].c_str(), text[k].size(), CE_UTF8));
    }
    return cpp11::writable::list({
      "row"_nm = SheetMeta::plusOne(row),
      "col"_nm = SheetMeta::plusOne(col),
      "author"_nm = a,
      "text"_nm = t,
      "threaded"_nm = SheetMeta::asLogical(threaded)
    });
  }
};
