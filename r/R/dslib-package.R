#' dslib: A Textbook-Grade Data Structure Library for Learners
#'
#' @description
#' `dslib` is the R member of a five-language (C++ / Python / R / Ruby / PHP)
#' textbook-grade data structure library covering the 408 / Yan Weimin
#' curriculum: linear lists, stacks, queues, trees, graphs, searching and
#' sorting. It fills the gap of missing ADTs in R and behaves identically
#' to its sibling implementations, because all five share one API contract
#' and one JSON test matrix suite.
#'
#' @details
#' Package positioning (one sentence): teaching-first, read-every-line
#' data structures for 408 exam students and beginners, with zero
#' runtime dependencies.
#'
#' Key conventions:
#' * Structures are R6 classes, one class per file, at `R/<adt>_class.R`.
#' * R6 objects have reference semantics; every class provides `$clone()`
#'   (deep copy) per the shared contract.
#' * Errors are raised via `stop()` carrying the machine-readable code
#'   string `"dslib.<CODE>"` (see `spec/errors.json`).
#' * Cross-language behavior is governed by the shared specification:
#'     - `spec/00-naming.md` — closed operation vocabulary and reserved
#'       word avoidance table (the single source for all public method
#'       names),
#'     - `spec/containers/<adt>.md` — per-structure contract (seven
#'       mandatory sections),
#'     - `spec/tests/<adt>.json` — the cross-language test matrix every
#'       implementation must pass,
#'     - `spec/errors.json` — error code to exception mapping.
#' * Each class carries an `SPEC_ID` constant of the form
#'   `"dslib.<adt>@<version>"` that must match the matrix's
#'   `spec_version` (anti-drift check).
#'
#' See `spec/` and `docs/开发文档.md` in the source repository for the
#' authoritative contract text.
#'
#' @keywords internal
"_PACKAGE"

## usethis namespace: start
## usethis namespace: end
NULL
