# dslib Heap 测试（testthat）。
#
# 来源：spec/tests/heap.json 矩阵（spec_version 1）手工转写——R 端 JSON 矩阵
# runner 属 WP-R2（M3 树族断言词扩展见 matrix_runner.R），本文件每个
# test_that 对应矩阵一个 case（含 error case），ops/out 逐条对照转写；
# 另加 $clone 深拷贝用例与 SPEC_ID 对账用例（DOD #5）。
#
# 【矩阵缺陷登记——已修复（551af05）】：矩阵 case 3（乱序六值插入）原
# 断言为裸插入数组（未 sift-up），已修正为 [1,2,3,8,4,6] / [1,2,8,4,3,6]
# （sift-up 确定算法，经编排者 PowerShell 模拟独立验证）。本文件自始按
# 契约正确值转写。
#
# 辅助快照：snap_levelorder / snap_preorder / snap_inorder /
# snap_postorder——先 $clone() 深拷贝再对副本遍历（与矩阵 runner 的
# tree_dfs_array 同算法，孩子 2i+1/2i+2，0-based），原对象不受影响。

snap_levelorder <- function(h) {
  tmp <- h$clone()
  priv <- tmp$.__enclos_env__$private$items_
  out <- vector("list", length = length(priv))
  for (i in seq_along(priv)) {
    out[[i]] <- priv[[i]]
  }
  out
}

snap_preorder <- function(h) {
  tmp <- h$clone()
  tree_dfs_from_items <- function(items, i) {
    if (i >= length(items)) {
      return(list())
    }
    c(list(items[[i + 1L]]),
      tree_dfs_from_items(items, 2L * i + 1L),
      tree_dfs_from_items(items, 2L * i + 2L))
  }
  tree_dfs_from_items(tmp$.__enclos_env__$private$items_, 0L)
}

snap_inorder <- function(h) {
  tmp <- h$clone()
  tree_dfs_from_items <- function(items, i) {
    if (i >= length(items)) {
      return(list())
    }
    c(tree_dfs_from_items(items, 2L * i + 1L),
      list(items[[i + 1L]]),
      tree_dfs_from_items(items, 2L * i + 2L))
  }
  tree_dfs_from_items(tmp$.__enclos_env__$private$items_, 0L)
}

snap_postorder <- function(h) {
  tmp <- h$clone()
  tree_dfs_from_items <- function(items, i) {
    if (i >= length(items)) {
      return(list())
    }
    c(tree_dfs_from_items(items, 2L * i + 1L),
      tree_dfs_from_items(items, 2L * i + 2L),
      list(items[[i + 1L]]))
  }
  tree_dfs_from_items(tmp$.__enclos_env__$private$items_, 0L)
}

# ---- 矩阵 case 1（空堆构造）----
test_that("heap matrix case 1: 空堆 size/items/empty", {
  h <- Heap$new()
  expect_equal(h$size(), 0)             # ["assert_size", 0]
  expect_equal(snap_levelorder(h), list())  # ["assert_items", []]
  expect_true(h$empty())                # ["empty"] -> true
})

# ---- 矩阵 case 2（上滤 + 四断言联合对账）----
test_that("heap matrix case 2: 上滤层序快照 + 三种深度优先对账", {
  h <- Heap$new()
  h$insert(5)
  h$insert(3)
  expect_equal(h$size(), 2)
  expect_equal(snap_levelorder(h), list(3, 5))
  h$insert(8)
  expect_equal(snap_levelorder(h), list(3, 5, 8))
  h$insert(1)
  expect_equal(h$size(), 4)
  expect_equal(snap_levelorder(h), list(1, 3, 8, 5))
  expect_equal(snap_preorder(h), list(1, 3, 5, 8))
  expect_equal(snap_inorder(h), list(3, 5, 1, 8))
  expect_equal(snap_postorder(h), list(5, 8, 3, 1))
  expect_false(h$empty())
})

