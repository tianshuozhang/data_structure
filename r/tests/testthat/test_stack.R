# dslib Stack 测试（testthat）。
#
# 来源：spec/tests/stack.json 矩阵（spec_version 1）手工转写——R 端 JSON
# 矩阵 runner 属 WP-R2，本文件每个 test_that 对应矩阵一个 case（含 error
# case），ops/out 逐条对照转写；另加 $clone 深拷贝用例与 SPEC_ID 对账
# 用例（DOD #5）。
#
# 辅助函数 snap_stack()：非破坏性取「规范顺序（栈底→栈顶）」快照（契约 §5），
# 对应矩阵的 assert_items 断言操作（FORMAT.md §3：断言 op 比对内部元素
# 的规范顺序）。实现：先 $clone() 深拷贝，再对副本 pop 到底（pop 序为
# 栈顶→栈底，逆序装填即栈底→栈顶）；原对象状态不受影响。

snap_stack <- function(s) {
  tmp <- s$clone()
  n <- tmp$size()
  out <- vector("list", length = n)
  if (n > 0) {
    for (k in seq_len(n)) {
      out[[n - k + 1L]] <- tmp$pop()
    }
  }
  out
}

# ---- 矩阵 case 1（ops/out 逐条对照）----
test_that("stack matrix case 1: push/size/assert_items/top/pop/empty 走查", {
  s <- Stack$new()
  expect_true(s$empty())              # ["empty"] -> true
  s$push(1)                           # ["push", 1] -> null
  expect_equal(s$size(), 1)            # ["size"] -> 1
  s$push(2)                           # ["push", 2] -> null
  expect_equal(snap_stack(s), list(1, 2))   # ["assert_items", [1, 2]]
  expect_equal(s$top(), 2)            # ["top"] -> 2
  expect_equal(s$pop(), 2)            # ["pop"] -> 2
  expect_equal(s$size(), 1)            # ["assert_size", 1]
  expect_equal(snap_stack(s), list(1))      # ["assert_items", [1]]
  expect_equal(s$pop(), 1)            # ["pop"] -> 1
  expect_true(s$empty())              # ["empty"] -> true
})

# ---- 矩阵 case 2 ----
test_that("stack matrix case 2: 三连 push 后清空式 pop 序列", {
  s <- Stack$new()
  s$push(10)                          # -> null
  s$push(20)                          # -> null
  s$push(30)                          # -> null
  expect_equal(s$size(), 3)           # ["assert_size", 3]
  expect_equal(snap_stack(s), list(10, 20, 30))  # ["assert_items", [10, 20, 30]]
  expect_equal(s$top(), 30)           # ["top"] -> 30
  expect_equal(s$pop(), 30)           # ["pop"] -> 30
  expect_equal(s$pop(), 20)           # ["pop"] -> 20
  expect_equal(s$pop(), 10)           # ["pop"] -> 10
  expect_equal(s$size(), 0)           # ["assert_size", 0]
})

# ---- 矩阵 case 3（字符串元素）----
test_that("stack matrix case 3: 字符串元素", {
  s <- Stack$new()
  s$push("a")                         # -> null
  s$push("b")                         # -> null
  expect_equal(snap_stack(s), list("a", "b"))  # ["assert_items", ["a", "b"]]
  expect_equal(s$top(), "b")          # ["top"] -> "b"
  expect_equal(s$pop(), "b")          # ["pop"] -> "b"
  expect_equal(s$size(), 1)           # ["size"] -> 1
})

# ---- 矩阵 case 4 ----
test_that("stack matrix case 4: clear 后 size 0 且 empty", {
  s <- Stack$new()
  s$push(3)                           # -> null
  s$push(4)                           # -> null
  s$clear()                           # -> null
  expect_equal(s$size(), 0)           # ["size"] -> 0
  expect_true(s$empty())              # ["empty"] -> true
})

# ---- 矩阵 case 5（error: EMPTY）----
test_that("stack matrix case 5: 空栈 pop 抛 dslib.EMPTY", {
  s <- Stack$new()
  expect_error(s$pop(), regexp = "dslib.EMPTY")
})

# ---- 矩阵 case 6（error: EMPTY）----
test_that("stack matrix case 6: clear 后空栈 top 抛 dslib.EMPTY", {
  s <- Stack$new()
  s$push(7)                           # -> null
  s$clear()                           # -> null
  expect_error(s$top(), regexp = "dslib.EMPTY")
})

# ---- DOD 附加：$clone 深拷贝（引用语义对照 + 独立性）----
test_that("clone returns an independent deep copy (R reference semantics)", {
  a <- Stack$new()
  a$push(1)
  a$push(2)
  # 引用语义对照：直接赋值是别名，改动互通。
  alias <- a
  alias$push(99)
  expect_equal(a$size(), 3)
  # 深拷贝：clone 之后互不影响。
  b <- a$clone()
  expect_equal(b$size(), 3)
  expect_equal(snap_stack(b), list(1, 2, 99))
  expect_equal(snap_stack(a), list(1, 2, 99))
  # 对副本的任何操作不影响原对象（独立性）。
  b$push(100)
  expect_equal(b$size(), 4)
  expect_equal(a$size(), 3)
  b$pop()
  b$pop()
  expect_equal(b$size(), 2)
  expect_equal(a$size(), 3)
  expect_equal(snap_stack(a), list(1, 2, 99))  # a 的元素序列不受 b 的影响
})

# ---- DOD 附加：SPEC_ID 对账（FORMAT.md §5 防漂移）----
test_that("SPEC_ID matches the stack matrix spec_version (anti-drift)", {
  # 矩阵 spec/tests/stack.json 文件头：{"adt":"stack","spec_version":1}。
  s <- Stack$new()
  expect_equal(s$SPEC_ID, "dslib.stack@1")
})
