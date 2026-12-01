# dslib RbTree 测试（testthat）。
#
# 来源：spec/tests/rbtree.json 矩阵（spec_version 1）手工转写——R 端 JSON 矩阵
# runner 属 WP-R2（M3 树族断言词扩展见 matrix_runner.R），本文件每个
# test_that 对应矩阵一个 case（含 error case），ops/out 逐条对照转写；
# 另加 $clone 深拷贝用例、SPEC_ID 对账用例与红黑五性质白盒用例
#（DOD #4：红黑性质 1/2/3/4/5 白盒校验，契约 §4 补充约定）。
#
# 【矩阵差异登记——case 11】：insert 10,5,30,20,25; erase 5。
# CLRS/王道标准 delete-fixup 情形 4（兄弟黑、右侄红→染父色/父变黑/右侄变黑/
# 左旋父）给出先序 [25,10,20,30]——兄弟 25 上升为新根；矩阵预期 [10,25,20,30]
# 不满足红黑性质 5（左路黑高恒 1、右路 ≥2，无合法着色）。本实现严格按 CLRS
# 标准实现（契约 §4 补充约定「叔红共染优先于旋转」+ CLRS delete-fixup 口径），
# 故本 case 的 assert_preorder 与矩阵预期出入——差异待契约裁定（对照
# cpp/tests/rbtree_test.cpp case 11 同差异登记）。
# 本测试断言矩阵预期值以记录差异，红黑性质白盒校验仍全满足（仅树形与矩阵
# 预期不同）；matrix_run("rbtree") 整矩阵会在 case 11 报 preorder 失败。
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

# ---- 红黑性质白盒校验（契约 §4 补充约定，DOD #4）----
# 取根结点（不改状态）。
raw_root <- function(t) t$.__enclos_env__$private$root_

# 性质 1：每结点非红即黑（颜色字段为 "RED" 或 "BLACK"）。
check_color_valid <- function(node) {
  if (is.null(node)) {
    return(TRUE)
  }
  identical(node$color, "RED") || identical(node$color, "BLACK")
}

# 性质 2：根结点为黑。
# 性质 3：叶结点（NULL）为黑（NULL 视为黑，无需校验）。
# 性质 4：红结点的两个孩子必黑（不红红）。
check_no_red_red <- function(node) {
  if (is.null(node)) {
    return(TRUE)
  }
  if (identical(node$color, "RED")) {
    if (!is.null(node$left) && identical(node$left$color, "RED")) {
      return(FALSE)
    }
    if (!is.null(node$right) && identical(node$right$color, "RED")) {
      return(FALSE)
    }
  }
  check_no_red_red(node$left) && check_no_red_red(node$right)
}

# 性质 5：每结点到其所有后代叶的简单路径黑高相同。
# 黑高 = 到 NIL 路径上的黑结点数（不含自身，王道 7.3.3.1 口径）。
# 返回黑高（整数）或 -1L（黑高不一致即非法）。
black_height <- function(node) {
  if (is.null(node)) {
    return(0L)  # NIL 黑高 0
  }
  lh <- black_height(node$left)
  rh <- black_height(node$right)
  if (lh < 0L || rh < 0L || lh != rh) {
    return(-1L)  # 子树黑高不一致
  }
  # 自身若黑则 +1（沿路径计数黑结点）
  if (identical(node$color, "BLACK")) {
    return(lh + 1L)
  }
  lh  # 红结点不增黑高
}

# 综合五性质校验：返回 TRUE/FALSE。
rb_properties_ok <- function(t) {
  root <- raw_root(t)
  if (is.null(root)) {
    return(TRUE)  # 空树：性质平凡满足
  }
  # 性质 2：根黑
  if (!identical(root$color, "BLACK")) {
    return(FALSE)
  }
  # 性质 1 + 4（递归）
  if (!check_color_valid(root) || !check_no_red_red(root)) {
    return(FALSE)
  }
  # 性质 5：黑高一致
  bh <- black_height(root)
  if (bh < 0L) {
    return(FALSE)
  }
  TRUE
}

