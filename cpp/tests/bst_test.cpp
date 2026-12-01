// ds::Bst<T> 单元测试 — 覆盖 spec/tests/bst.json 全部 17 个 case 的等价场景。
//
// 矩阵 op → 测试映射说明：
//   - assert_size / empty / find / min / max / contains 直接用 gtest 断言
//     （find 返回键本身——key-only 语义，契约 §4 #3）；
//   - assert_items 与 assert_inorder（规范顺序 = 中序，契约 §5：二者序列必须
//     相等）与 assert_preorder / assert_postorder（FORMAT.md §3 保留断言词）：
//     遍历观测不走实现公开 API（00-naming §1.6），经白盒探针 ds::TreeProbe
//     取快照（tree_probe.hpp：链式结点沿 left/right 递归），仅测试辅助；
//   - "error": "KEY_EXISTS" → std::invalid_argument；"NOT_FOUND" →
//     std::out_of_range；"EMPTY" → std::out_of_range（errors.json cpp 映射），
//     均断言消息含 "dslib.<CODE>" 且异常抛出后状态未变（fail before mutate）。

#include "tree_probe.hpp"

#include "ds/bst.hpp"

#include <gtest/gtest.h>

#include <stdexcept>  // std::invalid_argument / std::out_of_range
#include <string>
#include <vector>

namespace {

// 探针快捷别名（快照三件套：中序 = 规范顺序 + 先/后序树形对账）。
using Order = ds::TreeProbe::Order;

template <typename T> std::vector<T> inorder(const ds::Bst<T>& t) {
  return ds::TreeProbe::dfs_bst(t, Order::inorder);
}
template <typename T> std::vector<T> preorder(const ds::Bst<T>& t) {
  return ds::TreeProbe::dfs_bst(t, Order::preorder);
}
template <typename T> std::vector<T> postorder(const ds::Bst<T>& t) {
  return ds::TreeProbe::dfs_bst(t, Order::postorder);
}

bool message_has(const std::exception& ex, const char* code) {
  return std::string(ex.what()).find(code) != std::string::npos;
}

}  // namespace

// ---- 矩阵 case 0：空树构造 ----
TEST(BstTest, MatrixCase0EmptyTree) {
  ds::Bst<int> t;
  EXPECT_EQ(t.size(), 0u);                       // ["assert_size", 0]
  EXPECT_EQ(inorder(t), (std::vector<int>{}));  // ["assert_items", []]（= assert_inorder []）
  EXPECT_TRUE(t.empty());                       // ["empty"] -> true
}

// ---- 矩阵 case 1：乱序插入 → 中序有序性逐步对账（7 键成体系）----
TEST(BstTest, MatrixCase1InsertInorderStepByStep) {
  ds::Bst<int> t;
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
}

// ---- 矩阵 case 2：erase 情形 1 叶结点（1：3 的左孩子，直接摘除）----
TEST(BstTest, MatrixCase2EraseLeaf) {
  ds::Bst<int> t;
  t.insert(5);
  t.insert(3);
  t.insert(8);
  t.insert(1);
  t.insert(4);
  t.erase(1);  // 叶：直接摘除
  EXPECT_EQ(t.size(), 4u);
  EXPECT_EQ(inorder(t), (std::vector<int>{3, 4, 5, 8}));
  EXPECT_EQ(preorder(t), (std::vector<int>{5, 3, 4, 8}));
}

// ---- 矩阵 case 3：erase 情形 2 单孩子（8：只有右孩子 9，孩子顶替）----
TEST(BstTest, MatrixCase3EraseSingleChild) {
  ds::Bst<int> t;
  t.insert(5);
  t.insert(8);
  t.insert(3);
  t.insert(9);
  t.insert(7);
  t.erase(8);  // 单孩子（右孩子 9）：孩子结点顶替被删结点位置
  EXPECT_EQ(t.size(), 4u);
  EXPECT_EQ(inorder(t), (std::vector<int>{3, 5, 7, 9}));
  EXPECT_EQ(preorder(t), (std::vector<int>{5, 3, 7, 9}));
}

// ---- 矩阵 case 4：erase 情形 3 双孩子（3：直接前驱 1 填位，树形对账）----
TEST(BstTest, MatrixCase4EraseTwoChildrenPredecessor) {
  ds::Bst<int> t;
  t.insert(5);
  t.insert(3);
  t.insert(8);
  t.insert(1);
  t.insert(4);
  t.insert(7);
  t.insert(9);
  t.erase(3);  // 双孩子：直接前驱（左子树最右结点 1）的键填入被删结点
  EXPECT_EQ(t.size(), 6u);
  EXPECT_EQ(inorder(t), (std::vector<int>{1, 4, 5, 7, 8, 9}));
  // 先序对账前驱路径：3 的键位被 1 替换（王道 5.4.1 三情形教学覆盖）。
  EXPECT_EQ(preorder(t), (std::vector<int>{5, 1, 4, 8, 7, 9}));
}

