// ds::LinkList<T> 单元测试 — 覆盖 spec/tests/linklist.json 全部 16 个 case 的等价场景。
//
// 矩阵 op → 测试映射说明：
//   - assert_size / empty / size / get_at / remove_at 的返回值直接用 gtest 断言；
//   - assert_items（规范顺序 = 下标正序，契约 §5）：C++ 实现不公开迭代器
//     （矩阵保留词 assert_items 由 runner 实现，不进入实现公开 API，00-naming §1.6），
//     这里用「逐下标 get_at 收集」取规范顺序快照，仅测试内部使用，
//     不构成实现的公开接口；
//   - "error": "BOUNDS" / "INVALID" → 断言抛对应异常类型（errors.json 的 cpp 映射：
//     BOUNDS → std::out_of_range，INVALID → std::invalid_argument）且消息含
//     "dslib.<CODE>"，并断言异常抛出后状态未变（fail before mutate）。

#include "ds/linklist.hpp"

#include <gtest/gtest.h>

#include <stdexcept>  // std::out_of_range / std::invalid_argument（errors.json 映射）
#include <string>
#include <vector>

namespace {

// 取链表的规范顺序快照（下标 0 → size-1，契约 §5）：逐下标 get_at 收集。
// 仅测试辅助，不进入实现公开 API（对应矩阵 assert_items）。
template <typename T> std::vector<T> snapshot(const ds::LinkList<T>& l) {
  std::vector<T> items;
  for (std::size_t i = 0; i < l.size(); ++i) {
    items.push_back(l.get_at(static_cast<int>(i)));
  }
  return items;
}

bool message_has(const std::exception& ex, const char* code) {
  return std::string(ex.what()).find(code) != std::string::npos;
}

}  // namespace

// ---- 矩阵 case 1：构造空表 + append/get_at 正序逐步教学（整数）----
TEST(LinkListTest, MatrixCase1StepByStep) {
  ds::LinkList<int> l;
  EXPECT_TRUE(l.empty());   // ["empty"] -> true
  l.append(1);              // ["append", 1] -> null
  EXPECT_EQ(l.size(), 1u);  // ["size"] -> 1
  l.append(2);              // ["append", 2] -> null
  EXPECT_EQ(l.size(), 2u);                          // ["assert_size", 2]
  EXPECT_EQ(snapshot(l), (std::vector<int>{1, 2}));  // ["assert_items", [1, 2]]
  EXPECT_EQ(l.get_at(0), 1);                        // ["get_at", 0] -> 1
  EXPECT_EQ(l.get_at(1), 2);                        // ["get_at", 1] -> 2
  EXPECT_FALSE(l.empty());                         // ["empty"] -> false
}

// ---- 矩阵 case 2：insert_at 头插/中间插/尾插逐步教学 ----
TEST(LinkListTest, MatrixCase2InsertAt) {
  ds::LinkList<int> l;
  l.append(10);
  l.append(20);
  l.append(30);
  EXPECT_EQ(snapshot(l), (std::vector<int>{10, 20, 30}));        // ["assert_items"]
  l.insert_at(0, 5);                                             // 头插
  EXPECT_EQ(snapshot(l), (std::vector<int>{5, 10, 20, 30}));      // ["assert_items"]
  l.insert_at(2, 15);                                            // 中间插
  EXPECT_EQ(snapshot(l), (std::vector<int>{5, 10, 15, 20, 30}));  // ["assert_items"]
  l.insert_at(5, 40);                                            // 尾插（i == size）
  EXPECT_EQ(l.size(), 6u);                                       // ["assert_size", 6]
  EXPECT_EQ(snapshot(l), (std::vector<int>{5, 10, 15, 20, 30, 40}));  // ["assert_items"]
}

