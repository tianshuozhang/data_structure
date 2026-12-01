// ds::Heap<T> 单元测试 — 覆盖 spec/tests/heap.json 全部 14 个 case 的等价场景。
//
// 矩阵 op → 测试映射说明：
//   - assert_size / empty / min / contains 直接用 gtest 断言；
//   - assert_items（规范顺序 = 层序 = 数组顺序，契约 §5）与 assert_preorder /
//     assert_inorder / assert_postorder（FORMAT.md §3 保留断言词）：遍历观测
//     不走实现公开 API（00-naming §1.6），经白盒探针 ds::TreeProbe 取快照
//     （tree_probe.hpp：数组载体按完全二叉树位序递归），仅测试辅助；
//   - "error": "NOT_FOUND" / "EMPTY" → std::out_of_range（errors.json cpp
//     映射），断言消息含 "dslib.<CODE>" 且异常抛出后状态未变
//     （fail before mutate）。

#include "tree_probe.hpp"

#include "ds/heap.hpp"

#include <gtest/gtest.h>

#include <stdexcept>  // std::out_of_range
#include <string>
#include <vector>

namespace {

// 探针快捷别名（快照三件套：层序 = 规范顺序 + 三种深度优先遍历）。
using Order = ds::TreeProbe::Order;

template <typename T> std::vector<T> levelorder(const ds::Heap<T>& h) {
  return ds::TreeProbe::items(h);
}
template <typename T> std::vector<T> preorder(const ds::Heap<T>& h) {
  return ds::TreeProbe::dfs_array(ds::TreeProbe::items(h), 0, Order::preorder);
}
template <typename T> std::vector<T> inorder(const ds::Heap<T>& h) {
  return ds::TreeProbe::dfs_array(ds::TreeProbe::items(h), 0, Order::inorder);
}
template <typename T> std::vector<T> postorder(const ds::Heap<T>& h) {
  return ds::TreeProbe::dfs_array(ds::TreeProbe::items(h), 0, Order::postorder);
}

bool message_has(const std::exception& ex, const char* code) {
  return std::string(ex.what()).find(code) != std::string::npos;
}

}  // namespace

// ---- 矩阵 case 0：空堆构造 ----
TEST(HeapTest, MatrixCase0EmptyHeap) {
  ds::Heap<int> h;
  EXPECT_EQ(h.size(), 0u);                      // ["assert_size", 0]
  EXPECT_EQ(levelorder(h), (std::vector<int>{}));  // ["assert_items", []]
  EXPECT_TRUE(h.empty());                       // ["empty"] -> true
}

// ---- 矩阵 case 1：insert 上滤逐步对账 + 三种深度快照联合对账 ----
TEST(HeapTest, MatrixCase1InsertSiftUpStepByStep) {
  ds::Heap<int> h;
  h.insert(5);
  h.insert(3);
  EXPECT_EQ(h.size(), 2u);
  EXPECT_EQ(levelorder(h), (std::vector<int>{3, 5}));  // 3 上滤至顶
  h.insert(8);
  EXPECT_EQ(levelorder(h), (std::vector<int>{3, 5, 8}));  // 8 挂右叶，无上滤
  h.insert(1);
  EXPECT_EQ(h.size(), 4u);
  EXPECT_EQ(levelorder(h), (std::vector<int>{1, 3, 8, 5}));  // 1 上滤至顶
  // 完全二叉树语义联合对账（堆是完整二叉树，三种遍历良定义）：
  // 树形 1(3(5),8)：先序 1,3,5,8；中序 5,3,1,8；后序 5,3,8,1。
  EXPECT_EQ(preorder(h), (std::vector<int>{1, 3, 5, 8}));
  EXPECT_EQ(inorder(h), (std::vector<int>{5, 3, 1, 8}));
  EXPECT_EQ(postorder(h), (std::vector<int>{5, 3, 8, 1}));
  EXPECT_FALSE(h.empty());
}

// ---- 矩阵 case 2：乱序插入 6 元，层序 + 先序快照 ----
TEST(HeapTest, MatrixCase2SixElements) {
  ds::Heap<int> h;
  h.insert(2);
  h.insert(4);
  h.insert(6);
  h.insert(8);
  h.insert(1);
  h.insert(3);
  EXPECT_EQ(h.size(), 6u);
  EXPECT_EQ(levelorder(h), (std::vector<int>{1, 2, 3, 8, 4, 6}));
  // 树形 1(2(8,4),3(6))：先序 1,2,8,4,3,6。
  EXPECT_EQ(preorder(h), (std::vector<int>{1, 2, 8, 4, 3, 6}));
}