// ---- 矩阵 case 5：find 返回键本身 + contains 真假两分支 ----
TEST(BstTest, MatrixCase5FindAndContains) {
  ds::Bst<int> t;
  t.insert(5);
  t.insert(3);
  t.insert(8);
  EXPECT_EQ(t.find(3), 3);   // ["find", 3] -> 3（key-only：返回键本身）
  EXPECT_EQ(t.find(8), 8);   // ["find", 8] -> 8
  EXPECT_EQ(t.find(5), 5);   // ["find", 5] -> 5
  EXPECT_TRUE(t.contains(8));
  EXPECT_FALSE(t.contains(6));
}

// ---- 矩阵 case 6：空树 contains 恒假 ----
TEST(BstTest, MatrixCase6ContainsOnEmpty) {
  ds::Bst<int> t;
  EXPECT_FALSE(t.contains(7));
  EXPECT_TRUE(t.empty());
}

// ---- 矩阵 case 7：min/max 多结点树 ----
TEST(BstTest, MatrixCase7MinMax) {
  ds::Bst<int> t;
  t.insert(5);
  t.insert(3);
  t.insert(8);
  t.insert(1);
  EXPECT_EQ(t.min(), 1);  // 最左下结点
  EXPECT_EQ(t.max(), 8);  // 最右下结点
}

// ---- 矩阵 case 8：单结点树 min == max ----
TEST(BstTest, MatrixCase8MinMaxSingle) {
  ds::Bst<int> t;
  t.insert(4);
  EXPECT_EQ(t.min(), 4);
  EXPECT_EQ(t.max(), 4);
}

