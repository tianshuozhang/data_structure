// ds::Avl<T> 单元测试 — 覆盖 spec/tests/avl.json 全部 25 个 case 的等价场景。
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
// 契约 §4 补充约定：平衡不变量（全部结点 BF ∈ {-1,0,1}）的白盒校验为本
// 结构单元测试实现层职责——TreeProbe::check_avl_balance 扫描全树（友元探针
// 可访问 root_ 与 Node::height，tree_probe.hpp 内实现）。

#include "tree_probe.hpp"

#include "ds/avl.hpp"

#include <gtest/gtest.h>

#include <cstddef>
#include <stdexcept>  // std::invalid_argument / std::out_of_range
#include <string>
#include <vector>

namespace {

using Order = ds::TreeProbe::Order;

template <typename T> std::vector<T> inorder(const ds::Avl<T>& t) {
  return ds::TreeProbe::dfs_avl(t, Order::inorder);
}
template <typename T> std::vector<T> preorder(const ds::Avl<T>& t) {
  return ds::TreeProbe::dfs_avl(t, Order::preorder);
}
template <typename T> std::vector<T> postorder(const ds::Avl<T>& t) {
  return ds::TreeProbe::dfs_avl(t, Order::postorder);
}

bool message_has(const std::exception& ex, const char* code) {
  return std::string(ex.what()).find(code) != std::string::npos;
}

template <typename T> bool balanced(const ds::Avl<T>& t) {
  return ds::TreeProbe::check_avl_balance(t);
}

}  // namespace

// ---- 矩阵 case 0：空树构造 ----
TEST(AvlTest, MatrixCase0EmptyTree) {
  ds::Avl<int> t;
  EXPECT_EQ(t.size(), 0u);
  EXPECT_EQ(inorder(t), (std::vector<int>{}));
  EXPECT_EQ(preorder(t), (std::vector<int>{}));
  EXPECT_TRUE(t.empty());
}

// ---- 矩阵 case 1：乱序插入 → 中序有序性 + 先序旋转对账（7 键）----
TEST(AvlTest, MatrixCase1InsertInorderStepByStep) {
  ds::Avl<int> t;
  t.insert(5);
  EXPECT_EQ(inorder(t), (std::vector<int>{5}));
  t.insert(3);
  EXPECT_EQ(inorder(t), (std::vector<int>{3, 5}));
  t.insert(8);
  EXPECT_EQ(inorder(t), (std::vector<int>{3, 5, 8}));
  t.insert(1);
  EXPECT_EQ(inorder(t), (std::vector<int>{1, 3, 5, 8}));
  t.insert(4);
  EXPECT_EQ(inorder(t), (std::vector<int>{1, 3, 4, 5, 8}));
  t.insert(7);
  EXPECT_EQ(inorder(t), (std::vector<int>{1, 3, 4, 5, 7, 8}));
  t.insert(9);
  EXPECT_EQ(inorder(t), (std::vector<int>{1, 3, 4, 5, 7, 8, 9}));
  EXPECT_EQ(t.size(), 7u);
  EXPECT_EQ(preorder(t), (std::vector<int>{5, 3, 1, 4, 8, 7, 9}));
  EXPECT_TRUE(balanced(t));
}

// ---- 矩阵 case 2：RR 型（递增 1,2,3 → 左旋根 2）----
TEST(AvlTest, MatrixCase2RRType) {
  ds::Avl<int> t;
  t.insert(1);
  EXPECT_EQ(preorder(t), (std::vector<int>{1}));
  t.insert(2);
  EXPECT_EQ(preorder(t), (std::vector<int>{1, 2}));
  t.insert(3);  // RR
  EXPECT_EQ(preorder(t), (std::vector<int>{2, 1, 3}));
  EXPECT_EQ(t.size(), 3u);
  EXPECT_EQ(inorder(t), (std::vector<int>{1, 2, 3}));
  EXPECT_TRUE(balanced(t));
}

