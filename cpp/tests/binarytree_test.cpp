// ds::BinaryTree<T> 单元测试 — 覆盖 spec/tests/binarytree.json 全部 13 个 case
// 的等价场景。
//
// 矩阵 op → 测试映射说明：
//   - assert_size / empty / contains 直接用 gtest 断言；
//   - assert_items（规范顺序 = 层序，契约 §5）与 assert_preorder /
//     assert_inorder / assert_postorder（FORMAT.md §3 保留断言词）：遍历观测
//     不走实现公开 API（00-naming §1.6），经白盒探针 ds::TreeProbe 取快照
//     （tree_probe.hpp：数组载体按完全二叉树位序递归），仅测试辅助；
//   - "error": "NOT_FOUND" → 断言抛 std::out_of_range 且消息含
//     "dslib.NOT_FOUND"（errors.json cpp 映射），并断言异常抛出后状态未变
//     （fail before mutate）。
//
// 完全二叉树口径（契约 §2 不变量 4 + §5 示例）：依次 insert(1..4) 得层序
// [1,2,3,4]、先序 [1,2,4,3]、中序 [4,2,1,3]、后序 [4,2,3,1]——位序 0 起的
// 完全树，0/1/2 层 + 3 号位（0-based）为 1 的左孩子（2*1+1）。

#include "tree_probe.hpp"

#include "ds/binarytree.hpp"

#include <gtest/gtest.h>

#include <stdexcept>  // std::out_of_range
#include <string>
#include <vector>

namespace {

// 探针快捷别名（快照三件套：层序 + 三种深度优先遍历）。
using Order = ds::TreeProbe::Order;

template <typename T>
std::vector<T> levelorder(const ds::BinaryTree<T>& t) {
  return ds::TreeProbe::items(t);
}
template <typename T>
std::vector<T> preorder(const ds::BinaryTree<T>& t) {
  return ds::TreeProbe::dfs_array(ds::TreeProbe::items(t), 0, Order::preorder);
}
template <typename T>
std::vector<T> inorder(const ds::BinaryTree<T>& t) {
  return ds::TreeProbe::dfs_array(ds::TreeProbe::items(t), 0, Order::inorder);
}
template <typename T>
std::vector<T> postorder(const ds::BinaryTree<T>& t) {
  return ds::TreeProbe::dfs_array(ds::TreeProbe::items(t), 0, Order::postorder);
}

bool message_has(const std::exception& ex, const char* code) {
  return std::string(ex.what()).find(code) != std::string::npos;
}

}  // namespace

// ---- 矩阵 case 0：空树构造 ----
TEST(BinaryTreeTest, MatrixCase0EmptyTree) {
  ds::BinaryTree<int> t;
  EXPECT_EQ(t.size(), 0u);               // ["assert_size", 0]
  EXPECT_EQ(levelorder(t), (std::vector<int>{}));  // ["assert_items", []]
  EXPECT_TRUE(t.empty());                // ["empty"] -> true
}

// ---- 矩阵 case 1：单结点树，四种快照一致 ----
TEST(BinaryTreeTest, MatrixCase1SingleNode) {
  ds::BinaryTree<int> t;
  t.insert(1);                              // ["insert", 1] -> null
  EXPECT_EQ(t.size(), 1u);                  // ["assert_size", 1]
  EXPECT_EQ(levelorder(t), (std::vector<int>{1}));  // ["assert_items", [1]]
  EXPECT_EQ(preorder(t), (std::vector<int>{1}));   // ["assert_preorder", [1]]
  EXPECT_EQ(inorder(t), (std::vector<int>{1}));     // ["assert_inorder", [1]]
  EXPECT_EQ(postorder(t), (std::vector<int>{1}));  // ["assert_postorder", [1]]
  EXPECT_FALSE(t.empty());                  // ["empty"] -> false
}