// ---- 矩阵 case 3：重复值 insert 不抛错（多重集语义）+ min ----
TEST(HeapTest, MatrixCase3DuplicateValues) {
  ds::Heap<int> h;
  h.insert(4);
  h.insert(4);  // 重复值：不查重、不抛 KEY_EXISTS（与 BST 对照）
  h.insert(4);
  EXPECT_EQ(h.size(), 3u);
  EXPECT_EQ(levelorder(h), (std::vector<int>{4, 4, 4}));  // 堆序 <= 全成立
  EXPECT_EQ(h.min(), 4);
}

// ---- 矩阵 case 4：erase 删堆顶（extract-min 教学场景：删顶、末位补位、下滤）----
TEST(HeapTest, MatrixCase4EraseMin) {
  ds::Heap<int> h;
  h.insert(5);
  h.insert(3);
  h.insert(8);
  h.insert(1);
  h.erase(1);  // 堆顶值 1：删堆顶（末位 5 补位后下滤）
  EXPECT_EQ(h.size(), 3u);
  EXPECT_EQ(levelorder(h), (std::vector<int>{3, 5, 8}));  // 5 下滤与 3 交换
}

// ---- 矩阵 case 5：erase 删非堆顶（3：末位 5 补位，无调整）----
TEST(HeapTest, MatrixCase5EraseNonTop) {
  ds::Heap<int> h;
  h.insert(5);
  h.insert(3);
  h.insert(8);
  h.insert(1);
  h.erase(3);  // 位序 1（3）：末位 5 补位——5 >= 新双亲 1，无需调整
  EXPECT_EQ(h.size(), 3u);
  EXPECT_EQ(levelorder(h), (std::vector<int>{1, 5, 8}));
}

// ---- 矩阵 case 6：erase 删叶（8：末位 5 补位，无调整）----
TEST(HeapTest, MatrixCase6EraseLeaf) {
  ds::Heap<int> h;
  h.insert(5);
  h.insert(3);
  h.insert(8);
  h.insert(1);
  h.erase(8);  // 位序 2（右叶 8）：末位 5 补位（8 > 5，子树堆序保持）
  EXPECT_EQ(h.size(), 3u);
  EXPECT_EQ(levelorder(h), (std::vector<int>{1, 3, 5}));
}

// ---- 矩阵 case 7：erase 删堆顶（3 元小堆：末位 9 补位后下滤）----
TEST(HeapTest, MatrixCase7EraseTopSmallHeap) {
  ds::Heap<int> h;
  h.insert(9);
  h.insert(6);
  h.insert(3);
  // 树形：3(9,6)。
  h.erase(3);  // 删堆顶：末位 6 补根位（6 >= 无双亲；6 <= 9？否——6 与 9 交换）
  EXPECT_EQ(h.size(), 2u);
  EXPECT_EQ(levelorder(h), (std::vector<int>{6, 9}));  // 下滤后 6 为顶、9 为左孩
}

// ---- 矩阵 case 8：min 只读观测（不改状态）----
TEST(HeapTest, MatrixCase8MinIsReadOnly) {
  ds::Heap<int> h;
  h.insert(9);
  h.insert(6);
  h.insert(3);
  EXPECT_EQ(h.min(), 3);  // ["min"] -> 3
  EXPECT_EQ(h.size(), 3u);            // 只读：size 未变
  EXPECT_EQ(levelorder(h), (std::vector<int>{3, 9, 6}));  // 层序未变
}

// ---- 矩阵 case 9：contains 真假两分支 ----
TEST(HeapTest, MatrixCase9Contains) {
  ds::Heap<int> h;
  h.insert(4);
  h.insert(4);  // 重复值：contains 谓词不区分个数
  h.insert(6);
  EXPECT_TRUE(h.contains(4));
  EXPECT_TRUE(h.contains(6));
  EXPECT_FALSE(h.contains(9));
}

// ---- 矩阵 case 10：空堆 contains 恒假 ----
TEST(HeapTest, MatrixCase10ContainsOnEmpty) {
  ds::Heap<int> h;
  EXPECT_FALSE(h.contains(7));
  EXPECT_TRUE(h.empty());
}

// ---- 矩阵 case 11：clear 后可继续 insert ----
TEST(HeapTest, MatrixCase11ClearThenInsert) {
  ds::Heap<int> h;
  h.insert(5);
  h.insert(3);
  h.clear();
  EXPECT_EQ(h.size(), 0u);
  EXPECT_EQ(levelorder(h), (std::vector<int>{}));
  EXPECT_TRUE(h.empty());
  h.insert(7);
  EXPECT_EQ(h.size(), 1u);
  EXPECT_EQ(levelorder(h), (std::vector<int>{7}));
}

