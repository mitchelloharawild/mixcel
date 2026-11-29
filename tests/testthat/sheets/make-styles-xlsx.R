# Builds the hand-written style fixtures styles.xlsx and styles-palette.xlsx
# (exact control over styles.xml, the theme and style-only cells, which
# spreadsheet writers don't give). Run from the package root:
#   Rscript tests/testthat/sheets/make-styles-xlsx.R
# Requires the zip package.
#
# styles.xls is styles.xlsx converted by LibreOffice (BIFF8, with a PALETTE
# record holding the theme colours), from tests/testthat/sheets:
#   soffice --headless --convert-to xls styles.xlsx
# The conversion is lossy (see test-styles.R for what survives).

write_xlsx_parts <- function(path, sheet, styles, theme = NULL) {
  dir <- tempfile("xlsx")
  on.exit(unlink(dir, recursive = TRUE), add = TRUE)
  put <- function(file, text) {
    file <- file.path(dir, file)
    dir.create(dirname(file), recursive = TRUE, showWarnings = FALSE)
    writeLines(text, file, useBytes = TRUE)
  }
  ns <- 'xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"'
  rel <- "http://schemas.openxmlformats.org/officeDocument/2006/relationships"
  put("[Content_Types].xml", c(
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>',
    '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">',
    '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>',
    '<Default Extension="xml" ContentType="application/xml"/>',
    '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>',
    '<Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>',
    '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>',
    if (!is.null(theme)) '<Override PartName="/xl/theme/theme1.xml" ContentType="application/vnd.openxmlformats-officedocument.theme+xml"/>',
    '</Types>'
  ))
  put("_rels/.rels", c(
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>',
    '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">',
    sprintf('<Relationship Id="rId1" Type="%s/officeDocument" Target="xl/workbook.xml"/>', rel),
    '</Relationships>'
  ))
  put("xl/workbook.xml", c(
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>',
    sprintf('<workbook %s xmlns:r="%s">', ns, rel),
    '<sheets><sheet name="Sheet1" sheetId="1" r:id="rId1"/></sheets>',
    '</workbook>'
  ))
  put("xl/_rels/workbook.xml.rels", c(
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>',
    '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">',
    sprintf('<Relationship Id="rId1" Type="%s/worksheet" Target="worksheets/sheet1.xml"/>', rel),
    sprintf('<Relationship Id="rId2" Type="%s/styles" Target="styles.xml"/>', rel),
    if (!is.null(theme)) sprintf('<Relationship Id="rId3" Type="%s/theme" Target="theme/theme1.xml"/>', rel),
    '</Relationships>'
  ))
  put("xl/worksheets/sheet1.xml", c(
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>',
    sprintf('<worksheet %s>', ns), sheet, '</worksheet>'
  ))
  put("xl/styles.xml", c(
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>',
    sprintf('<styleSheet %s>', ns), styles, '</styleSheet>'
  ))
  if (!is.null(theme)) put("xl/theme/theme1.xml", theme)
  unlink(path)
  zip::zip(
    file.path(normalizePath(dirname(path)), basename(path)),
    files = list.files(dir, recursive = TRUE, all.files = TRUE),
    root = dir
  )
}

# Office 2007 default colour scheme (dk1/lt1 as system colours)
theme <- c(
  '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>',
  '<a:theme xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" name="Office Theme">',
  '<a:themeElements><a:clrScheme name="Office">',
  '<a:dk1><a:sysClr val="windowText" lastClr="000000"/></a:dk1>',
  '<a:lt1><a:sysClr val="window" lastClr="FFFFFF"/></a:lt1>',
  '<a:dk2><a:srgbClr val="1F497D"/></a:dk2>',
  '<a:lt2><a:srgbClr val="EEECE1"/></a:lt2>',
  '<a:accent1><a:srgbClr val="4F81BD"/></a:accent1>',
  '<a:accent2><a:srgbClr val="C0504D"/></a:accent2>',
  '<a:accent3><a:srgbClr val="9BBB59"/></a:accent3>',
  '<a:accent4><a:srgbClr val="8064A2"/></a:accent4>',
  '<a:accent5><a:srgbClr val="4BACC6"/></a:accent5>',
  '<a:accent6><a:srgbClr val="F79646"/></a:accent6>',
  '<a:hlink><a:srgbClr val="0000FF"/></a:hlink>',
  '<a:folHlink><a:srgbClr val="800080"/></a:folHlink>',
  '</a:clrScheme></a:themeElements></a:theme>'
)

