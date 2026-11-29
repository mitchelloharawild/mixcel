# Hierarchical column names from multi-row headers.
#
# The header block is a `k x p` character matrix of labels (NA = blank) plus
# the merged ranges that touch it, in area-relative 1-based coordinates.
# `header_nodes()` decides which header cells belong together (node ids) and
# `header_tree()` turns the node ids into a tree of column names, which
# `nest_columns()` uses to build a tibble with data frame columns.
#
# Tree format: a list of nodes in column order, where
# * a leaf is  `list(name = <chr1 or NA>, col = <int1>)`, and
# * a group is `list(name = <chr1 or NA>, children = <list of nodes>)`.

# Header cells -> node ids -----------------------------------------------------

# `origin` is the sheet row and column of the block's top-left cell, used to
# name merges in warnings.
#' @noRd
header_nodes <- function(labels, merges, span = "merged", origin = c(1L, 1L)) {
  k <- nrow(labels)
  p <- ncol(labels)
  nodes <- matrix(NA_integer_, k, p)
  node_labels <- character()
  node_row <- integer() # the row each node starts in
  new_node <- function(label, row) {
    node_labels[[length(node_labels) + 1L]] <<- label
    node_row[[length(node_row) + 1L]] <<- row
    length(node_labels)
  }

  # Clip merges to the header block. A merge whose part in the block starts
  # in the last row is a horizontal span originating in row k, which is never
  # applied: the last row always names one column per cell.
  if ("merged" %in% span && !is.null(merges) && nrow(merges) > 0L) {
    m <- merges[merges$last_row >= 1L & merges$first_row <= k &
      merges$last_col >= 1L & merges$first_col <= p, , drop = FALSE]
    m$anchor_in <- m$first_row >= 1L & m$first_col >= 1L
    m$r1 <- pmax(m$first_row, 1L)
    m$r2 <- pmin(m$last_row, k)
    m$c1 <- pmax(m$first_col, 1L)
    m$c2 <- pmin(m$last_col, p)
    m <- m[m$r1 < k, , drop = FALSE]
  } else {
    m <- NULL
  }

  for (r in seq_len(k)) {
    # Parent of each cell in row r: the nearest node above it (0 = none).
    # Spanning is restricted to the run of columns sharing the anchor's parent.
    parent <- vapply(seq_len(p), function(c) {
      above <- nodes[seq_len(r - 1L), c]
      above <- above[!is.na(above)]
      if (length(above)) above[[length(above)]] else 0L
    }, integer(1))
    parent_run <- function(c) {
      same <- parent == parent[[c]]
      lo <- c
      while (lo > 1L && same[[lo - 1L]]) lo <- lo - 1L
      hi <- c
      while (hi < p && same[[hi + 1L]]) hi <- hi + 1L
      c(lo, hi)
    }

    # merged
    for (i in which(m$r1 == r)) {
      a <- m$c1[[i]]
      run <- parent_run(a)
      c2 <- min(m$c2[[i]], run[[2]])
      if (c2 < m$c2[[i]]) {
        ref <- a1_range(
          m$first_row[[i]] + origin[[1]] - 1L, m$first_col[[i]] + origin[[2]] - 1L,
          m$last_row[[i]] + origin[[1]] - 1L, m$last_col[[i]] + origin[[2]] - 1L
        )
        cli::cli_warn(c(
          "Merged header cell {ref} crosses the edge of the header cell above it.",
          "i" = "Treating the cells outside it as not merged."
        ), call = NULL)
      }
      label <- if (m$anchor_in[[i]]) labels[[r, a]] else NA_character_
      nodes[r:m$r2[[i]], a:c2] <- new_node(label, r)
    }

    # every other labelled cell is its own node
    for (c in which(is.na(nodes[r, ]) & !is.na(labels[r, ]))) {
      nodes[r, c] <- new_node(labels[[r, c]], r)
    }
    if (r == k || p < 2L) next

    # repeat: neighbouring nodes that start in this row with the same label
    if ("repeat" %in% span) {
      for (c in 2:p) {
        a <- nodes[r, c - 1L]
        b <- nodes[r, c]
        if (!is.na(a) && !is.na(b) && a != b &&
          node_row[[a]] == r && node_row[[b]] == r &&
          !is.na(node_labels[[a]]) &&
          identical(node_labels[[a]], node_labels[[b]]) &&
          parent[[c]] == parent[[c - 1L]]) {
          nodes[!is.na(nodes) & nodes == b] <- a
        }
      }
    }

    # blank: a blank cell joins the node to its left, within the parent run
    if ("blank" %in% span) {
      for (c in 2:p) {
        if (is.na(nodes[r, c]) && !is.na(nodes[r, c - 1L]) &&
          parent[[c]] == parent[[c - 1L]]) {
          nodes[r, c] <- nodes[r, c - 1L]
        }
      }
    }
  }

  # renumber so that ids are 1..n in the order they appear
  used <- sort(unique(nodes[!is.na(nodes)]))
  nodes[] <- match(nodes, used)
  list(nodes = nodes, labels = node_labels[used])
}

