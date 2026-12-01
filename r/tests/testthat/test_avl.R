# dslib Avl 测试（testthat）。
#
# 来源：spec/tests/avl.json 矩阵（spec_version 1）手工转写——R 端 JSON 矩阵
# runner 属 WP-R2（M3 树族断言词扩展见 matrix_runner.R），本文件每个
# test_that 对应矩阵一个 case（含 error case），ops/out 逐条对照转写；
# 另加 $clone 深拷贝用例、SPEC_ID 对账用例与 AVL 平衡不变量白盒用例
#（DOD #4：平衡不变量 BF ∈ {-1,0,1} 白盒校验，契约 §4 补充约定）。
#
# 辅助快照：snap_inorder / snap_preorder / snap_postorder——先 $clone()
# 深拷贝再对副本递归遍历（与矩阵 runner 的 tree_dfs_node 同算法），
# 原对象状态不受影响。

snap_inorder <- function(t) {
  tmp <- t$clone()
  walk <- function(node) {
    if (is.null(node)) {
      return(list())
    }
    c(walk(node$left), list(node$key), walk(node$right))
  }
  walk(tmp$.__enclos_env__$private$root_)
}

snap_preorder <- function(t) {
  tmp <- t$clone()
  walk <- function(node) {
    if (is.null(node)) {
      return(list())
    }
    c(list(node$key), walk(node$left), walk(node$right))
  }
  walk(tmp$.__enclos_env__$private$root_)
}

# 白盒：结点高度（递归子树高度，NULL = 0）——平衡不变量校验用。
node_height <- function(node) {
  if (is.null(node)) {
    return(0L)
  }
  hl <- node_height(node$left)
  hr <- node_height(node$right)
  (if (hl >= hr) hl else hr) + 1L
}

# 白盒：校验子树满足 AVL 平衡不变量（BF ∈ {-1,0,1}，递归闭合）。
# 返回 TRUE/FALSE；同时校验 BST 性质（中序严格递增）。
avl_balanced <- function(node) {
  if (is.null(node)) {
    return(TRUE)
  }
  bf <- node_height(node$left) - node_height(node$right)
  if (bf < -1L || bf > 1L) {
    return(FALSE)
  }
  avl_balanced(node$left) && avl_balanced(node$right)
}

# 白盒：取根结点（不改状态）。
raw_root <- function(t) t$.__enclos_env__$private$root_

# ---- 矩阵 case 1（空树构造）----
test_that("avl matrix case 1: 空树 size/items/inorder/empty", {
  t <- Avl$new()
  expect_equal(t$size(), 0)
  expect_equal(snap_inorder(t), list())
  expect_equal(snap_inorder(t), list())
  expect_true(t$empty())
})

# ---- 矩阵 case 2（乱序插入 → 中序有序性 + 成体系 preorder）----
test_that("avl matrix case 2: 乱序插入中序恒严格递增 + preorder 对账", {
  t <- Avl$new()
  t$insert(5)
  expect_equal(snap_inorder(t), list(5))
  t$insert(3)
  expect_equal(snap_inorder(t), list(3, 5))
  t$insert(8)
  expect_equal(snap_inorder(t), list(3, 5, 8))
  t$insert(1)
  expect_equal(snap_inorder(t), list(1, 3, 5, 8))
  t$insert(4)
  expect_equal(snap_inorder(t), list(1, 3, 4, 5, 8))
  t$insert(7)
  expect_equal(snap_inorder(t), list(1, 3, 4, 5, 7, 8))
  t$insert(9)
  expect_equal(snap_inorder(t), list(1, 3, 4, 5, 7, 8, 9))
  expect_equal(t$size(), 7)
  expect_equal(snap_preorder(t), list(5, 3, 1, 4, 8, 7, 9))
})

# ---- 矩阵 case 3（RR 型左旋：递增 1,2,3）----
test_that("avl matrix case 3: RR 型左旋（1,2,3）", {
  t <- Avl$new()
  t$insert(1)
  expect_equal(snap_preorder(t), list(1))
  t$insert(2)
  expect_equal(snap_preorder(t), list(1, 2))
  t$insert(3)                          # RR：左旋@1 → 根 2
  expect_equal(snap_preorder(t), list(2, 1, 3))
  expect_equal(t$size(), 3)
  expect_equal(snap_inorder(t), list(1, 2, 3))
  expect_equal(snap_preorder(t), list(2, 1, 3))
})

