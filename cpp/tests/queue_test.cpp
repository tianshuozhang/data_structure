// ds::Queue<T> 单元测试 — 覆盖 spec/tests/queue.json 全部 8 个 case 的等价场景。
//
// 矩阵 op → 测试映射说明：
//   - assert_size / size / empty / front / dequeue 直接用 gtest 断言；
//   - assert_items（规范顺序 = 队头→队尾，契约 §5）：C++ 实现不公开迭代器
//     （矩阵保留词 assert_items 由 runner 实现，不进入实现公开 API，00-naming §1.6），
//     这里用「拷贝副本逐次 dequeue」取队头→队尾序列（即入队次序快照），
//     仅测试内部使用，不构成实现的公开接口；
//   - "error": "EMPTY" → 断言抛 std::out_of_range 且消息含 "dslib.EMPTY"
//     （errors.json 的 cpp 映射），并断言异常抛出后状态未变（fail before mutate）。

#include "ds/queue.hpp"

#include <gtest/gtest.h>

#include <stdexcept>  // std::out_of_range
#include <string>
#include <vector>

namespace {

// 取队列的规范顺序快照（队头→队尾）：对副本逐次 dequeue 得到入队次序。
// 仅测试辅助，不进入实现公开 API（对应矩阵 assert_items）。
template <typename T> std::vector<T> snapshot(const ds::Queue<T>& q) {
  ds::Queue<T> copy = q;  // 值语义深拷贝，副本操作不影响原队列
  std::vector<T> items;
  while (!copy.empty()) {
    items.push_back(copy.dequeue());
  }
  return items;
}

bool message_has_code(const std::out_of_range& ex) {
  return std::string(ex.what()).find("dslib.EMPTY") != std::string::npos;
}

}  // namespace

// ---- 矩阵 case 1：enqueue/dequeue/front 逐步教学，FIFO 次序 ----
TEST(QueueTest, MatrixCase1StepByStep) {
  ds::Queue<int> q;
  EXPECT_TRUE(q.empty());  // ["empty"] -> true

  q.enqueue(1);              // ["enqueue", 1] -> null
  EXPECT_EQ(q.size(), 1u);   // ["size"] -> 1
  q.enqueue(2);                                    // ["enqueue", 2] -> null
  EXPECT_EQ(snapshot(q), (std::vector<int>{1, 2}));  // ["assert_items", [1, 2]]
  EXPECT_EQ(q.front(), 1);                         // ["front"] -> 1
  EXPECT_EQ(q.dequeue(), 1);                        // ["dequeue"] -> 1（FIFO：先入先出）
  EXPECT_EQ(q.size(), 1u);                         // ["assert_size", 1]
  EXPECT_EQ(snapshot(q), (std::vector<int>{2}));   // ["assert_items", [2]]
  EXPECT_EQ(q.dequeue(), 2);                        // ["dequeue"] -> 2
  EXPECT_TRUE(q.empty());                          // ["empty"] -> true
}

// ---- 矩阵 case 2：三元素全出队，FIFO 次序 10/20/30 ----
TEST(QueueTest, MatrixCase2DequeueAllFifo) {
  ds::Queue<int> q;
  q.enqueue(10);
  q.enqueue(20);
  q.enqueue(30);
  EXPECT_EQ(q.size(), 3u);                            // ["assert_size", 3]
  EXPECT_EQ(snapshot(q), (std::vector<int>{10, 20, 30}));  // ["assert_items"]
  EXPECT_EQ(q.front(), 10);                           // ["front"] -> 10
  EXPECT_EQ(q.dequeue(), 10);                          // ["dequeue"] -> 10
  EXPECT_EQ(q.dequeue(), 20);                         // ["dequeue"] -> 20
  EXPECT_EQ(q.dequeue(), 30);                          // ["dequeue"] -> 30
  EXPECT_EQ(q.size(), 0u);                            // ["assert_size", 0]
}

// ---- 矩阵 case 3：出队后再入队，队头轮转 ----
TEST(QueueTest, MatrixCase3ReenqueueAfterDequeue) {
  ds::Queue<int> q;
  q.enqueue(1);               // ["enqueue", 1]
  EXPECT_EQ(q.dequeue(), 1);  // ["dequeue"] -> 1
  q.enqueue(2);               // ["enqueue", 2]
  q.enqueue(3);               // ["enqueue", 3]
  EXPECT_EQ(q.dequeue(), 2);  // ["dequeue"] -> 2
  EXPECT_EQ(q.front(), 3);    // ["front"] -> 3
  EXPECT_EQ(snapshot(q), (std::vector<int>{3}));  // ["assert_items", [3]]
  EXPECT_EQ(q.size(), 1u);                        // ["size"] -> 1
}

