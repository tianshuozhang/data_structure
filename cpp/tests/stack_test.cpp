// ds::Stack<T> 单元测试 — 覆盖 spec/tests/stack.json 全部 6 个 case 的等价场景。
//
// 矩阵 op → 测试映射说明：
//   - assert_size / empty / top / pop 直接用 gtest 断言；
//   - assert_items（规范顺序 = 栈底→栈顶，契约 §5）：C++ 实现不公开迭代器
//     （矩阵保留词 assert_items 由 runner 实现，不进入实现公开 API，00-naming §1.6），
//     这里用「拷贝副本逐次 pop」取栈顶→栈底序列，反转后即规范顺序快照，
//     仅测试内部使用，不构成实现的公开接口。
//   - "error": "EMPTY" → 断言抛 std::out_of_range 且消息含 "dslib.EMPTY"
//     （errors.json 的 cpp 映射），并断言异常抛出后状态未变（fail before mutate）。

#include "ds/stack.hpp"

#include <gtest/gtest.h>

#include <stdexcept>  // std::out_of_range
#include <string>
#include <vector>

namespace {

// 取栈的规范顺序快照（栈底→栈顶）：对副本逐次 pop 得到逆序，再反转。
// 仅测试辅助，不进入实现公开 API（对应矩阵 assert_items）。
template <typename T> std::vector<T> snapshot(const ds::Stack<T>& s) {
  ds::Stack<T> copy = s;  // 值语义深拷贝，副本操作不影响原栈
  std::vector<T> top_to_bottom;
  while (!copy.empty()) {
    top_to_bottom.push_back(copy.pop());
  }
  return {top_to_bottom.rbegin(), top_to_bottom.rend()};
}

bool message_has_code(const std::out_of_range& ex) {
  return std::string(ex.what()).find("dslib.EMPTY") != std::string::npos;
}

}  // namespace

// ---- 矩阵 case 1：push/pop/top 正序逐步教学（整数）----
TEST(StackTest, MatrixCase1StepByStep) {
  ds::Stack<int> s;
  EXPECT_TRUE(s.empty());  // ["empty"] -> true

  s.push(1);                // ["push", 1] -> null
  EXPECT_EQ(s.size(), 1u);  // ["size"] -> 1

  s.push(2);                                     // ["push", 2] -> null
  EXPECT_EQ(snapshot(s), (std::vector<int>{1, 2}));  // ["assert_items", [1, 2]]

  EXPECT_EQ(s.top(), 2);  // ["top"] -> 2
  EXPECT_EQ(s.pop(), 2);  // ["pop"] -> 2
  EXPECT_EQ(s.size(), 1u);                       // ["assert_size", 1]
  EXPECT_EQ(snapshot(s), (std::vector<int>{1}));  // ["assert_items", [1]]
  EXPECT_EQ(s.pop(), 1);                         // ["pop"] -> 1
  EXPECT_TRUE(s.empty());                        // ["empty"] -> true
}

// ---- 矩阵 case 2：三元素全弹出，LIFO 次序 30/20/10 ----
TEST(StackTest, MatrixCase2PopAllLifo) {
  ds::Stack<int> s;
  s.push(10);
  s.push(20);
  s.push(30);
  EXPECT_EQ(s.size(), 3u);                         // ["assert_size", 3]
  EXPECT_EQ(snapshot(s), (std::vector<int>{10, 20, 30}));  // ["assert_items"]
  EXPECT_EQ(s.top(), 30);                          // ["top"] -> 30
  EXPECT_EQ(s.pop(), 30);                          // ["pop"] -> 30
  EXPECT_EQ(s.pop(), 20);                          // ["pop"] -> 20
  EXPECT_EQ(s.pop(), 10);                          // ["pop"] -> 10
  EXPECT_EQ(s.size(), 0u);                         // ["assert_size", 0]
}