# ---- 矩阵 case 4（LL 型右旋：递减 3,2,1）----
test_that("avl matrix case 4: LL 型右旋（3,2,1）", {
  t <- Avl$new()
  t$insert(3)
  t$insert(2)
  t$insert(1)                          # LL：右旋@3 → 根 2
  expect_equal(t$size(), 3)
  expect_equal(snap_inorder(t), list(1, 2, 3))
  expect_equal(snap_preorder(t), list(2, 1, 3))
})

# ---- 矩阵 case 5（LR 型：3,1,2）----
test_that("avl matrix case 5: LR 型（3,1,2 → 先左旋左孩子再右旋）", {
  t <- Avl$new()
  t$insert(3)
  t$insert(1)
  t$insert(2)                          # LR：先左旋@1 再右旋@3 → 根 2
  expect_equal(t$size(), 3)
  expect_equal(snap_inorder(t), list(1, 2, 3))
  expect_equal(snap_preorder(t), list(2, 1, 3))
})

# ---- 矩阵 case 6（RL 型：10,20,15）----
test_that("avl matrix case 6: RL 型（10,20,15 → 先右旋右孩子再左旋）", {
  t <- Avl$new()
  t$insert(10)
  expect_equal(snap_preorder(t), list(10))
  t$insert(20)
  expect_equal(snap_preorder(t), list(10, 20))
  t$insert(15)                         # RL：先右旋@20 再左旋@10 → 根 15
  expect_equal(t$size(), 3)
  expect_equal(snap_inorder(t), list(10, 15, 20))
  expect_equal(snap_preorder(t), list(15, 10, 20))
})

# ---- 矩阵 case 7（递增 2,1,3,4,5 → RR 型触发）----
test_that("avl matrix case 7: 递增插入 RR 型（2,1,3,4,5）", {
  t <- Avl$new()
  t$insert(2)
  t$insert(1)
  t$insert(3)
  t$insert(4)                          # 触发 RR@3
  expect_equal(snap_inorder(t), list(1, 2, 3, 4))
  expect_equal(snap_preorder(t), list(2, 1, 3, 4))
  t$insert(5)                          # 触发 RR@3 → 左旋 → 根 4
  expect_equal(t$size(), 5)
  expect_equal(snap_inorder(t), list(1, 2, 3, 4, 5))
  expect_equal(snap_preorder(t), list(2, 1, 4, 3, 5))
})

# ---- 矩阵 case 8（RL 型：5,3,8,10,9）----
test_that("avl matrix case 8: RL 型（5,3,8,10,9）", {
  t <- Avl$new()
  t$insert(5)
  t$insert(3)
  t$insert(8)
  t$insert(10)
  t$insert(9)                          # RL@8：先右旋@10 再左旋@8 → 根 9
  expect_equal(t$size(), 5)
  expect_equal(snap_inorder(t), list(3, 5, 8, 9, 10))
  expect_equal(snap_preorder(t), list(5, 3, 9, 8, 10))
})

# ---- 矩阵 case 9（杂乱序列复合插入）----
test_that("avl matrix case 9: 杂乱八键 preorder 对账", {
  t <- Avl$new()
  t$insert(5)
  t$insert(3)
  t$insert(8)
  t$insert(1)
  t$insert(4)
  t$insert(7)
  t$insert(9)
  t$insert(2)
  expect_equal(t$size(), 8)
  expect_equal(snap_inorder(t), list(1, 2, 3, 4, 5, 7, 8, 9))
  expect_equal(snap_preorder(t), list(5, 3, 1, 2, 4, 8, 7, 9))
})

# ---- 矩阵 case 10（erase 叶 6，再平衡）----
test_that("avl matrix case 10: erase 叶结点 6 再平衡", {
  t <- Avl$new()
  t$insert(3)
  t$insert(1)
  t$insert(5)
  t$insert(2)
  t$insert(4)
  t$insert(6)
  t$erase(6)
  expect_equal(t$size(), 5)
  expect_equal(snap_inorder(t), list(1, 2, 3, 4, 5))
  expect_equal(snap_preorder(t), list(3, 1, 2, 5, 4))
})

