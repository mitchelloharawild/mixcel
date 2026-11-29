# libxls in mixcel

The files in this directory are libxls (<https://github.com/libxls/libxls>,
BSD 2-clause; see the header of each file and `LICENSE.note`), copied
from readxl 1.6.0.9000 (readxl commit `dec72cd`) and then brought forward
to a later upstream commit.

* readxl vendors libxls v1.6.4, commit `34c7cc6` (as recorded in readxl's
  DESCRIPTION `Note:` field).
* mixcel's base is upstream `93f1ad5` (`v1.6.4-4-g93f1ad5`). The four
  upstream commits after `34c7cc6` were applied as diffs to `xls.c` and
  `xlstool.c` (they applied cleanly with small line offsets):
  * `5bfc669` Grow the `xls_getCSS` buffer as rules are appended
    (`xlstool.c`; the test file and `test.c` parts are not vendored).
  * `ddd6b8c` Zero the XF entries added for BIFF5 records, and keep the
    BIFF5 colour word in `groundcolor` (`xls.c`, `xls_addXF5()`).
  * `0f07eaa` Fuzz `xls_getCSS` too (fuzz harness only; nothing to vendor).
  * `93f1ad5` Bounds-check the fallback index in `xls_getColor`
    (`xlstool.c`).
* readxl's own changes are marked `// --- Start readxl ---` /
  `// --- End readxl ---`: include paths prefixed with `libxls/`, `cran.h`
  masking of `printf`/`fprintf` for R CMD check (in `xlstypes.h`), and the
  `namespace xls` wrapper in `xls.h` (system headers hoisted before the
  namespace).

## mixcel patches

Mark every mixcel change with `/* --- mixcel --- */ ... /* --- end mixcel --- */`
and list it here.

* `xls.c`, `xls_addCell()`, FORMULA record whose cached result is an error
  (`resid == 2`): also set `cell->l = 0xFFFE`. Upstream sets `str = "error"`
  and `d` = error code for both errors and leaves `l = 0xFFFF`, so a `#NULL!`
  error (code 0) cannot be told apart from a string formula whose value is
  `"error"`. `XlsCell::inferType()` uses the marker.
* `xlsstruct.h`, `xlsWorkBook`: new fields `DWORD palette[56]` and
  `WORD palette_count` at the end of the struct. `xls.c`,
  `xls_parseWorkBook()`, `XLS_RECORD_PALETTE` case: store the record's
  colours (`palette[k]` is icv `8 + k` as `0x00RRGGBB`), clamped to 56
  entries and to the record size. Upstream only prints the record in debug
  mode, so custom palettes were lost. The workbook is `calloc`-ed, so
  `palette_count` is 0 when there is no PALETTE record and mixcel falls back
  to the default palette (`src/Styles.h`, `defaultIndexedColors()`).
* `xls.c`, `xls_addCell()`, FORMULA record whose cached result is a Boolean
  (`resid == 1`): also set `cell->l = 0xFFFD`. Upstream sets `str = "bool"`
  and leaves `l = 0xFFFF`, the same as for a string result, so readxl's
  `strncmp(str, "bool", 4)` misread string results such as `"bool"` or
  `"boolean"` as `FALSE`. `XlsCell::inferType()` uses the marker.
* `xlsstruct.h`, `xlsWorkSheet`: new fields `WORD defrowheight`,
  `WORD defrowflags` and `BYTE has_defrowheight` at the end of the struct.
  `xls.c`, `xls_parseWorkSheet()`, `XLS_RECORD_DEFAULTROWHEIGHT` case: store
  the record's flags and height (twips). Upstream only prints it in debug
  mode. mixcel uses it for the height (and default hidden state) of rows that
  have no ROW record (`XlsCellSet::meta()`). The sheet is `calloc`-ed, so
  `has_defrowheight` is 0 without the record.
* Cell comments (BIFF8). `xlsstruct.h`: new types `st_note` (NOTE records:
  `row`, `col`, object `id`, `author`) and `st_txo` (TXO text: object `id`,
  `text`), and fields `notes` and `txos` at the end of `xlsWorkSheet`.
  `xls.c`: new static functions `xls_mx_addNote()` and `xls_mx_addTxo()`;
  in `xls_parseWorkSheet()`, a block before the main `switch` (only for
  BIFF8, `!is5ver`) that tracks the last OBJ record's `ftCmo` (`ot == 0x19`
  is a comment, and its `id`), starts a TXO's text after a comment OBJ
  (`cchText` at offset 10), appends the text of the following CONTINUE
  records (each starts with an `fHighByte` flag: 8-bit characters are
  widened to UTF-16LE, so the text is decoded once with `unicode_decode()`)
  until `cchText` characters are read, and stores NOTE records (the author
  via `get_string()`). A TXO cut short by another record keeps what was
  read. `xls_close_WS()` frees both arrays and their strings. Upstream skips
  these records, so comments were lost. Size checks: every field read is
  within the record; CONTINUE copies are clamped to the remaining `cchText`.
  mixcel joins notes to text on the object id (`XlsCellSet::comments()`).
  BIFF5 NOTE records (text inline, no TXO) are not read.
