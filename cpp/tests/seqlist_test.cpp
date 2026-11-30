// ds::SeqList<T> 单元测试 — 覆盖 spec/tests/seqlist.json 全部 13 个 case 的等价场景。
//
// 矩阵 op → 测试映射说明：
//   - assert_size / empty / get_at / remove_at 的返回值直接用 gtest 断言；
//   - assert_items（规范顺序 = 下标正序，契约 §5）：C++ 实现不公开迭代器
//     （矩阵保留词 assert_items 由 runner 实现，不进入实现公开 API，00-naming §1.6），
//     这里用「逐下标 get_at 收集」取规范顺序快照，仅测试内部使用，
//     不构成实现的公开接口；
//   - "error": "BOUNDS" / "INVALID" → 断言抛对应异常类型（errors.json 的 cpp 映射：
//     BOUNDS → std::out_of_range，INVALID → std::invalid_argument）且消息含
//     "dslib.<CODE>"，并断言异常抛出后状态未变（fail before mutate）。

#include "ds/seqlist.hpp"

#include <gtest/gtest.h>

#include <stdexcept>  // std::out_of_range / std::invalid_argument（errors.json 映射）
#include <string>
#include <vector>

namespace {

// 取顺序表的规范顺序快照（下标 0 → size-1，契约 §5）：逐下标 get_at 收集。
// 仅测试辅助，不进入实现公开 API（对应矩阵 assert_items）。
template <typename T> std::vector<T> snapshot(const ds::SeqList<T>& s) {
  std::vector<T> items;
  for (std::size_t i = 0; i < s.size(); ++i) {
    items.push_back(s.get_at(static_cast<int>(i)));
  }
  return items;
}

bool message_has(const std::exception& ex, const char* code) {
  return std::string(ex.what()).find(code) != std::string::npos;
}

}  // namespace

// ---- 矩阵 case 1：append/get_at/set_at 正序逐步教学（整数）----
TEST(SeqListTest, MatrixCase1StepByStep) {
  ds::SeqList<int> s;
  s.append(1);                                          // ["append", 1] -> null
  s.append(2);                                          // ["append", 2] -> null
  EXPECT_EQ(s.size(), 2u);                              // ["assert_size", 2]
  EXPECT_EQ(snapshot(s), (std::vector<int>{1, 2}));      // ["assert_items", [1, 2]]
  EXPECT_EQ(s.get_at(0), 1);                            // ["get_at", 0] -> 1
  EXPECT_EQ(s.get_at(1), 2);                            // ["get_at", 1] -> 2
  s.set_at(1, 9);                                       // ["set_at", 1, 9] -> null
  EXPECT_EQ(snapshot(s), (std::vector<int>{1, 9}));      // ["assert_items", [1, 9]]
}

// ---- 矩阵 case 2：insert_at 头插/中间插逐步教学 ----
TEST(SeqListTest, MatrixCase2InsertAt) {
  ds::SeqList<int> s;
  s.insert_at(0, 1);                                    // ["insert_at", 0, 1] -> null
  EXPECT_EQ(snapshot(s), (std::vector<int>{1}));        // ["assert_items", [1]]
  s.insert_at(0, 2);                                    // ["insert_at", 0, 2] -> null
  EXPECT_EQ(snapshot(s), (std::vector<int>{2, 1}));     // ["assert_items", [2, 1]]
  s.insert_at(1, 3);                                    // ["insert_at", 1, 3] -> null
  EXPECT_EQ(snapshot(s), (std::vector<int>{2, 3, 1}));  // ["assert_items", [2, 3, 1]]
  EXPECT_EQ(s.size(), 3u);                              // ["assert_size", 3]
}

// ---- 矩阵 case 3：insert_at(size, e) 尾插与 append 语义等价 ----
TEST(SeqListTest, MatrixCase3InsertAtTailEqualsAppend) {
  ds::SeqList<int> s;
  s.append(1);
  s.append(2);
  s.append(3);
  s.insert_at(3, 4);  // ["insert_at", 3, 4] -> null（i == size：合法尾插）
  EXPECT_EQ(snapshot(s), (std::vector<int>{1, 2, 3, 4}));  // ["assert_items"]
  EXPECT_EQ(s.size(), 4u);                                  // ["assert_size", 4]
}