// ---- 矩阵 case 3：remove_at 头/中删并返回被移除元素，删空 ----
TEST(LinkListTest, MatrixCase3RemoveAt) {
  ds::LinkList<int> l;
  l.append(1);
  l.append(2);
  l.append(3);
  EXPECT_EQ(l.remove_at(1), 2);                       // ["remove_at", 1] -> 2
  EXPECT_EQ(snapshot(l), (std::vector<int>{1, 3}));    // ["assert_items", [1, 3]]
  EXPECT_EQ(l.size(), 2u);                             // ["assert_size", 2]
  EXPECT_EQ(l.remove_at(0), 1);                        // ["remove_at", 0] -> 1
  EXPECT_EQ(snapshot(l), (std::vector<int>{3}));        // ["assert_items", [3]]
  EXPECT_EQ(l.remove_at(0), 3);                        // ["remove_at", 0] -> 3
  EXPECT_TRUE(l.empty());                              // ["empty"] -> true
  EXPECT_EQ(l.size(), 0u);                              // ["size"] -> 0
}

// ---- 矩阵 case 4：字符串元素 + set_at ----
TEST(LinkListTest, MatrixCase4StringElements) {
  ds::LinkList<std::string> l;
  l.append("a");
  l.append("b");
  l.set_at(1, "c");  // ["set_at", 1, "c"] -> null
  EXPECT_EQ(snapshot(l), (std::vector<std::string>{"a", "c"}));  // ["assert_items"]
  EXPECT_EQ(l.get_at(1), "c");  // ["get_at", 1] -> "c"
  EXPECT_EQ(l.size(), 2u);      // ["size"] -> 2
}

// ---- 矩阵 case 5：clear 后可继续使用（size==0、empty、再 append）----
TEST(LinkListTest, MatrixCase5Clear) {
  ds::LinkList<int> l;
  l.append(3);
  l.append(4);
  l.clear();
  EXPECT_EQ(l.size(), 0u);   // ["size"] -> 0
  EXPECT_TRUE(l.empty());   // ["empty"] -> true
  l.append(7);              // 清空后再用：尾指针缓存已回退哑头，追加正常
  EXPECT_EQ(snapshot(l), (std::vector<int>{7}));  // ["assert_items", [7]]
}

// ---- 矩阵 case 6：contains 真假分支 ----
TEST(LinkListTest, MatrixCase6Contains) {
  ds::LinkList<int> l;
  l.append(1);
  l.append(2);
  l.append(3);
  EXPECT_TRUE(l.contains(2));   // ["contains", 2] -> true
  EXPECT_FALSE(l.contains(9));  // ["contains", 9] -> false
  EXPECT_TRUE(l.contains(1));   // ["contains", 1] -> true
  EXPECT_TRUE(l.contains(3));   // ["contains", 3] -> true
}

// ---- 矩阵 case 7：空表 contains 恒 false，不抛错 ----
TEST(LinkListTest, MatrixCase7ContainsOnEmpty) {
  ds::LinkList<int> l;
  EXPECT_FALSE(l.contains(1));  // ["contains", 1] -> false（空表恒假）
}

// ---- 矩阵 case 8：空表 get_at(0) → error BOUNDS ----
TEST(LinkListTest, MatrixCase8GetAtOnEmptyThrowsBounds) {
  ds::LinkList<int> l;
  try {
    (void)l.get_at(0);
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.BOUNDS")) << "message: " << ex.what();
  }
  EXPECT_EQ(l.size(), 0u);  // fail before mutate：抛错后状态不变
}

// ---- 矩阵 case 9：get_at 越界（i == size）→ error BOUNDS ----
TEST(LinkListTest, MatrixCase9GetAtOutOfBoundsThrows) {
  ds::LinkList<int> l;
  l.append(1);
  try {
    (void)l.get_at(1);  // i == size 越界（合法域 [0, size-1]）
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.BOUNDS")) << "message: " << ex.what();
  }
  EXPECT_EQ(l.size(), 1u);  // fail before mutate：抛错后状态不变
}

// ---- 矩阵 case 10：set_at 越界 → error BOUNDS ----
TEST(LinkListTest, MatrixCase10SetAtOutOfBoundsThrows) {
  ds::LinkList<int> l;
  l.append(1);
  try {
    l.set_at(5, 2);  // i == 5 越界
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.BOUNDS")) << "message: " << ex.what();
  }
  EXPECT_EQ(l.size(), 1u);   // fail before mutate：抛错后状态不变
  EXPECT_EQ(l.get_at(0), 1);  // 元素序列不变
}