# ---- 矩阵 case 3（乱序六值——矩阵 items/preorder 与 sift-up 推演矛盾，见文件头）----
test_that("heap matrix case 3: 乱序六值 sift-up 对账", {
  h <- Heap$new()
  h$insert(2)
  h$insert(4)
  h$insert(6)
  h$insert(8)
  h$insert(1)
  h$insert(3)
  expect_equal(h$size(), 6)
  # 矩阵值 [1,3,2,8,4,6] 与 sift-up 确定算法推演 [1,2,3,8,4,6] 矛盾
  #（且矩阵自身 items 与 preorder 互相不自洽）；按契约正确值断言，
  # 矩阵修复走评审流程（本文件头登记）。
  expect_equal(snap_levelorder(h), list(1, 2, 3, 8, 4, 6))
  # 推演 preorder：根 1 → 左子树（位序1=2，孩子 8、4）→ 右子树
  #（位序2=3，孩子 6）→ [1,2,8,4,3,6]。
  expect_equal(snap_preorder(h), list(1, 2, 8, 4, 3, 6))
})

# ---- 矩阵 case 4（重复值不抛错 + min 观测）----
test_that("heap matrix case 4: 重复值多重集语义", {
  h <- Heap$new()
  h$insert(4)
  h$insert(4)
  h$insert(4)
  expect_equal(h$size(), 3)
  expect_equal(snap_levelorder(h), list(4, 4, 4))
  expect_equal(h$min(), 4)
})

# ---- 矩阵 case 5（删堆顶 = erase(堆顶值)，末位补位下滤）----
test_that("heap matrix case 5: erase 堆顶末位补位下滤", {
  h <- Heap$new()
  h$insert(5)
  h$insert(3)
  h$insert(8)
  h$insert(1)
  h$erase(1)                            # 删堆顶（extract_min 教学场景）
  expect_equal(h$size(), 3)
  expect_equal(snap_levelorder(h), list(3, 5, 8))
})

# ---- 矩阵 case 6（删非堆顶中间元素）----
test_that("heap matrix case 6: erase 非堆顶中间元素", {
  h <- Heap$new()
  h$insert(5)
  h$insert(3)
  h$insert(8)
  h$insert(1)
  h$erase(3)
  expect_equal(h$size(), 3)
  expect_equal(snap_levelorder(h), list(1, 5, 8))
})

# ---- 矩阵 case 7（删层序末位元素）----
test_that("heap matrix case 7: erase 层序末位元素直接摘下", {
  h <- Heap$new()
  h$insert(5)
  h$insert(3)
  h$insert(8)
  h$insert(1)
  h$erase(8)
  expect_equal(h$size(), 3)
  expect_equal(snap_levelorder(h), list(1, 3, 5))
})

# ---- 矩阵 case 8（删根（值 3）于三元素堆）----
test_that("heap matrix case 8: 三元素堆删堆顶", {
  h <- Heap$new()
  h$insert(9)
  h$insert(6)
  h$insert(3)
  h$erase(3)
  expect_equal(h$size(), 2)
  expect_equal(snap_levelorder(h), list(6, 9))
})

# ---- 矩阵 case 9（min 只读观测不改状态）----
test_that("heap matrix case 9: min 只读观测", {
  h <- Heap$new()
  h$insert(9)
  h$insert(6)
  h$insert(3)
  expect_equal(h$min(), 3)
  expect_equal(h$size(), 3)
  expect_equal(snap_levelorder(h), list(3, 9, 6))
})

# ---- 矩阵 case 10（contains 真假两分支）----
test_that("heap matrix case 10: contains 真假两分支", {
  h <- Heap$new()
  h$insert(4)
  h$insert(4)
  h$insert(6)
  expect_true(h$contains(4))
  expect_true(h$contains(6))
  expect_false(h$contains(9))
})

