# dslib BST 测试（testthat）。
#
# 来源：spec/tests/bst.json 矩阵（spec_version 1）手工转写——R 端 JSON 矩阵
# runner 属 WP-R2（M3 树族断言词扩展见 matrix_runner.R），本文件每个
# test_that 对应矩阵一个 case（含 error case），ops/out 逐条对照转写；
# 另加 $clone 深拷贝用例与 SPEC_ID 对账用例（DOD #5）。
#
# 【矩阵缺陷登记——已修复（551af05）】：矩阵 case 4（erase(8) 双孩子）原
# [5,3,9,7] 为直接后继形态，已修正为契约规定的前驱替代 [5,3,7,9]，并补
# erase(根) 双孩子 case；case 5 经编排者复核为假阳性（前驱无右孩子时
# 前驱替代与左孩子顶替的先序结果重合）。本文件自始按契约正确值转写。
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

snap_postorder <- function(t) {
  tmp <- t$clone()
  walk <- function(node) {
    if (is.null(node)) {
      return(list())
    }
    c(walk(node$left), walk(node$right), list(node$key))
  }
  walk(tmp$.__enclos_env__$private$root_)
}

# ---- 矩阵 case 1（空树构造）----
test_that("bst matrix case 1: 空树 size/items/inorder/empty", {
  t <- BST$new()
  expect_equal(t$size(), 0)             # ["assert_size", 0]
  expect_equal(snap_inorder(t), list()) # ["assert_items", []]（= 中序，契约 §5）
  expect_equal(snap_inorder(t), list()) # ["assert_inorder", []]
  expect_true(t$empty())                # ["empty"] -> true
})

