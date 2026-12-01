// ds::Huffman<T> 单元测试 — 覆盖 spec/tests/huffman.json 全部 9 个 case 的等价场景。
//
// 矩阵 op → 测试映射说明：
//   - assert_size / empty / contains 直接用 gtest 断言（contains 只匹配叶权值，
//     内部和值结点不参与匹配，契约 §4 方法 2）；
//   - assert_items（规范顺序 = 层序 BFS，契约 §5）与 assert_preorder /
//     assert_inorder / assert_postorder（FORMAT.md §3 保留断言词）：遍历观测
//     不走实现公开 API（00-naming §1.6），经白盒探针 ds::TreeProbe 取快照
//     （tree_probe.hpp：huffman 层序 BFS + 链式结点沿 left/right 递归），仅测试辅助；
//   - 本结构无 error case（无抛错方法，契约 §4）。
//
// 契约 §4 补充约定：父权和不变量（每内部结点 = 两子树根权和）的白盒校验为
// 本结构单元测试实现层职责——parent_sum_ok 探针扫描全树（下方辅助）。

#include "tree_probe.hpp"

#include "ds/huffman.hpp"

#include <gtest/gtest.h>

#include <cstddef>
#include <string>
#include <vector>

namespace {

using Order = ds::TreeProbe::Order;

template <typename T> std::vector<T> levelorder(const ds::Huffman<T>& h) {
  return ds::TreeProbe::items(h);
}
template <typename T> std::vector<T> preorder(const ds::Huffman<T>& h) {
  return ds::TreeProbe::dfs_huffman(h, Order::preorder);
}
template <typename T> std::vector<T> inorder(const ds::Huffman<T>& h) {
  return ds::TreeProbe::dfs_huffman(h, Order::inorder);
}
template <typename T> std::vector<T> postorder(const ds::Huffman<T>& h) {
  return ds::TreeProbe::dfs_huffman(h, Order::postorder);
}

// 父权和不变量白盒校验（契约 §2 不变量 3 / §4 补充约定）：每内部结点 key =
// 左子树根权 + 右子树根权。经 TreeProbe 友元访问 root（forest_[0]）。
template <typename Node>
bool parent_sum_ok(const Node* n) {
  if (n == nullptr) {
    return true;
  }
  if (!parent_sum_ok(n->left.get())) return false;
  if (!parent_sum_ok(n->right.get())) return false;
  if (n->is_leaf) {
    return true;  // 叶：无子和约束
  }
  // 内部结点：key = 左根权 + 右根权
  auto left_key = n->left ? n->left->key : 0;
  auto right_key = n->right ? n->right->key : 0;
  return n->key == left_key + right_key;
}

template <typename T> bool sums_ok(const ds::Huffman<T>& h) {
  if (h.empty()) {
    return true;
  }
  // 经 TreeProbe 取 forest_[0] 的 root——huffman 的 Node 私有，用探针中转。
  // 探针的 dfs_huffman 已暴露遍历；此处需要裸 root 指针做和值校验。
  // 用 items 取层序后逐个校验不便（需树形），故用 root_of_huffman。
  return parent_sum_ok(ds::TreeProbe::root_of_huffman(h));
}

}  // namespace

// ---- 矩阵 case 0：空容器构造 ----
TEST(HuffmanTest, MatrixCase0Empty) {
  ds::Huffman<int> h;
  EXPECT_EQ(h.size(), 0u);
  EXPECT_EQ(levelorder(h), (std::vector<int>{}));
  EXPECT_TRUE(h.empty());
}

// ---- 矩阵 case 1：单叶不成树（k=1，size = 2·1−1 = 1）----
TEST(HuffmanTest, MatrixCase1SingleLeaf) {
  ds::Huffman<int> h;
  h.insert(5);
  EXPECT_EQ(h.size(), 1u);  // 2·1−1 = 1
  EXPECT_EQ(levelorder(h), (std::vector<int>{5}));
  EXPECT_EQ(preorder(h), (std::vector<int>{5}));
  EXPECT_EQ(inorder(h), (std::vector<int>{5}));
  EXPECT_FALSE(h.empty());
  EXPECT_TRUE(sums_ok(h));
}