inline <- function(ref, s, text) {
  sprintf('<c r="%s"%s t="inlineStr"><is><t>%s</t></is></c>', ref,
          if (is.na(s)) "" else sprintf(' s="%d"', s), text)
}

# styles.xlsx ------------------------------------------------------------------
#
# Values in A1:C5 (row 1 is the header). Formatted blanks:
#   C1      style-only header cell (xf 3)
#   B3      style-only cell inside the area (xf 2)
#   row 4   <row s="8" customFormat="1">: B4, C4 are holes -> xf 8
#   row 5   <row s="10"> without customFormat: ignored
#   col C   <col style="9">: C5 is a hole -> xf 9
#   E2, col E:F, row 7: formatted blanks outside the values; must not extend
#     the area (but are inside it when `range` asks for them)
# xf 10 is used by no cell inside A1:C5.
styles_sheet <- c(
  '<cols><col min="3" max="3" width="12" customWidth="1" style="9"/>',
  '<col min="5" max="6" style="2"/></cols>',
  '<sheetData>',
  paste0('<row r="1">', inline("A1", 1, "name"), inline("B1", 2, "value"),
         '<c r="C1" s="3"/></row>'),
  paste0('<row r="2">', inline("A2", 4, "a"), '<c r="B2" s="5"><v>0.5</v></c>',
         '<c r="C2" s="6"><v>45000</v></c><c r="E2" s="2"/></row>'),
  paste0('<row r="3">', inline("A3", 7, "b"), '<c r="B3" s="2"/>',
         '<c r="C3"><v>3</v></c></row>'),
  paste0('<row r="4" s="8" customFormat="1">', inline("A4", NA, "c"), '</row>'),
  paste0('<row r="5" s="10">', inline("A5", 11, "d"), '</row>'),
  '<row r="7" s="8" customFormat="1"><c r="A7" s="2"/><c r="B7" s="2"/></row>',
  '</sheetData>'
)

