// Adapted from readxl (https://github.com/tidyverse/readxl), src/XlsxCellSet.h
// Copyright Posit, PBC. MIT licence; see LICENSE.note.

#pragma once

#include "cpp11/integers.hpp"
#include "cpp11/list.hpp"
#include "cpp11/protect.hpp"
#include "cpp11/sexp.hpp"
#include "cpp11/strings.hpp"

#include <map>
#include <set>
#include <string>
#include <vector>

#include "rapidxml/rapidxml.h"

#include "CellLimits.h"
#include "CellType.h"
#include "SheetMeta.h"
#include "Spinner.h"
#include "XlsxCell.h"
#include "XlsxString.h"
#include "XlsxWorkBook.h"

// Page and section numbers below refer to
// ECMA-376 (version, date, and download URL given in XlsxCell.h)
// 18.3.1.73  row         (Row)        [p1685]
// 18.3.1.4   c           (Cell)       [p1593]
// 18.3.1.96  v           (Cell Value) [p1707]
// 18.18.11   ST_CellType (Cell Type)  [p2451]

class XlsxCellSet {
  // xlsx specifics
  // http://rapidxml.sourceforge.net/manual.html
  // "In-situ parsing requires that source text lives at least as long as the
  // document object. If source text is destroyed, names and values of nodes in
  // DOM tree will become destroyed as well."
  //              sheetXml_ = the document object
  // preciousXmlSourceText_ = the source text
  // Note: preciousXmlSourceText_ is the memory that backs sheetXml_ and,
  // ultimately, cells_. Therefore it must belong to the class and cannot just
  // be local to the constructor.
  rapidxml::xml_document<> sheetXml_;
  std::string preciousXmlSourceText_;
  rapidxml::xml_node<>* sheetData_;
  // mixcel: the <worksheet> node, for metadata outside <sheetData>, and the
  // sheet's part name (for its relationships, e.g. comments)
  rapidxml::xml_node<>* rootNode_;
  std::string sheetPath_;

  // common to xls[x]
  std::string sheetName_;
  CellLimits nominal_, actual_;
  int ncol_, nrow_;

  // mixcel: style indices of blank cells inside actual_ (see blankStyle())
  struct ColStyle { int min, max, style; };   // 0-based, inclusive
  std::map<std::pair<int, int>, int> blankCellStyles_;
  std::map<int, int> rowStyles_;
  std::vector<ColStyle> colStyles_;

public:

  std::vector<XlsxCell> cells_;

  // mixcel: wb by reference (readxl copies it), as it now holds the style table
  XlsxCellSet(const XlsxWorkBook& wb, int sheet_i,
                cpp11::integers limits, bool shim, Spinner spinner_)
    :  nominal_(limits)
  {
    if (sheet_i >= wb.n_sheets()) {
      cpp11::stop("Can't retrieve sheet in position %d, only %d sheet(s) found.",
                  sheet_i + 1,  wb.n_sheets());
    }
    sheetName_ = wb.sheets()[sheet_i];
    std::string sheetPath = wb.sheetPath(sheet_i);
    sheetPath_ = sheetPath;
    spinner_.spin();
    preciousXmlSourceText_ = zip_buffer(wb.path(), sheetPath);
    spinner_.spin();
    sheetXml_.parse<rapidxml::parse_strip_xml_namespaces>(&preciousXmlSourceText_[0]);
    spinner_.spin();

    rapidxml::xml_node<>* rootNode;
    rootNode = sheetXml_.first_node("worksheet");
    rootNode_ = rootNode;
    if (!rootNode) {
      cpp11::stop("Sheet '%s' (position %d): Invalid sheet xml (no <worksheet>)",
                  sheetName_.c_str(), sheet_i + 1);
    }

    sheetData_ = rootNode->first_node("sheetData");
    if (!sheetData_) {
      cpp11::stop("Sheet '%s' (position %d): Invalid sheet xml (no <sheetData>)",
                  sheetName_.c_str(), sheet_i + 1);
    }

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

    // mixcel: styles of blank cells inside the (now final) area
    loadBlankStyles(rootNode);

    nrow_ = (actual_.minRow() < 0) ? 0 : actual_.maxRow() - actual_.minRow() + 1;
    ncol_ = (actual_.minCol() < 0) ? 0 : actual_.maxCol() - actual_.minCol() + 1;
  }

