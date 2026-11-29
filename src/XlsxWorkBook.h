// Adapted from readxl (https://github.com/tidyverse/readxl), src/XlsxWorkBook.h
// Copyright Posit, PBC. MIT licence; see LICENSE.note.

#pragma once

#include <map>

#include "cpp11/protect.hpp"
#include "cpp11/strings.hpp"

#include "rapidxml/rapidxml.h"

#include "CellType.h"
#include "Styles.h"
#include "utils.h"
#include "XlsxString.h"
#include "zip.h"

class XlsxWorkBook {

  // holds objects related to package parts, such as file paths, but also
  // worksheet position, name, and id
  class PackageRelations {
    // non-worksheet package parts
    std::map<std::string, std::string> part_;

    // worksheets
    int n_;
    cpp11::writable::strings names_;
    cpp11::writable::strings id_;
    std::map<std::string, std::string> target_;

    // populate workbook element of part_
    void parse_package_rels(const std::string& path) {
      std::string rels_xml_file = zip_buffer(path, "_rels/.rels");
      rapidxml::xml_document<> rels_xml;
      rels_xml.parse<rapidxml::parse_strip_xml_namespaces>(&rels_xml_file[0]);

      rapidxml::xml_node<>* relationships = rels_xml.first_node("Relationships");
      if (relationships == NULL) {
        cpp11::stop("Spreadsheet has no package-level relationships");
      }

      std::map<std::string, std::string> scratch;
      for (rapidxml::xml_node<>* relationship = relationships->first_node();
           relationship; relationship = relationship->next_sibling()) {

        rapidxml::xml_attribute<>* type = relationship->first_attribute("Type");
        rapidxml::xml_attribute<>* target = relationship->first_attribute("Target");

        if (type != NULL && target != NULL) {
          // keys are derived by abbreviating Type
          // in XML: http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument
          // key is just the last part: officeDocument
          scratch[baseName(type->value())] = target->value();
        }
      }

      // identify and store the workbook part = the main part
      // ECMA-376 Part 1 section 8.5 SpreadsheetML
      std::map<std::string, std::string>::iterator m = scratch.find("officeDocument");
      if (m == scratch.end()) {
        cpp11::stop("No workbook part found");
      }
      // store 'xl/workbook.xml', not '/xl/workbook.xml' (rare, but have seen)
      part_["officeDocument"] = removeLeadingSlashes(m->second);
    }

    // populates n_, names_, id_
    void parse_workbook(const std::string& path) {
      std::string workbookXml = zip_buffer(path, part_["officeDocument"]);

      rapidxml::xml_document<> workbook;
      workbook.parse<rapidxml::parse_strip_xml_namespaces>(&workbookXml[0]);

      rapidxml::xml_node<>* root = workbook.first_node("workbook");
      if (root == NULL) {
        return;
      }

      rapidxml::xml_node<>* sheets = root->first_node("sheets");
      if (sheets == NULL) {
        return;
      }

      int i = 0;
      for (rapidxml::xml_node<>* sheet = sheets->first_node();
           sheet; sheet = sheet->next_sibling()) {
        if (i >= n_) {
          n_ *= 2;
          names_ = Rf_lengthgets(names_, n_);
          id_ = Rf_lengthgets(id_, n_);
        }
        rapidxml::xml_attribute<>* name = sheet->first_attribute("name");
        names_[i] = (name != NULL) ? Rf_mkCharCE(name->value(), CE_UTF8) : NA_STRING;

        rapidxml::xml_attribute<>* id = sheet->first_attribute("id");
        id_[i] = (id != NULL) ? Rf_mkCharCE(id->value(), CE_UTF8) : NA_STRING;

        i++;
      }

      if (i != n_) {
        names_ = Rf_lengthgets(names_, i);
        id_ = Rf_lengthgets(id_, i);
        n_ = i;
      }
    }