// ---- 矩阵 case 12：空堆 erase → error NOT_FOUND ----
TEST(HeapTest, MatrixCase12EraseOnEmptyThrows) {
  ds::Heap<int> h;
  try {
    h.erase(1);
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.NOT_FOUND"));
  }
  EXPECT_EQ(h.size(), 0u);
}

// ---- 矩阵 case 13：非空堆 erase 不存在值 → error NOT_FOUND ----
TEST(HeapTest, MatrixCase13EraseMissingThrows) {
  ds::Heap<int> h;
  h.insert(5);
  h.insert(3);
  try {
    h.erase(9);
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.NOT_FOUND"));
  }
  EXPECT_EQ(h.size(), 2u);  // fail before mutate：载体未动
  EXPECT_EQ(levelorder(h), (std::vector<int>{3, 5}));
}

// ---- 矩阵 case 14：空堆 min → error EMPTY ----
TEST(HeapTest, MatrixCase14MinOnEmptyThrows) {
  ds::Heap<int> h;
  try {
    (void)h.min();
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.EMPTY"));
  }
}

// ---- 契约补充场景（矩阵外教学项）----

// erase 补位元素的上滤退化情形（王道 8.4.2 删除调整——补位元素比新双亲小
// 时必须上滤，正确实现必须覆盖；契约 §4 #2「必要时上滤」）。
// 触发条件：末位元素只保证 >= 自身原祖先链，不保证 >= 被删位的双亲——
// 被删位双亲在末位的旁系分支上时可能值更大（堆序不约束旁系）。
TEST(HeapTest, EraseSiftUpDegenerateCase) {
  ds::Heap<int> h;
  // insert 序列的层序推演（逐步验证，各步均无上滤交换）：
  //   [1] → [1,9] → [1,9,2] → [1,9,2,10] → [1,9,2,10,11] → [1,9,2,10,11,4]
  //   → [1,9,2,10,11,4,3]
  // 树形：1(9(10,11),2(4,3))——逐对验证堆序：1<=9,2; 9<=10,11; 2<=4,3。
  h.insert(1);
  h.insert(9);
  h.insert(2);
  h.insert(10);
  h.insert(11);
  h.insert(4);
  h.insert(3);
  ASSERT_EQ(levelorder(h), (std::vector<int>{1, 9, 2, 10, 11, 4, 3}));
  // erase(10)（位序 3，9 的左孩）：末位 3 补位序 3——新双亲 9 > 3，上滤触发：
  //   3 与 9 交换（3 上至位序 1，9 下至位序 3），再与根 1 比较：1 <= 3 止。
  //   下滤一趟先空转（位序 3 无孩子），上滤真正动作。
  h.erase(10);
  EXPECT_EQ(levelorder(h), (std::vector<int>{1, 3, 2, 9, 11, 4}));
}

// 值语义补充：深拷贝后两堆独立（契约 §3 C++ 条目：数组深拷贝）。
TEST(HeapTest, ValueSemanticsDeepCopy) {
  ds::Heap<int> a;
  // insert 推演：[5] → 3 上滤与 5 交换 [3,5] → 1 上滤与 3 交换 [1,5,3]。
  a.insert(5);
  a.insert(3);
  a.insert(1);
  ds::Heap<int> b = a;  // 拷贝构造：数组深拷贝
  b.erase(1);           // 副本变更不影响原堆
  EXPECT_EQ(levelorder(a), (std::vector<int>{1, 5, 3}));
  EXPECT_EQ(levelorder(b), (std::vector<int>{3, 5}));
  ds::Heap<int> c;
  c = a;  // 拷贝赋值：同为深拷贝
  c.insert(2);
  EXPECT_EQ(a.size(), 3u);
  EXPECT_EQ(c.size(), 4u);
}

// 中序快照对账（矩阵 heap.json case 1 已覆盖三快照，此处补充删除后的
// 完全二叉树语义验证：下滤调整后三快照仍按完全树解读）。
TEST(HeapTest, PostorderAfterErase) {
  ds::Heap<int> h;
  h.insert(5);
  h.insert(3);
  h.insert(8);
  h.insert(1);
  // 层序 [1,3,8,5]：树形 1(3(5),8)。后序（左右根）：5, 3, 8, 1。
  ASSERT_EQ(postorder(h), (std::vector<int>{5, 3, 8, 1}));
  h.erase(1);
  // 层序 [3,5,8]：树形 3(5,8)。后序：5, 8, 3。
  EXPECT_EQ(postorder(h), (std::vector<int>{5, 8, 3}));
}