  int ncol() const { return ncol_; }
  int nrow() const { return nrow_; }
  std::string sheetName() const { return sheetName_; }
  int startCol() const { return actual_.minCol(); }
  int lastRow() const { return actual_.maxRow(); }

  // mixcel: 0-based style (cellXfs) index of a cell with no value at (i, j),
  // 0-based and inside the area read, or -1 if it has none. In order: a
  // style-only <c> node, the row's style (<row s customFormat="1">), the
  // column's style (<col style>). See _dev/readxl.md section 2.1.
  int blankStyle(int i, int j) const {
    std::map<std::pair<int, int>, int>::const_iterator c =
      blankCellStyles_.find(std::make_pair(i, j));
    if (c != blankCellStyles_.end()) return c->second;
    std::map<int, int>::const_iterator r = rowStyles_.find(i);
    if (r != rowStyles_.end()) return r->second;
    for (size_t k = 0; k < colStyles_.size(); ++k) {
      if (j >= colStyles_[k].min && j <= colStyles_[k].max) {
        return colStyles_[k].style;
      }
    }
    return -1;
  }

  // mixcel: merges, hidden rows/columns, widths and heights for the area
  // (see SheetMeta.h for units)
  SheetMeta meta(const SheetArea& area) const {
    SheetMeta out;
    if (area.empty()) return out;

    // 18.3.1.81 sheetFormatPr
    double baseColWidth = 8, defColWidth = -1, defRowHeight = 15;
    bool zeroHeight = false;
    rapidxml::xml_node<>* fmt = rootNode_->first_node("sheetFormatPr");
    if (fmt != NULL) {
      rapidxml::xml_attribute<>* a;
      if ((a = fmt->first_attribute("baseColWidth"))) baseColWidth = atof(a->value());
      if ((a = fmt->first_attribute("defaultColWidth"))) defColWidth = atof(a->value());
      if ((a = fmt->first_attribute("defaultRowHeight"))) defRowHeight = atof(a->value());
      if ((a = fmt->first_attribute("zeroHeight"))) zeroHeight = xmlBool(a->value());
    }
    if (defColWidth < 0) defColWidth = defaultColWidth(baseColWidth);

    // 18.3.1.55 mergeCells
    for (rapidxml::xml_node<>* mcs = rootNode_->first_node("mergeCells"); mcs;
         mcs = mcs->next_sibling("mergeCells")) {
      for (rapidxml::xml_node<>* mc = mcs->first_node("mergeCell"); mc;
           mc = mc->next_sibling("mergeCell")) {
        rapidxml::xml_attribute<>* ref = mc->first_attribute("ref");
        if (ref == NULL) continue;
        std::string r = ref->value();
        size_t colon = r.find(':');
        std::pair<int, int> ul = parseRef(r.substr(0, colon).c_str());
        std::pair<int, int> lr = (colon == std::string::npos) ? ul :
          parseRef(r.substr(colon + 1).c_str());
        out.addMerge(ul.first, ul.second, lr.first, lr.second, area);
      }
    }

    // 18.3.1.13 col: 1-based min/max
    struct ColInfo { int min, max; double width; bool custom, hidden; };
    std::vector<ColInfo> cols;
    for (rapidxml::xml_node<>* cs = rootNode_->first_node("cols"); cs;
         cs = cs->next_sibling("cols")) {
      for (rapidxml::xml_node<>* col = cs->first_node("col"); col;
           col = col->next_sibling("col")) {
        rapidxml::xml_attribute<>* min = col->first_attribute("min");
        rapidxml::xml_attribute<>* max = col->first_attribute("max");
        if (min == NULL || max == NULL) continue;
        rapidxml::xml_attribute<>* w = col->first_attribute("width");
        rapidxml::xml_attribute<>* cw = col->first_attribute("customWidth");
        rapidxml::xml_attribute<>* h = col->first_attribute("hidden");
        ColInfo ci = {atoi(min->value()) - 1, atoi(max->value()) - 1,
                      w ? atof(w->value()) : defColWidth,
                      cw ? xmlBool(cw->value()) : false,
                      h ? xmlBool(h->value()) : false};
        cols.push_back(ci);
      }
    }
    for (int j = area.firstCol; j <= area.lastCol; ++j) {
      bool found = false;
      for (size_t k = 0; k < cols.size(); ++k) {
        if (j >= cols[k].min && j <= cols[k].max) {
          out.addCol(j, cols[k].width, cols[k].custom, cols[k].hidden);
          found = true;
          break;
        }
      }
      if (!found) out.addCol(j, defColWidth, false, false);
    }

    // 18.3.1.73 row
    struct RowInfo { double height; bool custom, hidden; };
    std::map<int, RowInfo> rows;
    int i = 0;
    for (rapidxml::xml_node<>* row = sheetData_->first_node("row");
         row; row = row->next_sibling("row")) {
      rapidxml::xml_attribute<>* ref = row->first_attribute("r");
      if (ref) i = std::atoi(ref->value()) - 1;
      if (i > area.lastRow) break;
      if (i >= area.firstRow) {
        rapidxml::xml_attribute<>* ht = row->first_attribute("ht");
        rapidxml::xml_attribute<>* ch = row->first_attribute("customHeight");
        rapidxml::xml_attribute<>* h = row->first_attribute("hidden");
        RowInfo ri = {ht ? atof(ht->value()) : defRowHeight,
                      ch ? xmlBool(ch->value()) : false,
                      h ? xmlBool(h->value()) : false};
        rows[i] = ri;
      }
      i++;
    }
    for (int r = area.firstRow; r <= area.lastRow; ++r) {
      std::map<int, RowInfo>::const_iterator it = rows.find(r);
      if (it != rows.end()) {
        out.addRow(r, it->second.height, it->second.custom, it->second.hidden);
      } else {
        out.addRow(r, defRowHeight, false, zeroHeight);
      }
    }
    return out;
  }