# ---- 矩阵 case 2（乱序插入 → 中序有序性，逐步 + 成体系）----
test_that("bst matrix case 2: 乱序插入中序恒严格递增", {
  t <- BST$new()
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

# ---- 矩阵 case 3（erase 叶结点）----
test_that("bst matrix case 3: erase 叶结点直接摘除", {
  t <- BST$new()
  t$insert(5)
  t$insert(3)
  t$insert(8)
  t$insert(1)
  t$insert(4)
  t$erase(1)
  expect_equal(t$size(), 4)
  expect_equal(snap_inorder(t), list(3, 4, 5, 8))
  expect_equal(snap_preorder(t), list(5, 3, 4, 8))
})

# ---- 矩阵 case 4（erase 双孩子结点 8——矩阵 preorder 与契约矛盾，见文件头）
test_that("bst matrix case 4: erase 双孩子结点直接前驱替代", {
  t <- BST$new()
  t$insert(5)
  t$insert(8)
  t$insert(3)
  t$insert(9)
  t$insert(7)
  # 树形：5(3, 8(7, 9))——erase(8) 时 8 为**双孩子**（左 7、右 9）。
  t$erase(8)                           # 前驱 = 左子树最右 = 7 填位
  expect_equal(t$size(), 4)
  expect_equal(snap_inorder(t), list(3, 5, 7, 9))
  # 契约推演：5(3, 7(NULL, 9)) → preorder [5,3,7,9]；矩阵值 [5,3,9,7]
  # 是「直接后继」替代形态，与契约 §4「直接前驱」明文矛盾（见文件头
  # 登记）。按契约正确值断言。
  expect_equal(snap_preorder(t), list(5, 3, 7, 9))
})

# ---- 矩阵 case 5（erase 双孩子结点——直接前驱替代）----
test_that("bst matrix case 5: erase 双孩子结点直接前驱替代", {
  t <- BST$new()
  t$insert(5)
  t$insert(3)
  t$insert(8)
  t$insert(1)
  t$insert(4)
  t$insert(7)
  t$insert(9)
  t$erase(3)                           # 3 双孩子（1, 4），前驱 = 4 填位
  expect_equal(t$size(), 6)
  expect_equal(snap_inorder(t), list(1, 4, 5, 7, 8, 9))
  # 矩阵值 [5,1,4,8,7,9] 与契约「直接前驱（左子树最右 = 4）替代」推演
  # [5,4,1,8,7,9] 矛盾（矩阵形态是左孩子顶替 + 右子下挂，非教材三情形）；
  # 按契约正确值断言，矩阵修复走评审流程（本文件头登记）。
  expect_equal(snap_preorder(t), list(5, 4, 1, 8, 7, 9))
})

# ---- 矩阵 case 6（find 返回值对账 + contains）----
test_that("bst matrix case 6: find 返回键本身 + contains 谓词", {
  t <- BST$new()
  t$insert(5)
  t$insert(3)
  t$insert(8)
  expect_equal(t$find(3), 3)            # ["find", 3] -> 3
  expect_equal(t$find(8), 8)            # ["find", 8] -> 8
  expect_equal(t$find(5), 5)            # ["find", 5] -> 5
  expect_true(t$contains(8))
  expect_false(t$contains(6))
})

# ---- 矩阵 case 7（空树 contains 恒假）----
test_that("bst matrix case 7: 空树 contains 恒假", {
  t <- BST$new()
  expect_false(t$contains(7))
  expect_true(t$empty())
})

# ---- 矩阵 case 8（min/max 多结点）----
test_that("bst matrix case 8: min/max 最左最右下结点", {
  t <- BST$new()
  t$insert(5)
  t$insert(3)
  t$insert(8)
  t$insert(1)
  expect_equal(t$min(), 1)
  expect_equal(t$max(), 8)
})

# ---- 矩阵 case 9（单结点 min/max）----
test_that("bst matrix case 9: 单结点 min/max", {
  t <- BST$new()
  t$insert(4)
  expect_equal(t$min(), 4)
  expect_equal(t$max(), 4)
})

# ---- 矩阵 case 10（clear 后可继续 insert）----
test_that("bst matrix case 10: clear 后继续 insert", {
  t <- BST$new()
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

# ---- 矩阵 case 11（error: KEY_EXISTS，根重键）----
test_that("bst matrix case 11: 重复键 insert 抛 dslib.KEY_EXISTS", {
  t <- BST$new()
  t$insert(5)
  expect_error(t$insert(5), regexp = "dslib.KEY_EXISTS")
})

# ---- 矩阵 case 12（error: KEY_EXISTS，非根重键）----
test_that("bst matrix case 12: 非根重复键 insert 抛 dslib.KEY_EXISTS", {
  t <- BST$new()
  t$insert(5)
  t$insert(3)
  expect_error(t$insert(5), regexp = "dslib.KEY_EXISTS")
})

# ---- 矩阵 case 13（error: NOT_FOUND，空树 erase）----
test_that("bst matrix case 13: 空树 erase 抛 dslib.NOT_FOUND", {
  t <- BST$new()
  expect_error(t$erase(1), regexp = "dslib.NOT_FOUND")
})

# ---- 矩阵 case 14（error: NOT_FOUND，erase 不存在键）----
test_that("bst matrix case 14: erase 不存在键抛 dslib.NOT_FOUND", {
  t <- BST$new()
  t$insert(5)
  expect_error(t$erase(9), regexp = "dslib.NOT_FOUND")
})

# ---- 矩阵 case 15（error: NOT_FOUND，find 不存在键）----
test_that("bst matrix case 15: find 不存在键抛 dslib.NOT_FOUND", {
  t <- BST$new()
  t$insert(5)
  t$insert(3)
  expect_error(t$find(9), regexp = "dslib.NOT_FOUND")
})

# ---- 矩阵 case 16（error: EMPTY，空树 min）----
test_that("bst matrix case 16: 空树 min 抛 dslib.EMPTY", {
  t <- BST$new()
  expect_error(t$min(), regexp = "dslib.EMPTY")
})

# ---- 矩阵 case 17（error: EMPTY，clear 后 max）----
test_that("bst matrix case 17: clear 后 max 抛 dslib.EMPTY", {
  t <- BST$new()
  t$insert(5)
  t$max()                              # -> 5（非 error 路径）
  t$clear()
  expect_error(t$max(), regexp = "dslib.EMPTY")
})

# ---- DOD 附加：erase 三情形全覆盖（叶/单孩子/双孩子，契约 §4）----
test_that("bst erase 三情形对中序有序性保持", {
  t <- BST$new()
  for (k in c(5, 3, 8, 1, 4, 7, 9)) {
    t$insert(k)
  }
  t$erase(1)                           # 叶
  expect_equal(snap_inorder(t), list(3, 4, 5, 7, 8, 9))
  t$erase(8)                           # 单孩子（右子 9）
  expect_equal(snap_inorder(t), list(3, 4, 5, 7, 9))
  t$erase(3)                           # 双孩子（前驱 4 填位）
  expect_equal(snap_inorder(t), list(4, 5, 7, 9))
  expect_equal(t$size(), 4)
})

# ---- DOD 附加：$clone 深拷贝（引用语义对照 + 独立性，含子树递归）----
test_that("bst clone returns an independent deep copy", {
  a <- BST$new()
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
test_that("bst SPEC_ID matches the matrix spec_version (anti-drift)", {
  # 矩阵 spec/tests/bst.json 文件头：{"adt":"bst","spec_version":1}。
  t <- BST$new()
  expect_equal(t$SPEC_ID, "dslib.bst@1")
})
