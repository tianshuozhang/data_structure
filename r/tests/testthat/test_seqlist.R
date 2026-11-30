# dslib SeqList 测试（testthat）。
#
# 来源：spec/tests/seqlist.json 矩阵（spec_version 1）手工转写——R 端 JSON
# 矩阵 runner 属 WP-R2，本文件每个 test_that 对应矩阵一个 case（含 error
# case），ops/out 逐条对照转写；另加 $clone 深拷贝用例与 SPEC_ID 对账
# 用例（DOD #5）。
#
# 辅助函数 snap_seqlist()：非破坏性取「规范顺序（下标 0 → size-1）」快照（契约
# §5），对应矩阵的 assert_items 断言操作。实现：先 $clone() 深拷贝，再对
# 副本逐下标 get_at 收集；原对象状态不受影响。

snap_seqlist <- function(s) {
  tmp <- s$clone()
  n <- tmp$size()
  out <- vector("list", length = n)
  if (n > 0) {
    for (k in seq_len(n)) {
      out[[k]] <- tmp$get_at(k - 1L)
    }
  }
  out
}

# ---- 矩阵 case 1（ops/out 逐条对照）----
test_that("seqlist matrix case 1: append/get_at/set_at 走查", {
  s <- SeqList$new()
  s$append(1)                         # -> null
  s$append(2)                         # -> null
  expect_equal(s$size(), 2)            # ["assert_size", 2]
  expect_equal(snap_seqlist(s), list(1, 2))   # ["assert_items", [1, 2]]
  expect_equal(s$get_at(0), 1)        # ["get_at", 0] -> 1
  expect_equal(s$get_at(1), 2)        # ["get_at", 1] -> 2
  s$set_at(1, 9)                      # ["set_at", 1, 9] -> null
  expect_equal(snap_seqlist(s), list(1, 9))   # ["assert_items", [1, 9]]
})

# ---- 矩阵 case 2 ----
test_that("seqlist matrix case 2: insert_at 头插/中间插", {
  s <- SeqList$new()
  s$insert_at(0, 1)                    # -> null
  expect_equal(snap_seqlist(s), list(1))       # ["assert_items", [1]]
  s$insert_at(0, 2)                    # -> null
  expect_equal(snap_seqlist(s), list(2, 1))    # ["assert_items", [2, 1]]
  s$insert_at(1, 3)                     # -> null
  expect_equal(snap_seqlist(s), list(2, 3, 1))  # ["assert_items", [2, 3, 1]]
  expect_equal(s$size(), 3)            # ["assert_size", 3]
})

# ---- 矩阵 case 3（尾插等价）----
test_that("seqlist matrix case 3: insert_at(size, e) 尾插", {
  s <- SeqList$new()
  s$append(1)                          # -> null
  s$append(2)                          # -> null
  s$append(3)                          # -> null
  s$insert_at(3, 4)                     # -> null（i == size：尾插，与 append 等价）
  expect_equal(snap_seqlist(s), list(1, 2, 3, 4))  # ["assert_items", [1,2,3,4]]
  expect_equal(s$size(), 4)             # ["assert_size", 4]
})

# ---- 矩阵 case 4 ----
test_that("seqlist matrix case 4: insert_at 中插 + remove_at 删到底", {
  s <- SeqList$new()
  s$append(10)                         # -> null
  s$insert_at(1, 10)                   # -> null
  expect_equal(s$size(), 2)            # ["assert_size", 2]
  expect_equal(snap_seqlist(s), list(10, 10))  # ["assert_items", [10, 10]]
  expect_equal(s$remove_at(0), 10)     # ["remove_at", 0] -> 10
  expect_equal(s$size(), 1)            # ["assert_size", 1]
  expect_equal(s$remove_at(0), 10)     # ["remove_at", 0] -> 10
  expect_equal(s$size(), 0)            # ["assert_size", 0]
  expect_equal(snap_seqlist(s), list())        # ["assert_items", []]
  expect_true(s$empty())               # ["empty"] -> true
})

# ---- 矩阵 case 5 ----
test_that("seqlist matrix case 5: 单元素删空", {
  s <- SeqList$new()
  s$append(5)                          # -> null
  expect_equal(s$remove_at(0), 5)     # ["remove_at", 0] -> 5
  expect_equal(s$size(), 0)            # ["assert_size", 0]
  expect_true(s$empty())               # ["empty"] -> true
})

