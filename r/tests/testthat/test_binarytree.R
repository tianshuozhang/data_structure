# dslib BinaryTree 测试（testthat）。
#
# 来源：spec/tests/binarytree.json 矩阵（spec_version 1）手工转写——R 端
# JSON 矩阵 runner 属 WP-R2（M3 树族断言词扩展见 matrix_runner.R），本文件
# 每个 test_that 对应矩阵一个 case（含 error case），ops/out 逐条对照转写；
# 另加 $clone 深拷贝用例与 SPEC_ID 对账用例（DOD #5）。
#
# 辅助函数 snap_levelorder() / snap_preorder() / snap_inorder() /
# snap_postorder()：非破坏性取对应遍历快照（契约 §5：层序为 assert_items
# 口径、三种深度优先遍历为保留断言词口径）——先 $clone() 深拷贝再对副本
# 遍历，与矩阵 runner 的 tree_dfs_array 同算法（孩子 2i+1/2i+2，0-based），
# 原对象状态不受影响。

snap_levelorder <- function(t) {
  tmp <- t$clone()
  priv <- tmp$.__enclos_env__$private$items_
  out <- vector("list", length = length(priv))
  for (i in seq_along(priv)) {
    out[[i]] <- priv[[i]]
  }
  out
}

snap_preorder <- function(t) {
  tmp <- t$clone()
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

snap_inorder <- function(t) {
  tmp <- t$clone()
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

snap_postorder <- function(t) {
  tmp <- t$clone()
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

# ---- 矩阵 case 1（空树构造）----
test_that("binarytree matrix case 1: 空树 size/items/empty", {
  t <- BinaryTree$new()
  expect_equal(t$size(), 0)             # ["assert_size", 0]
  expect_equal(snap_levelorder(t), list())  # ["assert_items", []]
  expect_true(t$empty())                # ["empty"] -> true
})

# ---- 矩阵 case 2（单结点四断言）----
test_that("binarytree matrix case 2: 单结点四断言对账", {
  t <- BinaryTree$new()
  t$insert(1)                           # -> null
  expect_equal(t$size(), 1)             # ["assert_size", 1]
  expect_equal(snap_levelorder(t), list(1))     # ["assert_items", [1]]
  expect_equal(snap_preorder(t), list(1))       # ["assert_preorder", [1]]
  expect_equal(snap_inorder(t), list(1))        # ["assert_inorder", [1]]
  expect_equal(snap_postorder(t), list(1))      # ["assert_postorder", [1]]
  expect_false(t$empty())               # ["empty"] -> false
})

# ---- 矩阵 case 3（五结点跨层四断言）----
test_that("binarytree matrix case 3: 五结点跨层完全树四断言", {
  t <- BinaryTree$new()
  t$insert(1)
  t$insert(2)
  t$insert(3)
  t$insert(4)
  t$insert(5)
  expect_equal(t$size(), 5)
  expect_equal(snap_levelorder(t), list(1, 2, 3, 4, 5))
  expect_equal(snap_preorder(t), list(1, 2, 4, 5, 3))
  expect_equal(snap_inorder(t), list(4, 2, 5, 1, 3))
  expect_equal(snap_postorder(t), list(4, 5, 2, 3, 1))
})

# ---- 矩阵 case 4（三结点小树）----
test_that("binarytree matrix case 4: 根+叶小树四断言", {
  t <- BinaryTree$new()
  t$insert(1)
  t$insert(2)
  t$insert(3)
  expect_equal(snap_levelorder(t), list(1, 2, 3))
  expect_equal(snap_preorder(t), list(1, 2, 3))
  expect_equal(snap_inorder(t), list(2, 1, 3))
  expect_equal(snap_postorder(t), list(2, 3, 1))
})

# ---- 矩阵 case 5（四结点四断言）----
test_that("binarytree matrix case 5: 四结点完全树四断言", {
  t <- BinaryTree$new()
  t$insert(1)
  t$insert(2)
  t$insert(3)
  t$insert(4)
  expect_equal(t$size(), 4)
  expect_equal(snap_levelorder(t), list(1, 2, 3, 4))
  expect_equal(snap_preorder(t), list(1, 2, 4, 3))
  expect_equal(snap_inorder(t), list(4, 2, 1, 3))
  expect_equal(snap_postorder(t), list(4, 2, 3, 1))
})

# ---- 矩阵 case 6（erase 删中间结点，末结点填补）----
test_that("binarytree matrix case 6: erase 中间值末结点填补", {
  t <- BinaryTree$new()
  t$insert(1)
  t$insert(2)
  t$insert(3)
  t$insert(4)
  t$erase(3)
  expect_equal(t$size(), 3)
  expect_equal(snap_levelorder(t), list(1, 2, 4))
  expect_equal(snap_preorder(t), list(1, 2, 4))
  expect_equal(snap_inorder(t), list(2, 1, 4))
  expect_equal(snap_postorder(t), list(2, 4, 1))
})

# ---- 矩阵 case 7（erase 层序最末结点，直接摘下）----
test_that("binarytree matrix case 7: erase 层序最末结点直接摘下", {
  t <- BinaryTree$new()
  t$insert(1)
  t$insert(2)
  t$insert(3)
  t$erase(3)
  expect_equal(t$size(), 2)
  expect_equal(snap_levelorder(t), list(1, 2))
  expect_equal(snap_preorder(t), list(1, 2))
  expect_equal(snap_inorder(t), list(2, 1))
  expect_equal(snap_postorder(t), list(2, 1))
})

# ---- 矩阵 case 8（erase 删根）----
test_that("binarytree matrix case 8: erase 删根末结点填补", {
  t <- BinaryTree$new()
  t$insert(1)
  t$insert(2)
  t$insert(3)
  t$insert(4)
  t$erase(1)
  expect_equal(t$size(), 3)
  expect_equal(snap_levelorder(t), list(4, 2, 3))
  expect_equal(snap_preorder(t), list(4, 2, 3))
  expect_equal(snap_inorder(t), list(2, 4, 3))
  expect_equal(snap_postorder(t), list(2, 3, 4))
})

# ---- 矩阵 case 9（同值结点 + contains）----
test_that("binarytree matrix case 9: 同值结点并存 + contains 谓词", {
  t <- BinaryTree$new()
  t$insert(1)
  t$insert(2)
  t$insert(2)                           # 同值允许（无唯一性不变量）
  expect_true(t$contains(2))
  expect_false(t$contains(3))
  expect_true(t$contains(1))
})

# ---- 矩阵 case 10（空树 contains 恒假）----
test_that("binarytree matrix case 10: 空树 contains 恒假", {
  t <- BinaryTree$new()
  expect_false(t$contains(7))
  expect_true(t$empty())
})

# ---- 矩阵 case 11（clear 后可继续 insert）----
test_that("binarytree matrix case 11: clear 回空树后继续补位", {
  t <- BinaryTree$new()
  t$insert(5)
  t$insert(6)
  t$clear()
  expect_equal(t$size(), 0)
  expect_equal(snap_levelorder(t), list())
  expect_true(t$empty())
  t$insert(7)
  expect_equal(t$size(), 1)
  expect_equal(snap_levelorder(t), list(7))
})

# ---- 矩阵 case 12（error: NOT_FOUND，空树 erase）----
test_that("binarytree matrix case 12: 空树 erase 抛 dslib.NOT_FOUND", {
  t <- BinaryTree$new()
  expect_error(t$erase(1), regexp = "dslib.NOT_FOUND")
})

# ---- 矩阵 case 13（error: NOT_FOUND，未含值 erase）----
test_that("binarytree matrix case 13: erase 不存在值抛 dslib.NOT_FOUND", {
  t <- BinaryTree$new()
  t$insert(1)
  t$insert(2)
  expect_error(t$erase(9), regexp = "dslib.NOT_FOUND")
})

# ---- DOD 附加：$clone 深拷贝（引用语义对照 + 独立性）----
test_that("binarytree clone returns an independent deep copy", {
  a <- BinaryTree$new()
  a$insert(1)
  a$insert(2)
  a$insert(3)
  # 引用语义对照：直接赋值是别名，改动互通。
  alias <- a
  alias$insert(4)
  expect_equal(a$size(), 4)
  # 深拷贝：clone 之后互不影响。
  b <- a$clone()
  expect_equal(b$size(), 4)
  expect_equal(snap_levelorder(b), list(1, 2, 3, 4))
  b$insert(5)
  b$erase(1)
  expect_equal(b$size(), 4)
  expect_equal(a$size(), 4)             # 原树不受副本操作影响
  expect_equal(snap_levelorder(a), list(1, 2, 3, 4))
})

# ---- DOD 附加：SPEC_ID 对账（FORMAT.md §5 防漂移）----
test_that("binarytree SPEC_ID matches the matrix spec_version (anti-drift)", {
  # 矩阵 spec/tests/binarytree.json 文件头：
  # {"adt":"binarytree","spec_version":1}。
  t <- BinaryTree$new()
  expect_equal(t$SPEC_ID, "dslib.binarytree@1")
})
