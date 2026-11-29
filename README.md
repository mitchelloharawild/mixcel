
<!-- README.md is generated from README.Rmd. Please edit that file -->

# mixcel

<!-- badges: start -->

[![Lifecycle:
experimental](https://img.shields.io/badge/lifecycle-experimental-orange.svg)](https://lifecycle.r-lib.org/articles/stages.html#experimental)
[![R-CMD-check](https://github.com/mitchelloharawild/mixcel/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/mitchelloharawild/mixcel/actions/workflows/R-CMD-check.yaml)
<!-- badges: end -->

Excel files are not data. They are a very persuasive imitation of data.

mixcel reads spreadsheets into R and keeps *everything*: the numbers,
the text pretending to be numbers, the errors, the blanks, the fills,
the fonts, and the comment from someone who left in 2019. Cells are
stored in mixed-type
[vecvec](https://github.com/mitchelloharawild/vecvec) vectors, so each
one keeps its original value, type and formatting for you to inspect and
clean reproducibly in R.

mixcel is in early development, started at [OceaniaR
2026](https://github.com/StatSocAus/oceaniar-2026/issues/12).

## Installation

You can install the development version of mixcel from
[GitHub](https://github.com/mitchelloharawild/mixcel) with:

``` r
# install.packages("pak")
pak::pak("mitchelloharawild/mixcel")
```
