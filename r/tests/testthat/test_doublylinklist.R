# testthat 用例：DoublyLinkList（R6 版），矩阵 spec/tests/doublylinklist.json
# @ spec_version 1 的手工转写。
# 覆盖：append/insert_at/get_at/set_at/remove_at 正序逐步教学 case、assert_size/
# assert_items 快照（头→尾即下标次序）、错误码 BOUNDS 用例 5 条 + INVALID 用例 1 条
# （修正后口径：i<0 → INVALID；i>size() → BOUNDS；读写删越界 → BOUNDS）；
# 另含 $clone 深拷贝、SPEC_ID 对账、双向对称性 prev/next 专项用例、
# fail before mutate 防回归（矩阵 error case 只断言抛错，状态不变性在此显式补测，
# 对应契约 §2 不变量 4）。
# 本机无 R 环境：本文件为人工自查转写（语法与语义逐 case 对照矩阵），未经 testthat 运行。

# 快照断言：从头哨兵沿 next 放空（头→尾即下标次序 0..size-1），对照规范顺序。
snapshot_items <- function(l) {
  out <- list()
  while (!l$empty()) {
    out[[length(out) + 1L]] <- l$remove_at(0)
  }
  out
}

test_that("SPEC_ID matches the doublylinklist matrix spec_version (anti-drift)", {
  l <- DoublyLinkList$new()
  expect_equal(l$SPEC_ID, "dslib.doublylinklist@1")
})

# 矩阵 case 1（out = [true,null×4,0,2,2,null,null]）。
test_that("case 1: append/insert_at/get_at/remove_at baseline", {
  l <- DoublyLinkList$new()
  expect_true(l$empty())                        # empty -> true
  invisible(l$append(1))                        # -> null
  invisible(l$append(2))                        # -> null
  invisible(l$insert_at(0, 0))                   # -> null（0 插到下标 0，右移）
  expect_equal(l$size(), 3L)                    # assert_size 3
  # assert_items [0, 1, 2]：快照（remove_at(0) 序列即规范顺序）。
  expect_equal(snapshot_items(l$clone()), list(0, 1, 2))
  expect_equal(l$get_at(0), 0)                   # get_at 0 -> 0
  expect_equal(l$get_at(2), 2)                   # get_at 2 -> 2
  expect_equal(l$remove_at(2), 2)               # remove_at 2 -> 2（尾端实际 O(1)）
  expect_equal(l$size(), 2L)                    # assert_size 2
  # assert_items [0, 1]。
  expect_equal(snapshot_items(l$clone()), list(0, 1))
})

# 矩阵 case 2（out = [null×5, 25, 15, null, 3, true, false]）。
test_that("case 2: insert_at middle, set_at, remove_at, contains", {
  l <- DoublyLinkList$new()
  invisible(l$append(10))
  invisible(l$append(20))
  invisible(l$append(30))
  invisible(l$insert_at(1, 15))
  # assert_items [10, 15, 20, 30]。
  expect_equal(snapshot_items(l$clone()), list(10, 15, 20, 30))
  invisible(l$set_at(2, 25))                     # -> null
  expect_equal(l$get_at(2), 25)                  # get_at 2 -> 25
  expect_equal(l$remove_at(1), 15)               # remove_at 1 -> 15
  # assert_items [10, 25, 30]。
  expect_equal(snapshot_items(l$clone()), list(10, 25, 30))
  expect_equal(l$size(), 3L)                    # size -> 3
  expect_true(l$contains(25))                    # contains 25 -> true
  expect_false(l$contains(99))                    # contains 99 -> false
})

# 矩阵 case 3（out = [null,null,5,true]）。
test_that("case 3: single element insert_at then remove_at", {
  l <- DoublyLinkList$new()
  invisible(l$insert_at(0, 5))                   # 空表首插（哨兵消灭空表特判）
  expect_equal(l$size(), 1L)                    # assert_size 1
  expect_equal(l$remove_at(0), 5)               # remove_at 0 -> 5
  expect_true(l$empty())                         # empty -> true
})

