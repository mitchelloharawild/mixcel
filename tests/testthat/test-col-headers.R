# Header grids: one character vector per header row, "" = blank.
grid <- function(...) {
  rows <- list(...)
  m <- do.call(rbind, rows)
  m[m == ""] <- NA_character_
  m
}

# Merges as (first_row, first_col, last_row, last_col) quadruples.
mg <- function(...) {
  x <- matrix(as.integer(c(...)), ncol = 4, byrow = TRUE)
  data.frame(first_row = x[, 1], first_col = x[, 2], last_row = x[, 3], last_col = x[, 4])
}
no_merges <- mg()[0, ]

# A compact string for a tree: groups are `name{...}`, NA names are `NA`.
tree_str <- function(tree) {
  paste(vapply(tree, function(n) {
    nm <- if (is.na(n$name)) "NA" else n$name
    if (is.null(n$children)) nm else paste0(nm, "{", tree_str(n$children), "}")
  }, character(1)), collapse = ", ")
}

tree_of <- function(labels, merges = no_merges, span = "merged") {
  h <- header_nodes(labels, merges, span)
  header_tree(h$nodes, h$labels)
}

leaf_cols <- function(tree) {
  unlist(lapply(tree, function(n) if (is.null(n$children)) n$col else leaf_cols(n$children)))
}

classic <- grid(
  c("Region", "Revenue", "", "", "Costs", ""),
  c("", "2020", "2021", "2022", "2020", "2021")
)
classic_merges <- mg(1, 1, 2, 1, 1, 2, 1, 4, 1, 5, 1, 6)

test_that("a single header row gives flat names", {
  labels <- grid(c("a", "", "a", "a", "b"))
  flat <- flat_tree(5, labels[1, ])
  expect_identical(tree_of(labels), flat)
  expect_identical(
    tree_of(labels, mg(1, 1, 1, 2, 1, 4, 1, 5), span = c("merged", "blank", "repeat")),
    flat
  )
  # also with a merge coming from outside the area
  expect_identical(tree_of(labels, mg(0, 0, 1, 5), span = "merged"), flat)
  expect_identical(tree_of(grid(c("x", "y"))), list(
    list(name = "x", col = 1L), list(name = "y", col = 2L)
  ))
})

test_that("the classic two-row header", {
  tree <- tree_of(classic, classic_merges)
  expect_identical(tree_str(tree), "Region, Revenue{2020, 2021, 2022}, Costs{2020, 2021}")
  expect_identical(leaf_cols(tree), 1:6)
  # Region's lower cell just blank, not merged
  expect_identical(
    tree_str(tree_of(classic, mg(1, 2, 1, 4, 1, 5, 1, 6))),
    "Region, Revenue{2020, 2021, 2022}, Costs{2020, 2021}"
  )
  # without merges (or cues) nothing is grouped across columns
  expect_identical(
    tree_str(tree_of(classic, no_merges)),
    "Region, Revenue{2020}, 2021, 2022, Costs{2020}, 2021"
  )
  # node ids are cells, so `2020` under Revenue and Costs are different nodes
  h <- header_nodes(classic, classic_merges)
  expect_identical(h$nodes[1, ], c(1L, 2L, 2L, 2L, 3L, 3L))
  expect_false(h$nodes[2, 2] == h$nodes[2, 5])
})

test_that("three levels", {
  labels <- grid(
    c("Id", "Sales", "", "", ""),
    c("", "North", "", "South", ""),
    c("", "Q1", "Q2", "Q1", "Q2")
  )
  merges <- mg(1, 1, 3, 1, 1, 2, 1, 5, 2, 2, 2, 3, 2, 4, 2, 5)
  expect_identical(
    tree_str(tree_of(labels, merges)),
    "Id, Sales{North{Q1, Q2}, South{Q1, Q2}}"
  )
  expect_identical(
    tree_str(tree_of(labels, no_merges, "blank")),
    "Id, Sales{North{Q1, Q2}, South{Q1, Q2}}"
  )
})

