# dslib SkipList 测试（testthat）。
#
# 来源：spec/tests/skiplist.json 矩阵（spec_version 1）手工转写——R 端 JSON
# 矩阵 runner 属 WP-R2，本文件每个 test_that 对应矩阵一个 case（含 error
# case），ops/out 逐条对照转写；另加 $clone 深拷贝用例、SPEC_ID 对账用例
#（DOD #4 白盒校验）。
#
# 辅助快照：snap_items——升序（底层有序链表顺序，不依赖概率索引层）。

snap_items <- function(sl) {
  sl$.__enclos_env__$private$collect_sorted_()
}

# ---- 矩阵 case 1（空跳表构造）----
test_that("skiplist matrix case 1: 空容器 size/items/empty", {
  sl <- SkipList$new()
  expect_equal(sl$size(), 0)
  expect_equal(snap_items(sl), list())
  expect_true(sl$empty())
})

# ---- 矩阵 case 2（单键插入 + find + contains）----
test_that("skiplist matrix case 2: 单键 insert + find + contains", {
  sl <- SkipList$new()
  sl$insert(5)
  expect_equal(sl$size(), 1)
  expect_equal(snap_items(sl), list(5))
  expect_equal(sl$find(5), 5)
  expect_true(sl$contains(5))
  expect_false(sl$contains(3))
  expect_false(sl$empty())
})

# ---- 矩阵 case 3（乱序插入 → 升序有序性）----
test_that("skiplist matrix case 3: 乱序插入升序有序性 + find", {
  sl <- SkipList$new()
  sl$insert(5)
  sl$insert(3)
  sl$insert(8)
  sl$insert(1)
  sl$insert(4)
  sl$insert(7)
  sl$insert(9)
  expect_equal(sl$size(), 7)
  expect_equal(snap_items(sl), list(1, 3, 4, 5, 7, 8, 9))
  expect_equal(sl$find(3), 3)
  expect_equal(sl$find(4), 4)
  expect_equal(sl$find(8), 8)
  expect_true(sl$contains(9))
  expect_false(sl$contains(6))
})

# ---- 矩阵 case 4（erase 后有序性保持）----
test_that("skiplist matrix case 4: erase 后升序保持", {
  sl <- SkipList$new()
  sl$insert(5)
  sl$insert(3)
  sl$insert(8)
  sl$insert(1)
  sl$insert(4)
  sl$erase(3)
  expect_equal(sl$size(), 4)
  expect_equal(snap_items(sl), list(1, 4, 5, 8))
  sl$erase(1)
  expect_equal(sl$size(), 3)
  expect_equal(snap_items(sl), list(4, 5, 8))
  expect_false(sl$contains(3))
  expect_true(sl$contains(4))
})

# ---- 矩阵 case 5（多键 find + contains）----
test_that("skiplist matrix case 5: 多键 find 返回键本身 + contains 真假", {
  sl <- SkipList$new()
  sl$insert(5)
  sl$insert(3)
  sl$insert(8)
  expect_equal(sl$find(3), 3)
  expect_equal(sl$find(8), 8)
  expect_equal(sl$find(5), 5)
  expect_true(sl$contains(8))
  expect_false(sl$contains(6))
})

# ---- 矩阵 case 6（空跳表 contains 恒假）----
test_that("skiplist matrix case 6: 空跳表 contains 恒假", {
  sl <- SkipList$new()
  expect_false(sl$contains(7))
  expect_true(sl$empty())
})

# ---- 矩阵 case 7（min/max 多结点）----
test_that("skiplist matrix case 7: min/max 最小最大键", {
  sl <- SkipList$new()
  sl$insert(5)
  sl$insert(3)
  sl$insert(8)
  sl$insert(1)
  expect_equal(sl$min(), 1)
  expect_equal(sl$max(), 8)
})

# ---- 矩阵 case 8（单结点 min/max）----
test_that("skiplist matrix case 8: 单结点 min/max", {
  sl <- SkipList$new()
  sl$insert(4)
  expect_equal(sl$min(), 4)
  expect_equal(sl$max(), 4)
})

