# dslib LinkList 测试（testthat）。
#
# 来源：spec/tests/linklist.json 矩阵（spec_version 1）手工转写——R 端 JSON
# 矩阵 runner 属 WP-R2，本文件每个 test_that 对应矩阵一个 case（含 error
# case），ops/out 逐条对照转写；另加 $clone 深拷贝用例与 SPEC_ID 对账
# 用例（DOD #5）。
#
# 辅助函数 snap_linklist()：非破坏性取「规范顺序（下标 0 → size-1）」快照（契约
# §5），对应矩阵的 assert_items 断言操作。实现：先 $clone() 深拷贝，再对
# 副本逐下标 get_at 收集；原对象状态不受影响。

snap_linklist <- function(l) {
  tmp <- l$clone()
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
test_that("linklist matrix case 1: empty/append/size/get_at 走查", {
  l <- LinkList$new()
  expect_true(l$empty())               # ["empty"] -> true
  l$append(1)                          # -> null
  expect_equal(l$size(), 1)            # ["size"] -> 1
  l$append(2)                          # -> null
  expect_equal(l$size(), 2)            # ["assert_size", 2]
  expect_equal(snap_linklist(l), list(1, 2))    # ["assert_items", [1, 2]]
  expect_equal(l$get_at(0), 1)         # ["get_at", 0] -> 1
  expect_equal(l$get_at(1), 2)         # ["get_at", 1] -> 2
  expect_false(l$empty())              # ["empty"] -> false
})

# ---- 矩阵 case 2 ----
test_that("linklist matrix case 2: insert_at 头插/中插/尾插", {
  l <- LinkList$new()
  l$append(10)                         # -> null
  l$append(20)                         # -> null
  l$append(30)                         # -> null
  expect_equal(snap_linklist(l), list(10, 20, 30))  # ["assert_items", [10,20,30]]
  l$insert_at(0, 5)                     # -> null
  expect_equal(snap_linklist(l), list(5, 10, 20, 30))  # ["assert_items", [5,10,20,30]]
  l$insert_at(2, 15)                    # -> null
  expect_equal(snap_linklist(l), list(5, 10, 15, 20, 30))  # ["assert_items", [...]]
  l$insert_at(5, 40)                    # -> null（i == size：尾插，与 append 等价）
  expect_equal(l$size(), 6)            # ["assert_size", 6]
  expect_equal(snap_linklist(l), list(5, 10, 15, 20, 30, 40))  # ["assert_items", [...]]
})

# ---- 矩阵 case 3 ----
test_that("linklist matrix case 3: remove_at 删到空", {
  l <- LinkList$new()
  l$append(1)                          # -> null
  l$append(2)                          # -> null
  l$append(3)                          # -> null
  expect_equal(l$remove_at(1), 2)      # ["remove_at", 1] -> 2
  expect_equal(snap_linklist(l), list(1, 3))    # ["assert_items", [1, 3]]
  expect_equal(l$size(), 2)            # ["assert_size", 2]
  expect_equal(l$remove_at(0), 1)      # ["remove_at", 0] -> 1
  expect_equal(snap_linklist(l), list(3))       # ["assert_items", [3]]
  expect_equal(l$remove_at(0), 3)      # ["remove_at", 0] -> 3
  expect_true(l$empty())               # ["empty"] -> true
  expect_equal(l$size(), 0)            # ["size"] -> 0
})

# ---- 矩阵 case 4（set_at + 字符串元素）----
test_that("linklist matrix case 4: set_at 改写", {
  l <- LinkList$new()
  l$append("a")                        # -> null
  l$append("b")                        # -> null
  l$set_at(1, "c")                      # ["set_at", 1, "c"] -> null
  expect_equal(snap_linklist(l), list("a", "c"))  # ["assert_items", ["a", "c"]]
  expect_equal(l$get_at(1), "c")       # ["get_at", 1] -> "c"
  expect_equal(l$size(), 2)            # ["size"] -> 2
})

# ---- 矩阵 case 5 ----
test_that("linklist matrix case 5: clear 后可继续 append", {
  l <- LinkList$new()
  l$append(3)                          # -> null
  l$append(4)                          # -> null
  l$clear()                            # -> null
  expect_equal(l$size(), 0)            # ["size"] -> 0
  expect_true(l$empty())               # ["empty"] -> true
  l$append(7)                          # -> null
  expect_equal(snap_linklist(l), list(7))       # ["assert_items", [7]]
})

# ---- 矩阵 case 6 ----
test_that("linklist matrix case 6: contains 真假分支", {
  l <- LinkList$new()
  l$append(1)                          # -> null
  l$append(2)                          # -> null
  l$append(3)                          # -> null
  expect_true(l$contains(2))           # ["contains", 2] -> true
  expect_false(l$contains(9))          # ["contains", 9] -> false
  expect_true(l$contains(1))           # ["contains", 1] -> true
  expect_true(l$contains(3))           # ["contains", 3] -> true
})

# ---- 矩阵 case 7 ----
test_that("linklist matrix case 7: 空表 contains 恒假", {
  l <- LinkList$new()
  expect_false(l$contains(1))           # ["contains", 1] -> false
})

# ---- 矩阵 case 8（error: BOUNDS）----
test_that("linklist matrix case 8: 空表 get_at 抛 dslib.BOUNDS", {
  l <- LinkList$new()
  expect_error(l$get_at(0), regexp = "dslib.BOUNDS")
})

# ---- 矩阵 case 9（error: BOUNDS）----
test_that("linklist matrix case 9: 读越界抛 dslib.BOUNDS", {
  l <- LinkList$new()
  l$append(1)
  expect_error(l$get_at(1), regexp = "dslib.BOUNDS")
})

# ---- 矩阵 case 10（error: BOUNDS）----
test_that("linklist matrix case 10: 写越界抛 dslib.BOUNDS", {
  l <- LinkList$new()
  l$append(1)
  expect_error(l$set_at(5, 2), regexp = "dslib.BOUNDS")
})

# ---- 矩阵 case 11（error: BOUNDS）----
test_that("linklist matrix case 11: 空表插越界抛 dslib.BOUNDS", {
  l <- LinkList$new()
  expect_error(l$insert_at(2, 1), regexp = "dslib.BOUNDS")
})

# ---- 矩阵 case 12（error: BOUNDS）----
test_that("linklist matrix case 12: 插越界抛 dslib.BOUNDS", {
  l <- LinkList$new()
  l$append(1)
  expect_error(l$insert_at(2, 2), regexp = "dslib.BOUNDS")
})

# ---- 矩阵 case 13（error: BOUNDS）----
test_that("linklist matrix case 13: 空表删抛 dslib.BOUNDS", {
  l <- LinkList$new()
  expect_error(l$remove_at(0), regexp = "dslib.BOUNDS")
})

# ---- 矩阵 case 14（error: BOUNDS）----
test_that("linklist matrix case 14: 删越界抛 dslib.BOUNDS", {
  l <- LinkList$new()
  l$append(1)
  expect_error(l$remove_at(1), regexp = "dslib.BOUNDS")
})

# ---- 矩阵 case 15（error: INVALID，负下标）----
test_that("linklist matrix case 15: get_at 负下标抛 dslib.INVALID", {
  l <- LinkList$new()
  l$append(1)
  l$append(2)
  expect_error(l$get_at(-1), regexp = "dslib.INVALID")
})

# ---- 矩阵 case 16（error: INVALID，负下标）----
test_that("linklist matrix case 16: insert_at 负下标抛 dslib.INVALID", {
  l <- LinkList$new()
  l$append(1)
  expect_error(l$insert_at(-1, 9), regexp = "dslib.INVALID")
})

# ---- DOD 附加：fail before mutate（错误路径不改状态，契约 §2 不变量 4）----
test_that("error paths do not mutate state (fail before mutate)", {
  l <- LinkList$new()
  l$append(1)
  l$append(2)
  expect_error(l$get_at(5), regexp = "dslib.BOUNDS")
  expect_error(l$set_at(5, 9), regexp = "dslib.BOUNDS")
  expect_error(l$insert_at(-1, 9), regexp = "dslib.INVALID")
  expect_error(l$remove_at(2), regexp = "dslib.BOUNDS")
  expect_equal(l$size(), 2)  # 抛错路径下 size 不变
  expect_equal(snap_linklist(l), list(1, 2))  # 元素序列不变
})

# ---- DOD 附加：$clone 深拷贝（引用语义对照 + 独立性 + 逐结点复制）----
test_that("clone returns an independent deep copy (per-node copy)", {
  a <- LinkList$new()
  a$append(1)
  a$append(2)
  # 引用语义对照：直接赋值是别名，改动互通。
  alias <- a
  alias$append(99)
  expect_equal(a$size(), 3)
  # 深拷贝：clone 之后互不影响（逐结点复制，非 next 引用共享）。
  b <- a$clone()
  expect_equal(b$size(), 3)
  expect_equal(snap_linklist(b), list(1, 2, 99))
  # 对副本的任何操作不影响原对象（独立性）。
  b$append(100)
  b$remove_at(0)
  b$set_at(0, 777)
  expect_equal(b$size(), 3)
  expect_equal(a$size(), 3)
  expect_equal(snap_linklist(a), list(1, 2, 99))  # a 的元素序列不受 b 的影响
})

# ---- DOD 附加：SPEC_ID 对账（FORMAT.md §5 防漂移）----
test_that("SPEC_ID matches the linklist matrix spec_version (anti-drift)", {
  # 矩阵 spec/tests/linklist.json 文件头：{"adt":"linklist","spec_version":1}。
  l <- LinkList$new()
  expect_equal(l$SPEC_ID, "dslib.linklist@1")
})
