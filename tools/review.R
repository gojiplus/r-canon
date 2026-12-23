#!/usr/bin/env Rscript

# An advisory review of one package. Keep CI's canonical .lintr independent.
review_imports <- function(path) {
  dependencies <- desc::desc_get_deps(file.path(path, "DESCRIPTION"))
  optional <- dependencies$package[dependencies$type %in% c("Suggests", "Enhances")]
  imports <- parseNamespaceFile(basename(path), dirname(path))$imports
  imported <- unlist(lapply(imports, function(entry) {
    if (is.list(entry) && length(entry) == 2L) paste(entry[[1L]], entry[[2L]], sep = "::")
  }))
  list(optional = optional, imported = imported)
}

qualified_call_linter <- function(imports) {
  optional <- imports$optional
  imported <- imports$imported
  lintr::Linter(linter_level = "file", function(source_expression) {
    calls <- xml2::xml_find_all(
      source_expression$full_xml_parsed_content,
      "//expr[NS_GET and SYMBOL_PACKAGE and SYMBOL_FUNCTION_CALL]"
    )
    packages <- xml2::xml_text(xml2::xml_find_first(calls, "./SYMBOL_PACKAGE"))
    functions <- xml2::xml_text(xml2::xml_find_first(calls, "./SYMBOL_FUNCTION_CALL"))
    qualified <- paste(packages, functions, sep = "::")
    already_imported <- qualified %in% imported
    assertion <- packages == "checkmate" & startsWith(functions, "assert_")
    review <- !packages %in% optional & (already_imported | assertion)
    messages <- ifelse(
      already_imported,
      paste0("Already imported. Use ", functions, "() unless shadowed."),
      paste0("Add @importFrom checkmate ", functions, " and use the bare call.")
    )
    lintr::xml_nodes_to_lints(calls[review], source_expression, messages[review])
  })
}

count_tolerance_linter <- function(imports) {
  prefixes <- c("assert", "test", "check")
  checks <- outer(prefixes, c("_count", "_int", "Count", "Int"), paste0)
  vectors <- outer(prefixes, c("_integerish", "Integerish"), paste0)
  lintr::Linter(linter_level = "file", function(source_expression) {
    # Extra positional arguments or forwarded dots can supply a tolerance.
    calls <- xml2::xml_find_all(
      source_expression$full_xml_parsed_content,
      paste0(
        "//expr[expr[1]/SYMBOL_FUNCTION_CALL and OP-LEFT-PAREN",
        " and not(SYMBOL_SUB = 'tol' or expr/SYMBOL = '...')",
        " and count(OP-COMMA) <= count(EQ_SUB)]"
      )
    )
    functions <- xml2::xml_text(xml2::xml_find_first(calls, "./expr[1]/SYMBOL_FUNCTION_CALL"))
    packages <- xml2::xml_text(xml2::xml_find_first(calls, "./expr[1]/SYMBOL_PACKAGE"))
    imported <- paste0("checkmate::", functions) %in% imports$imported
    identified <- ifelse(is.na(packages), imported, packages == "checkmate")
    length_one <- xml2::xml_find_first(
      calls, "./SYMBOL_SUB[. = 'len']/following-sibling::expr[1]/NUM_CONST"
    )
    scalar_vector <- functions %in% vectors &
      xml2::xml_text(length_one) %in% c("1", "1L")
    lintr::xml_nodes_to_lints(
      calls[identified & (functions %in% checks | scalar_vector)], source_expression,
      "Default tolerance accepts near integers. Use tol = 0 for exact counts and indexes."
    )
  })
}

# Only flag a direct first use of a count argument. An earlier use might
# validate the argument, and conversions of arbitrary data are often intended.
count_coercion_linter <- function() {
  counts <- c("n", "k", "limit", "values", "year", "folds", "iterations", "batch_size",
              "max_results", "start_index", "position", "mc_iterations")
  lintr::Linter(linter_level = "file", function(source_expression) {
    calls <- xml2::xml_find_all(
      source_expression$full_xml_parsed_content,
      paste0(
        "//expr[expr[1]/SYMBOL_FUNCTION_CALL = 'as.integer' and OP-LEFT-PAREN",
        " and (not(expr[1]/SYMBOL_PACKAGE) or expr[1]/SYMBOL_PACKAGE = 'base')",
        " and expr[2]/SYMBOL and not(OP-COMMA) and ancestor::expr[FUNCTION]]"
      )
    )
    first_use <- vapply(calls, function(call) {
      symbol <- xml2::xml_find_first(call, "./expr[2]/SYMBOL")
      name <- xml2::xml_text(symbol)
      if (!name %in% counts && !startsWith(name, "n_")) return(FALSE)
      fn <- xml2::xml_find_first(call, "ancestor::expr[FUNCTION][1]")
      if (!name %in% xml2::xml_text(xml2::xml_find_all(fn, "./SYMBOL_FORMALS"))) return(FALSE)
      uses <- xml2::xml_find_all(fn, ".//SYMBOL")
      first <- uses[xml2::xml_text(uses) == name][[1L]]
      identical(xml2::xml_path(first), xml2::xml_path(symbol))
    }, logical(1))
    lintr::xml_nodes_to_lints(
      calls[first_use], source_expression,
      "Direct integer conversion can truncate a count. Validate before converting."
    )
  })
}

