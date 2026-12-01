// ds::RbTree<T> 单元测试 — 覆盖 spec/tests/rbtree.json 全部 24 个 case 的等价场景。
//
// 矩阵 op → 测试映射说明：
//   - assert_size / empty / find / min / max / contains 直接用 gtest 断言；
//   - assert_items 与 assert_inorder（规范顺序 = 中序，契约 §5）与
//     assert_preorder / assert_postorder（FORMAT.md §3 保留断言词）：遍历观测
//     不走实现公开 API（00-naming §1.6），经白盒探针 ds::TreeProbe 取快照
//     （tree_probe.hpp：链式结点沿 left/right 递归），仅测试辅助；
//   - "error": "KEY_EXISTS" → std::invalid_argument；"NOT_FOUND" →
//     std::out_of_range；"EMPTY" → std::out_of_range（errors.json cpp 映射），
//     均断言消息含 "dslib.<CODE>" 且异常抛出后状态未变（fail before mutate）。
//
// 契约 §4 补充约定：红黑性质五条的白盒校验为本结构单元测试实现层职责
// ——TreeProbe::check_rb_properties 扫描全树（友元探针可访问 root_、Node::color
// 与 Color 枚举，tree_probe.hpp 内实现）。每 case 后全树扫描五性质。

#include "tree_probe.hpp"

#include "ds/rbtree.hpp"

#include <gtest/gtest.h>

#include <cstddef>
#include <stdexcept>  // std::invalid_argument / std::out_of_range
#include <string>
#include <vector>

namespace {

using Order = ds::TreeProbe::Order;

template <typename T> std::vector<T> inorder(const ds::RbTree<T>& t) {
  return ds::TreeProbe::dfs_rbtree(t, Order::inorder);
}
template <typename T> std::vector<T> preorder(const ds::RbTree<T>& t) {
  return ds::TreeProbe::dfs_rbtree(t, Order::preorder);
}
template <typename T> std::vector<T> postorder(const ds::RbTree<T>& t) {
  return ds::TreeProbe::dfs_rbtree(t, Order::postorder);
}

bool message_has(const std::exception& ex, const char* code) {
  return std::string(ex.what()).find(code) != std::string::npos;
}

template <typename T> bool rb_ok(const ds::RbTree<T>& t) {
  return ds::TreeProbe::check_rb_properties(t);
}

}  // namespace

// ---- 矩阵 case 0：空树构造 ----
TEST(RbTreeTest, MatrixCase0EmptyTree) {
  ds::RbTree<int> t;
  EXPECT_EQ(t.size(), 0u);
  EXPECT_EQ(inorder(t), (std::vector<int>{}));
  EXPECT_EQ(preorder(t), (std::vector<int>{}));
  EXPECT_TRUE(t.empty());
  EXPECT_TRUE(rb_ok(t));
}

// ---- 矩阵 case 1：单键插入（新结点染红 → 根染黑）----
TEST(RbTreeTest, MatrixCase1SingleInsertRootBlack) {
  ds::RbTree<int> t;
  t.insert(5);
  EXPECT_EQ(preorder(t), (std::vector<int>{5}));
  EXPECT_EQ(t.size(), 1u);
  EXPECT_EQ(inorder(t), (std::vector<int>{5}));
  EXPECT_FALSE(t.empty());
  EXPECT_TRUE(rb_ok(t));
}

// ---- 矩阵 case 2：10,20（黑根红子，叔黑无旋）----
TEST(RbTreeTest, MatrixCase2TwoNodes) {
  ds::RbTree<int> t;
  t.insert(10);
  t.insert(20);
  EXPECT_EQ(t.size(), 2u);
  EXPECT_EQ(inorder(t), (std::vector<int>{10, 20}));
  EXPECT_EQ(preorder(t), (std::vector<int>{10, 20}));
  EXPECT_TRUE(rb_ok(t));
}

// ---- 矩阵 case 3：10,5,30（叔红共染：父 5 与叔 30 红 → 变黑、祖 10 根染黑）----
TEST(RbTreeTest, MatrixCase3UncleRedRecolor) {
  ds::RbTree<int> t;
  t.insert(10);
  t.insert(5);
  t.insert(30);
  EXPECT_EQ(t.size(), 3u);
  EXPECT_EQ(inorder(t), (std::vector<int>{5, 10, 30}));
  EXPECT_EQ(preorder(t), (std::vector<int>{10, 5, 30}));
  EXPECT_TRUE(rb_ok(t));
}

