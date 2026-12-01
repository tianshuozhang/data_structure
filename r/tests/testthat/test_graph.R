# dslib Graph 测试（testthat）。
#
# 来源：spec/tests/graph.json 矩阵（spec_version 1）手工转写——R 端 JSON
# 矩阵 runner 属 WP-R2，本文件每个 test_that 对应矩阵一个 case（含 error
# case），ops/out 逐条对照转写；另加 $clone 深拷贝用例、SPEC_ID 对账用例
#（DOD #4 白盒校验）。
#
# 辅助快照：snap_items——顶点编号升序序列（契约 §5）。

snap_items <- function(g) {
  vertices <- g$.__enclos_env__$private$vertices_
  keys <- ls(vertices, sorted = FALSE)
  if (length(keys) == 0L) {
    return(list())
  }
  vals <- integer(length(keys))
  for (i in seq_along(keys)) {
    vals[[i]] <- vertices$get(keys[[i]])
  }
  vals_sorted <- sort(vals)
  as.list(vals_sorted)
}

# ---- 矩阵 case 1（空图构造）----
test_that("graph matrix case 1: 空容器 size/items/empty", {
  g <- Graph$new()
  expect_equal(g$size(), 0)
  expect_equal(snap_items(g), list())
  expect_true(g$empty())
})

# ---- 矩阵 case 2（单顶点插入 + contains）----
test_that("graph matrix case 2: 单顶点 insert + contains", {
  g <- Graph$new()
  g$insert(5)
  expect_equal(g$size(), 1)
  expect_equal(snap_items(g), list(5))
  expect_true(g$contains(5))
  expect_false(g$contains(3))
  expect_false(g$empty())
})

# ---- 矩阵 case 3（成体系多顶点乱序 insert → 升序快照）----
test_that("graph matrix case 3: 多顶点乱序 insert 升序快照 + contains", {
  g <- Graph$new()
  g$insert(3)
  g$insert(1)
  g$insert(2)
  expect_equal(g$size(), 3)
  expect_equal(snap_items(g), list(1, 2, 3))
  expect_true(g$contains(1))
  expect_true(g$contains(2))
  expect_true(g$contains(3))
  expect_false(g$contains(9))
})

# ---- 矩阵 case 4（含 0 顶点的多顶点 insert → 升序快照）----
test_that("graph matrix case 4: 含 0 多顶点 insert 升序快照 + contains", {
  g <- Graph$new()
  g$insert(7)
  g$insert(2)
  g$insert(9)
  g$insert(4)
  g$insert(0)
  expect_equal(g$size(), 5)
  expect_equal(snap_items(g), list(0, 2, 4, 7, 9))
  expect_true(g$contains(0))
  expect_true(g$contains(9))
  expect_false(g$contains(5))
})

# ---- 矩阵 case 5（空图 contains 恒假）----
test_that("graph matrix case 5: 空图 contains 恒假", {
  g <- Graph$new()
  expect_false(g$contains(7))
  expect_true(g$empty())
})

# ---- 矩阵 case 6（clear 后可继续 insert）----
test_that("graph matrix case 6: clear 后继续 insert", {
  g <- Graph$new()
  g$insert(5)
  g$insert(3)
  g$clear()
  expect_equal(g$size(), 0)
  expect_equal(snap_items(g), list())
  expect_true(g$empty())
  g$insert(7)
  expect_equal(g$size(), 1)
  expect_equal(snap_items(g), list(7))
  expect_true(g$contains(7))
})

# ---- 矩阵 case 7（error: KEY_EXISTS，重复顶点 insert）----
test_that("graph matrix case 7: 重复顶点 insert 抛 dslib.KEY_EXISTS", {
  g <- Graph$new()
  g$insert(5)
  expect_error(g$insert(5), regexp = "dslib.KEY_EXISTS")
})

# ---- 矩阵 case 8（error: KEY_EXISTS，第三顶点重复）----
test_that("graph matrix case 8: 第三顶点重复抛 dslib.KEY_EXISTS", {
  g <- Graph$new()
  g$insert(5)
  g$insert(3)
  expect_error(g$insert(5), regexp = "dslib.KEY_EXISTS")
})

# ---- DOD 附加：fail before mutate 校验 ----
test_that("graph fail before mutate: KEY_EXISTS 抛错后顶点集不变", {
  g <- Graph$new()
  g$insert(5)
  g$insert(3)
  before_size <- g$size()
  expect_error(g$insert(5), regexp = "dslib.KEY_EXISTS")
  expect_equal(g$size(), before_size)
  expect_true(g$contains(5))
  expect_true(g$contains(3))
})

# ---- DOD 附加：$clone 深拷贝（引用语义对照 + 独立性）----
test_that("graph clone returns an independent deep copy", {
  a <- Graph$new()
  a$insert(5)
  a$insert(3)
  a$insert(8)
  # 引用语义对照：直接赋值是别名，改动互通。
  alias <- a
  alias$insert(1)
  expect_equal(a$size(), 4)
  # 深拷贝：clone 之后互不影响。
  b <- a$clone()
  expect_equal(b$size(), 4)
  expect_equal(snap_items(b), list(1, 3, 5, 8))
  b$insert(100)
  expect_equal(b$size(), 5)
  expect_equal(a$size(), 4)  # 原对象不受影响
})

# ---- DOD 附加：SPEC_ID 对账（FORMAT.md §5 防漂移）----
test_that("graph SPEC_ID matches the matrix spec_version (anti-drift)", {
  g <- Graph$new()
  expect_equal(g$SPEC_ID, "dslib.graph@1")
})
