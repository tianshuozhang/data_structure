# Package scaffold smoke test for the dslib R package.
#
# The original "package exports nothing yet" placeholder is superseded by
# WP-R1a (Stack / SeqList / LinkList are now implemented and exported).
# What remains is a load smoke test; per-structure matrix tests live in
# test_stack.R / test_seqlist.R / test_linklist.R (hand-transcribed from
# spec/tests/*.json; the JSON matrix runner is WP-R2).

test_that("package scaffold loads and exposes its namespace", {
  expect_true(requireNamespace("dslib", quietly = TRUE))
  expect_true(is.character(utils::packageDescription("dslib")$Package))
})

test_that("implemented structures are exported from the namespace", {
  exports <- ls(asNamespace("dslib"), all.names = TRUE)
  for (cls in c("Stack", "SeqList", "LinkList")) {
    expect_true(cls %in% exports, info = paste(cls, "should be exported"))
  }
})
