// ds::DoublyLinkList<T> 单元测试 — 覆盖 spec/tests/doublylinklist.json 全部 13 个 case 的等价场景。
//
// 矩阵 op → 测试映射说明：
//   - assert_size / size / empty / contains 直接用 gtest 断言；
//   - assert_items（规范顺序 = 头→尾，契约 §5）：C++ 实现不公开迭代器
//     （矩阵保留词 assert_items 由 runner 实现，不进入实现公开 API，00-naming §1.6），
//     这里用「get_at 逐下标取值」取规范顺序快照（合法公开 API 组合），
//     仅测试内部使用，不构成实现的公开接口；
//   - "error": "BOUNDS" / "INVALID" → 断言抛 std::out_of_range /
//     std::invalid_argument（errors.json 的 cpp 映射）且消息含对应错误码字符串，
//     并断言异常抛出后状态未变（fail before mutate）。
//
// 除矩阵 case 外，另测：双向对称性不变量（契约 §2 不变量 2：
// node->next->prev == node，通过正序/逆序快照互逆观测）、值语义深拷贝、SPEC_ID 对账。

#include "ds/doublylinklist.hpp"

#include <gtest/gtest.h>

#include <stdexcept>  // std::out_of_range / std::invalid_argument
#include <string>
#include <vector>

namespace {

// 取规范顺序快照（头→尾）：get_at 逐下标取值（仅公开 API 组合，不改状态）。
// 对应矩阵 assert_items；不进入实现公开 API。
template <typename T> std::vector<T> snapshot(const ds::DoublyLinkList<T>& l) {
  std::vector<T> items;
  items.reserve(l.size());
  for (std::size_t i = 0; i < l.size(); ++i) {
    items.push_back(l.get_at(i));
  }
  return items;
}

bool message_has(const std::exception& ex, const char* code) {
  return std::string(ex.what()).find(code) != std::string::npos;
}

}  // namespace

// ---- 矩阵 case 1：insert_at(0) 头插 + get_at/remove_at 逐步教学 ----
TEST(DoublyLinkListTest, MatrixCase1StepByStep) {
  ds::DoublyLinkList<int> l;
  EXPECT_TRUE(l.empty());  // ["empty"] -> true

  l.append(1);                   // ["append", 1] -> null
  l.append(2);                   // ["append", 2] -> null
  l.insert_at(0, 0);             // ["insert_at", 0, 0] -> null（头插）
  EXPECT_EQ(l.size(), 3u);       // ["assert_size", 3]
  EXPECT_EQ(snapshot(l), (std::vector<int>{0, 1, 2}));  // ["assert_items", [0,1,2]]
  EXPECT_EQ(l.get_at(0), 0);     // ["get_at", 0] -> 0
  EXPECT_EQ(l.get_at(2), 2);     // ["get_at", 2] -> 2
  EXPECT_EQ(l.remove_at(2), 2);   // ["remove_at", 2] -> 2（尾端，实际 O(1) 路径）
  EXPECT_EQ(l.size(), 2u);       // ["assert_size", 2]
  EXPECT_EQ(snapshot(l), (std::vector<int>{0, 1}));  // ["assert_items", [0,1]]
}

// ---- 矩阵 case 2：中插 + set_at + contains ----
TEST(DoublyLinkListTest, MatrixCase2MiddleInsertSetContains) {
  ds::DoublyLinkList<int> l;
  l.append(10);                                        // ["append", 10]
  l.append(20);                                        // ["append", 20]
  l.append(30);                                        // ["append", 30]
  l.insert_at(1, 15);                                  // ["insert_at", 1, 15]
  EXPECT_EQ(snapshot(l), (std::vector<int>{10, 15, 20, 30}));  // ["assert_items"]
  l.set_at(2, 25);                                     // ["set_at", 2, 25]
  EXPECT_EQ(l.get_at(2), 25);                         // ["get_at", 2] -> 25
  EXPECT_EQ(l.remove_at(1), 15);                      // ["remove_at", 1] -> 15
  EXPECT_EQ(snapshot(l), (std::vector<int>{10, 25, 30}));  // ["assert_items"]
  EXPECT_EQ(l.size(), 3u);                             // ["size"] -> 3
  EXPECT_TRUE(l.contains(25));                        // ["contains", 25] -> true
  EXPECT_FALSE(l.contains(99));                       // ["contains", 99] -> false
}