// ---- 矩阵 case 3：LL 型（递减 3,2,1 → 右旋根 2）----
TEST(AvlTest, MatrixCase3LLType) {
  ds::Avl<int> t;
  t.insert(3);
  t.insert(2);
  t.insert(1);  // LL
  EXPECT_EQ(t.size(), 3u);
  EXPECT_EQ(inorder(t), (std::vector<int>{1, 2, 3}));
  EXPECT_EQ(preorder(t), (std::vector<int>{2, 1, 3}));
  EXPECT_TRUE(balanced(t));
}

// ---- 矩阵 case 4：LR 型（3,1,2 → 先左旋孩子 1 再右旋根 3）----
TEST(AvlTest, MatrixCase4LRType) {
  ds::Avl<int> t;
  t.insert(3);
  t.insert(1);
  t.insert(2);  // LR
  EXPECT_EQ(t.size(), 3u);
  EXPECT_EQ(inorder(t), (std::vector<int>{1, 2, 3}));
  EXPECT_EQ(preorder(t), (std::vector<int>{2, 1, 3}));
  EXPECT_TRUE(balanced(t));
}

// ---- 矩阵 case 5：LR 型另一例（10,20,15 → 先左旋 20 再右旋 10）----
TEST(AvlTest, MatrixCase5LRTypeVariant) {
  ds::Avl<int> t;
  t.insert(10);
  EXPECT_EQ(preorder(t), (std::vector<int>{10}));
  t.insert(20);
  EXPECT_EQ(preorder(t), (std::vector<int>{10, 20}));
  t.insert(15);  // LR
  EXPECT_EQ(t.size(), 3u);
  EXPECT_EQ(inorder(t), (std::vector<int>{10, 15, 20}));
  EXPECT_EQ(preorder(t), (std::vector<int>{15, 10, 20}));
  EXPECT_TRUE(balanced(t));
}

// ---- 矩阵 case 6：2,1,3,4,5（右链连续 RR 旋转）----
TEST(AvlTest, MatrixCase6RightChainRR) {
  ds::Avl<int> t;
  t.insert(2);
  t.insert(1);
  t.insert(3);
  t.insert(4);
  EXPECT_EQ(inorder(t), (std::vector<int>{1, 2, 3, 4}));
  EXPECT_EQ(preorder(t), (std::vector<int>{2, 1, 3, 4}));
  t.insert(5);
  EXPECT_EQ(t.size(), 5u);
  EXPECT_EQ(inorder(t), (std::vector<int>{1, 2, 3, 4, 5}));
  EXPECT_EQ(preorder(t), (std::vector<int>{2, 1, 4, 3, 5}));
  EXPECT_TRUE(balanced(t));
}

// ---- 矩阵 case 7：RL 型（5,3,8,10,9 → 先右旋 8 再左旋 5）----
TEST(AvlTest, MatrixCase7RLType) {
  ds::Avl<int> t;
  t.insert(5);
  t.insert(3);
  t.insert(8);
  t.insert(10);
  t.insert(9);  // RL
  EXPECT_EQ(t.size(), 5u);
  EXPECT_EQ(inorder(t), (std::vector<int>{3, 5, 8, 9, 10}));
  EXPECT_EQ(preorder(t), (std::vector<int>{5, 3, 9, 8, 10}));
  EXPECT_TRUE(balanced(t));
}

// ---- 矩阵 case 8：8 键杂乱插入 + 平衡对账 ----
TEST(AvlTest, MatrixCase8MixedInsert) {
  ds::Avl<int> t;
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
  EXPECT_TRUE(balanced(t));
}

// ---- 矩阵 case 9：删除后失衡恢复（删叶 6）----
TEST(AvlTest, MatrixCase9EraseLeafRebalance) {
  ds::Avl<int> t;
  t.insert(3);
  t.insert(1);
  t.insert(5);
  t.insert(2);
  t.insert(4);
  t.insert(6);
  t.erase(6);
  EXPECT_EQ(t.size(), 5u);
  EXPECT_EQ(inorder(t), (std::vector<int>{1, 2, 3, 4, 5}));
  EXPECT_EQ(preorder(t), (std::vector<int>{3, 1, 2, 5, 4}));
  EXPECT_TRUE(balanced(t));
}

