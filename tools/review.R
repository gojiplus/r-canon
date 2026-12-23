#!/usr/bin/env Rscript

# An advisory review of one package. Keep CI's canonical .lintr independent.
qualified_call_linter <- function(path) {
  dependencies <- desc::desc_get_deps(file.path(path, "DESCRIPTION"))
  optional <- dependencies$package[dependencies$type %in% c("Suggests", "Enhances")]
  imports <- parseNamespaceFile(basename(path), dirname(path))$imports
  imported <- unlist(lapply(imports, function(entry) {
    if (is.list(entry) && length(entry) == 2L) paste(entry[[1L]], entry[[2L]], sep = "::")
  }))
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

review_linters <- function(path) {
  short_names <- "res|nms|txt|attrs|cats|tmp|req|resp"
  history <- "new|old|final|fixed|recovery|v[0-9]+"
  naming <- list(
    qualified_call_linter = qualified_call_linter(path),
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
  production <- lapply(naming, function(rule) {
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