test_that("blank cells don't fill past the edge of their parent", {
  labels <- grid(c("Revenue", "", "Notes"), c("2020", "2021", ""))
  expect_identical(tree_str(tree_of(labels, span = "blank")), "Revenue{2020, 2021}, Notes")
})

test_that("blank cells in the top row join the group only with 'blank'", {
  labels <- grid(c("Revenue", "", "", ""), c("2020", "2021", "2022", "Total"))
  expect_identical(
    tree_str(tree_of(labels, span = "blank")),
    "Revenue{2020, 2021, 2022, Total}"
  )
  expect_identical(
    tree_str(tree_of(labels, mg(1, 1, 1, 3))),
    "Revenue{2020, 2021, 2022}, Total"
  )
  # the last row is never filled
  labels <- grid(c("A", "", ""), c("x", "", "y"))
  expect_identical(tree_str(tree_of(labels, span = "blank")), "A{x, NA, y}")
})

test_that("'repeat' joins neighbouring cells with the same label", {
  labels <- grid(
    c("Revenue", "Revenue", "Revenue", "Costs", "Costs"),
    c("2020", "2021", "2021", "2020", "2021")
  )
  expect_identical(
    tree_str(tree_of(labels, span = "repeat")),
    "Revenue{2020, 2021, 2021}, Costs{2020, 2021}"
  )
  # not without it
  expect_identical(
    tree_str(tree_of(labels)),
    "Revenue{2020}, Revenue{2021}, Revenue{2021}, Costs{2020}, Costs{2021}"
  )
  # nor across a parent's edge
  labels <- grid(c("A", "B"), c("x", "x"), c("1", "2"))
  expect_identical(
    tree_str(tree_of(labels, span = c("repeat", "blank"))),
    "A{x{1}}, B{x{2}}"
  )
})

test_that("merges crossing their parent's edge are clipped with a warning", {
  labels <- grid(
    c("Revenue", "", "", "Costs", ""),
    c("2020", "", "", "", "2021"),
    c("a", "b", "c", "d", "e")
  )
  merges <- mg(1, 1, 1, 3, 1, 4, 1, 5, 2, 1, 2, 4)
  expect_warning(
    tree <- tree_of(labels, merges),
    "row 2, columns 1-4 crosses the edge"
  )
  expect_identical(tree_str(tree), "Revenue{2020{a, b, c}}, Costs{d, 2021{e}}")
})

test_that("merges with an anchor outside the area give unnamed groups", {
  labels <- grid(c("", "", "Other"), c("x", "y", "z"))
  expect_identical(
    tree_str(tree_of(labels, mg(0, 0, 1, 2))),
    "NA{x, y}, Other{z}"
  )
  expect_identical(
    tree_str(tree_of(labels, mg(1, -1, 1, 2))),
    "NA{x, y}, Other{z}"
  )
})

test_that("merges running below the header are clipped", {
  labels <- grid(c("Region", "Revenue", ""), c("", "2020", "2021"))
  expect_identical(
    tree_str(tree_of(labels, mg(1, 1, 10, 1, 1, 2, 1, 3))),
    "Region, Revenue{2020, 2021}"
  )
  # a merge anchored in the data rows is ignored
  expect_identical(
    tree_str(tree_of(labels, mg(3, 1, 4, 3, 1, 2, 1, 3))),
    "Region, Revenue{2020, 2021}"
  )
})

test_that("single-child groups, unnamed leaves and empty paths", {
  labels <- grid(c("Revenue", "Costs"), c("2020", "2020"))
  expect_identical(tree_str(tree_of(labels)), "Revenue{2020}, Costs{2020}")

  labels <- grid(c("Range", "", "x"), c("", "", "y"))
  tree <- tree_of(labels, mg(1, 1, 1, 2))
  expect_identical(tree_str(tree), "Range{NA, NA}, x{y}")
  expect_identical(leaf_cols(tree), 1:3)

  # a group with a leaf that has no deeper label
  labels <- grid(c("A", "", ""), c("x", "y", ""))
  expect_identical(tree_str(tree_of(labels, mg(1, 1, 1, 3))), "A{x, y, NA}")

  # an all-blank column, and a column labelled only lower down
  labels <- grid(c("A", "", ""), c("x", "", "Total"))
  expect_identical(tree_str(tree_of(labels)), "A{x}, NA, Total")
})