// ---- 矩阵 case 2：两叶归一（insert 1,3 → 根 4，左 1 右 3）----
TEST(HuffmanTest, MatrixCase2TwoLeavesMerge) {
  ds::Huffman<int> h;
  h.insert(1);
  EXPECT_EQ(h.size(), 1u);
  EXPECT_EQ(preorder(h), (std::vector<int>{1}));
  h.insert(3);  // 归一：根权小者（1）为左
  EXPECT_EQ(h.size(), 3u);  // 2·2−1 = 3
  EXPECT_EQ(levelorder(h), (std::vector<int>{4, 1, 3}));
  EXPECT_EQ(preorder(h), (std::vector<int>{4, 1, 3}));
  EXPECT_EQ(inorder(h), (std::vector<int>{1, 4, 3}));
  EXPECT_EQ(postorder(h), (std::vector<int>{1, 3, 4}));
  EXPECT_TRUE(sums_ok(h));
}

// ---- 矩阵 case 3：三步 insert（1,2,3 → 在线归一树形）----
TEST(HuffmanTest, MatrixCase3ThreeInserts) {
  ds::Huffman<int> h;
  h.insert(1);
  h.insert(2);
  h.insert(3);
  EXPECT_EQ(h.size(), 5u);  // 2·3−1 = 5
  EXPECT_EQ(levelorder(h), (std::vector<int>{6, 3, 3, 1, 2}));
  EXPECT_EQ(preorder(h), (std::vector<int>{6, 3, 3, 1, 2}));
  EXPECT_EQ(inorder(h), (std::vector<int>{3, 6, 1, 3, 2}));
  EXPECT_EQ(postorder(h), (std::vector<int>{3, 1, 2, 3, 6}));
  EXPECT_TRUE(sums_ok(h));
}

// ---- 矩阵 case 4：四步 insert（5,3,8,2 → 根 18）----
TEST(HuffmanTest, MatrixCase4FourInserts) {
  ds::Huffman<int> h;
  h.insert(5);
  h.insert(3);
  h.insert(8);
  h.insert(2);
  EXPECT_EQ(h.size(), 7u);  // 2·4−1 = 7
  EXPECT_EQ(levelorder(h), (std::vector<int>{18, 2, 16, 8, 8, 3, 5}));
  EXPECT_EQ(preorder(h), (std::vector<int>{18, 2, 16, 8, 8, 3, 5}));
  EXPECT_EQ(inorder(h), (std::vector<int>{2, 18, 8, 16, 3, 8, 5}));
  EXPECT_TRUE(sums_ok(h));
}

// ---- 矩阵 case 5：clear 后重复权值（1,1 → 根 2，左 1 右 1）----
TEST(HuffmanTest, MatrixCase5ClearThenDuplicate) {
  ds::Huffman<int> h;
  h.clear();
  EXPECT_EQ(h.size(), 0u);
  EXPECT_EQ(levelorder(h), (std::vector<int>{}));
  EXPECT_TRUE(h.empty());
  h.insert(1);
  h.insert(1);  // 重复权值：不抛 KEY_EXISTS（与 bst 对照）
  EXPECT_EQ(h.size(), 3u);
  EXPECT_EQ(preorder(h), (std::vector<int>{2, 1, 1}));
  EXPECT_TRUE(sums_ok(h));
}

// ---- 矩阵 case 6：contains 真假（叶权值匹配，内部和值不匹配）----
TEST(HuffmanTest, MatrixCase6ContainsLeafOnly) {
  ds::Huffman<int> h;
  h.insert(7);
  EXPECT_TRUE(h.contains(7));   // 叶 7 匹配
  EXPECT_FALSE(h.contains(3));  // 无叶 3
  EXPECT_FALSE(h.empty());
}