// ---- 矩阵 case 9：clear 后可继续 insert ----
TEST(BstTest, MatrixCase9ClearThenInsert) {
  ds::Bst<int> t;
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

// ---- 矩阵 case 10：重复键 insert → error KEY_EXISTS ----
TEST(BstTest, MatrixCase10DuplicateKeyThrows) {
  ds::Bst<int> t;
  t.insert(5);
  try {
    t.insert(5);
    FAIL() << "expected std::invalid_argument";
  } catch (const std::invalid_argument& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.KEY_EXISTS"));
  }
  EXPECT_EQ(t.size(), 1u);  // fail before mutate：树不变
  EXPECT_EQ(inorder(t), (std::vector<int>{5}));
}

// ---- 矩阵 case 11：重复键（非首个 insert）→ error KEY_EXISTS ----
TEST(BstTest, MatrixCase11DuplicateKeyLaterThrows) {
  ds::Bst<int> t;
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

// ---- 矩阵 case 12：空树 erase → error NOT_FOUND ----
TEST(BstTest, MatrixCase12EraseOnEmptyThrows) {
  ds::Bst<int> t;
  try {
    t.erase(1);
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.NOT_FOUND"));
  }
  EXPECT_EQ(t.size(), 0u);
}

// ---- 矩阵 case 13：非空树 erase 不存在键 → error NOT_FOUND ----
TEST(BstTest, MatrixCase13EraseMissingThrows) {
  ds::Bst<int> t;
  t.insert(5);
  try {
    t.erase(9);
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.NOT_FOUND"));
  }
  EXPECT_EQ(t.size(), 1u);
}

// ---- 矩阵 case 14：find 不存在键 → error NOT_FOUND ----
TEST(BstTest, MatrixCase14FindMissingThrows) {
  ds::Bst<int> t;
  t.insert(5);
  t.insert(3);
  try {
    (void)t.find(9);
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.NOT_FOUND"));
  }
  EXPECT_EQ(t.size(), 2u);  // 只读 find：不改状态
}

// ---- 矩阵 case 15：空树 min → error EMPTY ----
TEST(BstTest, MatrixCase15MinOnEmptyThrows) {
  ds::Bst<int> t;
  try {
    (void)t.min();
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.EMPTY"));
  }
}

// ---- 矩阵 case 16：clear 后 max → error EMPTY ----
TEST(BstTest, MatrixCase16MaxAfterClearThrows) {
  ds::Bst<int> t;
  t.insert(5);
  EXPECT_EQ(t.max(), 5);  // ["max"] -> 5（非错路径先行）
  t.clear();
  try {
    (void)t.max();
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.EMPTY"));
  }
}

// ---- 契约补充场景（矩阵外教学项）----

// 退化单枝树（insert 递增序列）：树高支配复杂度的 worst 形态（契约 §4 注）。
TEST(BstTest, DegenerateRightSpine) {
  ds::Bst<int> t;
  for (int k = 1; k <= 5; ++k) {
    t.insert(k);  // 递增序列：右单枝退化
  }
  EXPECT_EQ(t.size(), 5u);
  EXPECT_EQ(inorder(t), (std::vector<int>{1, 2, 3, 4, 5}));
  EXPECT_EQ(preorder(t), (std::vector<int>{1, 2, 3, 4, 5}));  // 右单枝：先序 == 中序
  EXPECT_EQ(t.min(), 1);  // 根即最小（沿左链下降 0 步）
  EXPECT_EQ(t.max(), 5);  // 最右下（沿右链下降 4 步：退化 O(n) 形态）
  t.erase(3);             // 单枝上的中间结点：单孩子（右孩子）顶替
  EXPECT_EQ(inorder(t), (std::vector<int>{1, 2, 4, 5}));
}

// erase 删根的三情形全覆盖：根为叶 / 根单孩 / 根双孩。
TEST(BstTest, EraseRootThreeCases) {
  ds::Bst<int> leaf;
  leaf.insert(5);
  leaf.erase(5);  // 根为叶：树变空
  EXPECT_TRUE(leaf.empty());

  ds::Bst<int> single;
  single.insert(5);
  single.insert(3);  // 根只有左孩子
  single.erase(5);
  EXPECT_EQ(inorder(single), (std::vector<int>{3}));
  EXPECT_EQ(preorder(single), (std::vector<int>{3}));  // 孩子（3）顶替为根

  ds::Bst<int> two;
  two.insert(5);
  two.insert(3);
  two.insert(8);
  two.insert(1);
  two.erase(5);  // 根双孩子：前驱 3 填根位
  EXPECT_EQ(inorder(two), (std::vector<int>{1, 3, 8}));
  EXPECT_EQ(preorder(two), (std::vector<int>{3, 1, 8}));
}

// 情形 3 的前驱自身带左孩子的形态：前驱摘除走「单孩子顶替」归约路径
//（前驱必无右孩子——左子树最右；其左孩子顶替前驱位）。
TEST(BstTest, ErasePredecessorWithLeftChild) {
  ds::Bst<int> t;
  // 建树（insert 序列逐步推演）：5 → 左 3 → 右 8 → 3 左 1 → 3 右 4 → 4 左 2
  // 树形：5(3(1,4(2)),8)。
  t.insert(5);
  t.insert(3);
  t.insert(8);
  t.insert(1);
  t.insert(4);
  t.insert(2);
  ASSERT_EQ(inorder(t), (std::vector<int>{1, 2, 3, 4, 5, 8}));
  // erase(5) 双孩子：直接前驱 = 左子树最右结点 4（4 有左孩子 2）。
  // 4 的键填入根位，4 的摘除走单孩子（2）顶替；结果树形：4(3(1,2),8)。
  t.erase(5);
  EXPECT_EQ(inorder(t), (std::vector<int>{1, 2, 3, 4, 8}));
  EXPECT_EQ(preorder(t), (std::vector<int>{4, 3, 1, 2, 8}));
}

// 后序快照对账（矩阵 bst.json 未用 postorder，FORMAT.md §3 保留词口径完备性）。
TEST(BstTest, PostorderSnapshot) {
  ds::Bst<int> t;
  t.insert(5);
  t.insert(3);
  t.insert(8);
  t.insert(1);
  t.insert(4);
  // 树形：5(3(1,4),8) → 后序（左右根）：1, 4, 3, 8, 5
  EXPECT_EQ(postorder(t), (std::vector<int>{1, 4, 3, 8, 5}));
}

// 契约 §3 C++ 值语义补充：递归深拷贝后两树独立。
TEST(BstTest, ValueSemanticsDeepCopy) {
  ds::Bst<int> a;
  a.insert(5);
  a.insert(3);
  a.insert(8);
  ds::Bst<int> b = a;  // 拷贝构造：递归深拷贝
  b.erase(5);          // 副本变更不影响原树
  EXPECT_EQ(inorder(a), (std::vector<int>{3, 5, 8}));
  EXPECT_EQ(inorder(b), (std::vector<int>{3, 8}));
  ds::Bst<int> c;
  c = a;  // 拷贝赋值：同为深拷贝
  c.insert(9);
  EXPECT_EQ(a.size(), 3u);
  EXPECT_EQ(c.size(), 4u);
}