test_that("col_names_tree() reads nested lists", {
  x <- list("Region", Revenue = c("2020", "2021", "2022"), Costs = list("2020", "2021"), list("min", "max"))
  tree <- col_names_tree(x, 8)
  expect_identical(
    tree_str(tree),
    "Region, Revenue{2020, 2021, 2022}, Costs{2020, 2021}, NA{min, max}"
  )
  expect_identical(leaf_cols(tree), 1:8)
  expect_identical(
    tree_str(col_names_tree(list(c("a", NA), "", G = list(H = "x")), 4)),
    "a, NA, , G{H{x}}"
  )
  # empty names count as unnamed
  x <- list("a", "b")
  names(x) <- c("", NA)
  expect_identical(tree_str(col_names_tree(x, 2)), "a, b")
  expect_identical(col_names_tree(list(), 0), list())

  expect_error(col_names_tree(x, 3), "has 3 columns, but `col_names` has 2 names")
  expect_error(col_names_tree(list("a", 1), 2), "Element 2 is a number")
  expect_error(col_names_tree(list(A = list()), 0), "A")
  expect_error(col_names_tree(list(A = list(B = NULL)), 0), "Element A\\$B is NULL")
  expect_error(col_names_tree(list(character()), 0), "must be a character vector")
})

test_that("nest_columns() builds data frame columns", {
  tree <- tree_of(classic, classic_merges)
  cols <- lapply(1:6, function(i) c(i, i + 10))
  df <- nest_columns(cols, tree)
  expect_identical(names(df), c("Region", "Revenue", "Costs"))
  expect_s3_class(df$Revenue, "tbl_df")
  expect_identical(names(df$Revenue), c("2020", "2021", "2022"))
  expect_identical(df$Costs$`2021`, c(6, 16))
  expect_identical(nrow(df), 2L)

  # 0-row columns
  df0 <- nest_columns(lapply(1:6, function(i) double()), tree)
  expect_identical(nrow(df0), 0L)
  expect_identical(names(df0$Costs), c("2020", "2021"))

  expect_identical(nest_columns(list(), list()), tibble::tibble())
})

test_that("nest_columns() repairs names within each group", {
  tree <- col_names_tree(list(A = c("x", "x", NA), B = c("x", "y"), "A"), 6)
  df <- suppressMessages(nest_columns(as.list(1:6), tree))
  expect_identical(names(df), c("A...1", "B", "A...3"))
  expect_identical(names(df$A...1), c("x...1", "x...2", "...3"))
  expect_identical(names(df$B), c("x", "y"))

  df <- nest_columns(as.list(1:6), tree, .name_repair = "minimal")
  expect_identical(names(df), c("A", "B", "A"))
  expect_identical(names(df[[1]]), c("x", "x", ""))

  df <- nest_columns(as.list(1:3), col_names_tree(list(A = c("x", "y"), "z"), 3), .name_repair = NULL)
  expect_identical(names(df), c("A", "z"))
  expect_error(nest_columns(as.list(1:2), flat_tree(2, c("x", "x")), .name_repair = NULL))
})

test_that("flatten_tree_names() joins label paths", {
  tree <- tree_of(classic, classic_merges)
  expect_identical(
    flatten_tree_names(tree, "_"),
    c("Region", "Revenue_2020", "Revenue_2021", "Revenue_2022", "Costs_2020", "Costs_2021")
  )
  tree <- col_names_tree(list(NA_character_, list("a", NA_character_), B = NA_character_), 4)
  expect_identical(flatten_tree_names(tree, "."), c(NA, "a", NA, "B"))
  expect_identical(flatten_tree_names(list(), "_"), character())
})
