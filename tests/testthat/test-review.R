source(file.path("..", "..", "tools", "review.R"), local = TRUE)

review_fixture <- function(path) {
  dir.create(file.path(path, "R"), recursive = TRUE)
  writeLines(c(
    "Package: reviewdemo", "Version: 0.1.0", "Title: Code Review Fixture",
    "Description: A small package for testing.", "License: MIT",
    "Imports: stats, checkmate", "Suggests: testthat"
  ), file.path(path, "DESCRIPTION"))
  writeLines(c("export(get_value)", "export(read_value)", "importFrom(stats, median, sd)"),
             file.path(path, "NAMESPACE"))
  normalizePath(path, winslash = "/")
}

testthat::test_that("naming review checks assignments and arguments, not strings or fields", {
  path <- review_fixture(tempfile())
  on.exit(unlink(path, recursive = TRUE))
  rules <- review_linters(path)[c("abbreviation_linter", "history_linter", "object_name_linter")]
  code <- c(
    "get_value <- function(req, resp) {",
    "  res <- req", "  nms <- resp", "  txt <- res", "  attrs <- txt",
    "  cats <- attrs", "  tmp <- cats", "  input_final <- tmp", "  input_v2 <- tmp",
    "  mixedCase <- tmp", "  result <- list(res = 'tmp', new = req$resp)",
    "  result$attrs <- 'text_final' # cats", "  return(result)", "}"
  )
  writeLines(code, file.path(path, "R", "naming.R"))
  dir.create(file.path(path, "tests"))
  writeLines("mock <- function(req) req", file.path(path, "tests", "mock.R"))
  findings <- lintr::lint_package(path, linters = rules)
  rules_found <- vapply(findings, function(x) x$linter, character(1))
  testthat::expect_equal(sum(rules_found == "abbreviation_linter"), 8)
  testthat::expect_equal(sum(rules_found == "history_linter"), 2)
  testthat::expect_equal(sum(rules_found == "object_name_linter"), 1)
  testthat::expect_false(any(vapply(findings, function(x) x$line_number >= 11, logical(1))))
})

testthat::test_that("review flags exact imports and required checkmate assertions", {
  path <- review_fixture(tempfile())
  on.exit(unlink(path, recursive = TRUE))
  dir.create(file.path(path, "tests"))
  code <- c(
    "get_value <- function(value) {",
    "  stats::median(value)", "  stats::sd(value)", "  stats::quantile(value)",
    "  checkmate::assert_string(value)", "  checkmate::test_string(value)",
    "  testthat::expect_true(TRUE)", "  'stats::median(value)'", "}"
  )
  writeLines(code, file.path(path, "R", "data.R"))
  writeLines(code, file.path(path, "tests", "example.R"))
  check_calls <- function() {
    lintr::lint_package(path, linters = review_linters(path)["qualified_call_linter"])
  }
  hits <- check_calls()
  testthat::expect_equal(vapply(hits, function(x) x$line_number, integer(1)), c(2L, 3L, 5L))
  testthat::expect_match(hits[[3]]$message, "@importFrom checkmate assert_string")

  description <- file.path(path, "DESCRIPTION")
  lines <- sub("stats, checkmate", "stats", readLines(description))
  writeLines(sub("Suggests: testthat", "Suggests: checkmate, testthat", lines), description)
  testthat::expect_length(check_calls(), 2L)
})

testthat::test_that("dead code and duplicate findings are advisory and name their locations", {
  path <- review_fixture(tempfile())
  on.exit(unlink(path, recursive = TRUE))
  body <- c("  value <- 1", "  value + 1", "}")
  writeLines(c("get_value <- function() {", body), file.path(path, "R", "first.R"))
  writeLines(c(
    "read_value <- function() {", body,
    "discard <- function() {", "  unused <- 1", "  return(2)", "  print(3)", "}"
  ), file.path(path, "R", "second.R"))
  output <- capture.output(audit <- review_package(path))
  testthat::expect_true(any(grepl("discard", output)))
  testthat::expect_false(any(audit$checks$passed))
  rules <- vapply(audit$lints, function(x) x$linter, character(1))
  testthat::expect_true(all(c("unreachable_code_linter", "object_usage_linter") %in% rules))

  writeLines("read_value <- function() 2", file.path(path, "R", "second.R"))
  invisible(capture.output(clean <- review_package(path)))
  testthat::expect_true(all(clean$checks$passed))
  testthat::expect_length(clean$lints, 0L)
  testthat::expect_error(review_package(file.path(path, "R")), "package root")
})

testthat::test_that("unused attachments skip only the common test runner", {
  path <- review_fixture(tempfile())
  on.exit(unlink(path, recursive = TRUE))
  dir.create(file.path(path, "tests", "testthat"), recursive = TRUE)
  writeLines("library(stats)", file.path(path, "tests", "testthat.R"))
  writeLines("library(stats)", file.path(path, "tests", "testthat", "test-example.R"))
  writeLines("get_value <- function(x) x", file.path(path, "R", "value.R"))
  writeLines("read_value <- function() 1", file.path(path, "R", "reader.R"))
  invisible(capture.output(audit <- review_package(path)))
  testthat::expect_length(audit$lints, 1L)
  testthat::expect_identical(audit$lints[[1]]$linter, "unused_import_linter")
  testthat::expect_identical(basename(audit$lints[[1]]$filename), "test-example.R")
})