// ---- 矩阵 case 3：单元素建表与清空 ----
TEST(DoublyLinkListTest, MatrixCase3SingleElement) {
  ds::DoublyLinkList<int> l;
  l.insert_at(0, 5);        // ["insert_at", 0, 5]（空表头插，哨兵保证无特判）
  EXPECT_EQ(l.size(), 1u);  // ["assert_size", 1]
  EXPECT_EQ(l.remove_at(0), 5);  // ["remove_at", 0] -> 5
  EXPECT_TRUE(l.empty());       // ["empty"] -> true
}

// ---- 矩阵 case 4：字符串元素 ----
TEST(DoublyLinkListTest, MatrixCase4StringElements) {
  ds::DoublyLinkList<std::string> l;
  l.append("a");                                              // ["append", "a"]
  l.append("b");                                              // ["append", "b"]
  EXPECT_EQ(snapshot(l), (std::vector<std::string>{"a", "b"}));  // ["assert_items"]
  EXPECT_EQ(l.get_at(1), "b");                                // ["get_at", 1] -> "b"
  EXPECT_EQ(l.remove_at(1), "b");                             // ["remove_at", 1] -> "b"
  EXPECT_EQ(l.size(), 1u);                                    // ["size"] -> 1
}

// ---- 矩阵 case 5：clear 后 size==0 且 empty ----
TEST(DoublyLinkListTest, MatrixCase5Clear) {
  ds::DoublyLinkList<int> l;
  l.append(3);        // ["append", 3]
  l.append(4);        // ["append", 4]
  l.clear();          // ["clear"]
  EXPECT_EQ(l.size(), 0u);  // ["size"] -> 0
  EXPECT_TRUE(l.empty());   // ["empty"] -> true
}

// ---- 矩阵 case 6：删空后 contains 为假 ----
TEST(DoublyLinkListTest, MatrixCase6ContainsAfterRemove) {
  ds::DoublyLinkList<int> l;
  l.append(7);                  // ["append", 7]
  EXPECT_EQ(l.remove_at(0), 7);  // ["remove_at", 0] -> 7
  EXPECT_EQ(l.size(), 0u);       // ["assert_size", 0]
  EXPECT_FALSE(l.contains(7));   // ["contains", 7] -> false
}

// ---- 矩阵 case 7：空表 get_at(0) → error BOUNDS ----
TEST(DoublyLinkListTest, MatrixCase7GetAtEmptyThrowsBounds) {
  ds::DoublyLinkList<int> l;
  try {
    (void)l.get_at(0);
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.BOUNDS")) << "message: " << ex.what();
  }
  EXPECT_EQ(l.size(), 0u);  // fail before mutate：抛错后状态不变
}

// ---- 矩阵 case 8：get_at(1) 越界（size==1）→ error BOUNDS ----
TEST(DoublyLinkListTest, MatrixCase8GetAtOutOfBoundsThrows) {
  ds::DoublyLinkList<int> l;
  l.append(1);  // ["append", 1]
  try {
    (void)l.get_at(1);
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.BOUNDS")) << "message: " << ex.what();
  }
  EXPECT_EQ(l.size(), 1u);  // fail before mutate：抛错后状态不变
  EXPECT_EQ(snapshot(l), (std::vector<int>{1}));
}

// ---- 矩阵 case 9：set_at(1, 2) 越界 → error BOUNDS ----
TEST(DoublyLinkListTest, MatrixCase9SetAtOutOfBoundsThrows) {
  ds::DoublyLinkList<int> l;
  l.append(1);  // ["append", 1]
  try {
    l.set_at(1, 2);
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.BOUNDS")) << "message: " << ex.what();
  }
  EXPECT_EQ(l.size(), 1u);                          // fail before mutate
  EXPECT_EQ(snapshot(l), (std::vector<int>{1}));    // 元素未被替换
}