styles_xml <- c(
  '<numFmts count="1"><numFmt numFmtId="164" formatCode="yyyy-mm-dd"/></numFmts>',
  '<fonts count="5">',
  '<font><sz val="11"/><color theme="1"/><name val="Calibri"/></font>',
  '<font><b/><sz val="11"/><color theme="1"/><name val="Calibri"/></font>',
  '<font><i/><strike/><u val="double"/><vertAlign val="superscript"/><sz val="10"/><color rgb="FFFF0000"/><name val="Arial"/></font>',
  '<font><sz val="11"/><color theme="4" tint="0.39997558519241921"/><name val="Calibri"/></font>',
  '<font><b val="0"/><u/><sz val="11"/><color indexed="10"/><name val="Calibri"/></font>',
  '</fonts>',
  '<fills count="4">',
  '<fill><patternFill patternType="none"/></fill>',
  '<fill><patternFill patternType="gray125"/></fill>',
  '<fill><patternFill patternType="solid"><fgColor rgb="FFFFFF00"/><bgColor indexed="64"/></patternFill></fill>',
  '<fill><patternFill patternType="solid"><fgColor theme="0" tint="-0.14999847407452621"/><bgColor indexed="64"/></patternFill></fill>',
  '</fills>',
  '<borders count="2">',
  '<border><left/><right/><top/><bottom/><diagonal/></border>',
  '<border><left style="thin"><color indexed="64"/></left><right style="dashed"/><top/><bottom style="medium"><color rgb="FF00FF00"/></bottom><diagonal/></border>',
  '</borders>',
  '<cellStyleXfs count="2">',
  '<xf numFmtId="0" fontId="0" fillId="0" borderId="0"/>',
  '<xf numFmtId="0" fontId="1" fillId="0" borderId="0"/>',
  '</cellStyleXfs>',
  '<cellXfs count="12">',
  '<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>',                      # 0
  '<xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0" applyFont="1"/>',        # 1 bold
  '<xf numFmtId="0" fontId="0" fillId="2" borderId="0" xfId="0" applyFill="1"/>',        # 2 yellow
  paste0(                                                                                 # 3
    '<xf numFmtId="0" fontId="0" fillId="3" borderId="1" xfId="0" applyFill="1" applyBorder="1" applyAlignment="1" applyProtection="1">',
    '<alignment horizontal="center" vertical="top" wrapText="1" indent="2" textRotation="45" shrinkToFit="1"/>',
    '<protection locked="0" hidden="1"/></xf>'
  ),
  '<xf numFmtId="0" fontId="2" fillId="0" borderId="0" xfId="0" applyFont="1"/>',        # 4 red italic
  '<xf numFmtId="10" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>', # 5 0.00%
  '<xf numFmtId="164" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>', # 6 date
  '<xf numFmtId="0" fontId="3" fillId="0" borderId="0" xfId="0" applyFont="1"/>',        # 7 theme tint
  '<xf numFmtId="0" fontId="4" fillId="0" borderId="0" xfId="0" applyFont="1"/>',        # 8 row style
  '<xf numFmtId="4" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>', # 9 col style
  '<xf numFmtId="0" fontId="1" fillId="2" borderId="0" xfId="0"/>',                      # 10 unused
  '<xf numFmtId="0" fillId="0" borderId="0" xfId="1"/>',                                 # 11 font from xfId
  '</cellXfs>'
)

write_xlsx_parts(
  testthat::test_path("sheets", "styles.xlsx"),
  styles_sheet, styles_xml, theme
)

# styles-palette.xlsx ----------------------------------------------------------
#
# A custom indexed palette and no theme part. Only xf 3 and 5 are used.
palette_sheet <- c(
  '<sheetData>',
  paste0('<row r="1">', inline("A1", 3, "x"), '</row>'),
  '<row r="2"><c r="A2" s="5"><v>1</v></c></row>',
  '</sheetData>'
)

palette_xml <- c(
  '<numFmts count="1"><numFmt numFmtId="165" formatCode="0.0"/></numFmts>',
  '<fonts count="2">',
  '<font><sz val="11"/><name val="Calibri"/></font>',
  '<font><sz val="11"/><color indexed="10"/><name val="Calibri"/></font>',
  '</fonts>',
  '<fills count="2">',
  '<fill><patternFill patternType="none"/></fill>',
  '<fill><patternFill patternType="solid"><fgColor theme="4"/><bgColor indexed="2"/></patternFill></fill>',
  '</fills>',
  '<borders count="1"><border/></borders>',
  '<cellXfs count="6">',
  '<xf numFmtId="0" fontId="0" fillId="0" borderId="0"/>',
  '<xf numFmtId="0" fontId="0" fillId="0" borderId="0"/>',
  '<xf numFmtId="0" fontId="0" fillId="0" borderId="0"/>',
  '<xf numFmtId="0" fontId="1" fillId="1" borderId="0"/>',
  '<xf numFmtId="0" fontId="0" fillId="0" borderId="0"/>',
  '<xf numFmtId="165" fontId="0" fillId="0" borderId="0"/>',
  '</cellXfs>',
  '<colors><indexedColors>',
  paste0('<rgbColor rgb="FF', c("000000", "FFFFFF", "ABCDEF", rep("000000", 7), "123456"), '"/>'),
  '</indexedColors></colors>'
)

write_xlsx_parts(
  testthat::test_path("sheets", "styles-palette.xlsx"),
  palette_sheet, palette_xml
)