// ---- 矩阵 case 2：五结点跨层树（层序 1..5），四断言对账 ----
TEST(BinaryTreeTest, MatrixCase2FiveNodesFourSnapshots) {
  ds::BinaryTree<int> t;
  t.insert(1);
  t.insert(2);
  t.insert(3);
  t.insert(4);
  t.insert(5);
  EXPECT_EQ(t.size(), 5u);                          // ["assert_size", 5]
  EXPECT_EQ(levelorder(t), (std::vector<int>{1, 2, 3, 4, 5}));  // 层序
  EXPECT_EQ(preorder(t), (std::vector<int>{1, 2, 4, 5, 3}));   // 先序
  EXPECT_EQ(inorder(t), (std::vector<int>{4, 2, 5, 1, 3}));    // 中序
  EXPECT_EQ(postorder(t), (std::vector<int>{4, 5, 2, 3, 1}));  // 后序
  EXPECT_FALSE(t.empty());
}

// ---- 矩阵 case 3：三结点树（根 + 两孩子）四快照 ----
TEST(BinaryTreeTest, MatrixCase3ThreeNodes) {
  ds::BinaryTree<int> t;
  t.insert(1);
  t.insert(2);
  t.insert(3);
  EXPECT_EQ(levelorder(t), (std::vector<int>{1, 2, 3}));
  EXPECT_EQ(preorder(t), (std::vector<int>{1, 2, 3}));
  EXPECT_EQ(inorder(t), (std::vector<int>{2, 1, 3}));
  EXPECT_EQ(postorder(t), (std::vector<int>{2, 3, 1}));
}

// ---- 矩阵 case 4：四结点树四快照（契约 §5 示例的矩阵对账 case）----
TEST(BinaryTreeTest, MatrixCase4FourNodes) {
  ds::BinaryTree<int> t;
  t.insert(1);
  t.insert(2);
  t.insert(3);
  t.insert(4);
  EXPECT_EQ(t.size(), 4u);
  EXPECT_EQ(levelorder(t), (std::vector<int>{1, 2, 3, 4}));
  EXPECT_EQ(preorder(t), (std::vector<int>{1, 2, 4, 3}));
  EXPECT_EQ(inorder(t), (std::vector<int>{4, 2, 1, 3}));
  EXPECT_EQ(postorder(t), (std::vector<int>{4, 2, 3, 1}));
}

// ---- 矩阵 case 5：erase 删中间结点（层序末结点 4 补位）----
TEST(BinaryTreeTest, MatrixCase5EraseMiddleNode) {
  ds::BinaryTree<int> t;
  t.insert(1);
  t.insert(2);
  t.insert(3);
  t.insert(4);
  t.erase(3);  // 删位序 2 的结点：末结点 4（必为叶）补位
  EXPECT_EQ(t.size(), 3u);
  EXPECT_EQ(levelorder(t), (std::vector<int>{1, 2, 4}));
  EXPECT_EQ(preorder(t), (std::vector<int>{1, 2, 4}));
  EXPECT_EQ(inorder(t), (std::vector<int>{2, 1, 4}));
  EXPECT_EQ(postorder(t), (std::vector<int>{2, 4, 1}));
}

// ---- 矩阵 case 6：erase 删层序最末结点（直接摘下，无补位动作）----
TEST(BinaryTreeTest, MatrixCase6EraseLastNode) {
  ds::BinaryTree<int> t;
  t.insert(1);
  t.insert(2);
  t.insert(3);
  t.erase(3);  // 恰为层序最末结点：直接摘下
  EXPECT_EQ(t.size(), 2u);
  EXPECT_EQ(levelorder(t), (std::vector<int>{1, 2}));
  EXPECT_EQ(preorder(t), (std::vector<int>{1, 2}));
  EXPECT_EQ(inorder(t), (std::vector<int>{2, 1}));
  EXPECT_EQ(postorder(t), (std::vector<int>{2, 1}));
}