  // mixcel: comments on cells inside the area, from the parts the sheet's
  // relationships point to:
  // * legacy comments (`comments`, 18.7.3): <comment ref authorId><text>,
  //   whose text is a CT_Rst (a <t>, or rich-text <r><t> runs, which are
  //   concatenated without their formatting);
  // * threaded comments (`threadedComment`, MS-XLSX 2.3.38), with author
  //   names from the workbook's persons part. Each comment and reply is its
  //   own entry, in file order (a thread's root comes first). Excel also
  //   writes a legacy placeholder ("[Threaded comment] ...", author
  //   "tc={id}") for each thread, which is dropped for cells that have a
  //   threaded comment.
  SheetComments comments(const SheetArea& area, const XlsxWorkBook& wb) const {
    SheetComments out;
    if (area.empty()) return out;

    std::string dir = dirName(sheetPath_);
    std::string relsPath = removeLeadingSlashes(
      dir + "/_rels/" + baseName(sheetPath_) + ".rels");
    if (!zip_has_file(wb.path(), relsPath)) return out;

    std::string legacyPath, threadedPath;
    std::string relsXml = zip_buffer(wb.path(), relsPath);
    rapidxml::xml_document<> rels;
    rels.parse<rapidxml::parse_strip_xml_namespaces>(&relsXml[0]);
    rapidxml::xml_node<>* relationships = rels.first_node("Relationships");
    if (relationships == NULL) return out;
    for (rapidxml::xml_node<>* r = relationships->first_node("Relationship");
         r; r = r->next_sibling("Relationship")) {
      rapidxml::xml_attribute<>* type = r->first_attribute("Type");
      rapidxml::xml_attribute<>* target = r->first_attribute("Target");
      rapidxml::xml_attribute<>* mode = r->first_attribute("TargetMode");
      if (type == NULL || target == NULL) continue;
      if (mode != NULL && strcmp(mode->value(), "External") == 0) continue;
      std::string t = baseName(type->value());
      std::string p = resolvePartPath(dir, target->value());
      if (t == "comments" && legacyPath.empty()) legacyPath = p;
      if (t == "threadedComment" && threadedPath.empty()) threadedPath = p;
    }

    // threaded comments first, to know which cells have them
    std::set<std::pair<int, int> > threadedCells;
    SheetComments threaded;
    if (!threadedPath.empty() && zip_has_file(wb.path(), threadedPath)) {
      std::map<std::string, std::string> persons = readPersons(wb);
      std::string xml = zip_buffer(wb.path(), threadedPath);
      rapidxml::xml_document<> doc;
      doc.parse<rapidxml::parse_strip_xml_namespaces>(&xml[0]);
      rapidxml::xml_node<>* root = doc.first_node("ThreadedComments");
      for (rapidxml::xml_node<>* c = root ? root->first_node("threadedComment") : NULL;
           c; c = c->next_sibling("threadedComment")) {
        rapidxml::xml_attribute<>* ref = c->first_attribute("ref");
        if (ref == NULL) continue;
        std::pair<int, int> loc = parseRef(ref->value());
        if (!area.contains(loc.first, loc.second)) continue;
        threadedCells.insert(loc);
        rapidxml::xml_attribute<>* pid = c->first_attribute("personId");
        std::map<std::string, std::string>::const_iterator who =
          pid ? persons.find(pid->value()) : persons.end();
        rapidxml::xml_node<>* text = c->first_node("text");
        threaded.add(loc.first, loc.second,
                     who != persons.end() ? who->second : "",
                     who != persons.end(),
                     text ? text->value() : "", true);
      }
    }

    if (!legacyPath.empty() && zip_has_file(wb.path(), legacyPath)) {
      std::string xml = zip_buffer(wb.path(), legacyPath);
      rapidxml::xml_document<> doc;
      doc.parse<rapidxml::parse_strip_xml_namespaces>(&xml[0]);
      rapidxml::xml_node<>* root = doc.first_node("comments");
      std::vector<std::string> authors;
      rapidxml::xml_node<>* as = root ? root->first_node("authors") : NULL;
      for (rapidxml::xml_node<>* a = as ? as->first_node("author") : NULL;
           a; a = a->next_sibling("author")) {
        authors.push_back(a->value());
      }
      rapidxml::xml_node<>* list = root ? root->first_node("commentList") : NULL;
      for (rapidxml::xml_node<>* c = list ? list->first_node("comment") : NULL;
           c; c = c->next_sibling("comment")) {
        rapidxml::xml_attribute<>* ref = c->first_attribute("ref");
        if (ref == NULL) continue;
        std::pair<int, int> loc = parseRef(ref->value());
        if (!area.contains(loc.first, loc.second)) continue;
        if (threadedCells.count(loc)) continue;
        rapidxml::xml_attribute<>* aid = c->first_attribute("authorId");
        int k = aid ? atoi(aid->value()) : -1;
        bool hasAuthor = k >= 0 && k < (int) authors.size();
        std::string text;
        rapidxml::xml_node<>* t = c->first_node("text");
        if (t != NULL) parseString(t, &text);
        out.add(loc.first, loc.second, hasAuthor ? authors[k] : "", hasAuthor,
                text, false);
      }
    }

    for (size_t k = 0; k < threaded.row.size(); ++k) {
      out.add(threaded.row[k], threaded.col[k], threaded.author[k],
              threaded.hasAuthor[k], threaded.text[k], true);
    }
    return out;
  }

private:

