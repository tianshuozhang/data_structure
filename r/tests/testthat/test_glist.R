# dslib GList 测试（testthat）。
#
# 来源：spec/tests/glist.json 矩阵（spec_version 1）手工转写——每个 test_that
# 对应矩阵一个 case（含 error case），ops/out 逐条对照转写；另加 $clone
# 递归深拷贝用例、子表嵌套构造用例（契约 §7：嵌套 case 属矩阵增强项，
# 单元测试先补教学覆盖）与 SPEC_ID 对账用例（DOD #6）。
#
# 辅助函数 snap_glist()：非破坏性取「规范顺序（顶层下标正序）」快照
# （契约 §5），对应矩阵的 assert_items 断言操作（本版矩阵只比对纯原子
# 顶层——含子表哨兵 null 的混合快照不进入矩阵比对，见契约 §4 补充约定）。
# 实现：get_at 只读观测逐项取；子表元素（is.list 判别）记 NULL 哨兵
#（契约 §5 快照形态：原子记整数值、子表记 null）——与 debug_repr 的
# 教学口径一致，本函数用于单元测试的人读断言。
# 注意 R 陷阱：out[[i]] <- NULL 是「删除元素」而非「存入 NULL」（[[<- 的
# NULL 特例语义），故哨兵与原子统一走 out[i] <- list(值) 的 [<- 形态
#（长度恒定，NULL 哨兵原位保留）。

snap_glist <- function(g) {
  n <- g$size()
  out <- vector("list", length = n)
  for (i in seq_len(n)) {
    e <- g$get_at(i - 1L)
    if (is.list(e)) {
      out[i] <- list(NULL)  # 子表哨兵（契约 §5：子表记 null，不进入矩阵比对）
    } else {
      out[i] <- list(e)
    }
  }
  out
}

# ---- 矩阵 case 1：原子元素 append/get_at/set_at 走查 ----
test_that("glist matrix case 1: append/get_at/set_at 原子走查", {
  g <- GList$new()
  g$append(1L)                              # ["append",1] -> null
  g$append(2L)                              # ["append",2] -> null
  expect_equal(g$size(), 2)                  # ["assert_size",2]
  expect_equal(snap_glist(g), list(1L, 2L)) # ["assert_items",[1,2]]
  expect_equal(g$get_at(0), 1L)             # ["get_at",0] -> 1
  expect_equal(g$get_at(1), 2L)             # ["get_at",1] -> 2
  g$set_at(1, 9L)                           # ["set_at",1,9] -> null
  expect_equal(snap_glist(g), list(1L, 9L)) # ["assert_items",[1,9]]
})

# ---- 矩阵 case 2：insert_at 头插/中插 ----
test_that("glist matrix case 2: insert_at 头插与中插", {
  g <- GList$new()
  g$insert_at(0, 1L)                        # ["insert_at",0,1] -> null
  expect_equal(snap_glist(g), list(1L))    # ["assert_items",[1]]
  g$insert_at(0, 2L)                        # -> null
  expect_equal(snap_glist(g), list(2L, 1L))  # ["assert_items",[2,1]]
  g$insert_at(1, 3L)                        # -> null
  expect_equal(snap_glist(g), list(2L, 3L, 1L))  # ["assert_items",[2,3,1]]
  expect_equal(g$size(), 3)                 # ["assert_size",3]
})

# ---- 矩阵 case 3：insert_at(size, e) 与 append(e) 尾插等价 ----
test_that("glist matrix case 3: insert_at(size, e) 尾插等价 append", {
  g <- GList$new()
  g$append(1L)                              # -> null
  g$append(2L)                              # -> null
  g$append(3L)                              # -> null
  g$insert_at(3, 4L)                        # ["insert_at",3,4]（i==size 尾插）
  expect_equal(snap_glist(g), list(1L, 2L, 3L, 4L))  # ["assert_items",[1,2,3,4]]
  expect_equal(g$size(), 4)                 # ["assert_size",4]
})

# ---- 矩阵 case 4：remove_at 返回被移除元素 ----
test_that("glist matrix case 4: remove_at 返回被移除元素", {
  g <- GList$new()
  g$append(1L)                              # -> null
  g$append(2L)                              # -> null
  expect_equal(g$remove_at(0), 1L)           # ["remove_at",0] -> 1
  expect_equal(g$size(), 1)                  # ["assert_size",1]
  expect_equal(snap_glist(g), list(2L))     # ["assert_items",[2]]
  expect_equal(g$remove_at(0), 2L)          # ["remove_at",0] -> 2
  expect_equal(g$size(), 0)                  # ["assert_size",0]
  expect_equal(snap_glist(g), list())       # ["assert_items",[]]
  expect_true(g$empty())                     # ["empty"] -> true
})