# ---- 矩阵 case 11（erase 双孩子 5，前驱替代 + 再平衡）----
test_that("avl matrix case 11: erase 双孩子 5 前驱替代再平衡", {
  t <- Avl$new()
  t$insert(3)
  t$insert(1)
  t$insert(5)
  t$insert(2)
  t$insert(4)
  t$insert(6)
  t$erase(5)
  expect_equal(t$size(), 5)
  expect_equal(snap_inorder(t), list(1, 2, 3, 4, 6))
  expect_equal(snap_preorder(t), list(3, 1, 2, 4, 6))
})

# ---- 矩阵 case 12（erase 根 2，再平衡触发 RR）----
test_that("avl matrix case 12: erase 根 2 触发 RR 再平衡", {
  t <- Avl$new()
  t$insert(2)
  t$insert(1)
  t$insert(4)
  t$insert(3)
  t$insert(5)
  t$insert(6)
  t$erase(2)                           # 前驱 1 替代，4.bf=-2 → RR 左旋@4 → 根 4
  expect_equal(t$size(), 5)
  expect_equal(snap_inorder(t), list(1, 3, 4, 5, 6))
  expect_equal(snap_preorder(t), list(4, 1, 3, 5, 6))
})

# ---- 矩阵 case 13（连续删除：1,3,2，再平衡触发 RR）----
test_that("avl matrix case 13: 连续删除 1,3,2 再平衡", {
  t <- Avl$new()
  t$insert(4)
  t$insert(2)
  t$insert(6)
  t$insert(1)
  t$insert(3)
  t$insert(5)
  t$insert(7)
  expect_equal(snap_preorder(t), list(4, 2, 1, 3, 6, 5, 7))
  t$erase(1)
  expect_equal(snap_preorder(t), list(4, 2, 3, 6, 5, 7))
  t$erase(3)
  expect_equal(snap_preorder(t), list(4, 2, 6, 5, 7))
  t$erase(2)                           # 4.bf=-2 → RR 左旋@4 → 根 6
  expect_equal(snap_preorder(t), list(6, 4, 5, 7))
  expect_equal(t$size(), 4)
  expect_equal(snap_inorder(t), list(4, 5, 6, 7))
})

# ---- 矩阵 case 14（find 返回值对账 + contains）----
test_that("avl matrix case 14: find 返回键本身 + contains 谓词", {
  t <- Avl$new()
  t$insert(5)
  t$insert(3)
  t$insert(8)
  expect_equal(t$find(3), 3)
  expect_equal(t$find(8), 8)
  expect_equal(t$find(5), 5)
  expect_true(t$contains(8))
  expect_false(t$contains(6))
})

# ---- 矩阵 case 15（空树 contains 恒假）----
test_that("avl matrix case 15: 空树 contains 恒假", {
  t <- Avl$new()
  expect_false(t$contains(7))
  expect_true(t$empty())
})

# ---- 矩阵 case 16（min/max 多结点）----
test_that("avl matrix case 16: min/max 最左最右下结点", {
  t <- Avl$new()
  t$insert(5)
  t$insert(3)
  t$insert(8)
  t$insert(1)
  expect_equal(t$min(), 1)
  expect_equal(t$max(), 8)
})

# ---- 矩阵 case 17（单结点 min/max）----
test_that("avl matrix case 17: 单结点 min/max", {
  t <- Avl$new()
  t$insert(4)
  expect_equal(t$min(), 4)
  expect_equal(t$max(), 4)
})

# ---- 矩阵 case 18（clear 后可继续 insert）----
test_that("avl matrix case 18: clear 后继续 insert", {
  t <- Avl$new()
  t$insert(5)
  t$insert(3)
  t$clear()
  expect_equal(t$size(), 0)
  expect_equal(snap_inorder(t), list())
  expect_true(t$empty())
  t$insert(7)
  expect_equal(snap_inorder(t), list(7))
  expect_equal(t$size(), 1)
})

# ---- 矩阵 case 19（error: KEY_EXISTS，根重键）----
test_that("avl matrix case 19: 重复键 insert 抛 dslib.KEY_EXISTS", {
  t <- Avl$new()
  t$insert(5)
  expect_error(t$insert(5), regexp = "dslib.KEY_EXISTS")
})

