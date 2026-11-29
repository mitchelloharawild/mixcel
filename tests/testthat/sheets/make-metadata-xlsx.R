# Builds the hand-written sheet metadata fixture metadata.xlsx: merges,
# hidden rows and columns, widths and heights, legacy comments (plain and
# rich text) and a threaded comment with a reply. Run from the package root:
#   Rscript tests/testthat/sheets/make-metadata-xlsx.R
# Requires the zip package.
#
# metadata.xls is metadata.xlsx converted by LibreOffice (BIFF8, comments as
# NOTE/OBJ/TXO records; threaded comments become their legacy placeholder),
# from tests/testthat/sheets:
#   soffice --headless --convert-to xls metadata.xlsx
#
# Sheet1, values in A1:E8 (row 1 is the header):
#   merges     B2:C3 (inside), D8:F9 (overlaps the edge), A11:B12 (outside)
#   rows       3: ht 30 customHeight; 4: hidden; 5: ht 20 (not custom);
#              12: hidden (outside)
#   cols       B: width 20 customWidth; C: width 5 (not custom);
#              D: hidden; G: hidden (outside)
#   comments   A2 legacy (Alice); C4 legacy rich text (Bob);
#              B5 threaded (Carol, reply by Dave) + its legacy placeholder;
#              E11 legacy (outside)
# Sheet2 has no comments part and no metadata.
# Sheet3 has legacy comments that test the xls TXO decoding: A1 non-Latin-1
# text (UTF-16 in xls), A2 a 10000-character text (split over several
# CONTINUE records in xls).

dir <- tempfile("xlsx")
put <- function(file, text) {
  file <- file.path(dir, file)
  dir.create(dirname(file), recursive = TRUE, showWarnings = FALSE)
  writeLines(enc2utf8(text), file, useBytes = TRUE)
}
xml <- '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
ns <- 'xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"'
rel <- "http://schemas.openxmlformats.org/officeDocument/2006/relationships"
rel17 <- "http://schemas.microsoft.com/office/2017/10/relationships"
ct <- "application/vnd.openxmlformats-officedocument.spreadsheetml"

put("[Content_Types].xml", c(
  xml,
  '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">',
  '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>',
  '<Default Extension="xml" ContentType="application/xml"/>',
  '<Default Extension="vml" ContentType="application/vnd.openxmlformats-officedocument.vmlDrawing"/>',
  sprintf('<Override PartName="/xl/workbook.xml" ContentType="%s.sheet.main+xml"/>', ct),
  sprintf('<Override PartName="/xl/worksheets/sheet1.xml" ContentType="%s.worksheet+xml"/>', ct),
  sprintf('<Override PartName="/xl/worksheets/sheet2.xml" ContentType="%s.worksheet+xml"/>', ct),
  sprintf('<Override PartName="/xl/worksheets/sheet3.xml" ContentType="%s.worksheet+xml"/>', ct),
  sprintf('<Override PartName="/xl/comments2.xml" ContentType="%s.comments+xml"/>', ct),
  sprintf('<Override PartName="/xl/comments1.xml" ContentType="%s.comments+xml"/>', ct),
  '<Override PartName="/xl/threadedComments/threadedComment1.xml" ContentType="application/vnd.ms-excel.threadedcomments+xml"/>',
  '<Override PartName="/xl/persons/person.xml" ContentType="application/vnd.ms-excel.person+xml"/>',
  '</Types>'
))
put("_rels/.rels", c(
  xml,
  '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">',
  sprintf('<Relationship Id="rId1" Type="%s/officeDocument" Target="xl/workbook.xml"/>', rel),
  '</Relationships>'
))
put("xl/workbook.xml", c(
  xml,
  sprintf('<workbook %s xmlns:r="%s">', ns, rel),
  '<sheets><sheet name="Sheet1" sheetId="1" r:id="rId1"/>',
  '<sheet name="Sheet2" sheetId="2" r:id="rId2"/>',
  '<sheet name="Sheet3" sheetId="3" r:id="rId4"/></sheets>',
  '</workbook>'
))
put("xl/_rels/workbook.xml.rels", c(
  xml,
  '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">',
  sprintf('<Relationship Id="rId1" Type="%s/worksheet" Target="worksheets/sheet1.xml"/>', rel),
  sprintf('<Relationship Id="rId2" Type="%s/worksheet" Target="worksheets/sheet2.xml"/>', rel),
  sprintf('<Relationship Id="rId3" Type="%s/person" Target="persons/person.xml"/>', rel17),
  sprintf('<Relationship Id="rId4" Type="%s/worksheet" Target="worksheets/sheet3.xml"/>', rel),
  '</Relationships>'
))