// ---- 矩阵 case 11：insert_at 越界（空表 i > size）→ error BOUNDS ----
TEST(LinkListTest, MatrixCase11InsertAtOutOfBoundsThrows) {
  ds::LinkList<int> l;
  try {
    l.insert_at(2, 1);  // 空表上 i == 2 > size == 0
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.BOUNDS")) << "message: " << ex.what();
  }
  EXPECT_EQ(l.size(), 0u);  // fail before mutate：抛错后状态不变
}

// ---- 矩阵 case 12：insert_at 越界（i > size）→ error BOUNDS ----
TEST(LinkListTest, MatrixCase12InsertAtOutOfBoundsThrows) {
  ds::LinkList<int> l;
  l.append(1);
  try {
    l.insert_at(2, 2);  // i == 2 > size == 1（i == size+1）
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.BOUNDS")) << "message: " << ex.what();
  }
  EXPECT_EQ(l.size(), 1u);   // fail before mutate：抛错后状态不变
  EXPECT_EQ(l.get_at(0), 1);
}

// ---- 矩阵 case 13：空表 remove_at(0) → error BOUNDS（空表删不是 EMPTY）----
TEST(LinkListTest, MatrixCase13RemoveAtOnEmptyThrowsBounds) {
  ds::LinkList<int> l;
  try {
    (void)l.remove_at(0);  // 空表上任何 i 必然越界 → BOUNDS（契约 §4 #4）
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.BOUNDS")) << "message: " << ex.what();
  }
  EXPECT_EQ(l.size(), 0u);  // fail before mutate：抛错后状态不变
}

// ---- 矩阵 case 14：remove_at 越界（i == size）→ error BOUNDS ----
TEST(LinkListTest, MatrixCase14RemoveAtOutOfBoundsThrows) {
  ds::LinkList<int> l;
  l.append(1);
  try {
    (void)l.remove_at(1);  // i == size 越界（合法域 [0, size-1]）
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.BOUNDS")) << "message: " << ex.what();
  }
  EXPECT_EQ(l.size(), 1u);   // fail before mutate：抛错后状态不变
  EXPECT_EQ(l.get_at(0), 1);
}

// ---- 矩阵 case 15：get_at 负下标 → error INVALID ----
TEST(LinkListTest, MatrixCase15GetAtNegativeThrowsInvalid) {
  ds::LinkList<int> l;
  l.append(1);
  l.append(2);
  try {
    (void)l.get_at(-1);
    FAIL() << "expected std::invalid_argument";
  } catch (const std::invalid_argument& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.INVALID")) << "message: " << ex.what();
  }
  EXPECT_EQ(l.size(), 2u);  // fail before mutate：抛错后状态不变
}

// ---- 矩阵 case 16：insert_at 负下标 → error INVALID ----
TEST(LinkListTest, MatrixCase16InsertAtNegativeThrowsInvalid) {
  ds::LinkList<int> l;
  l.append(1);
  try {
    l.insert_at(-1, 9);
    FAIL() << "expected std::invalid_argument";
  } catch (const std::invalid_argument& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.INVALID")) << "message: " << ex.what();
  }
  EXPECT_EQ(l.size(), 1u);   // fail before mutate：抛错后状态不变
  EXPECT_EQ(l.get_at(0), 1);
}

// ---- 补充 error 场景：set_at 负数（补全方法 × 错误码覆盖）----
TEST(LinkListTest, SetAtNegativeThrowsInvalid) {
  ds::LinkList<int> l;
  l.append(1);
  try {
    l.set_at(-1, 9);
    FAIL() << "expected std::invalid_argument";
  } catch (const std::invalid_argument& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.INVALID")) << "message: " << ex.what();
  }
  EXPECT_EQ(l.size(), 1u);   // fail before mutate：抛错后状态不变
  EXPECT_EQ(l.get_at(0), 1);
}

