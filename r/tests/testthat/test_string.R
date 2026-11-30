# dslib Str 测试（testthat）。
#
# 来源：spec/tests/string.json 矩阵（spec_version 1）手工转写——每个
# test_that 对应矩阵一个 case（含 error case），ops/out 逐条对照转写；
# 另加 $clone 深拷贝用例与 SPEC_ID 对账用例（DOD #6）。
#
# 辅助函数 snap_str()：非破坏性取「规范顺序（字符正序）」快照（契约 §5），
# 对应矩阵的 assert_items 断言操作。实现：get_at 只读观测逐位取（对照
# seqlist 的快照写法——Str 的 get_at 只读，无需 clone 消耗）。

snap_str <- function(s) {
  n <- s$size()
  out <- vector("list", length = n)
  for (i in seq_len(n)) {
    out[[i]] <- s$get_at(i - 1L)
  }
  out
}

# ---- 矩阵 case 1：append/set_at/get_at/assert_items 走查 ----
test_that("string matrix case 1: append/get_at/set_at 走查", {
  s <- Str$new()
  s$append("d")                             # ["append","d"] -> null
  s$append("s")                             # ["append","s"] -> null
  expect_equal(s$size(), 2)                  # ["assert_size",2]
  expect_equal(snap_str(s), list("d", "s"))  # ["assert_items",["d","s"]]
  expect_equal(s$get_at(0), "d")             # ["get_at",0] -> "d"
  expect_equal(s$get_at(1), "s")             # ["get_at",1] -> "s"
  s$set_at(1, "b")                           # ["set_at",1,"b"] -> null
  expect_equal(snap_str(s), list("d", "b"))  # ["assert_items",["d","b"]]
})

# ---- 矩阵 case 2：insert_at 头插/中插 ----
test_that("string matrix case 2: insert_at 头插与中插", {
  s <- Str$new()
  s$insert_at(0, "b")                        # -> null
  expect_equal(snap_str(s), list("b"))       # ["assert_items",["b"]]
  s$insert_at(0, "a")                        # -> null
  expect_equal(snap_str(s), list("a", "b")) # ["assert_items",["a","b"]]
  s$insert_at(1, "c")                        # -> null
  expect_equal(snap_str(s), list("a", "c", "b"))  # ["assert_items",["a","c","b"]]
  expect_equal(s$size(), 3)                  # ["assert_size",3]
})

# ---- 矩阵 case 3：insert_at(size, e) 与 append(e) 尾插等价 ----
test_that("string matrix case 3: insert_at(size, e) 尾插等价 append", {
  s <- Str$new()
  s$append("a")                              # -> null
  s$append("b")                              # -> null
  s$append("c")                              # -> null
  s$insert_at(3, "d")                        # ["insert_at",3,"d"]（i==size 尾插）
  expect_equal(snap_str(s), list("a", "b", "c", "d"))  # ["assert_items",[...]]
  expect_equal(s$size(), 4)                  # ["assert_size",4]
})

# ---- 矩阵 case 4：remove_at 返回被移除字符 ----
test_that("string matrix case 4: remove_at 返回被移除字符", {
  s <- Str$new()
  s$append("a")                              # -> null
  s$append("b")                              # -> null
  expect_equal(s$remove_at(0), "a")          # ["remove_at",0] -> "a"
  expect_equal(s$size(), 1)                  # ["assert_size",1]
  expect_equal(snap_str(s), list("b"))       # ["assert_items",["b"]]
  expect_equal(s$remove_at(0), "b")          # ["remove_at",0] -> "b"
  expect_equal(s$size(), 0)                  # ["assert_size",0]
  expect_equal(snap_str(s), list())          # ["assert_items",[]]
  expect_true(s$empty())                     # ["empty"] -> true
})

# ---- 矩阵 case 5：contains 真假两分支 ----
test_that("string matrix case 5: contains 真假分支", {
  s <- Str$new()
  s$append("a")                              # -> null
  s$append("b")                              # -> null
  expect_true(s$contains("b"))               # ["contains","b"] -> true
  expect_false(s$contains("z"))              # ["contains","z"] -> false
  expect_false(s$empty())                    # ["empty"] -> false
})

# ---- 矩阵 case 6：空串 contains 恒假 ----
test_that("string matrix case 6: 空串 contains 恒假", {
  s <- Str$new()
  expect_false(s$contains("a"))              # ["contains","a"] -> false
})

# ---- 矩阵 case 7：clear ----
test_that("string matrix case 7: clear 后 size 0 且 empty", {
  s <- Str$new()
  s$append("x")                              # -> null
  s$append("y")                              # -> null
  s$clear()                                  # -> null
  expect_equal(s$size(), 0)                  # ["assert_size",0]
  expect_equal(snap_str(s), list())          # ["assert_items",[]]
  expect_true(s$empty())                     # ["empty"] -> true
})

# ---- 矩阵 case 8（error: BOUNDS）：空串 get_at ----
test_that("string matrix case 8: 空串 get_at 抛 dslib.BOUNDS", {
  s <- Str$new()
  expect_error(s$get_at(0), regexp = "dslib.BOUNDS")
})

# ---- 矩阵 case 9（error: BOUNDS）：remove_at 越界 ----
test_that("string matrix case 9: remove_at 越界抛 dslib.BOUNDS", {
  s <- Str$new()
  s$append("a")                              # -> null
  expect_error(s$remove_at(1), regexp = "dslib.BOUNDS")
})

# ---- 矩阵 case 10（error: BOUNDS）：insert_at 越界 ----
test_that("string matrix case 10: insert_at 越界抛 dslib.BOUNDS", {
  s <- Str$new()
  expect_error(s$insert_at(2, "a"), regexp = "dslib.BOUNDS")
})

# ---- 矩阵 case 11（error: INVALID）：负下标 get_at ----
test_that("string matrix case 11: 负下标 get_at 抛 dslib.INVALID", {
  s <- Str$new()
  expect_error(s$get_at(-1), regexp = "dslib.INVALID")
})

# ---- 矩阵 case 12（error: INVALID）：负下标 insert_at ----
test_that("string matrix case 12: 负下标 insert_at 抛 dslib.INVALID", {
  s <- Str$new()
  expect_error(s$insert_at(-1, "a"), regexp = "dslib.INVALID")
})

# ---- DOD 附加：$clone 深拷贝（引用语义对照 + 独立性）----
test_that("clone returns an independent deep copy (R reference semantics)", {
  a <- Str$new()
  a$append("a")
  a$append("b")
  # 引用语义对照：直接赋值是别名，改动互通。
  alias <- a
  alias$append("z")
  expect_equal(a$size(), 3)
  # 深拷贝：clone 之后互不影响。
  b <- a$clone()
  expect_equal(b$size(), 3)
  expect_equal(snap_str(b), list("a", "b", "z"))
  expect_equal(snap_str(a), list("a", "b", "z"))
  # 对副本的任何操作不影响原对象（独立性）。
  b$append("w")
  expect_equal(b$size(), 4)
  expect_equal(a$size(), 3)
  b$remove_at(0)
  expect_equal(snap_str(b), list("b", "z", "w"))
  expect_equal(snap_str(a), list("a", "b", "z"))  # a 的字符序列不受 b 的影响
})

# ---- DOD 附加：SPEC_ID 对账（FORMAT.md §5 防漂移）----
test_that("SPEC_ID matches the string matrix spec_version (anti-drift)", {
  # 矩阵 spec/tests/string.json 文件头：{"adt":"string","spec_version":1}。
  s <- Str$new()
  expect_equal(s$SPEC_ID, "dslib.string@1")
})