num <- function(ref, v) sprintf('<c r="%s"><v>%s</v></c>', ref, v)
str <- function(ref, v) sprintf('<c r="%s" t="inlineStr"><is><t>%s</t></is></c>', ref, v)
row <- function(r, ..., attrs = "") {
  paste0(sprintf('<row r="%d"%s>', r, attrs), ..., '</row>')
}
data_row <- function(r, attrs = "") {
  row(r, num(paste0("A", r), r), num(paste0("B", r), r * 10),
      str(paste0("C", r), paste0("c", r)), num(paste0("D", r), -r),
      num(paste0("E", r), r / 10), attrs = attrs)
}

put("xl/worksheets/sheet1.xml", c(
  xml,
  sprintf('<worksheet %s xmlns:r="%s">', ns, rel),
  '<sheetFormatPr defaultRowHeight="15"/>',
  '<cols>',
  '<col min="2" max="2" width="20" customWidth="1"/>',
  '<col min="3" max="3" width="5"/>',
  '<col min="4" max="4" width="9.140625" hidden="1"/>',
  '<col min="7" max="7" width="9.140625" hidden="1"/>',
  '</cols>',
  '<sheetData>',
  row(1, str("A1", "a"), str("B1", "b"), str("C1", "c"), str("D1", "d"), str("E1", "e")),
  data_row(2),
  data_row(3, ' ht="30" customHeight="1"'),
  data_row(4, ' hidden="1"'),
  data_row(5, ' ht="20"'),
  data_row(6),
  data_row(7),
  data_row(8),
  '<row r="12" hidden="1"/>',
  '</sheetData>',
  '<mergeCells count="3">',
  '<mergeCell ref="B2:C3"/><mergeCell ref="D8:F9"/><mergeCell ref="A11:B12"/>',
  '</mergeCells>',
  '<legacyDrawing r:id="rId2"/>',
  '</worksheet>'
))
put("xl/worksheets/_rels/sheet1.xml.rels", c(
  xml,
  '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">',
  sprintf('<Relationship Id="rId1" Type="%s/comments" Target="../comments1.xml"/>', rel),
  sprintf('<Relationship Id="rId2" Type="%s/vmlDrawing" Target="../drawings/vmlDrawing1.vml"/>', rel),
  sprintf('<Relationship Id="rId3" Type="%s/threadedComment" Target="../threadedComments/threadedComment1.xml"/>', rel17),
  '</Relationships>'
))
put("xl/worksheets/sheet2.xml", c(
  xml,
  sprintf('<worksheet %s>', ns),
  '<sheetData>', row(1, str("A1", "x")), row(2, num("A2", 1)), '</sheetData>',
  '</worksheet>'
))

put("xl/comments1.xml", c(
  xml,
  sprintf('<comments %s>', ns),
  '<authors><author>Alice</author><author>Bob</author>',
  '<author>tc={00000000-0000-0000-0000-000000000001}</author></authors>',
  '<commentList>',
  '<comment ref="A2" authorId="0"><text><t>Plain note</t></text></comment>',
  paste0(
    '<comment ref="C4" authorId="1"><text>',
    '<r><rPr><b/><sz val="9"/><rFont val="Tahoma"/></rPr><t>Bob:</t></r>',
    '<r><rPr><sz val="9"/><rFont val="Tahoma"/></rPr>',
    '<t xml:space="preserve">&#10;rich &amp; text</t></r>',
    '</text></comment>'
  ),
  paste0(
    '<comment ref="B5" authorId="2"><text><t>[Threaded comment]&#10;&#10;',
    'Your version of Excel allows you to read this threaded comment; however, ',
    'any edits to it will get removed if the file is opened in a newer version ',
    'of Excel.&#10;&#10;Comment:&#10;    Is this right?&#10;Reply:&#10;    Yes</t>',
    '</text></comment>'
  ),
  '<comment ref="E11" authorId="0"><text><t>Outside</t></text></comment>',
  '</commentList></comments>'
))
put("xl/threadedComments/threadedComment1.xml", c(
  xml,
  '<ThreadedComments xmlns="http://schemas.microsoft.com/office/spreadsheetml/2018/threadedcomments">',
  paste0(
    '<threadedComment ref="B5" dT="2026-01-02T03:04:05.00" ',
    'personId="{00000000-0000-0000-0000-0000000000C0}" ',
    'id="{00000000-0000-0000-0000-000000000001}"><text>Is this right?</text></threadedComment>'
  ),
  paste0(
    '<threadedComment ref="B5" dT="2026-01-02T04:04:05.00" ',
    'personId="{00000000-0000-0000-0000-0000000000D0}" ',
    'id="{00000000-0000-0000-0000-000000000002}" ',
    'parentId="{00000000-0000-0000-0000-000000000001}"><text>Yes</text></threadedComment>'
  ),
  '</ThreadedComments>'
))
put("xl/persons/person.xml", c(
  xml,
  '<personList xmlns="http://schemas.microsoft.com/office/spreadsheetml/2018/threadedcomments">',
  '<person displayName="Carol" id="{00000000-0000-0000-0000-0000000000C0}" userId="carol" providerId="None"/>',
  '<person displayName="Dave" id="{00000000-0000-0000-0000-0000000000D0}" userId="dave" providerId="None"/>',
  '</personList>'
))

