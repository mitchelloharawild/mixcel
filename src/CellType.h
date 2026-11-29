// Adapted from readxl (https://github.com/tidyverse/readxl), src/ColSpec.h
// Copyright Posit, PBC. MIT licence; see LICENSE.note.
//
// mixcel keeps only the cell types and the date-format detection from
// readxl's ColSpec.h. Column typing (ColType, guessing and coercion) is not
// used: every cell keeps its own type.
//
// mixcel adds CELL_ERROR and a shared encoding of error values.

#pragma once

#include <set>
#include <string>
#include <vector>

#include <R_ext/Arith.h> // NA_INTEGER

enum CellType {
  CELL_UNKNOWN,
  CELL_BLANK,
  CELL_LOGICAL,
  CELL_DATE,
  CELL_NUMERIC,
  CELL_TEXT,
  CELL_ERROR    // mixcel: error cells (#N/A, #DIV/0!, ...) keep their code
};

inline std::string cellTypeDesc(CellType type) {
  switch(type) {
  case CELL_UNKNOWN:  return "unknown";
  case CELL_BLANK:    return "blank";
  case CELL_LOGICAL:  return "logical";
  case CELL_DATE:     return "date";
  case CELL_NUMERIC:  return "numeric";
  case CELL_TEXT:     return "text";
  case CELL_ERROR:    return "error";
  }
  return "???";
}

bool inline isDateTime(int id, const std::set<int> custom) {
  // Page and section numbers below refer to
  // ECMA-376 (version, date, and download URL given in XlsxCell.h)
  //
  // Example from L.2.7.4.4 p4698 for hypothetical cell D2
  // Cell D2 contains the text "Q1" and is defined in the cell table of sheet1
  // as:
  //
  // <c r="D2" s="7" t="s">
  //     <v>0</v>
  // </c>
  //
  // On this cell, the attribute value s="7" indicates that the 7th (zero-based)
  // <xf> definition of <cellXfs> holds the formatting information for the cell.
  // The 7th <xf> of <cellXfs> is defined as:
  //
  // <xf numFmtId="0" fontId="4" fillId="2" borderId="2" xfId="1" applyBorder="1"/>
  //
  // The number formatting information cannot be found in a <numFmt> definition
  // because it is a built-in format; instead, it is implicitly understood to be
  // the 0th built-in number format.
  //
  // This function stores knowledge about these built-in number formats.
  //
  // 18.8.30 numFmt (Number Format) p1786
  // Date times: 14-22, 27-36, 45-47, 50-58, 71-81 (inclusive)
  if ((id >= 14 && id <= 22) ||
      (id >= 27 && id <= 36) ||
      (id >= 45 && id <= 47) ||
      (id >= 50 && id <= 58) ||
      (id >= 71 && id <= 81))
    return true;

  // Built-in format that's not a date
  if (id < 164)
    return false;

  return custom.count(id) > 0;
}

// Adapted from @reviewher https://github.com/tidyverse/readxl/issues/388
// Similar code has long been used in https://github.com/nacnudus/tidyxl
// See also ECMA Part 1 page 1785 (actual page 1795) section 18.8.31 "numFmts
// (Number Formats)"
#define CASEI(c) case c: case (c | 0x20)
#define CMPLC(j,n) if(x[i+j] | (0x20 == n))
inline bool isDateFormat(std::string x) {
  char escaped = 0;
  char bracket = 0;
  for (size_t i = 0; i < x.size(); ++i) switch (x[i]) {
    CASEI('D'):
    // https://github.com/nacnudus/tidyxl/pull/75
    // CASEI('E'):
    CASEI('H'):
    CASEI('M'):
    CASEI('S'):
    CASEI('Y'):
      if(!escaped && !bracket) return true;
      break;
    case '"':
      escaped = 1 - escaped; break;
    case '\\':
    case '_':
      ++i;
      break;
    case '[': if(!escaped) bracket = 1; break;
    case ']': if(!escaped) bracket = 0; break;
    CASEI('G'):
      if(i + 6 < x.size())
      CMPLC(1,'e')
      CMPLC(2,'n')
      CMPLC(3,'e')
      CMPLC(4,'r')
      CMPLC(5,'a')
      CMPLC(6,'l')
        return false;
  }
  return false;
}
#undef CMPLC
#undef CASEI

// Error values ---------------------------------------------------------------
//
// mixcel encodes errors with the numbers returned by Excel's ERROR.TYPE()
// function, so xls and xlsx share one encoding:
//   1 #NULL!   2 #DIV/0!   3 #VALUE!   4 #REF!   5 #NAME?   6 #NUM!   7 #N/A
//   8 #GETTING_DATA   9 #SPILL!   10 #CONNECT!   11 #BLOCKED!   12 #UNKNOWN!
//   13 #FIELD!   14 #CALC!
// Unrecognised errors are NA_INTEGER.

static const char* const xlErrorStrings[] = {
  "#NULL!", "#DIV/0!", "#VALUE!", "#REF!", "#NAME?", "#NUM!", "#N/A",
  "#GETTING_DATA", "#SPILL!", "#CONNECT!", "#BLOCKED!", "#UNKNOWN!",
  "#FIELD!", "#CALC!"
};
static const int xlErrorCount = 14;

// error string as stored in xlsx (<c t="e"><v>#N/A</v></c>) --> code
inline int xlErrorCodeFromString(const std::string& x) {
  for (int i = 0; i < xlErrorCount; ++i) {
    if (x == xlErrorStrings[i]) return i + 1;
  }
  return NA_INTEGER;
}

// code --> error string ("" if unknown)
inline std::string xlErrorString(int code) {
  if (code == NA_INTEGER || code < 1 || code > xlErrorCount) return "";
  return xlErrorStrings[code - 1];
}

// xls BErr byte ([MS-XLS] 2.5.10 BErr) --> code
inline int xlErrorCodeFromXls(int berr) {
  switch(berr) {
  case 0x00: return 1;
  case 0x07: return 2;
  case 0x0F: return 3;
  case 0x17: return 4;
  case 0x1D: return 5;
  case 0x24: return 6;
  case 0x2A: return 7;
  case 0x2B: return 8;
  }
  return NA_INTEGER;
}