# 矩阵 case 4（out = [null,null,null,"b","b",1]）。
test_that("case 4: string elements", {
  l <- DoublyLinkList$new()
  invisible(l$append("a"))
  invisible(l$append("b"))
  # assert_items ["a", "b"]。
  expect_equal(snapshot_items(l$clone()), list("a", "b"))
  expect_equal(l$get_at(1), "b")                 # get_at 1 -> "b"
  expect_equal(l$remove_at(1), "b")              # remove_at 1 -> "b"
  expect_equal(l$size(), 1L)                     # size -> 1
})

# 矩阵 case 5（out = [null,null,null,0,true]）。
test_that("case 5: clear resets the list to empty", {
  l <- DoublyLinkList$new()
  invisible(l$append(3))
  invisible(l$append(4))
  invisible(l$clear())
  expect_equal(l$size(), 0L)                     # size -> 0
  expect_true(l$empty())                         # empty -> true
})

# 矩阵 case 6（out = [null,7,null,false]）。
test_that("case 6: remove sole element then contains", {
  l <- DoublyLinkList$new()
  invisible(l$append(7))
  expect_equal(l$remove_at(0), 7)               # remove_at 0 -> 7
  expect_equal(l$size(), 0L)                    # assert_size 0
  expect_false(l$contains(7))                    # contains 7 -> false
})

# 矩阵 case 7（error: BOUNDS）：空表 get_at(0)。
test_that("case 7: get_at on empty list raises dslib.BOUNDS", {
  l <- DoublyLinkList$new()
  expect_error(l$get_at(0), regexp = "dslib.BOUNDS")
})

# 矩阵 case 8（error: BOUNDS）：get_at(1) 越上界。
test_that("case 8: get_at beyond last index raises dslib.BOUNDS", {
  l <- DoublyLinkList$new()
  invisible(l$append(1))
  expect_error(l$get_at(1), regexp = "dslib.BOUNDS")
})

# 矩阵 case 9（error: BOUNDS）：set_at 越上界。
test_that("case 9: set_at beyond last index raises dslib.BOUNDS", {
  l <- DoublyLinkList$new()
  invisible(l$append(1))
  expect_error(l$set_at(1, 2), regexp = "dslib.BOUNDS")
})

# 矩阵 case 10（error: BOUNDS）：remove_at 越上界。
test_that("case 10: remove_at beyond last index raises dslib.BOUNDS", {
  l <- DoublyLinkList$new()
  invisible(l$append(1))
  expect_error(l$remove_at(1), regexp = "dslib.BOUNDS")
})

# 矩阵 case 11（error: INVALID）：insert_at 负下标（修正后口径：i<0 → INVALID）。
test_that("case 11: insert_at negative index raises dslib.INVALID", {
  l <- DoublyLinkList$new()
  expect_error(l$insert_at(-1, 5), regexp = "dslib.INVALID")
})

# 矩阵 case 12（error: BOUNDS）：insert_at 超范围（i > size()，修正后口径：BOUNDS）。
test_that("case 12: insert_at beyond size raises dslib.BOUNDS", {
  l <- DoublyLinkList$new()
  invisible(l$append(1))
  expect_error(l$insert_at(3, 5), regexp = "dslib.BOUNDS")
})

# 矩阵 case 13（error: BOUNDS）：clear 后 get_at(0)。
test_that("case 13: get_at after clear raises dslib.BOUNDS", {
  l <- DoublyLinkList$new()
  invisible(l$append(8))
  invisible(l$clear())
  expect_error(l$get_at(0), regexp = "dslib.BOUNDS")
})