// ---- 契约 §2 不变量 1/2：size 与链上元素一致，下标定位正确（交叉头尾操作）----
TEST(LinkListTest, InvariantSizeMatchesItems) {
  ds::LinkList<int> l;
  for (int e = 0; e < 5; ++e) {
    l.insert_at(0, e);  // 头插：新元素恒为下标 0
    EXPECT_EQ(l.size(), static_cast<std::size_t>(e) + 1u);
  }
  EXPECT_EQ(snapshot(l), (std::vector<int>{4, 3, 2, 1, 0}));  // 头插倒序
  for (int k = 0; k < 5; ++k) {
    EXPECT_EQ(l.remove_at(0), 4 - k);  // 逐头删，返回值即旧下标 0 元素
    EXPECT_EQ(l.size(), static_cast<std::size_t>(4 - k));
  }
  EXPECT_TRUE(l.empty());
}

// ---- 契约 §2 不变量（尾指针缓存）：尾删后再 append 正确接尾 ----
TEST(LinkListTest, TailCacheConsistentAfterRemoveTailAndClear) {
  ds::LinkList<int> l;
  l.append(1);
  l.append(2);
  l.append(3);
  EXPECT_EQ(l.remove_at(2), 3);   // 删尾：尾指针缓存回退
  l.append(4);                    // 再追加应成为新尾
  EXPECT_EQ(snapshot(l), (std::vector<int>{1, 2, 4}));
  l.remove_at(0);
  l.remove_at(0);
  l.remove_at(0);                  // 删空（缓存回退哑头）
  l.append(9);                     // 空表追加正常
  EXPECT_EQ(snapshot(l), (std::vector<int>{9}));
  EXPECT_EQ(l.size(), 1u);
}

// ---- 契约 §5 迭代顺序示例：append(1) append(2) insert_at(0,0) → [0,1,2] ----
TEST(LinkListTest, CanonicalOrderExample) {
  ds::LinkList<int> l;
  l.append(1);
  l.append(2);
  l.insert_at(0, 0);
  EXPECT_EQ(snapshot(l), (std::vector<int>{0, 1, 2}));  // 契约 §5 示例
}

// ---- 契约 §3：值语义逐结点深拷贝，副本互不影响 ----
TEST(LinkListTest, ValueSemanticsDeepCopy) {
  ds::LinkList<int> a;
  a.append(1);
  a.append(2);
  ds::LinkList<int> b = a;  // 拷贝构造：逐结点深拷贝
  b.append(3);
  b.set_at(0, 9);
  EXPECT_EQ(a.size(), 2u);
  EXPECT_EQ(b.size(), 3u);
  EXPECT_EQ(a.get_at(0), 1);  // 原链不受副本变更影响
  EXPECT_EQ(b.get_at(0), 9);

  ds::LinkList<int> c;
  c = a;  // 拷贝赋值
  EXPECT_EQ(c.size(), 2u);
  c.remove_at(0);
  EXPECT_EQ(a.size(), 2u);  // 原链不受副本变更影响
  EXPECT_EQ(a.get_at(0), 1);
}

// ---- 契约 §3：新构造的链表 size()==0 且 empty()（五语言初值一致）----
TEST(LinkListTest, InitialState) {
  ds::LinkList<int> l;
  EXPECT_EQ(l.size(), 0u);
  EXPECT_TRUE(l.empty());
}

// ---- 契约 §6：SPEC_ID 与矩阵 spec_version 对账（开发文档 §3.4）----
TEST(LinkListTest, SpecIdMatchesMatrix) {
  EXPECT_STREQ(ds::LinkList<int>::SPEC_ID, "dslib.linklist@1");
}

// ---- snapshot 取规范顺序不改动原链 ----
TEST(LinkListTest, SnapshotDoesNotMutateSource) {
  ds::LinkList<int> l;
  l.append(1);
  l.append(2);
  EXPECT_EQ(snapshot(l), (std::vector<int>{1, 2}));
  EXPECT_EQ(l.size(), 2u);  // 原链未被快照操作改动
  EXPECT_EQ(l.get_at(1), 2);
}
