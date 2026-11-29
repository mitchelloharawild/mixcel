# headers.xlsx is built by sheets/make-headers-xlsx.R, which documents the
# layout of each sheet; headers.xls is the same workbook converted by
# LibreOffice.

read_headers <- function(sheet, ..., ext) {
  read_values(test_sheet(paste0("headers.", ext)), sheet = sheet, ...)
}

# names of a tibble with data frame columns, as "a{b, c}, d"
names_str <- function(df) {
  paste(vapply(names(df), function(nm) {
    x <- df[[nm]]
    if (is.data.frame(x)) paste0(nm, "{", names_str(x), "}") else nm
  }, character(1)), collapse = ", ")
}

test_that("merged header rows become data frame columns", {
  for (ext in c("xlsx", "xls")) {
    df <- read_headers("merged", col_rows = 2, ext = ext)
    expect_identical(names_str(df), "Region, Revenue{2020, 2021, 2022}, Costs{2020, 2021}")
    expect_identical(nrow(df), 2L)
    expect_identical(df$Region, c("North", "South"))
    expect_s3_class(df$Revenue, "tbl_df")
    expect_identical(df$Revenue$`2021`, c(12, 9))
    expect_identical(df$Costs$`2020`, c(5, 4))
  }
})

test_that("col_sep gives flat names", {
  for (ext in c("xlsx", "xls")) {
    df <- read_headers("merged", col_rows = 2, col_sep = "_", ext = ext)
    expect_named(df, c(
      "Region", "Revenue_2020", "Revenue_2021", "Revenue_2022",
      "Costs_2020", "Costs_2021"
    ))
    expect_identical(df$Revenue_2022, c(13, 11))

    df <- read_headers("three", col_rows = 3, col_sep = "/", ext = ext)
    expect_identical(names(df)[c(1, 2, 7)], c("id", "Measures/Revenue/2020", "Measures/Costs/2022"))
  }
})

test_that("three header rows nest twice", {
  for (ext in c("xlsx", "xls")) {
    df <- read_headers("three", col_rows = 3, ext = ext)
    expect_identical(
      names_str(df),
      "id, Measures{Revenue{2020, 2021, 2022}, Costs{2020, 2021, 2022}}"
    )
    expect_identical(df$Measures$Costs$`2022`, c(22, 25))
  }
})

test_that("col_span chooses the cues for spanning labels", {
  for (ext in c("xlsx", "xls")) {
    nested <- "Region, Revenue{2020, 2021, 2022}, Costs{2020, 2021}"

    # no merges: without "blank", the upper labels are single columns
    expect_identical(
      names_str(suppressMessages(read_headers("blank", col_rows = 2, ext = ext))),
      "Region, Revenue{2020}, 2021...3, 2022, Costs{2020}, 2021...6"
    )
    df <- read_headers("blank", col_rows = 2, col_span = "blank", ext = ext)
    expect_identical(names_str(df), nested)

    df <- read_headers("repeat", col_rows = 2, col_span = "repeat", ext = ext)
    expect_identical(names_str(df), nested)

    # col_span = character() ignores merges
    df <- suppressMessages(read_headers("merged", col_rows = 2, col_span = character(), ext = ext))
    expect_identical(names_str(df), "Region, Revenue{2020}, 2021...3, 2022, Costs{2020}, 2021...6")
  }
})

test_that("leaves can sit at different depths", {
  for (ext in c("xlsx", "xls")) {
    df <- read_headers("ragged", col_rows = 2, ext = ext)
    expect_identical(names_str(df), "Revenue{2020, 2021}, Total, Notes")
    expect_identical(df$Notes, "a")

    # with "blank", the blank above Total continues Revenue
    df <- read_headers("ragged", col_rows = 2, col_span = c("merged", "blank"), ext = ext)
    expect_identical(names_str(df), "Revenue{2020, 2021, Total}, Notes")
  }
})

