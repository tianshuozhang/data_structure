# dslib SparseMatrix 测试（testthat）。
#
# 来源：spec/tests/sparsematrix.json 矩阵（spec_version 1）手工转写——每个
# test_that 对应矩阵一个 case（含 error case），ops/out 逐条对照转写；
# 另加 $clone 深拷贝用例与 SPEC_ID 对账用例（DOD #6）。
#
# 辅助函数 snap_sm()：非破坏性取「规范顺序（三元组 (row, col) 字典序严格
# 递增）」快照（契约 §5），对应矩阵的 assert_items 断言操作。实现：get_at
# 只读观测逐项取（每项为 c(row, col, value)，与矩阵 [[r,c,v],...] 形态对照）。

snap_sm <- function(s) {
  n <- s$size()
  out <- vector("list", length = n)
  for (i in seq_len(n)) {
    out[[i]] <- s$get_at(i - 1L)
  }
  out
}

# ---- 矩阵 case 1：构造 + 三元组快照对账（行序为主序）----
test_that("sparsematrix matrix case 1: append + assert_items 快照走查", {
  m <- SparseMatrix$new()
  expect_equal(m$size(), 0)                  # ["assert_size",0]
  expect_equal(snap_sm(m), list())           # ["assert_items",[]]
  expect_true(m$empty())                     # ["empty"] -> true
  m$append(c(0L, 1L, 5L))                    # ["append",[0,1,5]] -> null
  expect_equal(m$size(), 1)                  # ["assert_size",1]
  expect_equal(snap_sm(m), list(c(0L, 1L, 5L)))  # ["assert_items",[[0,1,5]]]
  m$append(c(2L, 0L, 3L))                    # ["append",[2,0,3]] -> null
  expect_equal(m$size(), 2)                  # ["assert_size",2]
  expect_equal(snap_sm(m), list(c(0L, 1L, 5L), c(2L, 0L, 3L)))  # [[0,1,5],[2,0,3]]
})

# ---- 矩阵 case 2：get_at/set_at（替换后仍满足字典序不变量）----
test_that("sparsematrix matrix case 2: get_at/set_at 走查", {
  m <- SparseMatrix$new()
  m$append(c(0L, 1L, 5L))                    # -> null
  m$append(c(2L, 0L, 3L))                    # -> null
  expect_equal(m$get_at(0), c(0L, 1L, 5L))   # ["get_at",0] -> [0,1,5]
  expect_equal(m$get_at(1), c(2L, 0L, 3L))   # ["get_at",1] -> [2,0,3]
  m$set_at(1, c(2L, 2L, 7L))                 # ["set_at",1,[2,2,7]] -> null
  expect_equal(snap_sm(m), list(c(0L, 1L, 5L), c(2L, 2L, 7L)))  # [[0,1,5],[2,2,7]]
})

# ---- 矩阵 case 3：insert_at/remove_at（含返回值对账）----
test_that("sparsematrix matrix case 3: insert_at/remove_at 走查", {
  m <- SparseMatrix$new()
  m$append(c(0L, 1L, 5L))                    # -> null
  m$append(c(2L, 2L, 7L))                    # -> null
  m$insert_at(1, c(1L, 0L, 2L))              # ["insert_at",1,[1,0,2]] -> null
  expect_equal(snap_sm(m),
               list(c(0L, 1L, 5L), c(1L, 0L, 2L), c(2L, 2L, 7L)))
  expect_equal(m$remove_at(1), c(1L, 0L, 2L))  # ["remove_at",1] -> [1,0,2]
  expect_equal(snap_sm(m), list(c(0L, 1L, 5L), c(2L, 2L, 7L)))
  expect_equal(m$size(), 2)                  # ["assert_size",2]
})

# ---- 矩阵 case 4：insert_at(size, e) 与 append(e) 等价 ----
test_that("sparsematrix matrix case 4: insert_at(size, e) 表尾追加等价 append", {
  m <- SparseMatrix$new()
  m$append(c(0L, 0L, 1L))                    # -> null
  m$insert_at(1, c(1L, 1L, 2L))              # ["insert_at",1,[1,1,2]]（i==size）
  expect_equal(m$size(), 2)                  # ["assert_size",2]
  expect_equal(snap_sm(m), list(c(0L, 0L, 1L), c(1L, 1L, 2L)))
})