    // populates target_
    void parse_workbook_rels(const std::string& path) {
      const std::string workbook_path = part_["officeDocument"];
      const std::string workbook_dir = dirName(workbook_path);
      std::string rels_xml_path =
        workbook_dir + "/_rels/" + baseName(workbook_path) + ".rels";
      rels_xml_path = removeLeadingSlashes(rels_xml_path);
      std::string rels_xml_file = zip_buffer(path, rels_xml_path);

      rapidxml::xml_document<> rels_xml;
      rels_xml.parse<rapidxml::parse_strip_xml_namespaces>(&rels_xml_file[0]);

      rapidxml::xml_node<>* relationships = rels_xml.first_node("Relationships");
      if (relationships == NULL) {
        return;
      }

      for (rapidxml::xml_node<>* relationship = relationships->first_node();
           relationship; relationship = relationship->next_sibling()) {

        rapidxml::xml_attribute<>* id = relationship->first_attribute("Id");
        rapidxml::xml_attribute<>* type = relationship->first_attribute("Type");
        rapidxml::xml_attribute<>* target = relationship->first_attribute("Target");

        if (id != NULL && type != NULL && target != NULL) {
          // store 'xl/blah' instead of '/xl/blah' (rare, but we've seen)
          std::string target_value = removeLeadingSlashes(target->value());
          // abbreviate Type
          // in XML: http://schemas.openxmlformats.org/officeDocument/2006/relationships/sharedStrings
          // whereas we only want: sharedStrings
          std::string type_value = baseName(type->value());

          // prepend workbook_dir iff needed; yes, we've seen both forms
          // xl/blah --> xl/blah
          //    blah --> xl/blah
          if (target_value.substr(0, workbook_dir.size()) != workbook_dir) {
            target_value = workbook_dir + "/" + target_value;
          }

          if (type_value.compare("worksheet") == 0) { // worksheet
            target_[id->value()] = target_value;
          } else { // not a worksheet, e.g. styles or sharedStrings
            part_[type_value] = target_value;
          }
        }
      }
    }

  public:
    PackageRelations(const std::string& path) :
    n_(100),
    names_(n_),
    id_(n_)
    {
      parse_package_rels(path);
      parse_workbook(path);
      parse_workbook_rels(path);
    }

    cpp11::strings names() const {
      return names_;
    }

    int n_sheets() const {
      return n_;
    }

    std::string target(int sheet_i) const {
      std::string id = cpp11::r_string(id_[sheet_i]);
      std::map<std::string, std::string>::const_iterator it = target_.find(id);
      if (it == target_.end()) {
        cpp11::stop("`%s` not found", id.c_str());
      }
      return it->second;
    }

    std::string part(std::string type) const {
      std::map<std::string, std::string>::const_iterator it = part_.find(type);
      if (it == part_.end()) {
        // e.g., sharedStrings may not be present
        // downstream functions should handle non-existent path
        return "";
      }
      return it->second;
    }
  }; // end of class PackageRelations

  // common to Xls[x]WorkBook
  std::string path_;
  bool is1904_;
  std::set<int> dateFormats_;

  // specific to XlsxWorkBook
  PackageRelations rel_;
  std::vector<std::string> stringTable_;
  StyleTable styleTable_;

public:

  XlsxWorkBook(const std::string& path):
  path_(path),
  rel_(path)
  {
    is1904_ = uses1904();
    cacheStringTable();
    cacheStyles();
  }

  const std::string& path() const{
    return path_;
  }

  int n_sheets() const {
    return rel_.n_sheets();
  }

  cpp11::strings sheets() const {
    return rel_.names();
  }

  bool is1904() const {
    return is1904_;
  }

  const std::set<int>& dateFormats() const {
    return dateFormats_;
  }

  std::string sheetPath(int sheet_i) const {
    return rel_.target(sheet_i);
  }

  const std::vector<std::string>& stringTable() const {
    return stringTable_;
  }

  // mixcel: path of a workbook-level part by relationship type (the last
  // part of its Type, e.g. "person"), or "" if there is none
  std::string part(const std::string& type) const {
    return rel_.part(type);
  }