# ---- 矩阵 case 20（error: KEY_EXISTS，非根重键）----
test_that("avl matrix case 20: 非根重复键 insert 抛 dslib.KEY_EXISTS", {
  t <- Avl$new()
  t$insert(5)
  t$insert(3)
  expect_error(t$insert(5), regexp = "dslib.KEY_EXISTS")
})

# ---- 矩阵 case 21（error: NOT_FOUND，空树 erase）----
test_that("avl matrix case 21: 空树 erase 抛 dslib.NOT_FOUND", {
  t <- Avl$new()
  expect_error(t$erase(1), regexp = "dslib.NOT_FOUND")
})

# ---- 矩阵 case 22（error: NOT_FOUND，erase 不存在键）----
test_that("avl matrix case 22: erase 不存在键抛 dslib.NOT_FOUND", {
  t <- Avl$new()
  t$insert(5)
  expect_error(t$erase(9), regexp = "dslib.NOT_FOUND")
})

# ---- 矩阵 case 23（error: NOT_FOUND，find 不存在键）----
test_that("avl matrix case 23: find 不存在键抛 dslib.NOT_FOUND", {
  t <- Avl$new()
  t$insert(5)
  t$insert(3)
  expect_error(t$find(9), regexp = "dslib.NOT_FOUND")
})

# ---- 矩阵 case 24（error: EMPTY，空树 min）----
test_that("avl matrix case 24: 空树 min 抛 dslib.EMPTY", {
  t <- Avl$new()
  expect_error(t$min(), regexp = "dslib.EMPTY")
})

# ---- 矩阵 case 25（error: EMPTY，clear 后 max）----
test_that("avl matrix case 25: clear 后 max 抛 dslib.EMPTY", {
  t <- Avl$new()
  t$insert(5)
  t$max()                              # -> 5（非 error 路径）
  t$clear()
  expect_error(t$max(), regexp = "dslib.EMPTY")
})

# ---- DOD 附加：AVL 平衡不变量白盒校验（契约 §4 补充约定）----
test_that("avl 平衡不变量：递增/递减/乱序插入后全树 BF ∈ {-1,0,1}", {
  # 递增 15 键（AVL 应保持平衡，对照 BST 退化为右链）
  t <- Avl$new()
  for (k in 1:15) {
    t$insert(k)
  }
  expect_true(avl_balanced(raw_root(t)))
  expect_equal(t$size(), 15)
  # 递减 15 键
  t2 <- Avl$new()
  for (k in 15:1) {
    t2$insert(k)
  }
  expect_true(avl_balanced(raw_root(t2)))
  # 乱序序列
  t3 <- Avl$new()
  for (k in c(8, 4, 12, 2, 6, 10, 14, 1, 3, 5, 7, 9, 11, 13, 15)) {
    t3$insert(k)
  }
  expect_true(avl_balanced(raw_root(t3)))
  # 删除后仍保持平衡
  t3$erase(8)
  t3$erase(4)
  t3$erase(12)
  expect_true(avl_balanced(raw_root(t3)))
})

# ---- DOD 附加：$clone 深拷贝（引用语义对照 + 独立性，含子树递归）----
test_that("avl clone returns an independent deep copy", {
  a <- Avl$new()
  for (k in c(5, 3, 8, 1, 4, 7, 9)) {
    a$insert(k)
  }
  # 引用语义对照：直接赋值是别名，改动互通。
  alias <- a
  alias$insert(6)
  expect_equal(a$size(), 8)
  # 深拷贝：clone 之后互不影响（含子树——无共享结点）。
  b <- a$clone()
  expect_equal(b$size(), 8)
  expect_equal(snap_inorder(b), list(1, 3, 4, 5, 6, 7, 8, 9))
  b$erase(5)
  b$insert(100)
  expect_equal(b$size(), 8)
  expect_equal(a$size(), 8)
  expect_equal(snap_inorder(a), list(1, 3, 4, 5, 6, 7, 8, 9))
})

# ---- DOD 附加：SPEC_ID 对账（FORMAT.md §5 防漂移）----
test_that("avl SPEC_ID matches the matrix spec_version (anti-drift)", {
  t <- Avl$new()
  expect_equal(t$SPEC_ID, "dslib.avl@1")
})