// ---- 矩阵 case 4：insert + remove 交替，remove_at 返回被移除元素 ----
TEST(SeqListTest, MatrixCase4RemoveAtReturnsRemoved) {
  ds::SeqList<int> s;
  s.append(10);                                        // ["append", 10] -> null
  s.insert_at(1, 10);                                  // ["insert_at", 1, 10] -> null
  EXPECT_EQ(s.size(), 2u);                             // ["assert_size", 2]
  EXPECT_EQ(snapshot(s), (std::vector<int>{10, 10}));   // ["assert_items", [10, 10]]
  EXPECT_EQ(s.remove_at(0), 10);                       // ["remove_at", 0] -> 10
  EXPECT_EQ(s.size(), 1u);                             // ["assert_size", 1]
  EXPECT_EQ(s.remove_at(0), 10);                       // ["remove_at", 0] -> 10
  EXPECT_EQ(s.size(), 0u);                             // ["assert_size", 0]
  EXPECT_EQ(snapshot(s), (std::vector<int>{}));         // ["assert_items", []]
  EXPECT_TRUE(s.empty());                              // ["empty"] -> true
}

// ---- 矩阵 case 5：单元素 remove 至空 ----
TEST(SeqListTest, MatrixCase5RemoveSingleToEmpty) {
  ds::SeqList<int> s;
  s.append(5);
  EXPECT_EQ(s.remove_at(0), 5);  // ["remove_at", 0] -> 5
  EXPECT_EQ(s.size(), 0u);       // ["assert_size", 0]
  EXPECT_TRUE(s.empty());        // ["empty"] -> true
}

// ---- 矩阵 case 6：contains 真假两分支 ----
TEST(SeqListTest, MatrixCase6Contains) {
  ds::SeqList<int> s;
  s.append(1);
  s.append(2);
  EXPECT_TRUE(s.contains(2));   // ["contains", 2] -> true
  EXPECT_FALSE(s.contains(9));  // ["contains", 9] -> false
  EXPECT_FALSE(s.empty());     // ["empty"] -> false
}

// ---- 矩阵 case 7：空表 contains 恒 false，不抛错 ----
TEST(SeqListTest, MatrixCase7ContainsOnEmpty) {
  ds::SeqList<int> s;
  EXPECT_FALSE(s.contains(7));  // ["contains", 7] -> false（空表恒假，契约 §2 #3）
}

// ---- 矩阵 case 8：clear 后 size==0 且 empty ----
TEST(SeqListTest, MatrixCase8Clear) {
  ds::SeqList<int> s;
  s.append(1);
  s.append(2);
  s.clear();
  EXPECT_EQ(s.size(), 0u);                       // ["assert_size", 0]
  EXPECT_EQ(snapshot(s), (std::vector<int>{}));  // ["assert_items", []]
  EXPECT_TRUE(s.empty());                       // ["empty"] -> true
}

// ---- 矩阵 case 9：空表 get_at(0) → error BOUNDS ----
TEST(SeqListTest, MatrixCase9GetAtOnEmptyThrowsBounds) {
  ds::SeqList<int> s;
  try {
    (void)s.get_at(0);  // 断言矩阵判定抛出 BOUNDS 对应异常
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.BOUNDS")) << "message: " << ex.what();
  }
  EXPECT_EQ(s.size(), 0u);  // fail before mutate：抛错后状态不变
}

// ---- 矩阵 case 10：remove_at 越界（i == size）→ error BOUNDS ----
TEST(SeqListTest, MatrixCase10RemoveAtOutOfBoundsThrows) {
  ds::SeqList<int> s;
  s.append(1);
  try {
    (void)s.remove_at(1);  // i == size 越界（合法域 [0, size-1]）
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.BOUNDS")) << "message: " << ex.what();
  }
  EXPECT_EQ(s.size(), 1u);  // fail before mutate：抛错后状态不变
  EXPECT_EQ(s.get_at(0), 1);
}

// ---- 矩阵 case 11：insert_at 越界（i > size）→ error BOUNDS ----
TEST(SeqListTest, MatrixCase11InsertAtOutOfBoundsThrows) {
  ds::SeqList<int> s;
  try {
    s.insert_at(2, 1);  // 空表上 i == 2 > size == 0
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.BOUNDS")) << "message: " << ex.what();
  }
  EXPECT_EQ(s.size(), 0u);  // fail before mutate：抛错后状态不变
}

// ---- 矩阵 case 12：get_at 负下标 → error INVALID ----
TEST(SeqListTest, MatrixCase12GetAtNegativeThrowsInvalid) {
  ds::SeqList<int> s;
  try {
    (void)s.get_at(-1);
    FAIL() << "expected std::invalid_argument";
  } catch (const std::invalid_argument& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.INVALID")) << "message: " << ex.what();
  }
  EXPECT_EQ(s.size(), 0u);  // fail before mutate：抛错后状态不变
}

// ---- 矩阵 case 13：insert_at 负下标 → error INVALID ----
TEST(SeqListTest, MatrixCase13InsertAtNegativeThrowsInvalid) {
  ds::SeqList<int> s;
  try {
    s.insert_at(-1, 1);
    FAIL() << "expected std::invalid_argument";
  } catch (const std::invalid_argument& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.INVALID")) << "message: " << ex.what();
  }
  EXPECT_EQ(s.size(), 0u);  // fail before mutate：抛错后状态不变
}