  // mixcel: one row per <cellXfs>/<xf>; row k is style index k (0-based)
  const StyleTable& styleTable() const {
    return styleTable_;
  }

private:

  void cacheStringTable() {
    if (!zip_has_file(path_, rel_.part("sharedStrings"))) {
      return;
    }

    std::string sharedStringsXml = zip_buffer(path_, rel_.part("sharedStrings"));
    rapidxml::xml_document<> sharedStrings;
    sharedStrings.parse<rapidxml::parse_strip_xml_namespaces>(&sharedStringsXml[0]);

    rapidxml::xml_node<>* sst = sharedStrings.first_node("sst");
    if (sst == NULL) {
      return;
    }

    rapidxml::xml_attribute<>* count = sst->first_attribute("count");
    if (count != NULL) {
      int n = atoi(count->value());
      stringTable_.reserve(n);
    }

    // 18.4.8 si (String Item) [p1725]
    for (rapidxml::xml_node<>* string = sst->first_node();
         string; string = string->next_sibling()) {
      std::string out;
      if (parseString(string, &out)) {
        stringTable_.push_back(out);
      }
    }
  }

  // Parse styles.xml once: the set of date-format XFs (as readxl does) and
  // the style table (one row per <cellXfs>/<xf>; see Styles.h and
  // _dev/readxl.md section 3).
  void cacheStyles() {
    if (!zip_has_file(path_, rel_.part("styles"))) {
      return;
    }

    std::string stylesXml = zip_buffer(path_, rel_.part("styles"));
    rapidxml::xml_document<> styles;
    styles.parse<rapidxml::parse_strip_xml_namespaces>(&stylesXml[0]);

    rapidxml::xml_node<>* styleSheet = styles.first_node("styleSheet");
    if (styleSheet == NULL) {
      return;
    }

    // Custom number formats, and which of them are dates
    // 18.8.31 numFmts (Number Formats) p1793 5th ed
    // <numFmts count="1">
    //   <numFmt numFmtId="166" formatCode="&quot;$&quot;#,##0.00"/>
    // </numFmts>
    std::set<int> customDateFormats;
    std::map<int, std::string> numFmts;
    rapidxml::xml_node<>* numFmtsNode = styleSheet->first_node("numFmts");
    if (numFmtsNode != NULL) {
      for (rapidxml::xml_node<>* numFmt = numFmtsNode->first_node("numFmt");
           numFmt; numFmt = numFmt->next_sibling("numFmt")) {
        rapidxml::xml_attribute<>* codeAttr = numFmt->first_attribute("formatCode");
        rapidxml::xml_attribute<>* idAttr = numFmt->first_attribute("numFmtId");
        if (codeAttr == NULL || idAttr == NULL) continue;
        std::string code(codeAttr->value());
        int id = atoi(idAttr->value());
        numFmts[id] = code;
        if (isDateFormat(code)) {
          customDateFormats.insert(id);
        }
      }
    }

    // Colour palette: a custom <colors><indexedColors> replaces the default
    std::vector<std::string> palette = defaultIndexedColors();
    rapidxml::xml_node<>* colors = styleSheet->first_node("colors");
    if (colors != NULL) {
      rapidxml::xml_node<>* indexed = colors->first_node("indexedColors");
      if (indexed != NULL) {
        std::vector<std::string> custom;
        for (rapidxml::xml_node<>* rgb = indexed->first_node("rgbColor");
             rgb; rgb = rgb->next_sibling("rgbColor")) {
          rapidxml::xml_attribute<>* a = rgb->first_attribute("rgb");
          custom.push_back(a == NULL ? "" : a->value());
        }
        if (!custom.empty()) palette = custom;
      }
    }
    std::vector<OptString> theme = themeColors();

    // fonts, fills, borders
    std::vector<StyleFont> fonts;
    rapidxml::xml_node<>* fontsNode = styleSheet->first_node("fonts");
    if (fontsNode != NULL) {
      for (rapidxml::xml_node<>* f = fontsNode->first_node("font"); f;
           f = f->next_sibling("font")) {
        StyleFont font;
        rapidxml::xml_node<>* n;
        if ((n = f->first_node("name")) && n->first_attribute("val")) {
          font.name = OptString(n->first_attribute("val")->value());
        }
        if ((n = f->first_node("sz")) && n->first_attribute("val")) {
          font.size = R_strtod(n->first_attribute("val")->value(), NULL);
        }
        font.bold = boolElement(f->first_node("b"));
        font.italic = boolElement(f->first_node("i"));
        font.strike = boolElement(f->first_node("strike"));
        if ((n = f->first_node("u"))) {
          rapidxml::xml_attribute<>* v = n->first_attribute("val");
          font.underline = OptString(v == NULL ? "single" : v->value());
        }
        if ((n = f->first_node("vertAlign")) && n->first_attribute("val")) {
          font.vertalign = OptString(n->first_attribute("val")->value());
        }
        font.color = resolveColor(f->first_node("color"), palette, theme);
        fonts.push_back(font);
      }
    }

    std::vector<StyleFill> fills;
    rapidxml::xml_node<>* fillsNode = styleSheet->first_node("fills");
    if (fillsNode != NULL) {
      for (rapidxml::xml_node<>* f = fillsNode->first_node("fill"); f;
           f = f->next_sibling("fill")) {
        StyleFill fill;
        rapidxml::xml_node<>* pf = f->first_node("patternFill");
        if (pf != NULL) {
          rapidxml::xml_attribute<>* type = pf->first_attribute("patternType");
          if (type != NULL) fill.pattern = OptString(type->value());
          fill.fg = resolveColor(pf->first_node("fgColor"), palette, theme);
          fill.bg = resolveColor(pf->first_node("bgColor"), palette, theme);
        } else if (f->first_node("gradientFill") != NULL) {
          fill.pattern = OptString("gradient");
        }
        fills.push_back(fill);
      }
    }

    std::vector<StyleBorder> borders;
    rapidxml::xml_node<>* bordersNode = styleSheet->first_node("borders");
    if (bordersNode != NULL) {
      for (rapidxml::xml_node<>* b = bordersNode->first_node("border"); b;
           b = b->next_sibling("border")) {
        StyleBorder border;
        border.left = borderSide(b, "left", "start", palette, theme);
        border.right = borderSide(b, "right", "end", palette, theme);
        border.top = borderSide(b, "top", NULL, palette, theme);
        border.bottom = borderSide(b, "bottom", NULL, palette, theme);
        borders.push_back(border);
      }
    }

    // Cell style XFs: the parents of cell XFs (via xfId). Used only to fill
    // in ids that a cell XF leaves out.
    std::vector<XfIds> styleXfs;
    rapidxml::xml_node<>* cellStyleXfs = styleSheet->first_node("cellStyleXfs");
    if (cellStyleXfs != NULL) {
      for (rapidxml::xml_node<>* xf = cellStyleXfs->first_node("xf"); xf;
           xf = xf->next_sibling("xf")) {
        styleXfs.push_back(xfIds(xf, NULL));
      }
    }

    rapidxml::xml_node<>* cellXfs = styleSheet->first_node("cellXfs");
    if (cellXfs == NULL) {
      return;
    }

    // Cell XFs. The applyX attributes are not used to gate properties: in
    // cellXfs they record whether the XF differs from its parent cell style,
    // and Excel renders the XF's own fontId/fillId/... regardless. An id
    // missing from the XF falls back to its parent (xfId), then to 0.
    // <alignment> and <protection> come from the XF itself, else defaults.
    int i = 0;
    for (rapidxml::xml_node<>* cellXf = cellXfs->first_node("xf");
         cellXf; cellXf = cellXf->next_sibling("xf")) {
      // readxl: date formats are judged on the XF's own numFmtId
      if (cellXf->first_attribute("numFmtId") != NULL) {
        int formatId = atoi(cellXf->first_attribute("numFmtId")->value());
        if (isDateTime(formatId, customDateFormats))
          dateFormats_.insert(i);
      }

      rapidxml::xml_attribute<>* xfIdAttr = cellXf->first_attribute("xfId");
      int xfId = xfIdAttr == NULL ? 0 : atoi(xfIdAttr->value());
      const XfIds* parent =
        (xfId >= 0 && xfId < (int) styleXfs.size()) ? &styleXfs[xfId] : NULL;
      XfIds ids = xfIds(cellXf, parent);

      StyleRow row;
      row.num_format_id = ids.numFmt;
      std::map<int, std::string>::const_iterator fmt = numFmts.find(ids.numFmt);
      row.num_format = (fmt != numFmts.end()) ?
        OptString(fmt->second) : builtinNumFormat(ids.numFmt);
      if (ids.font >= 0 && ids.font < (int) fonts.size()) row.font = fonts[ids.font];
      if (ids.fill >= 0 && ids.fill < (int) fills.size()) row.fill = fills[ids.fill];
      if (ids.border >= 0 && ids.border < (int) borders.size()) row.border = borders[ids.border];

      rapidxml::xml_node<>* align = cellXf->first_node("alignment");
      if (align != NULL) {
        rapidxml::xml_attribute<>* a;
        if ((a = align->first_attribute("horizontal"))) row.h_align = OptString(a->value());
        if ((a = align->first_attribute("vertical"))) row.v_align = OptString(a->value());
        if ((a = align->first_attribute("wrapText"))) row.wrap = boolValue(a->value());
        if ((a = align->first_attribute("indent"))) row.indent = atoi(a->value());
        if ((a = align->first_attribute("textRotation"))) row.rotation = atoi(a->value());
        if ((a = align->first_attribute("shrinkToFit"))) row.shrink = boolValue(a->value());
      }
      rapidxml::xml_node<>* prot = cellXf->first_node("protection");
      if (prot != NULL) {
        rapidxml::xml_attribute<>* a;
        if ((a = prot->first_attribute("locked"))) row.locked = boolValue(a->value());
        if ((a = prot->first_attribute("hidden"))) row.hidden = boolValue(a->value());
      }

      styleTable_.push_back(row);
      ++i;
    }
  }

