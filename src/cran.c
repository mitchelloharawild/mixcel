// Adapted from readxl (https://github.com/tidyverse/readxl), src/cran.c
// Copyright Posit, PBC. MIT licence; see LICENSE.note.

#include "cran.h"

void Rprintf2(FILE * stream, const char *format, ...) {
  va_list ap;
  va_start(ap, format);
  REvprintf(format, ap);
  va_end(ap);
}