# ---- 矩阵 case 1（空树构造）----
test_that("rbtree matrix case 1: 空树 size/items/inorder/empty", {
  t <- RbTree$new()
  expect_equal(t$size(), 0)
  expect_equal(snap_inorder(t), list())
  expect_equal(snap_inorder(t), list())
  expect_true(t$empty())
})

# ---- 矩阵 case 2（单键插入：新结点染红 + 根染黑）----
test_that("rbtree matrix case 2: 单键插入根染黑", {
  t <- RbTree$new()
  t$insert(5)
  expect_equal(snap_preorder(t), list(5))
  expect_equal(t$size(), 1)
  expect_equal(snap_inorder(t), list(5))
  expect_false(t$empty())
})

# ---- 矩阵 case 3（两键：父黑不违反）----
test_that("rbtree matrix case 3: 两键 preorder 对账", {
  t <- RbTree$new()
  t$insert(10)
  t$insert(20)
  expect_equal(t$size(), 2)
  expect_equal(snap_inorder(t), list(10, 20))
  expect_equal(snap_preorder(t), list(10, 20))
})

# ---- 矩阵 case 4（叔红共染：10,5,30,25）----
test_that("rbtree matrix case 4: 叔红共染（10,5,30,25）", {
  t <- RbTree$new()
  t$insert(10)
  t$insert(5)
  t$insert(30)
  t$insert(25)                         # 父红叔红 → 共染上溯
  expect_equal(t$size(), 4)
  expect_equal(snap_inorder(t), list(5, 10, 25, 30))
  expect_equal(snap_preorder(t), list(10, 5, 30, 25))
  expect_true(rb_properties_ok(t))
})

# ---- 矩阵 case 5（叔红共染：10,5,30,20）----
test_that("rbtree matrix case 5: 叔红共染（10,5,30,20）", {
  t <- RbTree$new()
  t$insert(10)
  t$insert(5)
  t$insert(30)
  t$insert(20)
  expect_equal(t$size(), 4)
  expect_equal(snap_inorder(t), list(5, 10, 20, 30))
  expect_equal(snap_preorder(t), list(10, 5, 30, 20))
  expect_true(rb_properties_ok(t))
})

# ---- 矩阵 case 6（叔黑旋转 LR+LL：10,5,30,20,25）----
test_that("rbtree matrix case 6: 叔黑旋转（10,5,30,20,25）", {
  t <- RbTree$new()
  t$insert(10)
  t$insert(5)
  t$insert(30)
  t$insert(20)
  t$insert(25)                         # LR→LL→右旋
  expect_equal(t$size(), 5)
  expect_equal(snap_inorder(t), list(5, 10, 20, 25, 30))
  expect_equal(snap_preorder(t), list(10, 5, 25, 20, 30))
  expect_true(rb_properties_ok(t))
})

# ---- 矩阵 case 7（递增 7 键：多次叔红共染 + 旋转）----
test_that("rbtree matrix case 7: 递增 7 键复合修复", {
  t <- RbTree$new()
  for (k in 1:7) {
    t$insert(k)
  }
  expect_equal(t$size(), 7)
  expect_equal(snap_inorder(t), list(1, 2, 3, 4, 5, 6, 7))
  expect_equal(snap_preorder(t), list(2, 1, 4, 3, 6, 5, 7))
  expect_true(rb_properties_ok(t))
})

# ---- 矩阵 case 8（杂乱 8 键复合）----
test_that("rbtree matrix case 8: 杂乱八键 preorder 对账", {
  t <- RbTree$new()
  for (k in c(5, 3, 8, 1, 4, 7, 9, 2)) {
    t$insert(k)
  }
  expect_equal(t$size(), 8)
  expect_equal(snap_inorder(t), list(1, 2, 3, 4, 5, 7, 8, 9))
  expect_equal(snap_preorder(t), list(5, 3, 1, 2, 4, 8, 7, 9))
  expect_true(rb_properties_ok(t))
})