a1_range <- function(r1, c1, r2, c2) {
  paste0(
    cellranger::num_to_letter(c1), r1, ":",
    cellranger::num_to_letter(c2), r2
  )
}

# Node ids -> tree --------------------------------------------------------------

#' @noRd
header_tree <- function(nodes, node_labels) {
  # A column's path is its node ids top to bottom, without blanks, and with a
  # vertical merge counted once.
  paths <- lapply(seq_len(ncol(nodes)), function(j) {
    ids <- nodes[, j]
    ids <- ids[!is.na(ids)]
    if (length(ids)) ids[c(TRUE, diff(ids) != 0L)] else ids
  })

  build <- function(cols, depth) {
    id <- vapply(cols, function(j) {
      if (length(paths[[j]]) >= depth) paths[[j]][[depth]] else NA_integer_
    }, integer(1))
    # runs of equal ids; a column whose path has ended is its own run
    start <- c(TRUE, is.na(id[-1L]) | is.na(id[-length(id)]) |
      id[-1L] != id[-length(id)])
    runs <- split(seq_along(cols), cumsum(start))
    lapply(unname(runs), function(i) {
      x <- id[[i[[1]]]]
      if (is.na(x)) {
        return(list(name = NA_character_, col = cols[[i]]))
      }
      if (length(i) == 1L && length(paths[[cols[[i]]]]) == depth) {
        return(list(name = node_labels[[x]], col = cols[[i]]))
      }
      list(name = node_labels[[x]], children = build(cols[i], depth + 1L))
    })
  }
  if (ncol(nodes) == 0L) list() else build(seq_len(ncol(nodes)), 1L)
}

# Other trees ------------------------------------------------------------------

#' @noRd
flat_tree <- function(p, names = rep(NA_character_, p)) {
  lapply(seq_len(p), function(j) list(name = names[[j]], col = j))
}

# A tree from a nested list of names, e.g.
# `list("Region", Revenue = c("2020", "2021"), list("min", "max"))`:
# unnamed strings are leaves, a named element is a group with that name, and
# an unnamed list is a group without a name.
#' @noRd
col_names_tree <- function(x, p) {
  col <- 0L
  leaves <- function(x) {
    lapply(x, function(nm) {
      col <<- col + 1L
      list(name = nm, col = col)
    })
  }
  children <- function(x, path) {
    if (is.character(x)) {
      return(leaves(unname(x)))
    }
    nms <- names(x)
    if (is.null(nms)) nms <- rep("", length(x))
    out <- list()
    for (i in seq_along(x)) {
      el <- x[[i]]
      named <- !is.na(nms[[i]]) && nzchar(nms[[i]])
      at <- if (named) nms[[i]] else i
      ok <- (is.character(el) || (is.list(el) && !is.data.frame(el))) &&
        length(el) > 0L
      if (!ok) {
        cli::cli_abort(
          c(
            "Each element of {.arg col_names} must be a character vector or a non-empty list.",
            "x" = "Element {.field {paste(c(path, at), collapse = '$')}} is {.obj_type_friendly {el}}."
          ),
          call = NULL
        )
      }
      if (named || is.list(el)) {
        name <- if (named) nms[[i]] else NA_character_
        out[[length(out) + 1L]] <- list(name = name, children = children(el, c(path, at)))
      } else {
        out <- c(out, leaves(unname(el)))
      }
    }
    out
  }
  tree <- children(x, character())
  if (col != p) {
    cli::cli_abort(
      "Sheet has {p} column{?s}, but {.arg col_names} has {col} name{?s}.",
      call = NULL
    )
  }
  tree
}

# Using trees ------------------------------------------------------------------

# Build a tibble with data frame columns from a flat list of columns. Name
# repair runs separately within each group, from the deepest level up.
#' @noRd
nest_columns <- function(cols, tree, .name_repair = "unique") {
  if (length(tree) == 0L) {
    return(tibble::tibble())
  }
  build <- function(nodes) {
    l <- lapply(nodes, function(n) {
      if (is.null(n$children)) cols[[n$col]] else build(n$children)
    })
    names(l) <- vapply(nodes, function(n) n$name, character(1))
    set_mixcel_names(l, .name_repair = .name_repair)
  }
  build(tree)
}

# Flat names: each leaf's path of labels joined by `sep`, blanks left out.
#' @noRd
flatten_tree_names <- function(tree, sep) {
  out <- rep(NA_character_, count_leaves(tree))
  walk <- function(nodes, path) {
    for (n in nodes) {
      if (is.null(n$children)) {
        parts <- c(path, n$name)
        parts <- parts[!is.na(parts)]
        if (length(parts)) out[[n$col]] <<- paste(parts, collapse = sep)
      } else {
        walk(n$children, c(path, n$name))
      }
    }
  }
  walk(tree, character())
  out
}

count_leaves <- function(tree) {
  sum(vapply(tree, function(n) {
    if (is.null(n$children)) 1L else count_leaves(n$children)
  }, integer(1)))
}