# ---- 矩阵 case 5：contains 真假两分支 ----
test_that("glist matrix case 5: contains 真假分支", {
  g <- GList$new()
  g$append(1L)                              # -> null
  g$append(2L)                              # -> null
  expect_true(g$contains(2L))               # ["contains",2] -> true
  expect_false(g$contains(9L))              # ["contains",9] -> false
  expect_false(g$empty())                    # ["empty"] -> false
})

# ---- 矩阵 case 6：空表 contains 恒假 ----
test_that("glist matrix case 6: 空表 contains 恒假", {
  g <- GList$new()
  expect_false(g$contains(7L))              # ["contains",7] -> false
})

# ---- 矩阵 case 7：clear ----
test_that("glist matrix case 7: clear 后 size 0 且 empty", {
  g <- GList$new()
  g$append(1L)                              # -> null
  g$append(2L)                              # -> null
  g$clear()                                  # -> null
  expect_equal(g$size(), 0)                  # ["assert_size",0]
  expect_equal(snap_glist(g), list())       # ["assert_items",[]]
  expect_true(g$empty())                     # ["empty"] -> true
})

# ---- 矩阵 case 8（error: BOUNDS）：空表 get_at ----
test_that("glist matrix case 8: 空表 get_at 抛 dslib.BOUNDS", {
  g <- GList$new()
  expect_error(g$get_at(0), regexp = "dslib.BOUNDS")
})

# ---- 矩阵 case 9（error: BOUNDS）：remove_at 越界 ----
test_that("glist matrix case 9: remove_at 越界抛 dslib.BOUNDS", {
  g <- GList$new()
  g$append(1L)                              # -> null
  expect_error(g$remove_at(1), regexp = "dslib.BOUNDS")
})

# ---- 矩阵 case 10（error: BOUNDS）：insert_at 越界 ----
test_that("glist matrix case 10: insert_at 越界抛 dslib.BOUNDS", {
  g <- GList$new()
  expect_error(g$insert_at(2, 1L), regexp = "dslib.BOUNDS")
})

# ---- 矩阵 case 11（error: INVALID）：负下标 get_at ----
test_that("glist matrix case 11: 负下标 get_at 抛 dslib.INVALID", {
  g <- GList$new()
  expect_error(g$get_at(-1), regexp = "dslib.INVALID")
})

# ---- 矩阵 case 12（error: INVALID）：负下标 insert_at ----
test_that("glist matrix case 12: 负下标 insert_at 抛 dslib.INVALID", {
  g <- GList$new()
  expect_error(g$insert_at(-1, 1L), regexp = "dslib.INVALID")
})

# ---- DOD 附加：子表构造与嵌套（契约 §7 增强项先补单元覆盖）----
test_that("子表嵌套：子表整体计 1（顶层长度口径）+ get_at 返回子表对象", {
  g <- GList$new()
  g$append(1L)
  sub <- GList$new()       # 子表对象（递归结构：R list 即递归载体）
  sub$append(2L)
  sub$append(3L)
  g$append(sub)           # 子表整体计 1
  g$append(4L)
  # 顶层长度：原子计 1、子表整体计 1，不递归展开（契约 §2 #2）。
  expect_equal(g$size(), 3)
  expect_equal(g$get_at(0), 1L)
  expect_equal(g$get_at(2), 4L)
  # get_at 返回子表对象本身：可继续调用 glist 方法（契约 §4 #1）。
  got <- g$get_at(1)
  expect_true(inherits(got, "dslib.GList"))
  expect_equal(got$size(), 2)
  expect_equal(got$get_at(0), 2L)
  expect_equal(got$get_at(1), 3L)
  # 快照：子表记 NULL 哨兵（契约 §5 教学口径：[1, null, 4]）。
  expect_equal(snap_glist(g), list(1L, NULL, 4L))
})

test_that("子表嵌套：空子表 (()) 不空且 size==1（≠ 空表）", {
  g <- GList$new()
  g$append(GList$new())   # (())：顶层 1 个空子表
  expect_equal(g$size(), 1)
  expect_false(g$empty())  # 契约 §4 #8：(()) 不空
  sub <- g$get_at(0)
  expect_true(sub$empty()) # 子表自身是空表
  expect_equal(sub$size(), 0)
})