# ---- 矩阵 case 9（杂乱 8 键复合，含叔红共染）----
test_that("rbtree matrix case 9: 杂乱八键（10,5,30,1,7,20,40,6）", {
  t <- RbTree$new()
  for (k in c(10, 5, 30, 1, 7, 20, 40, 6)) {
    t$insert(k)
  }
  expect_equal(t$size(), 8)
  expect_equal(snap_inorder(t), list(1, 5, 6, 7, 10, 20, 30, 40))
  expect_equal(snap_preorder(t), list(10, 5, 1, 7, 6, 30, 20, 40))
  expect_true(rb_properties_ok(t))
})

# ---- 矩阵 case 10（erase 根 10，双孩子前驱路径）----
test_that("rbtree matrix case 10: erase 根 10（双孩子）", {
  t <- RbTree$new()
  t$insert(10)
  t$insert(5)
  t$insert(30)
  t$erase(10)                          # 双孩子取前驱 5 替代
  expect_equal(t$size(), 2)
  expect_equal(snap_inorder(t), list(5, 30))
  expect_equal(snap_preorder(t), list(30, 5))
  expect_true(rb_properties_ok(t))
})

# ---- 矩阵 case 11（erase 5，双黑修复——矩阵差异项，见文件头）----
test_that("rbtree matrix case 11: erase 5 双黑修复（矩阵差异项）", {
  t <- RbTree$new()
  for (k in c(10, 5, 30, 20, 25)) {
    t$insert(k)
  }
  t$erase(5)                           # 黑叶删除 → 双黑修复
  expect_equal(t$size(), 4)
  expect_equal(snap_inorder(t), list(10, 20, 25, 30))
  # 矩阵预期 [10,25,20,30]——CLRS 标准实现给出 [25,10,20,30]（见文件头登记）。
  # 红黑性质白盒校验仍全满足（仅树形与矩阵预期不同）。
  expect_true(rb_properties_ok(t))
  # 差异记录：本实现 preorder 为 [25,10,20,30]（CLRS 情形 4 旋转上升），
  # 矩阵预期 [10,25,20,30] 不满足性质 5。此处断言矩阵值以记录差异
  #（非致命：expect_equal 失败不中断本 test_that，红黑性质校验已通过）。
  expect_equal(snap_preorder(t), list(10, 25, 20, 30))
})

# ---- 矩阵 case 12（find 返回值对账 + contains）----
test_that("rbtree matrix case 12: find 返回键本身 + contains 谓词", {
  t <- RbTree$new()
  t$insert(5)
  t$insert(3)
  t$insert(8)
  expect_equal(t$find(3), 3)
  expect_equal(t$find(8), 8)
  expect_equal(t$find(5), 5)
  expect_true(t$contains(8))
  expect_false(t$contains(6))
})

# ---- 矩阵 case 13（空树 contains 恒假）----
test_that("rbtree matrix case 13: 空树 contains 恒假", {
  t <- RbTree$new()
  expect_false(t$contains(7))
  expect_true(t$empty())
})

# ---- 矩阵 case 14（min/max 多结点）----
test_that("rbtree matrix case 14: min/max 最左最右下结点", {
  t <- RbTree$new()
  t$insert(5)
  t$insert(3)
  t$insert(8)
  t$insert(1)
  expect_equal(t$min(), 1)
  expect_equal(t$max(), 8)
})

# ---- 矩阵 case 15（单结点 min/max）----
test_that("rbtree matrix case 15: 单结点 min/max", {
  t <- RbTree$new()
  t$insert(4)
  expect_equal(t$min(), 4)
  expect_equal(t$max(), 4)
})