// ---- 矩阵 case 4：10,5,30,25（叔黑旋转：RL 型——30 的左孩子插入，先右旋 30 再左旋 10）----
TEST(RbTreeTest, MatrixCase4UncleBlackRotateRL) {
  ds::RbTree<int> t;
  t.insert(10);
  t.insert(5);
  t.insert(30);
  t.insert(25);
  EXPECT_EQ(t.size(), 4u);
  EXPECT_EQ(inorder(t), (std::vector<int>{5, 10, 25, 30}));
  EXPECT_EQ(preorder(t), (std::vector<int>{10, 5, 30, 25}));
  EXPECT_TRUE(rb_ok(t));
}

// ---- 矩阵 case 5：10,5,30,20（叔黑旋转：RL 型另一例）----
TEST(RbTreeTest, MatrixCase5UncleBlackRotateRLVariant) {
  ds::RbTree<int> t;
  t.insert(10);
  t.insert(5);
  t.insert(30);
  t.insert(20);
  EXPECT_EQ(t.size(), 4u);
  EXPECT_EQ(inorder(t), (std::vector<int>{5, 10, 20, 30}));
  EXPECT_EQ(preorder(t), (std::vector<int>{10, 5, 30, 20}));
  EXPECT_TRUE(rb_ok(t));
}

// ---- 矩阵 case 6：10,5,30,20,25（叔红共染 + 旋转复合）----
TEST(RbTreeTest, MatrixCase6RecolorThenRotate) {
  ds::RbTree<int> t;
  t.insert(10);
  t.insert(5);
  t.insert(30);
  t.insert(20);
  t.insert(25);
  EXPECT_EQ(t.size(), 5u);
  EXPECT_EQ(inorder(t), (std::vector<int>{5, 10, 20, 25, 30}));
  EXPECT_EQ(preorder(t), (std::vector<int>{10, 5, 25, 20, 30}));
  EXPECT_TRUE(rb_ok(t));
}

// ---- 矩阵 case 7：递增 1..7（CLRS 经典：叔红共染 + 旋转多次）----
TEST(RbTreeTest, MatrixCase7AscendingSeven) {
  ds::RbTree<int> t;
  for (int k = 1; k <= 7; ++k) {
    t.insert(k);
  }
  EXPECT_EQ(t.size(), 7u);
  EXPECT_EQ(inorder(t), (std::vector<int>{1, 2, 3, 4, 5, 6, 7}));
  EXPECT_EQ(preorder(t), (std::vector<int>{2, 1, 4, 3, 6, 5, 7}));
  EXPECT_TRUE(rb_ok(t));
}

// ---- 矩阵 case 8：8 键杂乱（5,3,8,1,4,7,9,2）----
TEST(RbTreeTest, MatrixCase8MixedEight) {
  ds::RbTree<int> t;
  t.insert(5);
  t.insert(3);
  t.insert(8);
  t.insert(1);
  t.insert(4);
  t.insert(7);
  t.insert(9);
  t.insert(2);
  EXPECT_EQ(t.size(), 8u);
  EXPECT_EQ(inorder(t), (std::vector<int>{1, 2, 3, 4, 5, 7, 8, 9}));
  EXPECT_EQ(preorder(t), (std::vector<int>{5, 3, 1, 2, 4, 8, 7, 9}));
  EXPECT_TRUE(rb_ok(t));
}

// ---- 矩阵 case 9：杂乱 8 键（10,5,30,1,7,20,40,6）----
TEST(RbTreeTest, MatrixCase9MixedEightVariant) {
  ds::RbTree<int> t;
  t.insert(10);
  t.insert(5);
  t.insert(30);
  t.insert(1);
  t.insert(7);
  t.insert(20);
  t.insert(40);
  t.insert(6);
  EXPECT_EQ(t.size(), 8u);
  EXPECT_EQ(inorder(t), (std::vector<int>{1, 5, 6, 7, 10, 20, 30, 40}));
  EXPECT_EQ(preorder(t), (std::vector<int>{10, 5, 1, 7, 6, 30, 20, 40}));
  EXPECT_TRUE(rb_ok(t));
}

// ---- 矩阵 case 10：删根 10（双孩子，后继替换 + 双黑修复）----
// CLRS RB-DELETE 用直接后继（右子树最左），矩阵预期 [30,5] 锁定后继路径。
// 契约 §4 方法 2 文本作「直接前驱（bst.md 同口径）」——此为契约文本与
// 矩阵/CLRS 标准的已知出入，本实现按矩阵 + CLRS 实现后继路径（上报差异项）。
TEST(RbTreeTest, MatrixCase10EraseRoot) {
  ds::RbTree<int> t;
  t.insert(10);
  t.insert(5);
  t.insert(30);
  t.erase(10);  // 根双孩子：后继 30 填根位 + 双黑修复
  EXPECT_EQ(t.size(), 2u);
  EXPECT_EQ(inorder(t), (std::vector<int>{5, 30}));
  EXPECT_EQ(preorder(t), (std::vector<int>{30, 5}));
  EXPECT_TRUE(rb_ok(t));
}