# The VML shapes Excel uses to draw the legacy comments (LibreOffice needs
# them to import the comments)
shape <- function(row, col) {
  paste0(
    '<v:shape type="#_x0000_t202" style="position:absolute;width:108pt;height:59.25pt;visibility:hidden" ',
    'fillcolor="#ffffe1" o:insetmode="auto">',
    '<x:ClientData ObjectType="Note"><x:MoveWithCells/><x:SizeWithCells/>',
    sprintf('<x:AutoFill>False</x:AutoFill><x:Row>%d</x:Row><x:Column>%d</x:Column>', row, col),
    '</x:ClientData></v:shape>'
  )
}
put("xl/drawings/vmlDrawing1.vml", c(
  '<xml xmlns:v="urn:schemas-microsoft-com:vml" xmlns:o="urn:schemas-microsoft-com:office:office" xmlns:x="urn:schemas-microsoft-com:office:excel">',
  '<v:shapetype id="_x0000_t202" coordsize="21600,21600" o:spt="202" path="m,l,21600r21600,l21600,xe">',
  '<v:stroke joinstyle="miter"/><v:path gradientshapeok="t" o:connecttype="rect"/></v:shapetype>',
  shape(1, 0), shape(3, 2), shape(4, 1), shape(10, 4),
  '</xml>'
))

put("xl/worksheets/sheet3.xml", c(
  xml,
  sprintf('<worksheet %s xmlns:r="%s">', ns, rel),
  '<sheetData>', row(1, str("A1", "x")), row(2, num("A2", 1)), '</sheetData>',
  '<legacyDrawing r:id="rId2"/>',
  '</worksheet>'
))
put("xl/worksheets/_rels/sheet3.xml.rels", c(
  xml,
  '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">',
  sprintf('<Relationship Id="rId1" Type="%s/comments" Target="/xl/comments2.xml"/>', rel),
  sprintf('<Relationship Id="rId2" Type="%s/vmlDrawing" Target="../drawings/vmlDrawing2.vml"/>', rel),
  '</Relationships>'
))
long_text <- paste(sprintf("%04d", 0:1999), collapse = " ")
put("xl/comments2.xml", c(
  xml,
  sprintf('<comments %s>', ns),
  '<authors><author>Ann \u00d6rtegren</author></authors>',
  '<commentList>',
  '<comment ref="A1" authorId="0"><text><t>Gr\u00f6\u00dfe \u65e5\u672c\u8a9e \u2713</t></text></comment>',
  sprintf('<comment ref="A2" authorId="0"><text><t>%s</t></text></comment>', long_text),
  '</commentList></comments>'
))
put("xl/drawings/vmlDrawing2.vml", c(
  '<xml xmlns:v="urn:schemas-microsoft-com:vml" xmlns:o="urn:schemas-microsoft-com:office:office" xmlns:x="urn:schemas-microsoft-com:office:excel">',
  '<v:shapetype id="_x0000_t202" coordsize="21600,21600" o:spt="202" path="m,l,21600r21600,l21600,xe">',
  '<v:stroke joinstyle="miter"/><v:path gradientshapeok="t" o:connecttype="rect"/></v:shapetype>',
  shape(0, 0), shape(1, 0),
  '</xml>'
))

path <- "tests/testthat/sheets/metadata.xlsx"
unlink(path)
zip::zip(
  file.path(normalizePath(dirname(path)), basename(path)),
  files = list.files(dir, recursive = TRUE, all.files = TRUE),
  root = dir
)
unlink(dir, recursive = TRUE)