  // mixcel: person id -> displayName, from the workbook's persons part
  static std::map<std::string, std::string> readPersons(const XlsxWorkBook& wb) {
    std::map<std::string, std::string> out;
    std::string path = wb.part("person");
    if (path.empty() || !zip_has_file(wb.path(), path)) return out;
    std::string xml = zip_buffer(wb.path(), path);
    rapidxml::xml_document<> doc;
    doc.parse<rapidxml::parse_strip_xml_namespaces>(&xml[0]);
    rapidxml::xml_node<>* root = doc.first_node("personList");
    for (rapidxml::xml_node<>* p = root ? root->first_node("person") : NULL;
         p; p = p->next_sibling("person")) {
      rapidxml::xml_attribute<>* id = p->first_attribute("id");
      rapidxml::xml_attribute<>* name = p->first_attribute("displayName");
      if (id != NULL && name != NULL) out[id->value()] = name->value();
    }
    return out;
  }

  void loadCells(const bool shim, Spinner spinner_) {
    // by convention, min_row = -2 means 'read no data'
    if (nominal_.minRow() < -1) {
      return;
    }

    rapidxml::xml_node<>* row = sheetData_->first_node("row");
    if (!row) {
      return;
    }

    // count is for spinner and checking for interrupt
    int count = 0;

    int i = 0;
    bool nominal_needs_checking = !shim && nominal_.maxRow() >= 0;
    for (; row; row = row->next_sibling("row")) {
      // if row declares its number, take this opportunity to update i
      // when it exists, this row number is 1-indexed, but i is 0-indexed
      rapidxml::xml_attribute<>* ref = row->first_attribute("r");
      if (ref) {
        i = std::atoi(ref->value()) - 1;
      }
      int j = 0;

      for (rapidxml::xml_node<>* cell = row->first_node("c");
           cell; cell = cell->next_sibling("c")) {
        count++;
        if (count % PROGRESS_TICK == 0) {
          spinner_.spin();
          cpp11::check_user_interrupt();
        }

        // if cell declares its location, take this opportunity to update i and j
        ref = cell->first_attribute("r");
        if (ref) {
          std::pair<int, int> location = parseRef(ref->value());
          i = location.first;
          j = location.second;
        }

        rapidxml::xml_node<>* first_child = cell->first_node(0);
        // only consider cells that have >= 1 child nodes
        // we require cell to have content, not just, e.g., a format
        if (first_child) {
          // We have a cell!

          // (i, j) is our best guess at location, but if cell declares
          // it's own location, we store that instead
          XlsxCell xcell(cell, i, j);

          if (nominal_needs_checking) {
            if (i > nominal_.minRow()) { // implicit skip happened
              nominal_.update(
                i, i + nominal_.maxRow() - nominal_.minRow(),
                nominal_.minCol(), nominal_.maxCol()
              );
            }
            nominal_needs_checking = false;
          }

          if (nominal_.contains(i, j)) {
            cells_.push_back(xcell);
            actual_.update(i, j);
          }

        }
        j++;
      }
      i++;
    }
  }