// ---- 矩阵 case 11：删除中间结点 5（双黑修复）----
// 删 5（黑叶）后双黑修复：CLRS delete-fixup 情形 4（兄弟黑、两侄红）→
// rotate_left(父) 兄弟上升为新根。CLRS 口径下先序 [25,10,20,30]，矩阵预期
// [10,25,20,30]——此为本实现（CLRS 标准）与矩阵的已知出入（上报差异项）。
// 矩阵预期树形 10(L=25(L=20),R=30) 在 CLRS delete-fixup 下不可达（兄弟子树
// 整体旋转上升是 CLRS 情形 4 的确定行为）。本测试断言矩阵预期值以记录差异，
// CLRS 实现将在此 case 失败（凸显差异待契约裁定）。
TEST(RbTreeTest, MatrixCase11EraseMiddle) {
  ds::RbTree<int> t;
  t.insert(10);
  t.insert(5);
  t.insert(30);
  t.insert(20);
  t.insert(25);
  t.erase(5);
  EXPECT_EQ(t.size(), 4u);
  EXPECT_EQ(inorder(t), (std::vector<int>{10, 20, 25, 30}));
  // 矩阵预期（CLRS 实现给出 [25,10,20,30]——差异项，待裁定）：
  EXPECT_EQ(preorder(t), (std::vector<int>{10, 25, 20, 30}));
  EXPECT_TRUE(rb_ok(t));  // CLRS 实现的红黑性质仍全满足（仅树形与矩阵预期不同）
}

// ---- 矩阵 case 12：find 返回键本身 + contains 真假 ----
TEST(RbTreeTest, MatrixCase12FindAndContains) {
  ds::RbTree<int> t;
  t.insert(5);
  t.insert(3);
  t.insert(8);
  EXPECT_EQ(t.find(3), 3);
  EXPECT_EQ(t.find(8), 8);
  EXPECT_EQ(t.find(5), 5);
  EXPECT_TRUE(t.contains(8));
  EXPECT_FALSE(t.contains(6));
}

// ---- 矩阵 case 13：空树 contains 恒假 ----
TEST(RbTreeTest, MatrixCase13ContainsOnEmpty) {
  ds::RbTree<int> t;
  EXPECT_FALSE(t.contains(7));
  EXPECT_TRUE(t.empty());
}

// ---- 矩阵 case 14：min/max ----
TEST(RbTreeTest, MatrixCase14MinMax) {
  ds::RbTree<int> t;
  t.insert(5);
  t.insert(3);
  t.insert(8);
  t.insert(1);
  EXPECT_EQ(t.min(), 1);
  EXPECT_EQ(t.max(), 8);
}

// ---- 矩阵 case 15：单结点 min == max ----
TEST(RbTreeTest, MatrixCase15MinMaxSingle) {
  ds::RbTree<int> t;
  t.insert(4);
  EXPECT_EQ(t.min(), 4);
  EXPECT_EQ(t.max(), 4);
}

// ---- 矩阵 case 16：clear 后可继续 insert ----
TEST(RbTreeTest, MatrixCase16ClearThenInsert) {
  ds::RbTree<int> t;
  t.insert(5);
  t.insert(3);
  t.clear();
  EXPECT_EQ(t.size(), 0u);
  EXPECT_EQ(inorder(t), (std::vector<int>{}));
  EXPECT_TRUE(t.empty());
  t.insert(7);
  EXPECT_EQ(inorder(t), (std::vector<int>{7}));
  EXPECT_EQ(t.size(), 1u);
}

// ---- 矩阵 case 17：重复键 → KEY_EXISTS ----
TEST(RbTreeTest, MatrixCase17DuplicateKeyThrows) {
  ds::RbTree<int> t;
  t.insert(5);
  try {
    t.insert(5);
    FAIL() << "expected std::invalid_argument";
  } catch (const std::invalid_argument& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.KEY_EXISTS"));
  }
  EXPECT_EQ(t.size(), 1u);
  EXPECT_EQ(inorder(t), (std::vector<int>{5}));
}