// ---- 补充 error 场景：set_at 越界/负数（矩阵门禁之外补全方法覆盖）----
TEST(SeqListTest, SetAtErrorPaths) {
  ds::SeqList<int> s;
  s.append(1);
  try {
    s.set_at(1, 9);  // i == size 越界（读/写/删合法域为 [0, size-1]）
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.BOUNDS")) << "message: " << ex.what();
  }
  try {
    s.set_at(-1, 9);
    FAIL() << "expected std::invalid_argument";
  } catch (const std::invalid_argument& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.INVALID")) << "message: " << ex.what();
  }
  EXPECT_EQ(s.size(), 1u);      // fail before mutate：抛错后状态不变
  EXPECT_EQ(s.get_at(0), 1);    // 元素序列不变
}

// ---- 契约 §2 不变量 1：size 与元素序列一致（反复 insert/remove 交叉）----
TEST(SeqListTest, InvariantSizeMatchesItems) {
  ds::SeqList<int> s;
  for (int e = 0; e < 5; ++e) {
    s.insert_at(0, e);  // 头插：新元素恒为下标 0
    EXPECT_EQ(s.size(), static_cast<std::size_t>(e) + 1u);
  }
  EXPECT_EQ(snapshot(s), (std::vector<int>{4, 3, 2, 1, 0}));  // 头插倒序
  for (int k = 0; k < 5; ++k) {
    EXPECT_EQ(s.remove_at(0), 4 - k);  // 逐头删，返回值即旧下标 0 元素
    EXPECT_EQ(s.size(), static_cast<std::size_t>(4 - k));
  }
  EXPECT_TRUE(s.empty());
}

// ---- 契约 §5 迭代顺序示例：insert_at(0,1) append(2) insert_at(1,3) → [1,3,2] ----
TEST(SeqListTest, CanonicalOrderExample) {
  ds::SeqList<int> s;
  s.insert_at(0, 1);
  s.append(2);
  s.insert_at(1, 3);
  EXPECT_EQ(snapshot(s), (std::vector<int>{1, 3, 2}));  // 契约 §5 示例
}

// ---- 契约 §3：值语义深拷贝，副本互不影响 ----
TEST(SeqListTest, ValueSemanticsDeepCopy) {
  ds::SeqList<int> a;
  a.append(1);
  a.append(2);
  ds::SeqList<int> b = a;  // 拷贝构造：元素深拷贝
  b.append(3);
  EXPECT_EQ(a.size(), 2u);
  EXPECT_EQ(b.size(), 3u);
  EXPECT_EQ(a.get_at(1), 2);
  EXPECT_EQ(b.get_at(2), 3);

  ds::SeqList<int> c;
  c = a;  // 拷贝赋值
  EXPECT_EQ(c.size(), 2u);
  c.remove_at(0);
  EXPECT_EQ(a.size(), 2u);  // 原表不受副本变更影响
  EXPECT_EQ(a.get_at(0), 1);
}

// ---- 契约 §3：新构造的顺序表 size()==0 且 empty()（五语言初值一致）----
TEST(SeqListTest, InitialState) {
  ds::SeqList<int> s;
  EXPECT_EQ(s.size(), 0u);
  EXPECT_TRUE(s.empty());
}

// ---- 契约 §3：非整数元素类型（字符串）同样适用 ----
TEST(SeqListTest, StringElements) {
  ds::SeqList<std::string> s;
  s.append("a");
  s.append("b");
  s.insert_at(1, "c");
  EXPECT_EQ(snapshot(s), (std::vector<std::string>{"a", "c", "b"}));
  EXPECT_TRUE(s.contains("c"));
  EXPECT_FALSE(s.contains("z"));
  EXPECT_EQ(s.remove_at(0), "a");
  EXPECT_EQ(snapshot(s), (std::vector<std::string>{"c", "b"}));
}

// ---- 契约 §6：SPEC_ID 与矩阵 spec_version 对账（开发文档 §3.4）----
TEST(SeqListTest, SpecIdMatchesMatrix) {
  EXPECT_STREQ(ds::SeqList<int>::SPEC_ID, "dslib.seqlist@1");
}

// ---- snapshot 取规范顺序不改动原表 ----
TEST(SeqListTest, SnapshotDoesNotMutateSource) {
  ds::SeqList<int> s;
  s.append(1);
  s.append(2);
  EXPECT_EQ(snapshot(s), (std::vector<int>{1, 2}));
  EXPECT_EQ(s.size(), 2u);  // 原表未被快照操作改动
  EXPECT_EQ(s.get_at(1), 2);
}
