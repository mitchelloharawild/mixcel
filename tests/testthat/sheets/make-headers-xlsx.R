# Builds the hand-written multi-row header fixture headers.xlsx. Run from the
# package root:
#   Rscript tests/testthat/sheets/make-headers-xlsx.R
# Requires the zip package.
#
# headers.xls is headers.xlsx converted by LibreOffice, from
# tests/testthat/sheets:
#   soffice --headless --convert-to xls headers.xlsx
# Both files are also copied to inst/extdata/ for the read_mixcel() examples.
#
# Numbers are stored as numbers, text as inline strings. In the layouts below
# "(blank)" means no cell at all and [A1:B2] marks a merge (the value sits in
# its top-left cell).
#
# merged: two header rows with merges.
#   A1 "Region" [A1:A2]; B1 "Revenue" [B1:D1]; E1 "Costs" [E1:F1]
#   row 2: B2..D2 = 2020, 2021, 2022 (numbers); E2..F2 = 2020, 2021 (numbers)
#   row 3: "North", 10, 12, 13, 5, 6
#   row 4: "South", 8, 9, 11, 4, 4
# blank: the values of merged, but no merges (A2, C1, D1, F1 are blank).
# repeat: no merges.
#   row 1: "Region", "Revenue", "Revenue", "Revenue", "Costs", "Costs"
#   row 2: (blank), 2020, 2021, 2022, 2020, 2021 (numbers)
#   rows 3-4 as in merged
# three: three header rows.
#   A1 "id" [A1:A3]; B1 "Measures" [B1:G1]
#   B2 "Revenue" [B2:D2]; E2 "Costs" [E2:G2]
#   row 3: B3..G3 = 2020, 2021, 2022, 2020, 2021, 2022 (numbers)
#   row 4: 1, 10, 11, 12, 20, 21, 22
#   row 5: 2, 13, 14, 15, 23, 24, 25
# crossing: a merge that crosses its parent's edge.
#   A1 "A" [A1:B1]; C1 "B" [C1:D1]
#   A2 "w"; B2 "x" [B2:C2]; D2 "z"
#   row 3: 1, 2, 3, 4
# offset: header not at the top.
#   A1 "A title" (single text cell); row 2 empty
#   the merged layout shifted down by 2 rows: header rows 3-4
#   (A3 [A3:A4], B3 [B3:D3], E3 [E3:F3]), data rows 5-6
# ragged: leaves at different depths and a trailing column.
#   A1 "Revenue" [A1:B1]; C1 (blank); D1 "Notes" (not merged)
#   row 2: A2 "2020", B2 "2021" (text, not numbers), C2 "Total", D2 (blank)
#   row 3: 1, 2, 3, "a"

dir <- tempfile("xlsx")
put <- function(file, text) {
  file <- file.path(dir, file)
  dir.create(dirname(file), recursive = TRUE, showWarnings = FALSE)
  writeLines(enc2utf8(text), file, useBytes = TRUE)
}
xml <- '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
ns <- 'xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"'
rel <- "http://schemas.openxmlformats.org/officeDocument/2006/relationships"
ct <- "application/vnd.openxmlformats-officedocument.spreadsheetml"

# A sheet is a named list of cells (name = A1 reference); numeric values are
# written as numbers, character values as inline strings
col_num <- function(ref) {
  l <- utf8ToInt(sub("[0-9]+$", "", ref)) - 64L
  sum(l * 26L^(rev(seq_along(l)) - 1L))
}
cell <- function(ref, v) {
  if (is.numeric(v)) {
    sprintf('<c r="%s"><v>%s</v></c>', ref, v)
  } else {
    sprintf('<c r="%s" t="inlineStr"><is><t>%s</t></is></c>', ref, v)
  }
}
sheet_xml <- function(cells, merges = character()) {
  refs <- names(cells)
  rows <- as.integer(sub("^[A-Z]+", "", refs))
  body <- vapply(sort(unique(rows)), function(r) {
    i <- which(rows == r)
    i <- i[order(vapply(refs[i], col_num, numeric(1)))]
    paste0(sprintf('<row r="%d">', r),
           paste(mapply(cell, refs[i], cells[i]), collapse = ""), '</row>')
  }, character(1))
  c(
    xml,
    sprintf('<worksheet %s>', ns),
    '<sheetData>', body, '</sheetData>',
    if (length(merges)) c(
      sprintf('<mergeCells count="%d">', length(merges)),
      sprintf('<mergeCell ref="%s"/>', merges),
      '</mergeCells>'
    ),
    '</worksheet>'
  )
}