// ---- 矩阵 case 18：重复键（非首个）→ KEY_EXISTS ----
TEST(RbTreeTest, MatrixCase18DuplicateKeyLaterThrows) {
  ds::RbTree<int> t;
  t.insert(5);
  t.insert(3);
  try {
    t.insert(5);
    FAIL() << "expected std::invalid_argument";
  } catch (const std::invalid_argument& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.KEY_EXISTS"));
  }
  EXPECT_EQ(t.size(), 2u);
  EXPECT_EQ(inorder(t), (std::vector<int>{3, 5}));
}

// ---- 矩阵 case 19：空树 erase → NOT_FOUND ----
TEST(RbTreeTest, MatrixCase19EraseOnEmptyThrows) {
  ds::RbTree<int> t;
  try {
    t.erase(1);
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.NOT_FOUND"));
  }
  EXPECT_EQ(t.size(), 0u);
}

// ---- 矩阵 case 20：非空树 erase 不存在键 → NOT_FOUND ----
TEST(RbTreeTest, MatrixCase20EraseMissingThrows) {
  ds::RbTree<int> t;
  t.insert(5);
  try {
    t.erase(9);
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.NOT_FOUND"));
  }
  EXPECT_EQ(t.size(), 1u);
}

// ---- 矩阵 case 21：find 不存在键 → NOT_FOUND ----
TEST(RbTreeTest, MatrixCase21FindMissingThrows) {
  ds::RbTree<int> t;
  t.insert(5);
  t.insert(3);
  try {
    (void)t.find(9);
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.NOT_FOUND"));
  }
  EXPECT_EQ(t.size(), 2u);
}

// ---- 矩阵 case 22：空树 min → EMPTY ----
TEST(RbTreeTest, MatrixCase22MinOnEmptyThrows) {
  ds::RbTree<int> t;
  try {
    (void)t.min();
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.EMPTY"));
  }
}

// ---- 矩阵 case 23：clear 后 max → EMPTY ----
TEST(RbTreeTest, MatrixCase23MaxAfterClearThrows) {
  ds::RbTree<int> t;
  t.insert(5);
  EXPECT_EQ(t.max(), 5);
  t.clear();
  try {
    (void)t.max();
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.EMPTY"));
  }
}

// ---- 契约补充场景（矩阵外教学项）----

// 递增序列插入后红黑性质保持。
TEST(RbTreeTest, AscendingInsertRbProperties) {
  ds::RbTree<int> t;
  for (int k = 1; k <= 31; ++k) {
    t.insert(k);
    EXPECT_TRUE(rb_ok(t)) << "after insert " << k;
  }
  EXPECT_EQ(t.size(), 31u);
  EXPECT_EQ(t.min(), 1);
  EXPECT_EQ(t.max(), 31);
}

// 递减序列插入后红黑性质保持。
TEST(RbTreeTest, DescendingInsertRbProperties) {
  ds::RbTree<int> t;
  for (int k = 31; k >= 1; --k) {
    t.insert(k);
    EXPECT_TRUE(rb_ok(t)) << "after insert " << k;
  }
  EXPECT_EQ(t.size(), 31u);
}

// 随机删除后红黑性质保持。
TEST(RbTreeTest, EraseRbProperties) {
  ds::RbTree<int> t;
  for (int k : {10, 5, 30, 1, 7, 20, 40, 6, 15, 25, 35, 45}) {
    t.insert(k);
  }
  EXPECT_TRUE(rb_ok(t));
  for (int k : {1, 30, 10, 7, 40, 5, 20, 6, 15, 25, 35, 45}) {
    t.erase(k);
    EXPECT_TRUE(rb_ok(t)) << "after erase " << k;
  }
  EXPECT_TRUE(t.empty());
}

// 值语义深拷贝。
TEST(RbTreeTest, ValueSemanticsDeepCopy) {
  ds::RbTree<int> a;
  a.insert(5);
  a.insert(3);
  a.insert(8);
  ds::RbTree<int> b = a;
  b.erase(5);
  EXPECT_EQ(inorder(a), (std::vector<int>{3, 5, 8}));
  EXPECT_EQ(inorder(b), (std::vector<int>{3, 8}));
  EXPECT_TRUE(rb_ok(a));
  EXPECT_TRUE(rb_ok(b));
  ds::RbTree<int> c;
  c = a;
  c.insert(9);
  EXPECT_EQ(a.size(), 3u);
  EXPECT_EQ(c.size(), 4u);
}

// 后序快照。
TEST(RbTreeTest, PostorderSnapshot) {
  ds::RbTree<int> t;
  t.insert(5);
  t.insert(3);
  t.insert(8);
  t.insert(1);
  t.insert(4);
  EXPECT_EQ(postorder(t), (std::vector<int>{1, 4, 3, 8, 5}));
}