// ---- 矩阵 case 10：删除中间结点 5 ----
TEST(AvlTest, MatrixCase10EraseMiddleRebalance) {
  ds::Avl<int> t;
  t.insert(3);
  t.insert(1);
  t.insert(5);
  t.insert(2);
  t.insert(4);
  t.insert(6);
  t.erase(5);
  EXPECT_EQ(t.size(), 5u);
  EXPECT_EQ(inorder(t), (std::vector<int>{1, 2, 3, 4, 6}));
  EXPECT_EQ(preorder(t), (std::vector<int>{3, 1, 2, 4, 6}));
  EXPECT_TRUE(balanced(t));
}

// ---- 矩阵 case 11：删根 2（双孩子，前驱替换 + 回溯平衡）----
TEST(AvlTest, MatrixCase11EraseRoot) {
  ds::Avl<int> t;
  t.insert(2);
  t.insert(1);
  t.insert(4);
  t.insert(3);
  t.insert(5);
  t.insert(6);
  t.erase(2);
  EXPECT_EQ(t.size(), 5u);
  EXPECT_EQ(inorder(t), (std::vector<int>{1, 3, 4, 5, 6}));
  EXPECT_EQ(preorder(t), (std::vector<int>{4, 1, 3, 5, 6}));
  EXPECT_TRUE(balanced(t));
}

// ---- 矩阵 case 12：连续删除（7 键树依次删 1,3,2）----
TEST(AvlTest, MatrixCase12SequentialErase) {
  ds::Avl<int> t;
  t.insert(4);
  t.insert(2);
  t.insert(6);
  t.insert(1);
  t.insert(3);
  t.insert(5);
  t.insert(7);
  EXPECT_EQ(preorder(t), (std::vector<int>{4, 2, 1, 3, 6, 5, 7}));
  t.erase(1);
  EXPECT_EQ(preorder(t), (std::vector<int>{4, 2, 3, 6, 5, 7}));
  t.erase(3);
  EXPECT_EQ(preorder(t), (std::vector<int>{4, 2, 6, 5, 7}));
  t.erase(2);
  EXPECT_EQ(preorder(t), (std::vector<int>{6, 4, 5, 7}));
  EXPECT_EQ(t.size(), 4u);
  EXPECT_EQ(inorder(t), (std::vector<int>{4, 5, 6, 7}));
  EXPECT_TRUE(balanced(t));
}

// ---- 矩阵 case 13：find 返回键本身 + contains 真假 ----
TEST(AvlTest, MatrixCase13FindAndContains) {
  ds::Avl<int> t;
  t.insert(5);
  t.insert(3);
  t.insert(8);
  EXPECT_EQ(t.find(3), 3);
  EXPECT_EQ(t.find(8), 8);
  EXPECT_EQ(t.find(5), 5);
  EXPECT_TRUE(t.contains(8));
  EXPECT_FALSE(t.contains(6));
}

// ---- 矩阵 case 14：空树 contains 恒假 ----
TEST(AvlTest, MatrixCase14ContainsOnEmpty) {
  ds::Avl<int> t;
  EXPECT_FALSE(t.contains(7));
  EXPECT_TRUE(t.empty());
}

// ---- 矩阵 case 15：min/max ----
TEST(AvlTest, MatrixCase15MinMax) {
  ds::Avl<int> t;
  t.insert(5);
  t.insert(3);
  t.insert(8);
  t.insert(1);
  EXPECT_EQ(t.min(), 1);
  EXPECT_EQ(t.max(), 8);
}