// ---- 矩阵 case 10：remove_at(1) 越界 → error BOUNDS ----
TEST(DoublyLinkListTest, MatrixCase10RemoveAtOutOfBoundsThrows) {
  ds::DoublyLinkList<int> l;
  l.append(1);  // ["append", 1]
  try {
    (void)l.remove_at(1);
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.BOUNDS")) << "message: " << ex.what();
  }
  EXPECT_EQ(l.size(), 1u);  // fail before mutate：抛错后状态不变
}

// ---- 矩阵 case 11：insert_at(-1, 5) 负参 → error INVALID（契约 §4 #3 修正后口径）----
TEST(DoublyLinkListTest, MatrixCase11InsertNegativeThrowsInvalid) {
  ds::DoublyLinkList<int> l;
  try {
    l.insert_at(-1, 5);
    FAIL() << "expected std::invalid_argument";
  } catch (const std::invalid_argument& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.INVALID")) << "message: " << ex.what();
  }
  EXPECT_EQ(l.size(), 0u);  // fail before mutate：抛错后状态不变
}

// ---- 矩阵 case 12：insert_at(3, 5) 越过尾（size==1）→ error BOUNDS ----
TEST(DoublyLinkListTest, MatrixCase12InsertBeyondTailThrowsBounds) {
  ds::DoublyLinkList<int> l;
  l.append(1);  // ["append", 1]
  try {
    l.insert_at(3, 5);
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.BOUNDS")) << "message: " << ex.what();
  }
  EXPECT_EQ(l.size(), 1u);                        // fail before mutate
  EXPECT_EQ(snapshot(l), (std::vector<int>{1}));  // 元素序列未变
}

// ---- 矩阵 case 13：append → clear → get_at(0) → error BOUNDS ----
TEST(DoublyLinkListTest, MatrixCase13GetAtAfterClearThrowsBounds) {
  ds::DoublyLinkList<int> l;
  l.append(8);  // ["append", 8]
  l.clear();    // ["clear"]
  try {
    (void)l.get_at(0);
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.BOUNDS")) << "message: " << ex.what();
  }
  EXPECT_EQ(l.size(), 0u);  // fail before mutate：抛错后状态不变
}

// ---- 契约 §2 不变量 2：双向对称性 node->next->prev == node ----
// 实现头注释承诺的对称不变量，通过「正逆快照互逆」间接观测（不触内部）：
// 正序 get_at 序列反转后应与「逆序观察」一致——此处用逆序逐下标取值对照。
TEST(DoublyLinkListTest, InvariantBidirectionalSymmetry) {
  ds::DoublyLinkList<int> l;
  for (int e = 0; e < 5; ++e) {
    l.append(e);
  }
  // 正序快照：0 1 2 3 4；逆序观察：从尾端逐次 remove_at(size()-1)（契约 §5
  // 「逆序不承诺、用 remove_at(size()-1) 序列自行表达」的合法表达）。
  std::vector<int> reverse_by_tail;
  while (!l.empty()) {
    reverse_by_tail.push_back(l.remove_at(l.size() - 1));  // 尾端路径，实际 O(1)
  }
  EXPECT_EQ(reverse_by_tail, (std::vector<int>{4, 3, 2, 1, 0}));

  // 对称性的另一观测：头删与尾删交替后快照仍连续一致。
  ds::DoublyLinkList<int> m;
  for (int e = 0; e < 6; ++e) {
    m.append(e);
  }
  EXPECT_EQ(m.remove_at(0), 0);              // 头删（前半段定位）
  EXPECT_EQ(m.remove_at(m.size() - 1), 5);   // 尾删（回走定位）
  EXPECT_EQ(snapshot(m), (std::vector<int>{1, 2, 3, 4}));
}