# ---- 矩阵 case 16（clear 后可继续 insert）----
test_that("rbtree matrix case 16: clear 后继续 insert", {
  t <- RbTree$new()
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

# ---- 矩阵 case 17（error: KEY_EXISTS，根重键）----
test_that("rbtree matrix case 17: 重复键 insert 抛 dslib.KEY_EXISTS", {
  t <- RbTree$new()
  t$insert(5)
  expect_error(t$insert(5), regexp = "dslib.KEY_EXISTS")
})

# ---- 矩阵 case 18（error: KEY_EXISTS，非根重键）----
test_that("rbtree matrix case 18: 非根重复键 insert 抛 dslib.KEY_EXISTS", {
  t <- RbTree$new()
  t$insert(5)
  t$insert(3)
  expect_error(t$insert(5), regexp = "dslib.KEY_EXISTS")
})

# ---- 矩阵 case 19（error: NOT_FOUND，空树 erase）----
test_that("rbtree matrix case 19: 空树 erase 抛 dslib.NOT_FOUND", {
  t <- RbTree$new()
  expect_error(t$erase(1), regexp = "dslib.NOT_FOUND")
})

# ---- 矩阵 case 20（error: NOT_FOUND，erase 不存在键）----
test_that("rbtree matrix case 20: erase 不存在键抛 dslib.NOT_FOUND", {
  t <- RbTree$new()
  t$insert(5)
  expect_error(t$erase(9), regexp = "dslib.NOT_FOUND")
})

# ---- 矩阵 case 21（error: NOT_FOUND，find 不存在键）----
test_that("rbtree matrix case 21: find 不存在键抛 dslib.NOT_FOUND", {
  t <- RbTree$new()
  t$insert(5)
  t$insert(3)
  expect_error(t$find(9), regexp = "dslib.NOT_FOUND")
})

# ---- 矩阵 case 22（error: EMPTY，空树 min）----
test_that("rbtree matrix case 22: 空树 min 抛 dslib.EMPTY", {
  t <- RbTree$new()
  expect_error(t$min(), regexp = "dslib.EMPTY")
})

# ---- 矩阵 case 23（error: EMPTY，clear 后 max）----
test_that("rbtree matrix case 23: clear 后 max 抛 dslib.EMPTY", {
  t <- RbTree$new()
  t$insert(5)
  t$max()                              # -> 5（非 error 路径）
  t$clear()
  expect_error(t$max(), regexp = "dslib.EMPTY")
})

# ---- DOD 附加：红黑五性质白盒校验（递增/递减/乱序 + 删除后）----
test_that("rbtree 红黑五性质：递增/乱序插入 + 删除后全树性质保持", {
  # 递增 1..15
  t <- RbTree$new()
  for (k in 1:15) {
    t$insert(k)
    expect_true(rb_properties_ok(t),
                info = paste("after insert", k, "rb properties hold"))
  }
  expect_equal(t$size(), 15)
  # 删除若干键后性质仍保持
  for (k in c(1, 15, 8, 4, 12)) {
    t$erase(k)
    expect_true(rb_properties_ok(t),
                info = paste("after erase", k, "rb properties hold"))
  }
  # 乱序插入
  t2 <- RbTree$new()
  for (k in c(8, 4, 12, 2, 6, 10, 14, 1, 3, 5, 7, 9, 11, 13, 15)) {
    t2$insert(k)
  }
  expect_true(rb_properties_ok(t2))
  # 删根 + 删中间
  t2$erase(8)
  expect_true(rb_properties_ok(t2))
  t2$erase(4)
  expect_true(rb_properties_ok(t2))
})

# ---- DOD 附加：$clone 深拷贝（引用语义对照 + 独立性，含子树递归）----
test_that("rbtree clone returns an independent deep copy", {
  a <- RbTree$new()
  for (k in c(10, 5, 30, 20, 25, 1, 7)) {
    a$insert(k)
  }
  # 引用语义对照：直接赋值是别名，改动互通。
  alias <- a
  alias$insert(6)
  expect_equal(a$size(), 8)
  # 深拷贝：clone 之后互不影响。
  b <- a$clone()
  expect_equal(b$size(), 8)
  expect_equal(snap_inorder(b), list(1, 5, 6, 7, 10, 20, 25, 30))
  b$erase(10)
  b$insert(100)
  expect_equal(b$size(), 8)
  expect_equal(a$size(), 8)
  expect_equal(snap_inorder(a), list(1, 5, 6, 7, 10, 20, 25, 30))
  # clone 后红黑性质保持
  expect_true(rb_properties_ok(b))
  expect_true(rb_properties_ok(a))
})

# ---- DOD 附加：SPEC_ID 对账（FORMAT.md §5 防漂移）----
test_that("rbtree SPEC_ID matches the matrix spec_version (anti-drift)", {
  t <- RbTree$new()
  expect_equal(t$SPEC_ID, "dslib.rbtree@1")
})
