# dslib UnionFind 测试（testthat）。
#
# 来源：spec/tests/unionfind.json 矩阵（spec_version 1）手工转写——R 端 JSON
# 矩阵 runner 属 WP-R2，本文件每个 test_that 对应矩阵一个 case（含 error
# case），ops/out 逐条对照转写；另加 $clone 深拷贝用例、SPEC_ID 对账用例
#（DOD #4 白盒校验）。
#
# 辅助快照：snap_items——按元素值升序排列，每元素取 find 返回值（根代表元；
# 本版无 union，恒返回元素自身）。

snap_items <- function(uf) {
  parent <- uf$.__enclos_env__$private$parent_
  keys <- ls(parent, sorted = FALSE)
  if (length(keys) == 0L) {
    return(list())
  }
  vals <- integer(length(keys))
  for (i in seq_along(keys)) {
    vals[[i]] <- parent$get(keys[[i]])
  }
  vals_sorted <- sort(vals)
  out <- vector("list", length = length(vals_sorted))
  for (i in seq_along(vals_sorted)) {
    out[[i]] <- uf$find(vals_sorted[[i]])
  }
  out
}

# ---- 矩阵 case 1（空并查集构造）----
test_that("unionfind matrix case 1: 空容器 size/items/empty", {
  uf <- UnionFind$new()
  expect_equal(uf$size(), 0)
  expect_equal(snap_items(uf), list())
  expect_true(uf$empty())
})

# ---- 矩阵 case 2（单元素初始化）----
test_that("unionfind matrix case 2: 单元素 insert + find + contains", {
  uf <- UnionFind$new()
  uf$insert(5)
  expect_equal(uf$size(), 1)
  expect_equal(snap_items(uf), list(5))
  expect_equal(uf$find(5), 5)
  expect_true(uf$contains(5))
  expect_false(uf$contains(3))
  expect_false(uf$empty())
})

# ---- 矩阵 case 3（成体系多元素乱序 insert）----
test_that("unionfind matrix case 3: 多元素乱序 insert 升序快照 + find 返回自身", {
  uf <- UnionFind$new()
  uf$insert(3)
  uf$insert(1)
  uf$insert(2)
  expect_equal(uf$size(), 3)
  expect_equal(snap_items(uf), list(1, 2, 3))
  expect_equal(uf$find(1), 1)
  expect_equal(uf$find(2), 2)
  expect_equal(uf$find(3), 3)
  expect_true(uf$contains(1))
  expect_false(uf$contains(9))
})

# ---- 矩阵 case 4（成体系多元素 + find 返回值对账）----
test_that("unionfind matrix case 4: 多元素 find 返回根代表元（= 自身）", {
  uf <- UnionFind$new()
  uf$insert(7)
  uf$insert(2)
  uf$insert(9)
  uf$insert(4)
  expect_equal(uf$size(), 4)
  expect_equal(snap_items(uf), list(2, 4, 7, 9))
  expect_equal(uf$find(9), 9)
  expect_equal(uf$find(2), 2)
  expect_equal(uf$find(4), 4)
  expect_equal(uf$find(7), 7)
})

# ---- 矩阵 case 5（空并查集 contains 恒假）----
test_that("unionfind matrix case 5: 空并查集 contains 恒假", {
  uf <- UnionFind$new()
  expect_false(uf$contains(7))
  expect_true(uf$empty())
})

# ---- 矩阵 case 6（clear 后可继续 insert）----
test_that("unionfind matrix case 6: clear 后继续 insert", {
  uf <- UnionFind$new()
  uf$insert(5)
  uf$insert(3)
  uf$clear()
  expect_equal(uf$size(), 0)
  expect_equal(snap_items(uf), list())
  expect_true(uf$empty())
  uf$insert(7)
  expect_equal(uf$size(), 1)
  expect_equal(snap_items(uf), list(7))
  expect_equal(uf$find(7), 7)
})

# ---- 矩阵 case 7（error: KEY_EXISTS，重复元素 insert）----
test_that("unionfind matrix case 7: 重复元素 insert 抛 dslib.KEY_EXISTS", {
  uf <- UnionFind$new()
  uf$insert(5)
  expect_error(uf$insert(5), regexp = "dslib.KEY_EXISTS")
})

# ---- 矩阵 case 8（error: KEY_EXISTS，第三元素重复）----
test_that("unionfind matrix case 8: 第三元素重复抛 dslib.KEY_EXISTS", {
  uf <- UnionFind$new()
  uf$insert(5)
  uf$insert(3)
  expect_error(uf$insert(5), regexp = "dslib.KEY_EXISTS")
})

# ---- 矩阵 case 9（error: NOT_FOUND，空并查集 find）----
test_that("unionfind matrix case 9: 空并查集 find 抛 dslib.NOT_FOUND", {
  uf <- UnionFind$new()
  expect_error(uf$find(1), regexp = "dslib.NOT_FOUND")
})

# ---- 矩阵 case 10（error: NOT_FOUND，非空并查集 find 不存在元素）----
test_that("unionfind matrix case 10: find 不存在元素抛 dslib.NOT_FOUND", {
  uf <- UnionFind$new()
  uf$insert(5)
  uf$insert(3)
  expect_error(uf$find(9), regexp = "dslib.NOT_FOUND")
})

# ---- DOD 附加：fail before mutate 校验（KEY_EXISTS 抛错路径下 size 不变）----
test_that("unionfind fail before mutate: KEY_EXISTS 抛错后 size 与映射不变", {
  uf <- UnionFind$new()
  uf$insert(5)
  uf$insert(3)
  before_size <- uf$size()
  expect_error(uf$insert(5), regexp = "dslib.KEY_EXISTS")
  expect_equal(uf$size(), before_size)  # size 不变
  expect_true(uf$contains(5))           # 映射不变
  expect_true(uf$contains(3))
})

# ---- DOD 附加：$clone 深拷贝（引用语义对照 + 独立性）----
test_that("unionfind clone returns an independent deep copy", {
  a <- UnionFind$new()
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
test_that("unionfind SPEC_ID matches the matrix spec_version (anti-drift)", {
  uf <- UnionFind$new()
  expect_equal(uf$SPEC_ID, "dslib.unionfind@1")
})