// ---- 矩阵 case 16：单结点 min == max ----
TEST(AvlTest, MatrixCase16MinMaxSingle) {
  ds::Avl<int> t;
  t.insert(4);
  EXPECT_EQ(t.min(), 4);
  EXPECT_EQ(t.max(), 4);
}

// ---- 矩阵 case 17：clear 后可继续 insert ----
TEST(AvlTest, MatrixCase17ClearThenInsert) {
  ds::Avl<int> t;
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

// ---- 矩阵 case 18：重复键 → KEY_EXISTS ----
TEST(AvlTest, MatrixCase18DuplicateKeyThrows) {
  ds::Avl<int> t;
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

// ---- 矩阵 case 19：重复键（非首个）→ KEY_EXISTS ----
TEST(AvlTest, MatrixCase19DuplicateKeyLaterThrows) {
  ds::Avl<int> t;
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

// ---- 矩阵 case 20：空树 erase → NOT_FOUND ----
TEST(AvlTest, MatrixCase20EraseOnEmptyThrows) {
  ds::Avl<int> t;
  try {
    t.erase(1);
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.NOT_FOUND"));
  }
  EXPECT_EQ(t.size(), 0u);
}

// ---- 矩阵 case 21：非空树 erase 不存在键 → NOT_FOUND ----
TEST(AvlTest, MatrixCase21EraseMissingThrows) {
  ds::Avl<int> t;
  t.insert(5);
  try {
    t.erase(9);
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.NOT_FOUND"));
  }
  EXPECT_EQ(t.size(), 1u);
}

// ---- 矩阵 case 22：find 不存在键 → NOT_FOUND ----
TEST(AvlTest, MatrixCase22FindMissingThrows) {
  ds::Avl<int> t;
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

// ---- 矩阵 case 23：空树 min → EMPTY ----
TEST(AvlTest, MatrixCase23MinOnEmptyThrows) {
  ds::Avl<int> t;
  try {
    (void)t.min();
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.EMPTY"));
  }
}

// ---- 矩阵 case 24：clear 后 max → EMPTY ----
TEST(AvlTest, MatrixCase24MaxAfterClearThrows) {
  ds::Avl<int> t;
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

// 递增序列插入后平衡（对照 BST 的右链退化）。
TEST(AvlTest, AscendingInsertBalanced) {
  ds::Avl<int> t;
  for (int k = 1; k <= 15; ++k) {
    t.insert(k);
  }
  EXPECT_EQ(t.size(), 15u);
  EXPECT_TRUE(balanced(t));
  EXPECT_EQ(inorder(t), (std::vector<int>{1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15}));
  EXPECT_EQ(t.min(), 1);
  EXPECT_EQ(t.max(), 15);
}

// 递减序列插入后平衡。
TEST(AvlTest, DescendingInsertBalanced) {
  ds::Avl<int> t;
  for (int k = 15; k >= 1; --k) {
    t.insert(k);
  }
  EXPECT_EQ(t.size(), 15u);
  EXPECT_TRUE(balanced(t));
}

// 值语义深拷贝。
TEST(AvlTest, ValueSemanticsDeepCopy) {
  ds::Avl<int> a;
  a.insert(5);
  a.insert(3);
  a.insert(8);
  ds::Avl<int> b = a;
  b.erase(5);
  EXPECT_EQ(inorder(a), (std::vector<int>{3, 5, 8}));
  EXPECT_EQ(inorder(b), (std::vector<int>{3, 8}));
  ds::Avl<int> c;
  c = a;
  c.insert(9);
  EXPECT_EQ(a.size(), 3u);
  EXPECT_EQ(c.size(), 4u);
}

// 后序快照（FORMAT.md §3 保留词口径完备性）。
TEST(AvlTest, PostorderSnapshot) {
  ds::Avl<int> t;
  t.insert(5);
  t.insert(3);
  t.insert(8);
  t.insert(1);
  t.insert(4);
  EXPECT_EQ(postorder(t), (std::vector<int>{1, 4, 3, 8, 5}));
}
