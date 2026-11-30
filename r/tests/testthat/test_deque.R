# testthat 用例：Deque（R6 版），矩阵 spec/tests/deque.json @ spec_version 1 的手工转写。
# 覆盖：双端交替操作（push_front/push_back 混合、pop_front/pop_back 混合）正序
# 逐步教学 case、assert_size/assert_items 快照（头→尾）、错误码 EMPTY 用例
# ≥2 条（front 端与 back 端各一，矩阵实为 3 条：冷启动 pop_front / pop_back 放空后
# 再 pop_back / pop_front 放空后再 pop_front）；
# 另含 $clone 深拷贝、SPEC_ID 对账、fail before mutate 防回归
# （矩阵 error case 只断言抛错，状态不变性在此显式补测，对应契约 §2 不变量 4）。
# 本机无 R 环境：本文件为人工自查转写（语法与语义逐 case 对照矩阵），未经 testthat 运行。

test_that("SPEC_ID matches the deque matrix spec_version (anti-drift)", {
  d <- Deque$new()
  expect_equal(d$SPEC_ID, "dslib.deque@1")
})

# 矩阵 case 1（out = [null×5, 0, null, 2, null]）。
test_that("case 1: mixed push_front/push_back then pop both ends", {
  d <- Deque$new()
  invisible(d$push_back(1))                    # -> null
  invisible(d$push_back(2))                    # -> null
  invisible(d$push_front(0))                   # -> null
  expect_equal(d$size(), 3L)                  # assert_size 3
  # assert_items [0, 1, 2]：push 后立即 pop 观测法（契约 §4：无 front/back
  # 只读观测，两端语义由 pop 返回值承载）。快照点用 clone 保状态重放。
  snapshot <- d$clone()
  expect_equal(d$pop_front(), 0)               # pop_front -> 0（顺序首元素）
  expect_equal(d$size(), 2L)                  # assert_size 2
  expect_equal(d$pop_back(), 2)                # pop_back -> 2（顺序末元素）
  # assert_items [1]：剩余唯一元素。
  expect_equal(snapshot$size(), 3L)            # clone 不受原对象影响
  expect_equal(snapshot$pop_front(), 0)
  expect_equal(snapshot$pop_front(), 1)
  expect_equal(snapshot$pop_front(), 2)
})

# 矩阵 case 2（out = [null×5, 4, 1, null, null, 2, 5, null, null, true, 0]）。
test_that("case 2: interleaved both-end operations with clear at the end", {
  d <- Deque$new()
  invisible(d$push_front(2))
  invisible(d$push_back(3))
  invisible(d$push_front(1))
  invisible(d$push_back(4))
  # assert_items [1, 2, 3, 4]：两端放空观测快照。
  expect_equal(d$pop_front(), 1)               # pop_front -> 1
  expect_equal(d$pop_back(), 4)                # pop_back -> 4
  # assert_items [2, 3]。
  invisible(d$push_back(5))
  expect_equal(d$pop_front(), 2)               # pop_front -> 2
  expect_equal(d$pop_back(), 5)                # pop_back -> 5
  # assert_items [3]。
  expect_equal(d$size(), 1L)
  expect_equal(d$pop_back(), 3)
  invisible(d$clear())                          # clear -> null
  expect_true(d$empty())                        # empty -> true
  expect_equal(d$size(), 0L)                   # size -> 0
})

# 矩阵 case 3（out = [null, 7, null, 8, true, 0]）。
test_that("case 3: single-element push/pop from both ends", {
  d <- Deque$new()
  invisible(d$push_back(7))
  expect_equal(d$pop_back(), 7)                 # pop_back -> 7
  invisible(d$push_front(8))
  expect_equal(d$pop_front(), 8)                # pop_front -> 8
  expect_true(d$empty())                       # empty -> true
  expect_equal(d$size(), 0L)                    # size -> 0
})

# 矩阵 case 4（out = [null,null,null,3,false,0,2,1,null]）。
test_that("case 4: size/empty interleave then drain both ends", {
  d <- Deque$new()
  invisible(d$push_front(1))
  invisible(d$push_back(2))
  invisible(d$push_front(0))
  expect_equal(d$size(), 3L)                   # size -> 3
  expect_false(d$empty())                     # empty -> false
  expect_equal(d$pop_front(), 0)               # pop_front -> 0
  expect_equal(d$pop_back(), 2)                # pop_back -> 2
  expect_equal(d$pop_front(), 1)               # pop_front -> 1
  expect_equal(d$size(), 0L)                   # assert_size 0
})

# 矩阵 case 5（error: EMPTY）：冷启动 pop_front（front 端覆盖）。
test_that("case 5: pop_front from empty deque raises dslib.EMPTY (front end)", {
  d <- Deque$new()
  expect_error(d$pop_front(), regexp = "dslib.EMPTY")
})

# 矩阵 case 6（error: EMPTY）：pop_back 放空后再 pop_back（back 端覆盖）。
test_that("case 6: pop_back after draining raises dslib.EMPTY (back end)", {
  d <- Deque$new()
  invisible(d$push_back(1))
  expect_equal(d$pop_back(), 1)
  expect_error(d$pop_back(), regexp = "dslib.EMPTY")
})

# 矩阵 case 7（error: EMPTY）：pop_front 放空后再 pop_front（front 端再覆盖）。
test_that("case 7: pop_front after draining raises dslib.EMPTY (front end again)", {
  d <- Deque$new()
  invisible(d$push_front(1))
  expect_equal(d$pop_front(), 1)
  expect_error(d$pop_front(), regexp = "dslib.EMPTY")
})

# 契约 §2 不变量 4（fail before mutate）显式防回归（矩阵 error case 的补充）。
test_that("EMPTY error paths leave size unchanged", {
  d <- Deque$new()
  expect_error(d$pop_front(), regexp = "dslib.EMPTY")
  expect_error(d$pop_back(), regexp = "dslib.EMPTY")
  expect_equal(d$size(), 0L)                  # 抛错路径下状态保持不变
  expect_true(d$empty())
})

# 契约 §3 R 条目：$clone() 深拷贝，clone 后两个对象互不影响。
test_that("clone() is a deep copy (independent after clone)", {
  a <- Deque$new()
  invisible(a$push_back(1))
  invisible(a$push_back(2))
  b <- a$clone()
  expect_equal(b$pop_front(), 1)              # 动 b 不动 a
  expect_equal(a$size(), 2L)
  expect_equal(a$pop_back(), 2)
  expect_equal(b$size(), 1L)
  expect_equal(b$pop_back(), 2)
  invisible(a$push_front(99))                   # 动 a 不动 b
  expect_equal(b$size(), 0L)
  expect_true(b$empty())
})