// ---- 契约 §2 不变量 1：size 与元素个数一致（反复插入/删除混合）----
TEST(DoublyLinkListTest, InvariantSizeMatchesNodes) {
  ds::DoublyLinkList<int> l;
  for (int e = 0; e < 10; ++e) {
    l.insert_at(e % 3, e);  // 混合头插/中插/尾插（i <= size() 合法范围）
    EXPECT_EQ(l.size(), static_cast<std::size_t>(e) + 1u);
  }
  // 快照长度恒等于 size()，且删除后序列保持连续有序（元素 0..9 的排列）。
  std::vector<int> removed;
  while (!l.empty()) {
    removed.push_back(l.remove_at(l.size() / 2));  // 交替从中段/两端删
    EXPECT_EQ(snapshot(l).size(), l.size());      // 不变量 1：size 即元素个数
  }
  EXPECT_EQ(removed.size(), 10u);
}

// ---- 契约 §4 #5：append 严格 O(1)（持尾哨兵，行为可观测面：尾端即时生效）----
TEST(DoublyLinkListTest, AppendIsConstantTimeBehavioral) {
  ds::DoublyLinkList<int> l;
  for (int e = 0; e < 100; ++e) {
    l.append(e);  // 严格 O(1)：不经过 locate 头走
  }
  EXPECT_EQ(l.size(), 100u);
  EXPECT_EQ(l.get_at(99), 99);  // 尾端定位实际 O(1)（后半段回走分支）
  EXPECT_EQ(l.get_at(0), 0);
}

// ---- 契约 §3：值语义深拷贝（拷贝构造/赋值），副本互不影响 ----
TEST(DoublyLinkListTest, ValueSemanticsDeepCopy) {
  ds::DoublyLinkList<int> a;
  a.append(1);
  a.append(2);
  ds::DoublyLinkList<int> b = a;  // 拷贝构造：元素深拷贝
  b.append(3);
  EXPECT_EQ(a.size(), 2u);
  EXPECT_EQ(b.size(), 3u);
  EXPECT_EQ(a.get_at(1), 2);
  EXPECT_EQ(b.get_at(2), 3);

  ds::DoublyLinkList<int> c;
  c.append(9);
  c = a;  // 拷贝赋值（先清空自身再逐元素深拷贝）
  EXPECT_EQ(c.size(), 2u);
  c.remove_at(0);
  EXPECT_EQ(a.size(), 2u);  // 原表不受副本变更影响
  EXPECT_EQ(snapshot(a), (std::vector<int>{1, 2}));

  // 自赋值安全。
  ds::DoublyLinkList<int>& ref = a;
  a = ref;  // 自赋值路径：先检查 this == &other 直接返回，无操作
  EXPECT_EQ(snapshot(a), (std::vector<int>{1, 2}));
}

// ---- 契约 §3：新构造的表 size()==0 且 empty()（五语言初值一致）----
TEST(DoublyLinkListTest, InitialState) {
  ds::DoublyLinkList<int> l;
  EXPECT_EQ(l.size(), 0u);
  EXPECT_TRUE(l.empty());
}

// ---- 契约 §6：SPEC_ID 与矩阵 spec_version 对账（开发文档 §3.4）----
TEST(DoublyLinkListTest, SpecIdMatchesMatrix) {
  EXPECT_STREQ(ds::DoublyLinkList<int>::SPEC_ID, "dslib.doublylinklist@1");
}

// ---- 空表不变量：clear 后可继续正常使用（哨兵重新互指）----
TEST(DoublyLinkListTest, ReusableAfterClear) {
  ds::DoublyLinkList<int> l;
  l.append(1);
  l.append(2);
  l.clear();
  EXPECT_TRUE(l.empty());
  l.append(7);        // clear 后再插入：哨兵已重新互指，无需特判
  l.insert_at(0, 6);  // 头插
  EXPECT_EQ(snapshot(l), (std::vector<int>{6, 7}));
  EXPECT_EQ(l.remove_at(0), 6);
  EXPECT_EQ(l.remove_at(0), 7);
  EXPECT_TRUE(l.empty());
}