testthat::test_that("resolve local helpers and imports while catching real mistakes", {
  path <- review_fixture(tempfile())
  on.exit(unlink(path, recursive = TRUE))
  cat("importFrom(tools, file_ext)\n", file = file.path(path, "NAMESPACE"), append = TRUE)
  writeLines("read_value <- function(path) file_ext(path)", file.path(path, "R", "reader.R"))
  writeLines(c(
    "get_value <- function(path) {", "  unused <- 1", "  missing_helper(read_value(path))", "}"
  ), file.path(path, "R", "first.R"))
  invisible(capture.output(audit <- review_package(path)))
  usage <- Filter(function(x) x$linter == "object_usage_linter", audit$lints)
  messages <- vapply(usage, function(x) x$message, character(1))
  testthat::expect_true(any(grepl("unused", messages)))
  testthat::expect_true(any(grepl("missing_helper", messages)))
  testthat::expect_false(any(grepl("read_value|file_ext", messages)))
})

testthat::test_that("a failed package load preserves unused locals without stale call warnings", {
  path <- review_fixture(tempfile())
  on.exit(unlink(path, recursive = TRUE))
  writeLines(c(
    "stop('simulated missing native library')",
    "get_value <- function() {", "  unused <- 1", "  read_value()", "}"
  ), file.path(path, "R", "first.R"))
  writeLines("read_value <- function() 1", file.path(path, "R", "reader.R"))
  testthat::expect_message(
    invisible(capture.output(audit <- review_package(path))),
    "Could not load checkout"
  )
  usage <- Filter(function(x) x$linter == "object_usage_linter", audit$lints)
  testthat::expect_length(usage, 1L)
  testthat::expect_match(usage[[1]]$message, "unused")
})

testthat::test_that("count checks flag implicit tolerance only in identified checkmate calls", {
  path <- review_fixture(tempfile())
  on.exit(unlink(path, recursive = TRUE))
  cat("importFrom(checkmate, assert_count, test_int)\n",
      file = file.path(path, "NAMESPACE"), append = TRUE)
  code <- c(
    "assert_count(limit, positive = TRUE)",
    "test_int(index)",
    "checkmate::check_int(x = index, lower = 1)",
    "assert_count(limit, tol = 0)",
    "test_int(index, tol = measurement_error)",
    "checkmate::assert_count(limit, FALSE, TRUE, 0)",
    "other::assert_count(limit)",
    "assert_int(index)",
    "checkmate::assert_number(timeout)",
    "assert_count(limit, ...)",
    "'assert_count(limit)'",
    "assert_count(length(values), positive = TRUE)",
    "checkmate::assert_integerish(n, len = 1L)",
    "checkmate::test_integerish(n, len = 1, lower = 1)",
    "checkmate::test_integerish(values, len = 2)",
    "checkmate::test_integerish(values)",
    "checkmate::test_integerish(n, len = 1, tol = 0)"
  )
  writeLines(code, file.path(path, "R", "input.R"))
  dir.create(file.path(path, "tests"))
  writeLines(code, file.path(path, "tests", "mock.R"))
  rules <- review_linters(path)["count_tolerance_linter"]
  hits <- lintr::lint_package(path, linters = rules)
  testthat::expect_equal(vapply(hits, function(x) x$line_number, integer(1)), c(1L, 2L, 3L, 12L, 13L, 14L))
  testthat::expect_match(hits[[1L]]$message, "tol = 0")
})

testthat::test_that("exact counts accept both R numeric types and reject nearby fractions", {
  valid <- function(value) checkmate::test_count(value, positive = TRUE, tol = 0)
  testthat::expect_true(valid(2))
  testthat::expect_true(valid(2L))
  testthat::expect_true(checkmate::test_count(2 + 1e-9))
  invalid <- list(2 - 1e-9, 2 + 1e-9, 0, -1, Inf, NA, NULL, "2", c(2, 3))
  testthat::expect_false(any(vapply(invalid, valid, logical(1))))
})

testthat::test_that("checkmate camel case aliases get the same tolerance advisory", {
  path <- review_fixture(tempfile())
  on.exit(unlink(path, recursive = TRUE))
  cat("importFrom(checkmate, assertCount, testInt)\n",
      file = file.path(path, "NAMESPACE"), append = TRUE)
  writeLines(c(
    "assertCount(k, positive = TRUE)", "testInt(year)",
    "checkmate::checkIntegerish(n, len = 1L)", "checkmate::assertInt(index)",
    "assertCount(k, tol = 0)", "other::testInt(n)", "checkmate::checkIntegerish(x, len = 2)"
  ), file.path(path, "R", "input.R"))
  hits <- lintr::lint_package(path, linters = review_linters(path)["count_tolerance_linter"])
  testthat::expect_equal(vapply(hits, function(x) x$line_number, integer(1)), 1:4)
})

testthat::test_that("direct first conversions of count arguments are advisory", {
  path <- review_fixture(tempfile())
  on.exit(unlink(path, recursive = TRUE))
  writeLines(c(
    "fit <- function(k) as.integer(k)",
    "sample_rows <- function(values) list(rows = base::as.integer(values))",
    "run <- function(n_items) as.integer(n_items)",
    "check <- function(k) { checkmate::assert_count(k, tol = 0); as.integer(k) }",
    "other <- function(k) other::as.integer(k)",
    "labels <- function(x) as.integer(x)",
    "derived <- function(k) as.integer(length(k))",
    "local <- function() as.integer(k)",
    "as.integer(n)"
  ), file.path(path, "R", "input.R"))
  hits <- lintr::lint_package(path, linters = review_linters(path)["count_coercion_linter"])
  testthat::expect_equal(vapply(hits, function(x) x$line_number, integer(1)), 1:3)
})