# ---- 矩阵 case 5：contains 真假两分支 ----
test_that("sparsematrix matrix case 5: contains 真假分支", {
  m <- SparseMatrix$new()
  m$append(c(0L, 0L, 1L))                    # -> null
  m$append(c(0L, 2L, 3L))                    # -> null
  expect_true(m$contains(c(0L, 2L, 3L)))     # ["contains",[0,2,3]] -> true
  expect_false(m$contains(c(0L, 2L, 9L)))   # ["contains",[0,2,9]] -> false
  expect_false(m$contains(c(1L, 0L, 1L)))    # ["contains",[1,0,1]] -> false
  expect_false(m$empty())                    # ["empty"] -> false
})

# ---- 矩阵 case 6：全零矩阵 contains 恒假 ----
test_that("sparsematrix matrix case 6: 空表 contains 恒假", {
  m <- SparseMatrix$new()
  expect_false(m$contains(c(0L, 0L, 1L)))    # ["contains",[0,0,1]] -> false
})

# ---- 矩阵 case 7：clear 后可继续 append ----
test_that("sparsematrix matrix case 7: clear 后继续 append", {
  m <- SparseMatrix$new()
  m$append(c(0L, 0L, 1L))                    # -> null
  m$append(c(1L, 1L, 2L))                    # -> null
  m$clear()                                  # -> null
  expect_equal(m$size(), 0)                  # ["assert_size",0]
  expect_equal(snap_sm(m), list())           # ["assert_items",[]]
  expect_true(m$empty())                     # ["empty"] -> true
  m$append(c(0L, 0L, 9L))                    # ["append",[0,0,9]] -> null
  expect_equal(m$size(), 1)                  # ["assert_size",1]
  expect_equal(snap_sm(m), list(c(0L, 0L, 9L)))  # ["assert_items",[[0,0,9]]]
})

# ---- 矩阵 case 8（error: BOUNDS）：空表 get_at ----
test_that("sparsematrix matrix case 8: 空表 get_at 抛 dslib.BOUNDS", {
  m <- SparseMatrix$new()
  expect_error(m$get_at(0), regexp = "dslib.BOUNDS")
})

# ---- 矩阵 case 9（error: BOUNDS）：remove_at 越界 ----
test_that("sparsematrix matrix case 9: remove_at 越界抛 dslib.BOUNDS", {
  m <- SparseMatrix$new()
  m$append(c(0L, 0L, 1L))                    # -> null
  expect_error(m$remove_at(1), regexp = "dslib.BOUNDS")
})

# ---- 矩阵 case 10（error: BOUNDS）：insert_at 越界 ----
test_that("sparsematrix matrix case 10: insert_at 越界抛 dslib.BOUNDS", {
  m <- SparseMatrix$new()
  expect_error(m$insert_at(2, c(0L, 0L, 1L)), regexp = "dslib.BOUNDS")
})

# ---- 矩阵 case 11（error: INVALID）：负下标 get_at ----
test_that("sparsematrix matrix case 11: 负下标 get_at 抛 dslib.INVALID", {
  m <- SparseMatrix$new()
  expect_error(m$get_at(-1), regexp = "dslib.INVALID")
})

# ---- 矩阵 case 12（error: INVALID）：负下标 insert_at ----
test_that("sparsematrix matrix case 12: 负下标 insert_at 抛 dslib.INVALID", {
  m <- SparseMatrix$new()
  expect_error(m$insert_at(-1, c(0L, 0L, 1L)), regexp = "dslib.INVALID")
})

# ---- 矩阵 case 13（error: INVALID）：append 重复坐标 ----
test_that("sparsematrix matrix case 13: append 重复坐标抛 dslib.INVALID", {
  m <- SparseMatrix$new()
  m$append(c(0L, 0L, 1L))                    # -> null
  expect_error(m$append(c(0L, 0L, 2L)), regexp = "dslib.INVALID")
})

# ---- 矩阵 case 14（error: INVALID）：append 零值 ----
test_that("sparsematrix matrix case 14: append 零值抛 dslib.INVALID", {
  m <- SparseMatrix$new()
  m$append(c(0L, 0L, 1L))                    # -> null
  expect_error(m$append(c(0L, 0L, 0L)), regexp = "dslib.INVALID")
})

