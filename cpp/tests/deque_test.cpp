// ds::Deque<T> 单元测试 — 覆盖 spec/tests/deque.json 全部 7 个 case 的等价场景。
//
// 矩阵 op → 测试映射说明：
//   - assert_size / empty / size / pop_front / pop_back 直接用 gtest 断言；
//   - assert_items（规范顺序 = 头→尾，契约 §5）：C++ 实现不公开迭代器
//     （矩阵保留词 assert_items 由 runner 实现，不进入实现公开 API，00-naming §1.6），
//     这里用「拷贝副本逐次 pop_front」直接得到头→尾序列（双端队列无需反转，
//     与栈测试的「pop 后反转」不同），仅测试内部使用，不构成实现的公开接口；
//   - 契约 §4 裁定：本版无 front/back 只读观测，测试矩阵中观测两端元素一律用
//     「push 后立即 pop」观测法（pop 返回值即被移除元素）；
//   - "error": "EMPTY" → 断言抛 std::out_of_range 且消息含 "dslib.EMPTY"
//     （errors.json 的 cpp 映射），并断言异常抛出后状态未变（fail before mutate）。
//     矩阵 3 条 EMPTY 用例（front 端 2 条、back 端 1 条）逐条对应。

#include "ds/deque.hpp"

#include <gtest/gtest.h>

#include <stdexcept>  // std::out_of_range
#include <string>
#include <vector>

namespace {

// 取双端队列的规范顺序快照（头→尾）：对副本逐次 pop_front 直接得正序。
// 仅测试辅助，不进入实现公开 API（对应矩阵 assert_items）。
template <typename T> std::vector<T> snapshot(const ds::Deque<T>& d) {
  ds::Deque<T> copy = d;  // 值语义深拷贝，副本操作不影响原队列
  std::vector<T> head_to_tail;
  while (!copy.empty()) {
    head_to_tail.push_back(copy.pop_front());
  }
  return head_to_tail;
}

bool message_has_code(const std::out_of_range& ex) {
  return std::string(ex.what()).find("dslib.EMPTY") != std::string::npos;
}

}  // namespace

// ---- 矩阵 case 1：push_back/push_front 混合，双端弹出正序教学 ----
TEST(DequeTest, MatrixCase1StepByStep) {
  ds::Deque<int> d;
  d.push_back(1);   // ["push_back", 1] -> null
  d.push_back(2);   // ["push_back", 2] -> null
  d.push_front(0);  // ["push_front", 0] -> null
  EXPECT_EQ(d.size(), 3u);  // ["assert_size", 3]
  EXPECT_EQ(snapshot(d), (std::vector<int>{0, 1, 2}));  // ["assert_items", [0,1,2]]

  EXPECT_EQ(d.pop_front(), 0);  // ["pop_front"] -> 0
  EXPECT_EQ(d.size(), 2u);      // ["assert_size", 2]
  EXPECT_EQ(d.pop_back(), 2);   // ["pop_back"] -> 2
  EXPECT_EQ(snapshot(d), (std::vector<int>{1}));  // ["assert_items", [1]]
}

// ---- 矩阵 case 2：双端交替操作 + clear ----
TEST(DequeTest, MatrixCase2BothEndsAndClear) {
  ds::Deque<int> d;
  d.push_front(2);  // ["push_front", 2] -> null
  d.push_back(3);   // ["push_back", 3] -> null
  d.push_front(1);  // ["push_front", 1] -> null
  d.push_back(4);   // ["push_back", 4] -> null
  EXPECT_EQ(snapshot(d), (std::vector<int>{1, 2, 3, 4}));  // ["assert_items"]

  EXPECT_EQ(d.pop_back(), 4);   // ["pop_back"] -> 4
  EXPECT_EQ(d.pop_front(), 1);  // ["pop_front"] -> 1
  EXPECT_EQ(snapshot(d), (std::vector<int>{2, 3}));  // ["assert_items", [2,3]]

  d.push_back(5);             // ["push_back", 5] -> null
  EXPECT_EQ(d.pop_front(), 2);  // ["pop_front"] -> 2
  EXPECT_EQ(d.pop_back(), 5);    // ["pop_back"] -> 5
  EXPECT_EQ(snapshot(d), (std::vector<int>{3}));  // ["assert_items", [3]]

  d.clear();                  // ["clear"] -> null
  EXPECT_TRUE(d.empty());     // ["empty"] -> true
  EXPECT_EQ(d.size(), 0u);    // ["size"] -> 0
}

// ---- 矩阵 case 3：单元素两端进出，归空 ----
TEST(DequeTest, MatrixCase3SingleElement) {
  ds::Deque<int> d;
  d.push_back(7);            // ["push_back", 7] -> null
  EXPECT_EQ(d.pop_back(), 7);  // ["pop_back"] -> 7
  d.push_front(8);           // ["push_front", 8] -> null
  EXPECT_EQ(d.pop_front(), 8);  // ["pop_front"] -> 8
  EXPECT_TRUE(d.empty());    // ["empty"] -> true
  EXPECT_EQ(d.size(), 0u);   // ["size"] -> 0
}

// ---- 矩阵 case 4：push_front 夹入 0，三元素全弹出 ----
TEST(DequeTest, MatrixCase4DrainAll) {
  ds::Deque<int> d;
  d.push_front(1);   // ["push_front", 1] -> null
  d.push_back(2);    // ["push_back", 2] -> null
  d.push_front(0);   // ["push_front", 0] -> null
  EXPECT_EQ(d.size(), 3u);   // ["size"] -> 3
  EXPECT_FALSE(d.empty());  // ["empty"] -> false

  EXPECT_EQ(d.pop_front(), 0);  // ["pop_front"] -> 0
  EXPECT_EQ(d.pop_back(), 2);   // ["pop_back"] -> 2
  EXPECT_EQ(d.pop_front(), 1);  // ["pop_front"] -> 1
  EXPECT_EQ(d.size(), 0u);      // ["assert_size", 0]
}

