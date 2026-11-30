# Placeholder test for the dslib package scaffold.
#
# This file intentionally contains no data structure tests. Once a
# structure is implemented (R/<adt>_class.R) and its matrix runner is
# wired in, real tests go to tests/testthat/test_<adt>.R and read the
# shared JSON matrix from spec/tests/<adt>.json (per docs/开发文档.md §5.5.2).

test_that("package scaffold loads and exposes its namespace", {
  expect_true(requireNamespace("dslib", quietly = TRUE))
  expect_true(is.character(utils::packageDescription("dslib")$Package))
})

test_that("placeholder invariant holds (package exports nothing yet)", {
  # Scaffold stage: no data structure implementations exist, so the
  # package namespace should contain no dslib-specific exports.
  exports <- ls(asNamespace("dslib"), all.names = TRUE)
  dslib_exports <- setdiff(exports, c(".__NAMESPACE__.", ".packageName",
                                      ".__S3MethodsTable__.", ".First.lib",
                                      ".onLoad", ".onAttach", ".conflicts.OK"))
  expect_length(dslib_exports, 0)
})