// ---- 矩阵 case 7：空容器 contains 恒假 ----
TEST(HuffmanTest, MatrixCase7ContainsOnEmpty) {
  ds::Huffman<int> h;
  EXPECT_FALSE(h.contains(7));
  EXPECT_TRUE(h.empty());
}

// ---- 矩阵 case 8：contains 真假（两叶 + 内部和值不匹配）----
TEST(HuffmanTest, MatrixCase8ContainsInternalNotMatch) {
  ds::Huffman<int> h;
  h.insert(1);
  h.insert(2);
  EXPECT_TRUE(h.contains(1));   // 叶 1
  EXPECT_TRUE(h.contains(2));   // 叶 2
  EXPECT_FALSE(h.contains(3));  // 内部和值 3 不匹配（契约 §4 方法 2：只匹配叶）
}

// ---- 契约补充场景（矩阵外教学项）----

// 在线归一 vs 教材一次性构造的差异演示（契约 §1 诚实注记）：
// 教材例 {5,29,7,8,14,23,3,11} 一次构造 WPL 最优树以 100 为根；逐次 insert
// 的在线归一树因「和值再入森林」链化，树形与最优树不同（WPL 次优）。
// 注意：根权恒 = Σwᵢ = 100（父权和不变量，契约 §2 不变量 3——无论在线/批量，
// 根权守恒为全部叶权之和；契约 §1「以 2749 为根」的表述疑为 WPL 值而非根权，
// 本测试按不变量 3 断言根权 = 100）。
TEST(HuffmanTest, OnlineVsBatchWplDifference) {
  ds::Huffman<int> h;
  for (int w : {5, 29, 7, 8, 14, 23, 3, 11}) {
    h.insert(w);
  }
  EXPECT_EQ(h.size(), 15u);  // 2·8−1 = 15
  // 根权 = 全部叶权之和（父权和不变量守恒）：5+29+7+8+14+23+3+11 = 100
  EXPECT_EQ(levelorder(h)[0], 100);
  EXPECT_TRUE(sums_ok(h));
  // 树形与教材最优树不同（在线归一链化），WPL 次优——但根权守恒。
}

// 重复权值的并列打破规则（契约 §2 不变量 4：后入森林者为左）。
TEST(HuffmanTest, TieBreakDuplicateWeights) {
  ds::Huffman<int> h;
  h.insert(1);
  h.insert(1);
  // 两棵权 1 并列：先入者优先被取（第二棵），后入者为左。
  // 先入 seq=0，后入 seq=1。left=后入（seq=1），right=先入（seq=0）。
  // 树形：2(L=1, R=1)——值相同，树形不可由值区分，但结构和值正确。
  EXPECT_EQ(h.size(), 3u);
  EXPECT_EQ(preorder(h), (std::vector<int>{2, 1, 1}));
  EXPECT_TRUE(sums_ok(h));
}

// 值语义深拷贝。
TEST(HuffmanTest, ValueSemanticsDeepCopy) {
  ds::Huffman<int> a;
  a.insert(1);
  a.insert(3);
  ds::Huffman<int> b = a;
  b.insert(2);  // 副本继续 insert 不影响原
  EXPECT_EQ(a.size(), 3u);
  EXPECT_EQ(b.size(), 5u);
  EXPECT_EQ(preorder(a), (std::vector<int>{4, 1, 3}));
  // b = insert 1,3,2 → 根 6(L=2, R=4(内部 L=1,R=3))
  EXPECT_EQ(levelorder(b), (std::vector<int>{6, 2, 4, 1, 3}));
}

// 后序快照（FORMAT.md §3 保留词口径完备性）。
TEST(HuffmanTest, PostorderSnapshot) {
  ds::Huffman<int> h;
  h.insert(1);
  h.insert(3);
  // 树形：4(L=1, R=3) → 后序（左右根）：1, 3, 4
  EXPECT_EQ(postorder(h), (std::vector<int>{1, 3, 4}));
}
