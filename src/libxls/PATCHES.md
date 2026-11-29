# libxls in mixcel

The files in this directory are libxls (<https://github.com/libxls/libxls>,
BSD 2-clause; see the header of each file and `LICENSE.note`), copied
unchanged from readxl 1.6.0.9000 (readxl commit `dec72cd`).

* Upstream: libxls v1.6.4, commit `34c7cc6` (as recorded in readxl's
  DESCRIPTION `Note:` field).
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
