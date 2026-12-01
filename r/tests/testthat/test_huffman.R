# dslib Huffman 测试（testthat）。
#
# 来源：spec/tests/huffman.json 矩阵（spec_version 1，**刚修正**：并列打破
# 全序规则——根权小者为左、并列时后入森林者为左；case 4/5 根权修正为
# 18）手工转写——R 端 JSON 矩阵 runner 属 WP-R2（M3 树族断言词扩展见
# matrix_runner.R），本文件每个 test_that 对应矩阵一个 case，ops/out 逐条
# 对照转写；另加 $clone 深拷贝用例、SPEC_ID 对账用例与父权和不变量白盒
# 用例（DOD #4：不变量 3 白盒校验，契约 §4 补充约定）。
#
# 辅助快照：snap_levelorder / snap_preorder / snap_inorder / snap_postorder
# ——先 $clone() 深拷贝再对副本遍历（与矩阵 runner 的 tree_dfs_node /
# tree_bfs_node 同算法），原对象状态不受影响。

snap_levelorder <- function(h) {
  tmp <- h$clone()
  root <- tmp$.__enclos_env__$private$forest_
  if (length(root) == 0L) {
    return(list())
  }
  bfs <- function(r) {
    if (is.null(r)) {
      return(list())
    }
    out <- list()
    queue <- list(r)
    while (length(queue) > 0L) {
      node <- queue[[1L]]
      queue <- queue[-1L]
      out <- c(out, list(node$key))
      if (!is.null(node$left)) {
        queue <- c(queue, list(node$left))
      }
      if (!is.null(node$right)) {
        queue <- c(queue, list(node$right))
      }
    }
    out
  }
  bfs(root[[1L]])
}

snap_preorder <- function(h) {
  tmp <- h$clone()
  root <- tmp$.__enclos_env__$private$forest_
  if (length(root) == 0L) {
    return(list())
  }
  walk <- function(node) {
    if (is.null(node)) {
      return(list())
    }
    c(list(node$key), walk(node$left), walk(node$right))
  }
  walk(root[[1L]])
}

snap_inorder <- function(h) {
  tmp <- h$clone()
  root <- tmp$.__enclos_env__$private$forest_
  if (length(root) == 0L) {
    return(list())
  }
  walk <- function(node) {
    if (is.null(node)) {
      return(list())
    }
    c(walk(node$left), list(node$key), walk(node$right))
  }
  walk(root[[1L]])
}

snap_postorder <- function(h) {
  tmp <- h$clone()
  root <- tmp$.__enclos_env__$private$forest_
  if (length(root) == 0L) {
    return(list())
  }
  walk <- function(node) {
    if (is.null(node)) {
      return(list())
    }
    c(walk(node$left), walk(node$right), list(node$key))
  }
  walk(root[[1L]])
}

# ---- 父权和不变量白盒校验（契约 §2 不变量 3，DOD #4）----
# 对每个内部结点 x：x.key == x.left 子树根权 + x.right 子树根权
#（根权 = 以该结点为根的子树全部叶权之和——父子和的递归推论）。
# 返回该子树的根权（= 全部叶权之和），或 NA_integer_（违反不变量）。
check_parent_sum <- function(node) {
  if (is.null(node)) {
    return(0L)
  }
  if (isTRUE(node$is_leaf)) {
    return(node$key)  # 叶：根权 = 权值本身
  }
  lw <- check_parent_sum(node$left)
  rw <- check_parent_sum(node$right)
  if (is.na(lw) || is.na(rw)) {
    return(NA_integer_)
  }
  if (!identical(node$key, lw + rw)) {
    return(NA_integer_)  # 违反父权和
  }
  lw + rw
}

# 取根结点（不改状态；空容器返回 NULL）。
raw_root <- function(h) {
  forest <- h$.__enclos_env__$private$forest_
  if (length(forest) == 0L) {
    return(NULL)
  }
  forest[[1L]]
}

# ---- 矩阵 case 1（空容器构造）----
test_that("huffman matrix case 1: 空容器 size/items/empty", {
  h <- Huffman$new()
  expect_equal(h$size(), 0)
  expect_equal(snap_levelorder(h), list())
  expect_true(h$empty())
})

# ---- 矩阵 case 2（单叶不成树：size = 1 = 2·1−1）----
test_that("huffman matrix case 2: 单叶不成树", {
  h <- Huffman$new()
  h$insert(5)
  expect_equal(h$size(), 1)
  expect_equal(snap_levelorder(h), list(5))
  expect_equal(snap_preorder(h), list(5))
  expect_equal(snap_inorder(h), list(5))
  expect_false(h$empty())
})

# ---- 矩阵 case 3（两叶归一：size = 3 = 2·2−1）----
test_that("huffman matrix case 3: 两叶归一（1,3 → 根 4）", {
  h <- Huffman$new()
  h$insert(1)
  expect_equal(h$size(), 1)
  expect_equal(snap_preorder(h), list(1))
  h$insert(3)                          # 1<3 → 左 1 右 3 → 根 4
  expect_equal(h$size(), 3)
  expect_equal(snap_levelorder(h), list(4, 1, 3))
  expect_equal(snap_preorder(h), list(4, 1, 3))
  expect_equal(snap_inorder(h), list(1, 4, 3))
  expect_equal(snap_postorder(h), list(1, 3, 4))
})