// ---- 矩阵 case 4：字符串元素 ----
TEST(QueueTest, MatrixCase4StringElements) {
  ds::Queue<std::string> q;
  q.enqueue("a");
  q.enqueue("b");
  EXPECT_EQ(snapshot(q), (std::vector<std::string>{"a", "b"}));
  EXPECT_EQ(q.front(), "a");
  EXPECT_EQ(q.dequeue(), "a");
  EXPECT_EQ(q.size(), 1u);
}

// ---- 矩阵 case 5：clear 后 size==0 且 empty ----
TEST(QueueTest, MatrixCase5Clear) {
  ds::Queue<int> q;
  q.enqueue(3);
  q.enqueue(4);
  q.clear();
  EXPECT_EQ(q.size(), 0u);
  EXPECT_TRUE(q.empty());
}

// ---- 矩阵 case 6：空队列 dequeue → error EMPTY ----
TEST(QueueTest, MatrixCase6DequeueOnEmptyThrows) {
  ds::Queue<int> q;
  try {
    (void)q.dequeue();  // 断言矩阵判定抛出 EMPTY 对应异常
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has_code(ex)) << "message: " << ex.what();
  }
  EXPECT_EQ(q.size(), 0u);  // fail before mutate：抛错后状态不变
  EXPECT_TRUE(q.empty());
}

// ---- 矩阵 case 7：空队列 front → error EMPTY ----
TEST(QueueTest, MatrixCase7FrontOnEmptyThrows) {
  ds::Queue<int> q;
  try {
    (void)q.front();
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has_code(ex)) << "message: " << ex.what();
  }
  EXPECT_EQ(q.size(), 0u);  // fail before mutate：抛错后状态不变
  EXPECT_TRUE(q.empty());
}

// ---- 矩阵 case 8：enqueue → clear → front → error EMPTY ----
TEST(QueueTest, MatrixCase8FrontAfterClearThrows) {
  ds::Queue<int> q;
  q.enqueue(7);
  q.clear();
  try {
    (void)q.front();
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has_code(ex)) << "message: " << ex.what();
  }
  EXPECT_EQ(q.size(), 0u);  // fail before mutate：抛错后状态不变
}

// ---- 契约 §2 不变量 1：size 与载体长度一致（反复 enqueue/dequeue）----
TEST(QueueTest, InvariantSizeMatchesItems) {
  ds::Queue<int> q;
  for (int e = 0; e < 5; ++e) {
    q.enqueue(e);
    EXPECT_EQ(q.size(), static_cast<std::size_t>(e) + 1u);
  }
  for (int k = 0; k < 5; ++k) {
    EXPECT_EQ(q.front(), k);   // 队头恒为剩余元素的最小值（FIFO）
    EXPECT_EQ(q.dequeue(), k);
    EXPECT_EQ(q.size(), static_cast<std::size_t>(4 - k));
  }
}

// ---- 契约 §3：值语义深拷贝，副本互不影响 ----
TEST(QueueTest, ValueSemanticsDeepCopy) {
  ds::Queue<int> a;
  a.enqueue(1);
  a.enqueue(2);
  ds::Queue<int> b = a;  // 拷贝构造：元素深拷贝
  b.enqueue(3);
  EXPECT_EQ(a.size(), 2u);
  EXPECT_EQ(b.size(), 3u);
  EXPECT_EQ(a.front(), 1);
  EXPECT_EQ(b.front(), 1);

  ds::Queue<int> c;
  c = a;  // 拷贝赋值
  EXPECT_EQ(c.size(), 2u);
  c.dequeue();
  EXPECT_EQ(a.size(), 2u);  // 原队列不受副本变更影响
  EXPECT_EQ(a.front(), 1);
}

// ---- 契约 §3：新构造的队列 size()==0 且 empty()（五语言初值一致）----
TEST(QueueTest, InitialState) {
  ds::Queue<int> q;
  EXPECT_EQ(q.size(), 0u);
  EXPECT_TRUE(q.empty());
}

// ---- 契约 §6：SPEC_ID 与矩阵 spec_version 对账（开发文档 §3.4）----
TEST(QueueTest, SpecIdMatchesMatrix) {
  EXPECT_STREQ(ds::Queue<int>::SPEC_ID, "dslib.queue@1");
}

// ---- snapshot 取规范顺序（队头→队尾）不受副本操作影响原队列 ----
TEST(QueueTest, SnapshotDoesNotMutateSource) {
  ds::Queue<int> q;
  q.enqueue(1);
  q.enqueue(2);
  EXPECT_EQ(snapshot(q), (std::vector<int>{1, 2}));
  EXPECT_EQ(q.size(), 2u);  // 原队列未被快照操作改动
  EXPECT_EQ(q.front(), 1);
}