// ---- 矩阵 case 5：空队列 pop_front → error EMPTY（front 端）----
TEST(DequeTest, MatrixCase5PopFrontOnEmptyThrows) {
  ds::Deque<int> d;
  try {
    (void)d.pop_front();  // 断言矩阵判定抛出 EMPTY 对应异常
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has_code(ex)) << "message: " << ex.what();
  }
  EXPECT_EQ(d.size(), 0u);  // fail before mutate：抛错后状态不变
  EXPECT_TRUE(d.empty());
}

// ---- 矩阵 case 6：push_back → pop_back → 再 pop_back → error EMPTY（back 端）----
TEST(DequeTest, MatrixCase6PopBackTwiceThrows) {
  ds::Deque<int> d;
  d.push_back(1);
  EXPECT_EQ(d.pop_back(), 1);  // 第一次 pop_back 正常返回被移除元素
  try {
    (void)d.pop_back();  // 队列已空，断言抛出 EMPTY 对应异常
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has_code(ex)) << "message: " << ex.what();
  }
  EXPECT_EQ(d.size(), 0u);  // fail before mutate：抛错后状态不变
  EXPECT_TRUE(d.empty());
}

// ---- 矩阵 case 7：push_front → pop_front → 再 pop_front → error EMPTY（front 端）----
TEST(DequeTest, MatrixCase7PopFrontTwiceThrows) {
  ds::Deque<int> d;
  d.push_front(1);
  EXPECT_EQ(d.pop_front(), 1);
  try {
    (void)d.pop_front();  // 队列已空，断言抛出 EMPTY 对应异常
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has_code(ex)) << "message: " << ex.what();
  }
  EXPECT_EQ(d.size(), 0u);  // fail before mutate：抛错后状态不变
}

// ---- 契约 §2 不变量 1/2：size 与载体长度一致；规范顺序头→尾 ----
TEST(DequeTest, InvariantSizeMatchesItems) {
  ds::Deque<int> d;
  for (int e = 0; e < 5; ++e) {
    d.push_back(e);
    EXPECT_EQ(d.size(), static_cast<std::size_t>(e) + 1u);
  }
  // 规范顺序：push_front 插入的元素出现在更靠前位置（契约 §5）
  d.push_front(9);
  EXPECT_EQ(d.size(), 6u);
  EXPECT_EQ(snapshot(d), (std::vector<int>{9, 0, 1, 2, 3, 4}));

  // 双端交替弹出，每步 size 同步递减
  EXPECT_EQ(d.pop_front(), 9);
  EXPECT_EQ(d.size(), 5u);
  for (int e = 4; e >= 0; --e) {
    EXPECT_EQ(d.pop_back(), e);
    EXPECT_EQ(d.size(), static_cast<std::size_t>(e));
  }
  EXPECT_TRUE(d.empty());
}

// ---- 契约 §3：值语义深拷贝，副本互不影响 ----
TEST(DequeTest, ValueSemanticsDeepCopy) {
  ds::Deque<int> a;
  a.push_back(1);
  a.push_back(2);
  ds::Deque<int> b = a;  // 拷贝构造：元素深拷贝
  b.push_front(0);
  EXPECT_EQ(a.size(), 2u);
  EXPECT_EQ(b.size(), 3u);
  EXPECT_EQ(b.pop_front(), 0);
  EXPECT_EQ(a.pop_back(), 2);   // 原队列不受副本变更影响
  EXPECT_EQ(a.size(), 1u);
  EXPECT_EQ(b.size(), 2u);

  ds::Deque<int> c;
  c = a;  // 拷贝赋值
  EXPECT_EQ(c.size(), 1u);
  c.pop_back();
  EXPECT_EQ(a.size(), 1u);  // 原队列不受副本变更影响
}

// ---- 契约 §3：新构造的队列 size()==0 且 empty()（五语言初值一致）----
TEST(DequeTest, InitialState) {
  ds::Deque<int> d;
  EXPECT_EQ(d.size(), 0u);
  EXPECT_TRUE(d.empty());
}

// ---- 契约 §6：SPEC_ID 与矩阵 spec_version 对账（开发文档 §3.4）----
TEST(DequeTest, SpecIdMatchesMatrix) {
  EXPECT_STREQ(ds::Deque<int>::SPEC_ID, "dslib.deque@1");
}

// ---- 字符串元素（矩阵值编码表含短字符串，这里补非整型元素等价场景）----
TEST(DequeTest, StringElements) {
  ds::Deque<std::string> d;
  d.push_back("b");
  d.push_front("a");
  d.push_back("c");
  EXPECT_EQ(snapshot(d), (std::vector<std::string>{"a", "b", "c"}));
  EXPECT_EQ(d.pop_front(), "a");
  EXPECT_EQ(d.pop_back(), "c");
  EXPECT_EQ(d.size(), 1u);
}

// ---- snapshot 取规范顺序（头→尾）不受副本操作影响原队列 ----
TEST(DequeTest, SnapshotDoesNotMutateSource) {
  ds::Deque<int> d;
  d.push_back(1);
  d.push_front(0);
  EXPECT_EQ(snapshot(d), (std::vector<int>{0, 1}));
  EXPECT_EQ(d.size(), 2u);  // 原队列未被快照操作改动
  EXPECT_EQ(d.pop_front(), 0);
  EXPECT_EQ(d.pop_back(), 1);
}