// ---- 矩阵 case 7：erase 删根（末结点 4 补根位，契约 §5 示例第二段）----
TEST(BinaryTreeTest, MatrixCase7EraseRoot) {
  ds::BinaryTree<int> t;
  t.insert(1);
  t.insert(2);
  t.insert(3);
  t.insert(4);
  t.erase(1);  // 删根：末结点 4 填补根位
  EXPECT_EQ(t.size(), 3u);
  EXPECT_EQ(levelorder(t), (std::vector<int>{4, 2, 3}));
  EXPECT_EQ(preorder(t), (std::vector<int>{4, 2, 3}));
  EXPECT_EQ(inorder(t), (std::vector<int>{2, 4, 3}));
  EXPECT_EQ(postorder(t), (std::vector<int>{2, 3, 4}));
}

// ---- 矩阵 case 8：contains 真假两分支（含同值结点）----
TEST(BinaryTreeTest, MatrixCase8Contains) {
  ds::BinaryTree<int> t;
  t.insert(1);
  t.insert(2);
  t.insert(2);  // 同值结点允许并存（无唯一性不变量，契约 §2 不变量 6）
  EXPECT_TRUE(t.contains(2));
  EXPECT_FALSE(t.contains(3));
  EXPECT_TRUE(t.contains(1));
}

// ---- 矩阵 case 9：空树 contains 恒假 ----
TEST(BinaryTreeTest, MatrixCase9ContainsOnEmpty) {
  ds::BinaryTree<int> t;
  EXPECT_FALSE(t.contains(7));
  EXPECT_TRUE(t.empty());
}

// ---- 矩阵 case 10：clear 后可继续 insert（回到空树补位）----
TEST(BinaryTreeTest, MatrixCase10ClearThenInsert) {
  ds::BinaryTree<int> t;
  t.insert(5);
  t.insert(6);
  t.clear();
  EXPECT_EQ(t.size(), 0u);
  EXPECT_EQ(levelorder(t), (std::vector<int>{}));
  EXPECT_TRUE(t.empty());
  t.insert(7);
  EXPECT_EQ(t.size(), 1u);
  EXPECT_EQ(levelorder(t), (std::vector<int>{7}));
}

// ---- 矩阵 case 11：空树 erase → error NOT_FOUND ----
TEST(BinaryTreeTest, MatrixCase11EraseOnEmptyThrows) {
  ds::BinaryTree<int> t;
  try {
    t.erase(1);
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.NOT_FOUND"));
  }
  EXPECT_EQ(t.size(), 0u);  // fail before mutate：状态未变
}

// ---- 矩阵 case 12：非空树 erase 不存在值 → error NOT_FOUND ----
TEST(BinaryTreeTest, MatrixCase12EraseMissingThrows) {
  ds::BinaryTree<int> t;
  t.insert(1);
  t.insert(2);
  try {
    t.erase(9);
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.NOT_FOUND"));
  }
  EXPECT_EQ(t.size(), 2u);  // fail before mutate：状态未变
  EXPECT_EQ(levelorder(t), (std::vector<int>{1, 2}));
}

// ---- 契约 §3 C++ 值语义补充（矩阵外教学项）：深拷贝后两树独立 ----
TEST(BinaryTreeTest, ValueSemanticsDeepCopy) {
  ds::BinaryTree<int> a;
  a.insert(1);
  a.insert(2);
  a.insert(3);
  ds::BinaryTree<int> b = a;  // 拷贝构造：递归（逐元素）深拷贝
  b.erase(1);                  // 副本变更不影响原树
  EXPECT_EQ(levelorder(a), (std::vector<int>{1, 2, 3}));
  EXPECT_EQ(levelorder(b), (std::vector<int>{3, 2}));
  ds::BinaryTree<int> c;
  c = a;  // 拷贝赋值：同为深拷贝
  c.insert(9);
  EXPECT_EQ(a.size(), 3u);
  EXPECT_EQ(c.size(), 4u);
}
