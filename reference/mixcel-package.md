# mixcel: Read Excel Cells with Their Types, Formatting and Metadata

Read spreadsheets into R without losing information. Each cell keeps its
original value, type (number, text, date, error, blank) and formatting
(fills, fonts, comments) in mixed-type vectors, so messy spreadsheets
can be inspected and cleaned reproducibly in R. Supports '.xls' via the
embedded 'libxls' C library <https://github.com/libxls/libxls> and
'.xlsx' via the embedded 'RapidXML' C++ library
<https://rapidxml.sourceforge.net/>. The reader is adapted from the
'readxl' package.

## See also

Useful links:

- <https://pkg.mitchelloharawild.com/mixcel/>

- <https://github.com/mitchelloharawild/mixcel>

- Report bugs at <https://github.com/mitchelloharawild/mixcel/issues>

## Author

**Maintainer**: Mitchell O'Hara-Wild <mail@mitchelloharawild.com>
([ORCID](https://orcid.org/0000-0001-6729-7695))

Authors:

- Mitchell O'Hara-Wild <mail@mitchelloharawild.com>
  ([ORCID](https://orcid.org/0000-0001-6729-7695))

Other contributors:

- Posit, PBC (Copyright holder of R and C++ code adapted from the readxl
  package) \[copyright holder\]

- Hadley Wickham (Author of readxl code adapted in mixcel)
  \[contributor\]

- Jennifer Bryan (Author of readxl code adapted in mixcel)
  \[contributor\]

- Marcin Kalicinski (Author of included RapidXML code) \[contributor,
  copyright holder\]

- Komarov Valery (Author of included libxls code) \[contributor,
  copyright holder\]

- Christophe Leitienne (Author of included libxls code) \[contributor,
  copyright holder\]

- Bob Colbert (Author of included libxls code) \[contributor, copyright
  holder\]

- David Hoerl (Author of included libxls code) \[contributor, copyright
  holder\]

- Evan Miller (Author of included libxls code) \[contributor, copyright
  holder\]