  // mixcel: a second pass over <sheetData>, once the extent is known, so
  // that formatted blanks never change it (and only those inside it are
  // kept). Row/column bookkeeping mirrors loadCells().
  void loadBlankStyles(rapidxml::xml_node<>* rootNode) {
    if (actual_.minRow() < 0 || actual_.minCol() < 0) {
      return;
    }
    int minRow = actual_.minRow(), maxRow = actual_.maxRow();
    int minCol = actual_.minCol(), maxCol = actual_.maxCol();

    // 18.3.1.13 col (Column Width & Formatting): 1-based min/max
    rapidxml::xml_node<>* cols = rootNode->first_node("cols");
    for (; cols; cols = cols->next_sibling("cols")) {
      for (rapidxml::xml_node<>* col = cols->first_node("col"); col;
           col = col->next_sibling("col")) {
        rapidxml::xml_attribute<>* style = col->first_attribute("style");
        rapidxml::xml_attribute<>* min = col->first_attribute("min");
        rapidxml::xml_attribute<>* max = col->first_attribute("max");
        if (style == NULL || min == NULL || max == NULL) continue;
        ColStyle cs = {atoi(min->value()) - 1, atoi(max->value()) - 1,
                       atoi(style->value())};
        if (cs.max < minCol || cs.min > maxCol) continue;
        colStyles_.push_back(cs);
      }
    }

    int i = 0;
    for (rapidxml::xml_node<>* row = sheetData_->first_node("row");
         row; row = row->next_sibling("row")) {
      rapidxml::xml_attribute<>* ref = row->first_attribute("r");
      if (ref) {
        i = std::atoi(ref->value()) - 1;
      }
      if (i > maxRow) break;
      bool inRows = i >= minRow;

      if (inRows) {
        rapidxml::xml_attribute<>* s = row->first_attribute("s");
        rapidxml::xml_attribute<>* custom = row->first_attribute("customFormat");
        if (s != NULL && custom != NULL && atoi(custom->value()) != 0) {
          rowStyles_[i] = atoi(s->value());
        }
      }

      int j = 0;
      for (rapidxml::xml_node<>* cell = row->first_node("c");
           cell; cell = cell->next_sibling("c")) {
        ref = cell->first_attribute("r");
        if (ref) {
          std::pair<int, int> location = parseRef(ref->value());
          i = location.first;
          j = location.second;
        }
        if (inRows && cell->first_node(0) == NULL &&
            j >= minCol && j <= maxCol && i >= minRow && i <= maxRow) {
          rapidxml::xml_attribute<>* s = cell->first_attribute("s");
          blankCellStyles_[std::make_pair(i, j)] = (s == NULL) ? 0 : atoi(s->value());
        }
        j++;
      }
      i++;
    }
  }

};
