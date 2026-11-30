// ds::Str 单元测试 — 覆盖 spec/tests/string.json 全部 12 个 case 的等价场景。
//
// 矩阵 op → 测试映射说明：
//   - assert_size / empty / get_at / remove_at 的返回值直接用 gtest 断言；
//   - assert_items（规范顺序 = 下标正序，契约 §5）：C++ 实现不公开迭代器
//     （矩阵保留词 assert_items 由 runner 实现，不进入实现公开 API，00-naming §1.6），
//     这里用「逐下标 get_at 收集」取规范顺序快照，仅测试内部使用，
//     不构成实现的公开接口；
//   - 矩阵字符值用短字符串承载（"a" 等，契约 §7）：本 C++ 版元素载体为 char
//     （string.hpp 载体取舍注记），测试用字符字面量 'a' 一一对应；
//   - "error": "BOUNDS" / "INVALID" → 断言抛对应异常类型（errors.json 的 cpp 映射：
//     BOUNDS → std::out_of_range，INVALID → std::invalid_argument）且消息含
//     "dslib.<CODE>"，并断言异常抛出后状态未变（fail before mutate）。

#include "ds/string.hpp"

#include <gtest/gtest.h>

#include <stdexcept>  // std::out_of_range / std::invalid_argument（errors.json 映射）
#include <string>
#include <vector>

namespace {

// 取串的规范顺序快照（下标 0 → size-1，契约 §5）：逐下标 get_at 收集为
// 字符串（一元一 char 的直观形态；对应矩阵 assert_items 的 ["a","b"] 形态）。
// 仅测试辅助，不进入实现公开 API。
std::string snapshot(const ds::Str& s) {
  std::string items;
  for (std::size_t i = 0; i < s.size(); ++i) {
    items.push_back(s.get_at(static_cast<int>(i)));
  }
  return items;
}

bool message_has(const std::exception& ex, const char* code) {
  return std::string(ex.what()).find(code) != std::string::npos;
}

}  // namespace

// ---- 矩阵 case 1：append/get_at/set_at 正序逐步教学 ----
TEST(StrTest, MatrixCase1StepByStep) {
  ds::Str s;
  s.append('d');                                 // ["append", "d"] -> null
  s.append('s');                                 // ["append", "s"] -> null
  EXPECT_EQ(s.size(), 2u);                       // ["assert_size", 2]
  EXPECT_EQ(snapshot(s), "ds");                   // ["assert_items", ["d","s"]]
  EXPECT_EQ(s.get_at(0), 'd');                   // ["get_at", 0] -> "d"
  EXPECT_EQ(s.get_at(1), 's');                   // ["get_at", 1] -> "s"
  s.set_at(1, 'b');                              // ["set_at", 1, "b"] -> null
  EXPECT_EQ(snapshot(s), "db");                  // ["assert_items", ["d","b"]]
}

// ---- 矩阵 case 2：insert_at 头插/中间插逐步教学 ----
TEST(StrTest, MatrixCase2InsertAt) {
  ds::Str s;
  s.insert_at(0, 'b');                    // ["insert_at", 0, "b"] -> null
  EXPECT_EQ(snapshot(s), "b");             // ["assert_items", ["b"]]
  s.insert_at(0, 'a');                    // ["insert_at", 0, "a"] -> null
  EXPECT_EQ(snapshot(s), "ab");           // ["assert_items", ["a","b"]]
  s.insert_at(1, 'c');                    // ["insert_at", 1, "c"] -> null
  EXPECT_EQ(snapshot(s), "acb");          // ["assert_items", ["a","c","b"]]
  EXPECT_EQ(s.size(), 3u);                // ["assert_size", 3]
}

// ---- 矩阵 case 3：insert_at(size, e) 尾插与 append 语义等价 ----
TEST(StrTest, MatrixCase3InsertAtTailEqualsAppend) {
  ds::Str s;
  s.append('a');
  s.append('b');
  s.append('c');
  s.insert_at(3, 'd');               // ["insert_at", 3, "d"]（i == size：合法尾插）
  EXPECT_EQ(snapshot(s), "abcd");    // ["assert_items", ["a","b","c","d"]]
  EXPECT_EQ(s.size(), 4u);           // ["assert_size", 4]
}

// ---- 矩阵 case 4：remove_at 返回被移除字符，删至空 ----
TEST(StrTest, MatrixCase4RemoveAtReturnsRemoved) {
  ds::Str s;
  s.append('a');                            // ["append", "a"] -> null
  s.append('b');                            // ["append", "b"] -> null
  EXPECT_EQ(s.remove_at(0), 'a');            // ["remove_at", 0] -> "a"
  EXPECT_EQ(s.size(), 1u);                  // ["assert_size", 1]
  EXPECT_EQ(snapshot(s), "b");               // ["assert_items", ["b"]]
  EXPECT_EQ(s.remove_at(0), 'b');            // ["remove_at", 0] -> "b"
  EXPECT_EQ(s.size(), 0u);                   // ["assert_size", 0]
  EXPECT_EQ(snapshot(s), "");                // ["assert_items", []]
  EXPECT_TRUE(s.empty());                   // ["empty"] -> true
}

// ---- 矩阵 case 5：contains 真假两分支（空白字符与普通字符同等对待）----
TEST(StrTest, MatrixCase5Contains) {
  ds::Str s;
  s.append('a');
  s.append('b');
  EXPECT_TRUE(s.contains('b'));    // ["contains", "b"] -> true
  EXPECT_FALSE(s.contains('z'));  // ["contains", "z"] -> false
  EXPECT_FALSE(s.empty());       // ["empty"] -> false
}