test_that("a merge in the last header row does not span", {
  for (ext in c("xlsx", "xls")) {
    df <- suppressMessages(read_headers("crossing", col_rows = 2, ext = ext))
    expect_identical(names_str(df), "A{w, x}, B{...1, z}")
  }
})

test_that("skip, range and col_rows work together", {
  for (ext in c("xlsx", "xls")) {
    nested <- "Region, Revenue{2020, 2021, 2022}, Costs{2020, 2021}"
    df <- read_headers("offset", col_rows = 2, skip = 2, ext = ext)
    expect_identical(names_str(df), nested)
    expect_identical(df$Region, c("North", "South"))

    df <- read_headers("offset", range = "A3:F6", col_rows = 2, ext = ext)
    expect_identical(names_str(df), nested)

    # n_max counts data rows
    df <- read_headers("merged", col_rows = 2, n_max = 1, ext = ext)
    expect_identical(df$Region, "North")

    # a range that cuts through a merge: its label is outside the area
    df <- suppressMessages(read_headers("merged", range = "C1:F4", col_rows = 2, ext = ext))
    expect_identical(names_str(df), "...1{2021, 2022}, Costs{2020, 2021}")
  }
})

test_that("col_rows header rows are dropped with other col_names", {
  for (ext in c("xlsx", "xls")) {
    df <- read_headers(
      "merged",
      col_rows = 2,
      col_names = list("region", revenue = c("y20", "y21", "y22"), costs = list("y20", "y21")),
      ext = ext
    )
    expect_identical(names_str(df), "region, revenue{y20, y21, y22}, costs{y20, y21}")
    expect_identical(df$region, c("North", "South"))

    df <- read_headers("merged", col_rows = 2, col_names = letters[1:6], ext = ext)
    expect_named(df, letters[1:6])
    expect_identical(nrow(df), 2L)

    df <- suppressMessages(read_headers("merged", col_rows = 2, col_names = FALSE, ext = ext))
    expect_identical(nrow(df), 2L)
    expect_identical(df[[1]], c("North", "South"))

    # list col_names with no header rows: every row is data
    df <- read_headers("merged", col_names = list("a", b = letters[1:5]), ext = ext)
    expect_identical(nrow(df), 4L)
  }
})

test_that("one header row is unchanged", {
  for (ext in c("xlsx", "xls")) {
    path <- test_sheet(paste0("headers.", ext))
    expect_identical(
      suppressMessages(read_mixcel(path, "merged")),
      suppressMessages(read_mixcel(path, "merged", col_rows = 1, col_span = c("merged", "blank", "repeat")))
    )
    expect_named(
      suppressMessages(read_mixcel(path, "merged")),
      c("Region", "Revenue", "...3", "...4", "Costs", "...6")
    )
  }
})

test_that("name repair runs within each data frame column", {
  path <- test_sheet("headers.xlsx")
  df <- read_mixcel(path, "merged", col_rows = 2, .name_repair = "universal_quiet")
  expect_identical(names_str(df), "Region, Revenue{...2020, ...2021, ...2022}, Costs{...2020, ...2021}")
  df <- suppressMessages(read_mixcel(
    path, "merged", col_rows = 2,
    col_names = list("a", b = c("x", "x", "y"), b = c("x", "y"))
  ))
  expect_identical(names_str(df), "a, b...2{x...1, x...2, y}, b...3{x, y}")
})

test_that("invalid col_* arguments are errors", {
  path <- test_sheet("headers.xlsx")
  expect_snapshot(error = TRUE, {
    read_mixcel(path, col_rows = 0)
    read_mixcel(path, col_rows = -1)
    read_mixcel(path, col_span = "merge")
    read_mixcel(path, col_sep = c("_", "."))
    read_mixcel(path, range = "A1:F2", col_rows = 3)
    read_mixcel(path, col_rows = 2, col_names = list("a", b = c("x", "y")))
    read_mixcel(path, col_names = list("a", b = 1))
    read_mixcel(path, col_names = data.frame(a = 1))
  })
})