# ---- 矩阵 case 15（error: INVALID）：append 乱序 ----
test_that("sparsematrix matrix case 15: append 乱序抛 dslib.INVALID", {
  m <- SparseMatrix$new()
  m$append(c(1L, 1L, 5L))                    # -> null
  expect_error(m$append(c(0L, 2L, 3L)), regexp = "dslib.INVALID")
})

# ---- 矩阵 case 16（error: INVALID）：set_at 零值 ----
test_that("sparsematrix matrix case 16: set_at 零值抛 dslib.INVALID", {
  m <- SparseMatrix$new()
  m$append(c(0L, 0L, 1L))                    # -> null
  expect_error(m$set_at(0, c(0L, 0L, 0L)), regexp = "dslib.INVALID")
})

# ---- DOD 附加：set_at 破坏字典序（左邻违反）——不变量校验补漏 ----
test_that("set_at 违反字典序不变量抛 dslib.INVALID（fail before mutate）", {
  m <- SparseMatrix$new()
  m$append(c(0L, 1L, 5L))                    # 表：(0,1,5)
  m$append(c(2L, 2L, 7L))                    # 表：(0,1,5),(2,2,7)
  # 替换表尾为字典序小于表头的坐标：与前驱 (0,1) 非严格递增 → INVALID。
  expect_error(m$set_at(1, c(0L, 0L, 9L)), regexp = "dslib.INVALID")
  # fail before mutate：抛错后三元组序列不变。
  expect_equal(snap_sm(m), list(c(0L, 1L, 5L), c(2L, 2L, 7L)))
  # 首项替换为大于后继的坐标：与后继 (2,2) 非严格递增 → INVALID。
  expect_error(m$set_at(0, c(5L, 0L, 9L)), regexp = "dslib.INVALID")
  expect_equal(snap_sm(m), list(c(0L, 1L, 5L), c(2L, 2L, 7L)))
})

# ---- DOD 附加：insert_at 乱序（违反不变量的插入向校验）----
test_that("insert_at 违反字典序不变量抛 dslib.INVALID（fail before mutate）", {
  m <- SparseMatrix$new()
  m$append(c(0L, 1L, 5L))                    # 表：(0,1,5)
  # 在 0 位插入字典序更大的坐标：与后继 (0,1) 非严格递增 → INVALID。
  expect_error(m$insert_at(0, c(1L, 0L, 9L)), regexp = "dslib.INVALID")
  expect_equal(snap_sm(m), list(c(0L, 1L, 5L)))  # fail before mutate
})

# ---- DOD 附加：$clone 深拷贝（引用语义对照 + 独立性）----
test_that("clone returns an independent deep copy (R reference semantics)", {
  a <- SparseMatrix$new()
  a$append(c(0L, 1L, 5L))
  a$append(c(2L, 0L, 3L))
  # 引用语义对照：直接赋值是别名，改动互通。
  alias <- a
  alias$append(c(3L, 3L, 9L))
  expect_equal(a$size(), 3)
  # 深拷贝：clone 之后互不影响。
  b <- a$clone()
  expect_equal(b$size(), 3)
  expect_equal(snap_sm(b), list(c(0L, 1L, 5L), c(2L, 0L, 3L), c(3L, 3L, 9L)))
  expect_equal(snap_sm(a), list(c(0L, 1L, 5L), c(2L, 0L, 3L), c(3L, 3L, 9L)))
  # 对副本的任何操作不影响原对象（独立性）。
  b$remove_at(0)
  expect_equal(b$size(), 2)
  expect_equal(a$size(), 3)
  expect_equal(snap_sm(a), list(c(0L, 1L, 5L), c(2L, 0L, 3L), c(3L, 3L, 9L)))
})

# ---- DOD 附加：SPEC_ID 对账（FORMAT.md §5 防漂移）----
test_that("SPEC_ID matches the sparsematrix matrix spec_version (anti-drift)", {
  # 矩阵 spec/tests/sparsematrix.json 文件头：
  # {"adt":"sparsematrix","spec_version":1}。
  m <- SparseMatrix$new()
  expect_equal(m$SPEC_ID, "dslib.sparsematrix@1")
})
