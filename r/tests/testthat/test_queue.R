# testthat 用例：Queue（R6 版），矩阵 spec/tests/queue.json @ spec_version 1 的手工转写。
# 覆盖：FIFO 次序逐步教学 case、assert_size/assert_items 快照（队头→队尾）、
# 错误码 EMPTY 用例（dequeue on empty / front on empty，含 clear 后与放空后）；
# 另含 $clone 深拷贝、SPEC_ID 对账、fail before mutate 防回归
# （矩阵 error case 只断言抛错，状态不变性在此显式补测，对应契约 §2 不变量 4）。
# 本机无 R 环境：本文件为人工自查转写（语法与语义逐 case 对照矩阵），未经 testthat 运行。

test_that("SPEC_ID matches the queue matrix spec_version (anti-drift)", {
  q <- Queue$new()
  expect_equal(q$SPEC_ID, "dslib.queue@1")
})

# 矩阵 case 1：FIFO 次序 + 观测快照（out = [true,null,1,null,null,1,1,null,null,2,true]）。
test_that("case 1: FIFO order with intermediate snapshots", {
  q <- Queue$new()
  expect_true(q$empty())                       # empty -> true
  invisible(q$enqueue(1))                      # enqueue 1 -> null
  expect_equal(q$size(), 1L)                   # size -> 1
  invisible(q$enqueue(2))                      # enqueue 2 -> null
  # assert_items [1, 2]：快照点用 clone 保状态，放空 clone 观测（队头→队尾即出队次序）。
  snapshot <- q$clone()
  expect_equal(snapshot$dequeue(), 1)
  expect_equal(snapshot$dequeue(), 2)
  expect_equal(q$front(), 1)                   # front -> 1
  expect_equal(q$dequeue(), 1)                 # dequeue -> 1
  expect_equal(q$size(), 1L)                   # assert_size 1
  # assert_items [2]：剩余唯一元素（clone 快照）。
  expect_equal(q$front(), 2)
  expect_equal(q$dequeue(), 2)                 # dequeue -> 2（FIFO：后进后出）
  expect_true(q$empty())                       # empty -> true
})

# 矩阵 case 2：三元素入队后逐一出队（out = [null×5, 10, 10, 20, 30, null]）。
test_that("case 2: enqueue three then drain in FIFO order", {
  q <- Queue$new()
  invisible(q$enqueue(10))
  invisible(q$enqueue(20))
  invisible(q$enqueue(30))
  expect_equal(q$size(), 3L)                  # assert_size 3
  # assert_items [10, 20, 30]：快照点用 clone 保状态观测（队头→队尾即出队次序）。
  snapshot <- q$clone()
  expect_equal(snapshot$dequeue(), 10)
  expect_equal(snapshot$dequeue(), 20)
  expect_equal(snapshot$dequeue(), 30)
  expect_equal(q$front(), 10)                 # front -> 10
  expect_equal(q$dequeue(), 10)               # dequeue -> 10
  expect_equal(q$dequeue(), 20)                # dequeue -> 20
  expect_equal(q$dequeue(), 30)               # dequeue -> 30
  expect_equal(q$size(), 0L)                  # assert_size 0
})

# 矩阵 case 3：交错入出队后 front（out = [null,1,null,null,2,3,null,1]）。
test_that("case 3: interleaved enqueue/dequeue keeps FIFO order", {
  q <- Queue$new()
  invisible(q$enqueue(1))                     # -> null
  expect_equal(q$dequeue(), 1)                 # dequeue -> 1
  invisible(q$enqueue(2))                      # -> null
  invisible(q$enqueue(3))                     # -> null
  expect_equal(q$dequeue(), 2)                 # dequeue -> 2
  expect_equal(q$front(), 3)                   # front -> 3
  # assert_items [3]：仅剩 3（clone 快照）。
  snapshot <- q$clone()
  expect_equal(snapshot$dequeue(), 3)
  expect_equal(q$size(), 1L)                  # size -> 1
})

# 矩阵 case 4：字符串元素（out = [null,null,null,"a","a",1]）。
test_that("case 4: string elements observe the same FIFO order", {
  q <- Queue$new()
  invisible(q$enqueue("a"))
  invisible(q$enqueue("b"))
  # assert_items ["a", "b"]：快照点用 clone 保状态观测。
  snapshot <- q$clone()
  expect_equal(snapshot$dequeue(), "a")
  expect_equal(snapshot$dequeue(), "b")
  expect_equal(q$front(), "a")                # front -> "a"
  expect_equal(q$dequeue(), "a")              # dequeue -> "a"
  expect_equal(q$size(), 1L)                   # size -> 1
})

# 矩阵 case 5：clear 后空（out = [null,null,null,0,true]）。
test_that("case 5: clear resets the queue to empty", {
  q <- Queue$new()
  invisible(q$enqueue(3))
  invisible(q$enqueue(4))
  invisible(q$clear())
  expect_equal(q$size(), 0L)                  # size -> 0
  expect_true(q$empty())                      # empty -> true
})

# 矩阵 case 6（error: EMPTY）：dequeue on empty。
test_that("case 6: dequeue from empty queue raises dslib.EMPTY", {
  q <- Queue$new()
  expect_error(q$dequeue(), regexp = "dslib.EMPTY")
})

# 矩阵 case 7（error: EMPTY）：front on empty。
test_that("case 7: front on empty queue raises dslib.EMPTY", {
  q <- Queue$new()
  expect_error(q$front(), regexp = "dslib.EMPTY")
})

# 矩阵 case 8（error: EMPTY）：clear 后 front。
test_that("case 8: front after clear raises dslib.EMPTY", {
  q <- Queue$new()
  invisible(q$enqueue(7))
  invisible(q$clear())
  expect_error(q$front(), regexp = "dslib.EMPTY")
})

# 矩阵 case 9（error: EMPTY）：放空后继续 dequeue。
test_that("case 9: dequeue after draining raises dslib.EMPTY", {
  q <- Queue$new()
  invisible(q$enqueue(5))
  expect_equal(q$dequeue(), 5)
  expect_error(q$dequeue(), regexp = "dslib.EMPTY")
})

# 契约 §2 不变量 4（fail before mutate）显式防回归（矩阵 error case 的补充）。
test_that("EMPTY error paths leave size and items unchanged", {
  q <- Queue$new()
  expect_error(q$dequeue(), regexp = "dslib.EMPTY")
  expect_error(q$front(), regexp = "dslib.EMPTY")
  expect_equal(q$size(), 0L)                  # 抛错路径下状态保持不变
  expect_true(q$empty())
})

# 契约 §3 R 条目：$clone() 深拷贝，clone 后两个对象互不影响。
test_that("clone() is a deep copy (independent after clone)", {
  a <- Queue$new()
  invisible(a$enqueue(1))
  invisible(a$enqueue(2))
  b <- a$clone()
  # 别名语义对照：赋值是别名，$clone() 才是深拷贝。
  expect_equal(b$dequeue(), 1)                # 动 b 不动 a
  expect_equal(a$size(), 2L)
  expect_equal(a$front(), 1)
  expect_equal(b$size(), 1L)
  invisible(a$enqueue(99))                     # 动 a 不动 b
  expect_equal(b$size(), 1L)
})