# ---- 矩阵 case 4（三叶归一：在线归一的树形演化）----
test_that("huffman matrix case 4: 三叶在线归一（1,2,3）", {
  h <- Huffman$new()
  h$insert(1)                          # 叶 1
  h$insert(2)                          # 1<2 → 根 3(左1右2)
  h$insert(3)                          # 森林 {树3, 叶3}，3==3 并列后入者(叶3)为左 → 根 6(左3右3)
  expect_equal(h$size(), 5)            # 2·3−1 = 5
  expect_equal(snap_levelorder(h), list(6, 3, 3, 1, 2))
  expect_equal(snap_preorder(h), list(6, 3, 3, 1, 2))
  expect_equal(snap_inorder(h), list(3, 6, 1, 3, 2))
  expect_equal(snap_postorder(h), list(3, 1, 2, 3, 6))
})

# ---- 矩阵 case 5（四叶归一：在线归一链化）----
test_that("huffman matrix case 5: 四叶在线归一（5,3,8,2 → 根 18）", {
  h <- Huffman$new()
  h$insert(5)
  h$insert(3)                          # 3<5 → 根 8(左3右5)
  h$insert(8)                          # 8==8 并列后入者(叶8)为左 → 根 16(左8右树8)
  h$insert(2)                          # 2<16 → 根 18(左2右16)
  expect_equal(h$size(), 7)            # 2·4−1 = 7
  expect_equal(snap_levelorder(h), list(18, 2, 16, 8, 8, 3, 5))
  expect_equal(snap_preorder(h), list(18, 2, 16, 8, 8, 3, 5))
  expect_equal(snap_inorder(h), list(2, 18, 8, 16, 3, 8, 5))
})

# ---- 矩阵 case 6（clear 后重新归一 + 等权并列打破）----
test_that("huffman matrix case 6: clear 后重新归一 + 等权并列", {
  h <- Huffman$new()
  h$insert(5)
  h$insert(3)
  h$clear()
  expect_equal(h$size(), 0)
  expect_equal(snap_levelorder(h), list())
  expect_true(h$empty())
  h$insert(1)
  h$insert(1)                          # 1==1 并列后入者(第二叶)为左 → 根 2(左1右1)
  expect_equal(h$size(), 3)
  expect_equal(snap_preorder(h), list(2, 1, 1))
})

# ---- 矩阵 case 7（contains 真假两分支 + 内部和值不匹配）----
test_that("huffman matrix case 7: contains 叶权值匹配 + 内部和值不匹配", {
  h <- Huffman$new()
  h$insert(7)                          # 单叶不成树，size=1
  expect_true(h$contains(7))           # 叶权值匹配
  expect_false(h$contains(3))          # 不存在
  expect_false(h$empty())
})

# ---- 矩阵 case 8（空容器 contains 恒假）----
test_that("huffman matrix case 8: 空容器 contains 恒假", {
  h <- Huffman$new()
  expect_false(h$contains(7))
  expect_true(h$empty())
})

# ---- 矩阵 case 9（contains 真假 + 内部和值不匹配）----
test_that("huffman matrix case 9: contains 叶权值 + 内部和值不匹配", {
  h <- Huffman$new()
  h$insert(1)
  h$insert(2)                          # 根 3(左1右2)
  expect_true(h$contains(1))           # 叶权值匹配
  expect_true(h$contains(2))           # 叶权值匹配
  expect_false(h$contains(3))          # 3 是内部和值，非用户叶权值
})

# ---- DOD 附加：父权和不变量白盒校验（契约 §2 不变量 3）----
test_that("huffman 父权和不变量：多步 insert 后每内部结点 = 两子树根权和", {
  h <- Huffman$new()
  for (w in c(5, 29, 7, 8, 14, 23, 3, 11)) {
    h$insert(w)
  }
  # size = 2·8−1 = 15（k 次 insert 后 size = 2k−1，契约 §2 不变量 2）
  expect_equal(h$size(), 15L)
  root <- raw_root(h)
  # 父权和不变量：根权 = 全部叶权之和 = 5+29+7+8+14+23+3+11 = 100
  #（注：在线归一树形与教材全量构造不同，但父权和不变量恒成立）
  total <- check_parent_sum(root)
  expect_false(is.na(total))
  expect_equal(total, 5L + 29L + 7L + 8L + 14L + 23L + 3L + 11L)
})

# ---- DOD 附加：$clone 深拷贝（引用语义对照 + 独立性，含子树递归）----
test_that("huffman clone returns an independent deep copy", {
  a <- Huffman$new()
  for (w in c(1, 3, 2)) {
    a$insert(w)
  }
  # 引用语义对照：直接赋值是别名，改动互通。
  alias <- a
  alias$insert(5)
  expect_equal(a$size(), 7L)           # alias 共享 a：a$size 也增（2·4−1 = 7）
  # 深拷贝：clone 之后互不影响。
  b <- a$clone()
  expect_equal(b$size(), a$size())
  expect_equal(snap_preorder(b), snap_preorder(a))
  b$insert(10)
  expect_gt(b$size(), a$size())        # 副本新增不影响原
  # 父权和不变量在 clone 后仍成立
  expect_false(is.na(check_parent_sum(raw_root(b))))
  expect_false(is.na(check_parent_sum(raw_root(a))))
})

# ---- DOD 附加：SPEC_ID 对账（FORMAT.md §5 防漂移）----
test_that("huffman SPEC_ID matches the matrix spec_version (anti-drift)", {
  h <- Huffman$new()
  expect_equal(h$SPEC_ID, "dslib.huffman@1")
})