  // ids an <xf> points to; -1 = not given
  struct XfIds {
    int numFmt, font, fill, border;
  };

  static XfIds xfIds(rapidxml::xml_node<>* xf, const XfIds* parent) {
    XfIds out;
    out.numFmt = xfId(xf, "numFmtId", parent ? parent->numFmt : 0);
    out.font = xfId(xf, "fontId", parent ? parent->font : 0);
    out.fill = xfId(xf, "fillId", parent ? parent->fill : 0);
    out.border = xfId(xf, "borderId", parent ? parent->border : 0);
    return out;
  }

  static int xfId(rapidxml::xml_node<>* xf, const char* name, int fallback) {
    rapidxml::xml_attribute<>* a = xf->first_attribute(name);
    return a == NULL ? fallback : atoi(a->value());
  }

  // xsd:boolean
  static int boolValue(const char* x) {
    std::string v(x);
    return !(v == "0" || v == "false");
  }

  // <b/>, <b val="1"/>, <b val="0"/>; absent = FALSE
  static int boolElement(rapidxml::xml_node<>* node) {
    if (node == NULL) return 0;
    rapidxml::xml_attribute<>* v = node->first_attribute("val");
    return v == NULL ? 1 : boolValue(v->value());
  }

  static StyleBorderSide borderSide(rapidxml::xml_node<>* border,
                                    const char* name, const char* alt,
                                    const std::vector<std::string>& palette,
                                    const std::vector<OptString>& theme) {
    StyleBorderSide side;
    rapidxml::xml_node<>* node = border->first_node(name);
    if (node == NULL && alt != NULL) node = border->first_node(alt);
    if (node == NULL) return side;
    rapidxml::xml_attribute<>* style = node->first_attribute("style");
    if (style != NULL) side.style = OptString(style->value());
    side.color = resolveColor(node->first_node("color"), palette, theme);
    return side;
  }