# ---- 矩阵 case 9（clear 后可继续 insert）----
test_that("skiplist matrix case 9: clear 后继续 insert", {
  sl <- SkipList$new()
  sl$insert(5)
  sl$insert(3)
  sl$clear()
  expect_equal(sl$size(), 0)
  expect_equal(snap_items(sl), list())
  expect_true(sl$empty())
  sl$insert(7)
  expect_equal(sl$size(), 1)
  expect_equal(snap_items(sl), list(7))
  expect_equal(sl$find(7), 7)
})

# ---- 矩阵 case 10（error: KEY_EXISTS，重复键 insert）----
test_that("skiplist matrix case 10: 重复键 insert 抛 dslib.KEY_EXISTS", {
  sl <- SkipList$new()
  sl$insert(5)
  expect_error(sl$insert(5), regexp = "dslib.KEY_EXISTS")
})

# ---- 矩阵 case 11（error: KEY_EXISTS，第三键重复）----
test_that("skiplist matrix case 11: 第三键重复抛 dslib.KEY_EXISTS", {
  sl <- SkipList$new()
  sl$insert(5)
  sl$insert(3)
  expect_error(sl$insert(5), regexp = "dslib.KEY_EXISTS")
})

# ---- 矩阵 case 12（error: NOT_FOUND，空跳表 erase）----
test_that("skiplist matrix case 12: 空跳表 erase 抛 dslib.NOT_FOUND", {
  sl <- SkipList$new()
  expect_error(sl$erase(1), regexp = "dslib.NOT_FOUND")
})

# ---- 矩阵 case 13（error: NOT_FOUND，非空 erase 不存在键）----
test_that("skiplist matrix case 13: erase 不存在键抛 dslib.NOT_FOUND", {
  sl <- SkipList$new()
  sl$insert(5)
  expect_error(sl$erase(9), regexp = "dslib.NOT_FOUND")
})

# ---- 矩阵 case 14（error: NOT_FOUND，find 不存在键）----
test_that("skiplist matrix case 14: find 不存在键抛 dslib.NOT_FOUND", {
  sl <- SkipList$new()
  sl$insert(5)
  sl$insert(3)
  expect_error(sl$find(9), regexp = "dslib.NOT_FOUND")
})

# ---- 矩阵 case 15（error: EMPTY，空跳表 min）----
test_that("skiplist matrix case 15: 空跳表 min 抛 dslib.EMPTY", {
  sl <- SkipList$new()
  expect_error(sl$min(), regexp = "dslib.EMPTY")
})

# ---- 矩阵 case 16（error: EMPTY，clear 后 max）----
test_that("skiplist matrix case 16: clear 后 max 抛 dslib.EMPTY", {
  sl <- SkipList$new()
  sl$insert(5)
  sl$max()  # -> 5（非 error 路径）
  sl$clear()
  expect_error(sl$max(), regexp = "dslib.EMPTY")
})

# ---- DOD 附加：fail before mutate 校验 ----
test_that("skiplist fail before mutate: KEY_EXISTS/NOT_FOUND 抛错后状态不变", {
  sl <- SkipList$new()
  sl$insert(5)
  sl$insert(3)
  before_size <- sl$size()
  expect_error(sl$insert(5), regexp = "dslib.KEY_EXISTS")
  expect_equal(sl$size(), before_size)
  expect_error(sl$erase(9), regexp = "dslib.NOT_FOUND")
  expect_equal(sl$size(), before_size)
})

# ---- DOD 附加：$clone 深拷贝（引用语义对照 + 独立性）----
test_that("skiplist clone returns an independent deep copy", {
  a <- SkipList$new()
  for (k in c(5, 3, 8, 1, 4, 7, 9)) {
    a$insert(k)
  }
  # 引用语义对照：直接赋值是别名，改动互通。
  alias <- a
  alias$insert(6)
  expect_equal(a$size(), 8)
  # 深拷贝：clone 之后互不影响。
  b <- a$clone()
  expect_equal(b$size(), 8)
  expect_equal(snap_items(b), list(1, 3, 4, 5, 6, 7, 8, 9))
  b$erase(5)
  b$insert(100)
  expect_equal(b$size(), 8)
  expect_equal(a$size(), 8)  # 原对象不受影响
})

# ---- DOD 附加：SPEC_ID 对账（FORMAT.md §5 防漂移）----
test_that("skiplist SPEC_ID matches the matrix spec_version (anti-drift)", {
  sl <- SkipList$new()
  expect_equal(sl$SPEC_ID, "dslib.skiplist@1")
})