test_that("子表嵌套：多层嵌套（递归闭合不变量）", {
  inner <- GList$new()
  inner$append(10L)
  inner$append(20L)
  outer <- GList$new()
  outer$append(1L)
  outer$append(inner)     # 二层嵌套：外层的子表自身含元素
  outer$append(2L)
  expect_equal(outer$size(), 3)
  mid <- outer$get_at(1)
  expect_equal(mid$size(), 2)
  expect_equal(mid$get_at(0), 10L)
  expect_equal(mid$get_at(1), 20L)
  # 递归观测：外层 → 中层 → 内层原子。
  expect_equal(outer$get_at(1)$get_at(1), 20L)
})

test_that("子表嵌套：contains 只对顶层原子生效", {
  g <- GList$new()
  g$append(1L)
  sub <- GList$new()
  sub$append(2L)
  g$append(sub)
  g$append(3L)
  expect_true(g$contains(1L))
  expect_false(g$contains(2L))   # 2 只在子表内，不在顶层原子
  expect_true(g$contains(3L))
  # 子表对象作为 contains 实参：恒 FALSE（契约 §4 #6）。
  expect_false(g$contains(sub))
})

test_that("子表嵌套：remove_at 返回子表对象（引用）+ fail before mutate", {
  g <- GList$new()
  g$append(1L)
  sub <- GList$new()
  sub$append(2L)
  g$append(sub)
  removed <- g$remove_at(1)
  expect_equal(g$size(), 1)
  expect_true(inherits(removed, "dslib.GList"))
  expect_equal(removed$size(), 1)
  expect_equal(removed$get_at(0), 2L)
})

test_that("元素合法性：第三种形态拒绝（dslib.INVALID）", {
  g <- GList$new()
  expect_error(g$append("a"), regexp = "dslib.INVALID")       # 字符串原子
  expect_error(g$append(list(1L)), regexp = "dslib.INVALID")   # 裸 list
  expect_error(g$append(c(1L, 2L)), regexp = "dslib.INVALID") # 多元素向量
  expect_error(g$append(1.5), regexp = "dslib.INVALID")        # 双精度
  expect_error(g$set_at(0, "a"), regexp = "dslib.BOUNDS")     # set_at 先查下标
  g$append(1L)
  expect_error(g$set_at(0, "a"), regexp = "dslib.INVALID")
  expect_error(g$insert_at(0, TRUE), regexp = "dslib.INVALID")
  # fail before mutate：抛错路径下顶层元素序列不变。
  expect_equal(g$size(), 1)
  expect_equal(snap_glist(g), list(1L))
})

# ---- DOD 附加：$clone 递归深拷贝（含各自子表，契约 §3 R 条目）----
test_that("clone returns an independent recursive deep copy", {
  a <- GList$new()
  a$append(1L)
  sub <- GList$new()
  sub$append(2L)
  sub$append(3L)
  a$append(sub)
  a$append(4L)
  # 引用语义对照：直接赋值是别名，改动互通。
  alias <- a
  alias$append(9L)
  expect_equal(a$size(), 4)
  # 递归深拷贝：clone 之后两个对象（含各自子表）互不影响。
  b <- a$clone()
  expect_equal(b$size(), 4)
  expect_equal(b$get_at(1)$size(), 2)
  # 对副本子表的操作不影响原对象子表（递归独立性——glist 特有差异）。
  b_sub <- b$get_at(1)
  b_sub$append(99L)
  expect_equal(b$get_at(1)$size(), 3)
  expect_equal(a$get_at(1)$size(), 2)  # 原对象的子表不受副本子表修改影响
  # 对副本顶层的操作不影响原对象顶层。
  b$remove_at(0)
  expect_equal(b$size(), 3)
  expect_equal(a$size(), 4)
  expect_equal(snap_glist(a), list(1L, NULL, 4L, 9L))
})

# ---- DOD 附加：SPEC_ID 对账（FORMAT.md §5 防漂移）----
test_that("SPEC_ID matches the glist matrix spec_version (anti-drift)", {
  # 矩阵 spec/tests/glist.json 文件头：{"adt":"glist","spec_version":1}。
  g <- GList$new()
  expect_equal(g$SPEC_ID, "dslib.glist@1")
})