  // 18.3.1.15 color (Data Bar Color) / CT_Color: rgb, indexed, theme + tint,
  // or auto. Resolved to "#RRGGBB" (NA if it can't be), raw reference kept.
  static StyleColor resolveColor(rapidxml::xml_node<>* node,
                                 const std::vector<std::string>& palette,
                                 const std::vector<OptString>& theme) {
    StyleColor out;
    if (node == NULL) return out;
    rapidxml::xml_attribute<>* a;
    std::string ref;
    if ((a = node->first_attribute("rgb"))) {
      ref = std::string("rgb:") + a->value();
      out.rgb = hexColor(a->value());
    } else if ((a = node->first_attribute("indexed"))) {
      ref = std::string("indexed:") + a->value();
      out.rgb = indexedColor(atoi(a->value()), palette);
    } else if ((a = node->first_attribute("theme"))) {
      ref = std::string("theme:") + a->value();
      int i = atoi(a->value());
      if (i >= 0 && i < (int) theme.size()) out.rgb = theme[i];
    } else if ((a = node->first_attribute("auto")) && boolValue(a->value())) {
      ref = "auto";
    } else {
      return out;
    }
    if ((a = node->first_attribute("tint"))) {
      ref += std::string(",tint:") + a->value();
      out.rgb = tintColor(out.rgb, R_strtod(a->value(), NULL));
    }
    out.ref = OptString(ref);
    return out;
  }