// ---- 矩阵 case 3：字符串元素 ----
TEST(StackTest, MatrixCase3StringElements) {
  ds::Stack<std::string> s;
  s.push("a");
  s.push("b");
  EXPECT_EQ(snapshot(s), (std::vector<std::string>{"a", "b"}));
  EXPECT_EQ(s.top(), "b");
  EXPECT_EQ(s.pop(), "b");
  EXPECT_EQ(s.size(), 1u);
}

// ---- 矩阵 case 4：clear 后 size==0 且 empty ----
TEST(StackTest, MatrixCase4Clear) {
  ds::Stack<int> s;
  s.push(3);
  s.push(4);
  s.clear();
  EXPECT_EQ(s.size(), 0u);
  EXPECT_TRUE(s.empty());
}

// ---- 矩阵 case 5：空栈 pop → error EMPTY ----
TEST(StackTest, MatrixCase5PopOnEmptyThrows) {
  ds::Stack<int> s;
  try {
    (void)s.pop();  // 断言矩阵判定抛出 EMPTY 对应异常
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has_code(ex)) << "message: " << ex.what();
  }
  EXPECT_EQ(s.size(), 0u);  // fail before mutate：抛错后状态不变
  EXPECT_TRUE(s.empty());
}

// ---- 矩阵 case 6：push → clear → top → error EMPTY ----
TEST(StackTest, MatrixCase6TopAfterClearThrows) {
  ds::Stack<int> s;
  s.push(7);
  s.clear();
  try {
    (void)s.top();
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has_code(ex)) << "message: " << ex.what();
  }
  EXPECT_EQ(s.size(), 0u);  // fail before mutate：抛错后状态不变
}

// ---- 契约 §2 不变量 1：size 与载体长度一致（size 即对应物，反复 push/pop）----
TEST(StackTest, InvariantSizeMatchesItems) {
  ds::Stack<int> s;
  for (int e = 0; e < 5; ++e) {
    s.push(e);
    EXPECT_EQ(s.size(), static_cast<std::size_t>(e) + 1u);
  }
  for (int k = 4; k >= 0; --k) {
    EXPECT_EQ(s.top(), k);
    EXPECT_EQ(s.pop(), k);
    EXPECT_EQ(s.size(), static_cast<std::size_t>(k));
  }
}

// ---- 契约 §3：值语义深拷贝，副本互不影响 ----
TEST(StackTest, ValueSemanticsDeepCopy) {
  ds::Stack<int> a;
  a.push(1);
  a.push(2);
  ds::Stack<int> b = a;  // 拷贝构造：元素深拷贝
  b.push(3);
  EXPECT_EQ(a.size(), 2u);
  EXPECT_EQ(b.size(), 3u);
  EXPECT_EQ(a.top(), 2);
  EXPECT_EQ(b.top(), 3);

  ds::Stack<int> c;
  c = a;  // 拷贝赋值
  EXPECT_EQ(c.size(), 2u);
  c.pop();
  EXPECT_EQ(a.size(), 2u);  // 原栈不受副本变更影响
}

// ---- 契约 §3：新构造的栈 size()==0 且 empty()（五语言初值一致）----
TEST(StackTest, InitialState) {
  ds::Stack<int> s;
  EXPECT_EQ(s.size(), 0u);
  EXPECT_TRUE(s.empty());
}

// ---- 契约 §6：SPEC_ID 与矩阵 spec_version 对账（开发文档 §3.4）----
TEST(StackTest, SpecIdMatchesMatrix) {
  EXPECT_STREQ(ds::Stack<int>::SPEC_ID, "dslib.stack@1");
}

// ---- snapshot 取规范顺序（栈底→栈顶）不受副本操作影响原栈 ----
TEST(StackTest, SnapshotDoesNotMutateSource) {
  ds::Stack<int> s;
  s.push(1);
  s.push(2);
  EXPECT_EQ(snapshot(s), (std::vector<int>{1, 2}));
  EXPECT_EQ(s.size(), 2u);  // 原栈未被快照操作改动
  EXPECT_EQ(s.top(), 2);
}