merged_cells <- list(
  A1 = "Region", B1 = "Revenue", E1 = "Costs",
  B2 = 2020, C2 = 2021, D2 = 2022, E2 = 2020, F2 = 2021,
  A3 = "North", B3 = 10, C3 = 12, D3 = 13, E3 = 5, F3 = 6,
  A4 = "South", B4 = 8, C4 = 9, D4 = 11, E4 = 4, F4 = 4
)
merged_merges <- c("A1:A2", "B1:D1", "E1:F1")
shift <- function(cells, by) {
  refs <- names(cells)
  names(cells) <- paste0(sub("[0-9]+$", "", refs),
                         as.integer(sub("^[A-Z]+", "", refs)) + by)
  cells
}

sheets <- list(
  merged = sheet_xml(merged_cells, merged_merges),
  blank = sheet_xml(merged_cells),
  `repeat` = sheet_xml(c(
    list(A1 = "Region", B1 = "Revenue", C1 = "Revenue", D1 = "Revenue",
         E1 = "Costs", F1 = "Costs"),
    merged_cells[!names(merged_cells) %in% c("A1", "B1", "E1")]
  )),
  three = sheet_xml(list(
    A1 = "id", B1 = "Measures", B2 = "Revenue", E2 = "Costs",
    B3 = 2020, C3 = 2021, D3 = 2022, E3 = 2020, F3 = 2021, G3 = 2022,
    A4 = 1, B4 = 10, C4 = 11, D4 = 12, E4 = 20, F4 = 21, G4 = 22,
    A5 = 2, B5 = 13, C5 = 14, D5 = 15, E5 = 23, F5 = 24, G5 = 25
  ), c("A1:A3", "B1:G1", "B2:D2", "E2:G2")),
  crossing = sheet_xml(list(
    A1 = "A", C1 = "B", A2 = "w", B2 = "x", D2 = "z",
    A3 = 1, B3 = 2, C3 = 3, D3 = 4
  ), c("A1:B1", "C1:D1", "B2:C2")),
  offset = sheet_xml(
    c(list(A1 = "A title"), shift(merged_cells, 2)),
    c("A3:A4", "B3:D3", "E3:F3")
  ),
  ragged = sheet_xml(list(
    A1 = "Revenue", D1 = "Notes",
    A2 = "2020", B2 = "2021", C2 = "Total",
    A3 = 1, B3 = 2, C3 = 3, D3 = "a"
  ), "A1:B1")
)
n <- length(sheets)

put("[Content_Types].xml", c(
  xml,
  '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">',
  '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>',
  '<Default Extension="xml" ContentType="application/xml"/>',
  sprintf('<Override PartName="/xl/workbook.xml" ContentType="%s.sheet.main+xml"/>', ct),
  sprintf('<Override PartName="/xl/worksheets/sheet%d.xml" ContentType="%s.worksheet+xml"/>', seq_len(n), ct),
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
  '<sheets>',
  sprintf('<sheet name="%s" sheetId="%d" r:id="rId%d"/>', names(sheets), seq_len(n), seq_len(n)),
  '</sheets>',
  '</workbook>'
))
put("xl/_rels/workbook.xml.rels", c(
  xml,
  '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">',
  sprintf('<Relationship Id="rId%d" Type="%s/worksheet" Target="worksheets/sheet%d.xml"/>', seq_len(n), rel, seq_len(n)),
  '</Relationships>'
))
for (i in seq_len(n)) {
  put(sprintf("xl/worksheets/sheet%d.xml", i), sheets[[i]])
}

path <- "tests/testthat/sheets/headers.xlsx"
unlink(path)
zip::zip(
  file.path(normalizePath(dirname(path)), basename(path)),
  files = list.files(dir, recursive = TRUE, all.files = TRUE),
  root = dir
)
unlink(dir, recursive = TRUE)