  // Theme colours from the theme part (usually xl/theme/theme1.xml), in the
  // order Excel's `theme` index uses: lt1, dk1, lt2, dk2, accent1-6, hlink,
  // folHlink. (Index 0 is "Background 1" = lt1 and 1 is "Text 1" = dk1,
  // the reverse of their order in <clrScheme>.) Empty if there is no theme.
  std::vector<OptString> themeColors() const {
    std::vector<OptString> out;
    std::string part = rel_.part("theme");
    if (part.empty() || !zip_has_file(path_, part)) {
      return out;
    }
    std::string themeXml = zip_buffer(path_, part);
    rapidxml::xml_document<> doc;
    doc.parse<rapidxml::parse_strip_xml_namespaces>(&themeXml[0]);
    rapidxml::xml_node<>* node = doc.first_node("theme");
    if (node) node = node->first_node("themeElements");
    if (node) node = node->first_node("clrScheme");
    if (node == NULL) return out;

    const char* names[] = {"lt1", "dk1", "lt2", "dk2", "accent1", "accent2",
                           "accent3", "accent4", "accent5", "accent6",
                           "hlink", "folHlink"};
    for (int i = 0; i < 12; ++i) {
      OptString color;
      rapidxml::xml_node<>* clr = node->first_node(names[i]);
      if (clr != NULL) {
        rapidxml::xml_node<>* srgb = clr->first_node("srgbClr");
        rapidxml::xml_node<>* sys = clr->first_node("sysClr");
        rapidxml::xml_attribute<>* a = NULL;
        if (srgb != NULL) a = srgb->first_attribute("val");
        else if (sys != NULL) a = sys->first_attribute("lastClr");
        if (a != NULL) color = hexColor(a->value());
      }
      out.push_back(color);
    }
    return out;
  }

  bool uses1904() {
    std::string workbookXml = zip_buffer(path_, rel_.part("officeDocument"));
    rapidxml::xml_document<> workbook;
    workbook.parse<rapidxml::parse_strip_xml_namespaces>(&workbookXml[0]);

    rapidxml::xml_node<>* root = workbook.first_node("workbook");
    if (root == NULL) {
      return false;
    }

    rapidxml::xml_node<>* workbookPr = root->first_node("workbookPr");
    if (workbookPr == NULL) {
      return false;
    }

    rapidxml::xml_attribute<>* date1904 = workbookPr->first_attribute("date1904");
    if (date1904 == NULL) {
      return false;
    }

    return atoi(date1904->value()) == 1;
  }

};