# ---- 矩阵 case 11（空堆 contains 恒假）----
test_that("heap matrix case 11: 空堆 contains 恒假", {
  h <- Heap$new()
  expect_false(h$contains(7))
  expect_true(h$empty())
})

# ---- 矩阵 case 12（clear 后可继续 insert）----
test_that("heap matrix case 12: clear 后继续 insert", {
  h <- Heap$new()
  h$insert(5)
  h$insert(3)
  h$clear()
  expect_equal(h$size(), 0)
  expect_equal(snap_levelorder(h), list())
  expect_true(h$empty())
  h$insert(7)
  expect_equal(h$size(), 1)
  expect_equal(snap_levelorder(h), list(7))
})

# ---- 矩阵 case 13（error: NOT_FOUND，空堆 erase）----
test_that("heap matrix case 13: 空堆 erase 抛 dslib.NOT_FOUND", {
  h <- Heap$new()
  expect_error(h$erase(1), regexp = "dslib.NOT_FOUND")
})

# ---- 矩阵 case 14（error: NOT_FOUND，未含值 erase）----
test_that("heap matrix case 14: erase 不存在值抛 dslib.NOT_FOUND", {
  h <- Heap$new()
  h$insert(5)
  h$insert(3)
  expect_error(h$erase(9), regexp = "dslib.NOT_FOUND")
})

# ---- 矩阵 case 15（error: EMPTY，空堆 min）----
test_that("heap matrix case 15: 空堆 min 抛 dslib.EMPTY", {
  h <- Heap$new()
  expect_error(h$min(), regexp = "dslib.EMPTY")
})

# ---- DOD 附加：erase 后上滤退化情形（补位元素比新祖先小，契约 §4 #2）----
test_that("heap erase 补位后上滤退化情形恢复堆序", {
  # 王道 8.4.2 删除调整的退化分支：末位元素补位后比新双亲小，须上滤
  # （只下滤的实现在此暴露 bug）。构造 [1,6,4,8,7,5]（合法 min-heap），
  # erase(8)：末位 5 补位序 3 → [1,6,4,5,7]，5 无孩子、新双亲 6 > 5
  # ——sift_down 停、sift_up 交换 → [1,5,4,6,7]，5 与根 1 比较停。
  h <- Heap$new()
  for (k in c(1, 6, 4, 8, 7, 5)) {
    h$insert(k)
  }
  expect_equal(snap_levelorder(h), list(1, 6, 4, 8, 7, 5))
  h$erase(8)
  expect_equal(snap_levelorder(h), list(1, 5, 4, 6, 7))
})

# ---- DOD 附加：$clone 深拷贝（引用语义对照 + 独立性）----
test_that("heap clone returns an independent deep copy", {
  a <- Heap$new()
  for (k in c(5, 3, 8, 1)) {
    a$insert(k)
  }
  # 引用语义对照：直接赋值是别名，改动互通。
  alias <- a
  alias$insert(2)
  expect_equal(a$size(), 5)
  # 深拷贝：clone 之后互不影响。
  # alias$insert(2) 推演：尾 [1,3,8,5,2]，2 与父位序1（3）交换 →
  # [1,2,8,5,3]，与父位序0（1）比较停。
  b <- a$clone()
  expect_equal(b$size(), 5)
  expect_equal(snap_levelorder(b), list(1, 2, 8, 5, 3))
  b$erase(1)
  b$insert(9)
  expect_equal(a$size(), 5)             # 原堆不受副本操作影响
  expect_equal(snap_levelorder(a), list(1, 2, 8, 5, 3))
})

# ---- DOD 附加：SPEC_ID 对账（FORMAT.md §5 防漂移）----
test_that("heap SPEC_ID matches the matrix spec_version (anti-drift)", {
  # 矩阵 spec/tests/heap.json 文件头：{"adt":"heap","spec_version":1}。
  h <- Heap$new()
  expect_equal(h$SPEC_ID, "dslib.heap@1")
})