review_linters <- function(path) {
  short_names <- "res|nms|txt|attrs|cats|tmp|req|resp"
  history <- "new|old|final|fixed|recovery|v[0-9]+"
  imports <- review_imports(path)
  production_rules <- list(
    qualified_call_linter = qualified_call_linter(imports),
    count_tolerance_linter = count_tolerance_linter(imports),
    count_coercion_linter = count_coercion_linter(),
    object_name_linter = lintr::object_name_linter(styles = "snake_case"),
    abbreviation_linter = lintr::object_name_linter(
      regexes = c("descriptive words" = paste0("^(?!(", short_names, ")$).*"))
    ),
    history_linter = lintr::object_name_linter(
      regexes = c("meaningful suffixes" = paste0("^(?!.*_(", history, ")$).*"))
    )
  )
  # Test doubles can require exact argument names, e.g. httr2's req.
  source_dir <- paste0(file.path(path, "R"), "/")
  production <- lapply(production_rules, function(rule) {
    lintr::Linter(linter_level = "file", function(source_expression) {
      filename <- normalizePath(source_expression$filename, winslash = "/")
      if (!startsWith(filename, source_dir)) return(list())
      rule(source_expression)
    })
  })
  c(production, list(
    object_usage_linter = lintr::object_usage_linter(),
    unreachable_code_linter = lintr::unreachable_code_linter(),
    unused_import_linter = lintr::unused_import_linter()
  ))
}

load_checkout <- function(path) {
  # object_usage_linter resolves calls in getNamespace(package). Without
  # the checkout this can silently inspect a different installed release.
  tryCatch({
    pkgload::load_all(
      path, attach = FALSE, compile = FALSE, helpers = FALSE,
      attach_testthat = FALSE, quiet = TRUE, warn_conflicts = FALSE
    )
    TRUE
  }, error = function(error) {
    message("Could not load checkout. Checking only unused locals for object usage.\n",
            conditionMessage(error))
    FALSE
  })
}

review_package <- function(path = ".") {
  path <- normalizePath(path, winslash = "/", mustWork = TRUE)
  description <- file.path(path, "DESCRIPTION")
  if (!file.exists(description) || is.na(read.dcf(description, fields = "Package")[1L, 1L]) ||
        !dir.exists(file.path(path, "R"))) {
    stop("Expected an R package root with DESCRIPTION and R/ at ", path)
  }
  if (packageVersion("lintr") < "3.4.0" || packageVersion("goodpractice") < "1.2.0") {
    stop("Install lintr >= 3.4.0 and goodpractice >= 1.2.0.")
  }

  cat("Advisory review of ", path, "\n", sep = "")
  loaded <- load_checkout(path)
  findings <- lintr::lint_package(
    path, linters = review_linters(path), parse_settings = FALSE,
    exclusions = list(
      "R/RcppExports.R", "tests/testthat/_fixtures",
      "tests/testthat.R" = list(unused_import_linter = Inf)
    )
  )
  if (!loaded) {
    keep <- vapply(findings, function(finding) {
      finding$linter != "object_usage_linter" || startsWith(finding$message, "local variable ")
    }, logical(1))
    findings <- structure(findings[keep], class = "lints")
  }
  print(findings)
  checks <- c("complexity_unused_internal", "duplicate_function_bodies")
  audit <- goodpractice::gp(path = path, checks = checks)
  results <- goodpractice::results(audit)
  print(results)
  for (check in goodpractice::failed_positions(audit)) {
    for (position in check) {
      cat(position$filename, ":", position$line_number, " ", position$line, "\n", sep = "")
    }
  }
  if (!setequal(results$check, checks) || anyNA(results$passed)) {
    stop("Package review incomplete. Check the goodpractice results above.")
  }
  if (any(vapply(findings, function(finding) finding$type == "error", logical(1)))) {
    stop("Package review incomplete. Check the lint errors above.")
  }
  cat("Review names in context. Verify usage and duplication before deleting code.\n")
  invisible(list(lints = findings, checks = results))
}

if (sys.nframe() == 0L) {
  arguments <- commandArgs(trailingOnly = TRUE)
  if (length(arguments) > 1L) stop("Usage: Rscript tools/review.R [package-directory]")
  review_package(if (length(arguments)) arguments[[1L]] else ".")
}