# ---- 矩阵 case 6 ----
test_that("seqlist matrix case 6: contains 真假两分支", {
  s <- SeqList$new()
  s$append(1)                          # -> null
  s$append(2)                          # -> null
  expect_true(s$contains(2))           # ["contains", 2] -> true
  expect_false(s$contains(9))          # ["contains", 9] -> false
  expect_false(s$empty())              # ["empty"] -> false
})

# ---- 矩阵 case 7 ----
test_that("seqlist matrix case 7: 空表 contains 恒假", {
  s <- SeqList$new()
  expect_false(s$contains(7))           # ["contains", 7] -> false
})

# ---- 矩阵 case 8 ----
test_that("seqlist matrix case 8: clear 后 size 0 且 empty", {
  s <- SeqList$new()
  s$append(1)                          # -> null
  s$append(2)                          # -> null
  s$clear()                            # -> null
  expect_equal(s$size(), 0)            # ["assert_size", 0]
  expect_equal(snap_seqlist(s), list())        # ["assert_items", []]
  expect_true(s$empty())               # ["empty"] -> true
})

# ---- 矩阵 case 9（error: BOUNDS）----
test_that("seqlist matrix case 9: 空表 get_at 抛 dslib.BOUNDS", {
  s <- SeqList$new()
  expect_error(s$get_at(0), regexp = "dslib.BOUNDS")
})

# ---- 矩阵 case 10（error: BOUNDS）----
test_that("seqlist matrix case 10: remove_at 越界抛 dslib.BOUNDS", {
  s <- SeqList$new()
  s$append(1)
  expect_error(s$remove_at(1), regexp = "dslib.BOUNDS")
})

# ---- 矩阵 case 11（error: BOUNDS）----
test_that("seqlist matrix case 11: insert_at 越界抛 dslib.BOUNDS", {
  s <- SeqList$new()
  expect_error(s$insert_at(2, 1), regexp = "dslib.BOUNDS")
})

# ---- 矩阵 case 12（error: INVALID）----
test_that("seqlist matrix case 12: get_at 负下标抛 dslib.INVALID", {
  s <- SeqList$new()
  expect_error(s$get_at(-1), regexp = "dslib.INVALID")
})

# ---- 矩阵 case 13（error: INVALID）----
test_that("seqlist matrix case 13: insert_at 负下标抛 dslib.INVALID", {
  s <- SeqList$new()
  expect_error(s$insert_at(-1, 1), regexp = "dslib.INVALID")
})

# ---- DOD 附加：fail before mutate（错误路径不改状态，契约 §2 不变量 4）----
test_that("error paths do not mutate state (fail before mutate)", {
  s <- SeqList$new()
  s$append(1)
  s$append(2)
  expect_error(s$set_at(5, 9), regexp = "dslib.BOUNDS")
  expect_error(s$insert_at(-1, 9), regexp = "dslib.INVALID")
  expect_error(s$remove_at(2), regexp = "dslib.BOUNDS")
  expect_equal(s$size(), 2)  # 抛错路径下 size 不变
  expect_equal(snap_seqlist(s), list(1, 2))  # 元素序列不变
})

# ---- DOD 附加：$clone 深拷贝（引用语义对照 + 独立性）----
test_that("clone returns an independent deep copy (R reference semantics)", {
  a <- SeqList$new()
  a$append(1)
  a$append(2)
  # 引用语义对照：直接赋值是别名，改动互通。
  alias <- a
  alias$append(99)
  expect_equal(a$size(), 3)
  # 深拷贝：clone 之后互不影响。
  b <- a$clone()
  expect_equal(b$size(), 3)
  expect_equal(snap_seqlist(b), list(1, 2, 99))
  # 对副本的任何操作不影响原对象（独立性）。
  b$append(100)
  b$remove_at(0)
  expect_equal(b$size(), 3)
  expect_equal(a$size(), 3)
  expect_equal(snap_seqlist(a), list(1, 2, 99))  # a 的元素序列不受 b 的影响
})

# ---- DOD 附加：SPEC_ID 对账（FORMAT.md §5 防漂移）----
test_that("SPEC_ID matches the seqlist matrix spec_version (anti-drift)", {
  # 矩阵 spec/tests/seqlist.json 文件头：{"adt":"seqlist","spec_version":1}。
  s <- SeqList$new()
  expect_equal(s$SPEC_ID, "dslib.seqlist@1")
})