# 契约 §2 不变量 4（fail before mutate）显式防回归（矩阵 error case 的补充）。
test_that("BOUNDS/INVALID error paths leave size and items unchanged", {
  l <- DoublyLinkList$new()
  invisible(l$append(1))
  invisible(l$append(2))
  before_size <- l$size()
  expect_error(l$get_at(2), regexp = "dslib.BOUNDS")
  expect_error(l$set_at(2, 9), regexp = "dslib.BOUNDS")
  expect_error(l$remove_at(2), regexp = "dslib.BOUNDS")
  expect_error(l$insert_at(-1, 9), regexp = "dslib.INVALID")
  expect_error(l$insert_at(3, 9), regexp = "dslib.BOUNDS")
  expect_equal(l$size(), before_size)          # 抛错路径下状态保持不变
  expect_equal(l$get_at(0), 1)
  expect_equal(l$get_at(1), 2)
})

# 契约 §2 不变量 2（双向对称性）：任意结点满足 node$next$prev 是 node 自身、
# node$prev$next 是 node 自身；正序（沿 next）与逆序（沿 prev）互为反序。
# 注：结点是 private 字段，测试经由公开行为等价观测——正序快照 vs 逆序快照
# （remove_at(0) 序列 vs remove_at(size-1) 序列反序对照）。
test_that("prev/next symmetry: forward and backward traversal agree", {
  l <- DoublyLinkList$new()
  invisible(l$append(1))
  invisible(l$append(2))
  invisible(l$append(3))
  invisible(l$insert_at(1, 99))
  # 正序（沿 next）：[1, 99, 2, 3]。
  forward <- snapshot_items(l$clone())
  expect_equal(forward, list(1, 99, 2, 3))
  # 逆序（沿 prev 的行为等价）：从尾端逐个 remove_at(size()-1)。
  backward <- list()
  while (!l$empty()) {
    backward[[length(backward) + 1L]] <- l$remove_at(l$size() - 1L)
  }
  expect_equal(backward, list(3, 2, 99, 1))   # 逆序 = 正序的反序
})

# 双向对称性——哨兵互指回归（空表与 clear 后：头尾哨兵必须恢复互指，
# 任何后续操作不再依赖旧结点引用）。
test_that("prev/next symmetry: empty list sentinel ring stays consistent", {
  l <- DoublyLinkList$new()
  expect_true(l$empty())
  invisible(l$append(1))
  invisible(l$append(2))
  invisible(l$clear())                           # 恢复 head_<->tail_ 互指
  expect_true(l$empty())
  invisible(l$append(5))                         # 空表上重建仍对称成立
  expect_equal(l$size(), 1L)
  expect_equal(l$remove_at(0), 5)
  expect_true(l$empty())
})

# 尾端 O(1) 定位（契约 §4 补充约定：i 在后半段从尾哨兵沿 prev 回走）行为回归。
test_that("backward locate path (second half) serves get_at/set_at/remove_at", {
  l <- DoublyLinkList$new()
  invisible(l$append(0))
  invisible(l$append(1))
  invisible(l$append(2))
  invisible(l$append(3))
  invisible(l$append(4))
  # size=5：i=4 走后半段（尾哨兵零步即达）。
  expect_equal(l$get_at(4), 4)
  invisible(l$set_at(4, 40))                     # 尾端写走回走路径
  expect_equal(l$get_at(4), 40)
  # size=5：i=3 走后半段（回走一步）。
  expect_equal(l$get_at(3), 3)
  expect_equal(l$remove_at(4), 40)               # 尾删走回走路径
  expect_equal(l$size(), 4L)
  expect_equal(snapshot_items(l$clone()), list(0, 1, 2, 3))
})

# 契约 §3 R 条目：$clone() 深拷贝，clone 后两个对象互不影响。
test_that("clone() is a deep copy (independent after clone)", {
  a <- DoublyLinkList$new()
  invisible(a$append(1))
  invisible(a$append(2))
  invisible(a$append(3))
  b <- a$clone()
  expect_equal(b$remove_at(1), 2)               # 动 b 不动 a
  expect_equal(a$size(), 3L)
  expect_equal(a$get_at(1), 2)
  expect_equal(b$size(), 2L)
  invisible(a$insert_at(3, 99))                   # 动 a 不动 b（a: [1,2,3,99]）
  expect_equal(b$size(), 2L)
  expect_equal(snapshot_items(b$clone()), list(1, 3))
})
