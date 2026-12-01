# dslib Hash 测试（testthat）。
#
# 来源：spec/tests/hash.json 矩阵（spec_version 1）手工转写——R 端 JSON
# 矩阵 runner 属 WP-R2，本文件每个 test_that 对应矩阵一个 case（含 error
# case），ops/out 逐条对照转写；另加 $clone 深拷贝用例、SPEC_ID 对账用例
#（DOD #4 白盒校验）。
#
# 辅助快照：snap_items——插入序（按 insert 调用次序排列，erase 后剩余键
# 保持原始插入相对序——不变量 5）。

snap_items <- function(h) {
  h$.__enclos_env__$private$order_
}

# ---- 矩阵 case 1（空哈希表构造）----
test_that("hash matrix case 1: 空容器 size/items/empty", {
  h <- Hash$new()
  expect_equal(h$size(), 0)
  expect_equal(snap_items(h), list())
  expect_true(h$empty())
})

# ---- 矩阵 case 2（单键插入 + find + contains）----
test_that("hash matrix case 2: 单键 insert + find + contains", {
  h <- Hash$new()
  h$insert(5)
  expect_equal(h$size(), 1)
  expect_equal(snap_items(h), list(5))
  expect_equal(h$find(5), 5)
  expect_true(h$contains(5))
  expect_false(h$contains(3))
  expect_false(h$empty())
})

# ---- 矩阵 case 3（乱序插入 → 插入序快照）----
test_that("hash matrix case 3: 乱序插入插入序快照 + find", {
  h <- Hash$new()
  h$insert(5)
  h$insert(3)
  h$insert(8)
  h$insert(1)
  expect_equal(h$size(), 4)
  expect_equal(snap_items(h), list(5, 3, 8, 1))  # 插入序，非升序
  expect_equal(h$find(3), 3)
  expect_equal(h$find(1), 1)
  expect_equal(h$find(8), 8)
  expect_true(h$contains(8))
  expect_false(h$contains(9))
})

# ---- 矩阵 case 4（erase 后插入序保持）----
test_that("hash matrix case 4: erase 后插入序保持（剩余键原始相对序）", {
  h <- Hash$new()
  h$insert(5)
  h$insert(3)
  h$insert(8)
  h$insert(1)
  h$erase(3)
  expect_equal(h$size(), 3)
  expect_equal(snap_items(h), list(5, 8, 1))  # 3 移除，剩余键原始插入相对序
  h$erase(8)
  expect_equal(h$size(), 2)
  expect_equal(snap_items(h), list(5, 1))
  expect_false(h$contains(3))
  expect_true(h$contains(5))
  expect_true(h$contains(1))
})

# ---- 矩阵 case 5（多键 find + contains）----
test_that("hash matrix case 5: 多键 find 返回键本身 + contains 真假", {
  h <- Hash$new()
  h$insert(10)
  h$insert(20)
  h$insert(30)
  expect_equal(h$find(10), 10)
  expect_equal(h$find(20), 20)
  expect_equal(h$find(30), 30)
  expect_true(h$contains(10))
  expect_false(h$contains(40))
})

# ---- 矩阵 case 6（空哈希表 contains 恒假）----
test_that("hash matrix case 6: 空哈希表 contains 恒假", {
  h <- Hash$new()
  expect_false(h$contains(7))
  expect_true(h$empty())
})

# ---- 矩阵 case 7（clear 后可继续 insert）----
test_that("hash matrix case 7: clear 后继续 insert", {
  h <- Hash$new()
  h$insert(5)
  h$insert(3)
  h$clear()
  expect_equal(h$size(), 0)
  expect_equal(snap_items(h), list())
  expect_true(h$empty())
  h$insert(7)
  expect_equal(h$size(), 1)
  expect_equal(snap_items(h), list(7))
  expect_equal(h$find(7), 7)
})

# ---- 矩阵 case 8（error: KEY_EXISTS，重复键 insert）----
test_that("hash matrix case 8: 重复键 insert 抛 dslib.KEY_EXISTS", {
  h <- Hash$new()
  h$insert(5)
  expect_error(h$insert(5), regexp = "dslib.KEY_EXISTS")
})

# ---- 矩阵 case 9（error: KEY_EXISTS，第三键重复）----
test_that("hash matrix case 9: 第三键重复抛 dslib.KEY_EXISTS", {
  h <- Hash$new()
  h$insert(5)
  h$insert(3)
  expect_error(h$insert(5), regexp = "dslib.KEY_EXISTS")
})

# ---- 矩阵 case 10（error: NOT_FOUND，空哈希表 erase）----
test_that("hash matrix case 10: 空哈希表 erase 抛 dslib.NOT_FOUND", {
  h <- Hash$new()
  expect_error(h$erase(1), regexp = "dslib.NOT_FOUND")
})

# ---- 矩阵 case 11（error: NOT_FOUND，非空 erase 不存在键）----
test_that("hash matrix case 11: erase 不存在键抛 dslib.NOT_FOUND", {
  h <- Hash$new()
  h$insert(5)
  expect_error(h$erase(9), regexp = "dslib.NOT_FOUND")
})

# ---- 矩阵 case 12（error: NOT_FOUND，find 不存在键）----
test_that("hash matrix case 12: find 不存在键抛 dslib.NOT_FOUND", {
  h <- Hash$new()
  h$insert(5)
  h$insert(3)
  expect_error(h$find(9), regexp = "dslib.NOT_FOUND")
})

# ---- 矩阵 case 13（error: NOT_FOUND，erase 后 find 已删键）----
test_that("hash matrix case 13: erase 后 find 已删键抛 dslib.NOT_FOUND", {
  h <- Hash$new()
  h$insert(5)
  h$insert(3)
  h$erase(3)
  expect_error(h$find(3), regexp = "dslib.NOT_FOUND")
})

# ---- DOD 附加：fail before mutate 校验 ----
test_that("hash fail before mutate: KEY_EXISTS/NOT_FOUND 抛错后状态不变", {
  h <- Hash$new()
  h$insert(5)
  h$insert(3)
  # KEY_EXISTS 抛错后 size 不变
  before_size <- h$size()
  expect_error(h$insert(5), regexp = "dslib.KEY_EXISTS")
  expect_equal(h$size(), before_size)
  # NOT_FOUND 抛错后 size 不变
  expect_error(h$erase(9), regexp = "dslib.NOT_FOUND")
  expect_equal(h$size(), before_size)
})

# ---- DOD 附加：$clone 深拷贝（引用语义对照 + 独立性）----
test_that("hash clone returns an independent deep copy", {
  a <- Hash$new()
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
  expect_equal(snap_items(b), list(5, 3, 8, 1))
  b$erase(5)
  b$insert(100)
  expect_equal(b$size(), 4)
  expect_equal(a$size(), 4)  # 原对象不受影响
})

# ---- DOD 附加：SPEC_ID 对账（FORMAT.md §5 防漂移）----
test_that("hash SPEC_ID matches the matrix spec_version (anti-drift)", {
  h <- Hash$new()
  expect_equal(h$SPEC_ID, "dslib.hash@1")
})