// ---- 矩阵 case 6：空串 contains 恒 false，不抛错 ----
TEST(StrTest, MatrixCase6ContainsOnEmpty) {
  ds::Str s;
  EXPECT_FALSE(s.contains('a'));  // ["contains", "a"] -> false（空串恒假，契约 §2 #3）
}

// ---- 矩阵 case 7：clear 后 size==0 且 empty ----
TEST(StrTest, MatrixCase7Clear) {
  ds::Str s;
  s.append('x');
  s.append('y');
  s.clear();
  EXPECT_EQ(s.size(), 0u);      // ["assert_size", 0]
  EXPECT_EQ(snapshot(s), "");   // ["assert_items", []]
  EXPECT_TRUE(s.empty());      // ["empty"] -> true
}

// ---- 矩阵 case 8：空串 get_at(0) → error BOUNDS ----
TEST(StrTest, MatrixCase8GetAtOnEmptyThrowsBounds) {
  ds::Str s;
  try {
    (void)s.get_at(0);  // 断言矩阵判定抛出 BOUNDS 对应异常
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.BOUNDS")) << "message: " << ex.what();
  }
  EXPECT_EQ(s.size(), 0u);  // fail before mutate：抛错后状态不变
}

// ---- 矩阵 case 9：remove_at 越界（i == size）→ error BOUNDS ----
TEST(StrTest, MatrixCase9RemoveAtOutOfBoundsThrows) {
  ds::Str s;
  s.append('a');
  try {
    (void)s.remove_at(1);  // i == size 越界（合法域 [0, size-1]）
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.BOUNDS")) << "message: " << ex.what();
  }
  EXPECT_EQ(s.size(), 1u);  // fail before mutate：抛错后状态不变
  EXPECT_EQ(s.get_at(0), 'a');
}

// ---- 矩阵 case 10：insert_at 越界（i > size）→ error BOUNDS ----
TEST(StrTest, MatrixCase10InsertAtOutOfBoundsThrows) {
  ds::Str s;
  try {
    s.insert_at(2, 'a');  // 空串上 i == 2 > size == 0
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.BOUNDS")) << "message: " << ex.what();
  }
  EXPECT_EQ(s.size(), 0u);  // fail before mutate：抛错后状态不变
}

// ---- 矩阵 case 11：get_at 负下标 → error INVALID ----
TEST(StrTest, MatrixCase11GetAtNegativeThrowsInvalid) {
  ds::Str s;
  try {
    (void)s.get_at(-1);
    FAIL() << "expected std::invalid_argument";
  } catch (const std::invalid_argument& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.INVALID")) << "message: " << ex.what();
  }
  EXPECT_EQ(s.size(), 0u);  // fail before mutate：抛错后状态不变
}

// ---- 矩阵 case 12：insert_at 负下标 → error INVALID ----
TEST(StrTest, MatrixCase12InsertAtNegativeThrowsInvalid) {
  ds::Str s;
  try {
    s.insert_at(-1, 'a');
    FAIL() << "expected std::invalid_argument";
  } catch (const std::invalid_argument& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.INVALID")) << "message: " << ex.what();
  }
  EXPECT_EQ(s.size(), 0u);  // fail before mutate：抛错后状态不变
}

// ---- 契约 §5 迭代顺序示例：append('a') insert_at(0,'b') set_at(1,'c') → ["b","c"] ----
TEST(StrTest, CanonicalOrderExample) {
  ds::Str s;
  s.append('a');
  s.insert_at(0, 'b');
  s.set_at(1, 'c');
  EXPECT_EQ(snapshot(s), "bc");  // 契约 §5 示例（字符正序）
}

// ---- 契约 §2 #3 补充：空白字符与普通字符同等对待（无字符集白名单）----
TEST(StrTest, WhitespaceCharsAreOrdinary) {
  ds::Str s;
  s.append(' ');
  s.append('\t');
  EXPECT_EQ(s.size(), 2u);
  EXPECT_TRUE(s.contains(' '));   // 空白字符参与 contains（非空白判断——词表外）
  EXPECT_EQ(s.remove_at(0), ' ');
  EXPECT_EQ(snapshot(s), "\t");
}

// ---- 契约 §3：值语义深拷贝，副本互不影响 ----
TEST(StrTest, ValueSemanticsDeepCopy) {
  ds::Str a;
  a.append('a');
  a.append('b');
  ds::Str b = a;  // 拷贝构造：字符深拷贝
  b.append('c');
  EXPECT_EQ(a.size(), 2u);
  EXPECT_EQ(b.size(), 3u);
  EXPECT_EQ(a.get_at(1), 'b');
  EXPECT_EQ(b.get_at(2), 'c');

  ds::Str c;
  c = a;  // 拷贝赋值
  EXPECT_EQ(c.size(), 2u);
  c.remove_at(0);
  EXPECT_EQ(a.size(), 2u);  // 原串不受副本变更影响
  EXPECT_EQ(a.get_at(0), 'a');
}

// ---- 契约 §3：新构造的串 size()==0 且 empty()（五语言初值一致）----
TEST(StrTest, InitialState) {
  ds::Str s;
  EXPECT_EQ(s.size(), 0u);
  EXPECT_TRUE(s.empty());
}

// ---- 契约 §6：SPEC_ID 与矩阵 spec_version 对账（开发文档 §3.4）----
TEST(StrTest, SpecIdMatchesMatrix) {
  EXPECT_STREQ(ds::Str::SPEC_ID, "dslib.string@1");
}

// ---- snapshot 取规范顺序不改动原串 ----
TEST(StrTest, SnapshotDoesNotMutateSource) {
  ds::Str s;
  s.append('a');
  s.append('b');
  EXPECT_EQ(snapshot(s), "ab");
  EXPECT_EQ(s.size(), 2u);  // 原串未被快照操作改动
  EXPECT_EQ(s.get_at(1), 'b');
}
