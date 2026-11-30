// ds::GList 单元测试 — 覆盖 spec/tests/glist.json 全部 12 个 case 的等价场景
// + 契约 §2 递归定义不变量与 §3 值语义的嵌套补充场景（矩阵外教学项）。
//
// 矩阵 op → 测试映射说明：
//   - assert_size / empty / get_at / remove_at 的返回值直接用 gtest 断言；
//   - assert_items（规范顺序 = 顶层下标正序，契约 §5）：本版矩阵只比对纯原子
//     顶层（同质整数数组），这里用「逐下标收集顶层元素」取顶层快照，仅测试
//     内部使用，不构成实现的公开接口（子表以哨兵 null 记——对应契约 §5 顶层
//     快照形态 [1, null, 2]，见 MatrixCase7NestedSublist）；
//   - 矩阵 ops 的元素参数仅允许整数原子（契约 §4 补充约定）：测试用
//     atom_element(n) 构造原子元素；
//   - "error": "BOUNDS" / "INVALID" → 断言抛对应异常类型（errors.json 的 cpp
//     映射：BOUNDS → std::out_of_range，INVALID → std::invalid_argument）且
//     消息含 "dslib.<CODE>"，并断言异常抛出后状态未变（fail before mutate）。

#include "ds/glist.hpp"

#include <gtest/gtest.h>

#include <stdexcept>  // std::out_of_range / std::invalid_argument（errors.json 映射）
#include <string>
#include <vector>

namespace {

// 顶层快照的项：原子记整数值、子表记哨兵 null（契约 §5 顶层观测口径；
// gtest 无 JSON 值类型，用「kind + 值」的朴素对账视图，仅测试辅助）。
struct ItemView {
  bool is_null;  // 子表哨兵（此处有一个子表，其内部不进入本层快照）
  int atom;      // is_null == false 时的原子值
};

bool operator==(const ItemView& a, const ItemView& b) {
  return a.is_null == b.is_null && a.atom == b.atom;
}

// 取顶层快照（顶层下标 0 → size-1，契约 §5）：get_at 逐位取（原子即值；
// 子表元素经 to_glist 装载亦计 1 项、记哨兵 null）。仅测试辅助。
std::vector<ItemView> snapshot(const ds::GList& g) {
  std::vector<ItemView> items;
  for (std::size_t i = 0; i < g.size(); ++i) {
    ds::GListElement e = g.get_at(static_cast<int>(i));
    if (e.is_atom) {
      items.push_back(ItemView{false, e.atom});
    } else {
      items.push_back(ItemView{true, 0});  // 子表哨兵 null（契约 §5）
    }
  }
  return items;
}

// 原子顶层快照的等价断言辅助：期望「纯整数序列」（矩阵 assert_items 形态）。
::testing::AssertionResult AtomsMatch(const ds::GList& g, const std::vector<int>& expected) {
  const std::size_t n = g.size();
  if (n != expected.size()) {
    return ::testing::AssertionFailure()
           << "size " << n << " != expected " << expected.size();
  }
  for (std::size_t i = 0; i < n; ++i) {
    ds::GListElement e = g.get_at(static_cast<int>(i));
    if (!e.is_atom) {
      return ::testing::AssertionFailure()
             << "item " << i << " is a sublist, expected atom " << expected[i];
    }
    if (e.atom != expected[i]) {
      return ::testing::AssertionFailure()
             << "item " << i << ": " << e.atom << " != " << expected[i];
    }
  }
  return ::testing::AssertionSuccess();
}

bool message_has(const std::exception& ex, const char* code) {
  return std::string(ex.what()).find(code) != std::string::npos;
}

}  // namespace

// ---- 矩阵 case 1：append/get_at/set_at 正序逐步教学（纯原子顶层）----
TEST(GListTest, MatrixCase1StepByStep) {
  ds::GList g;
  g.append(ds::atom_element(1));                   // ["append", 1] -> null
  g.append(ds::atom_element(2));                   // ["append", 2] -> null
  EXPECT_EQ(g.size(), 2u);                          // ["assert_size", 2]
  EXPECT_TRUE(AtomsMatch(g, {1, 2}));               // ["assert_items", [1,2]]
  ds::GListElement e0 = g.get_at(0);                // ["get_at", 0] -> 1
  EXPECT_TRUE(e0.is_atom);
  EXPECT_EQ(e0.atom, 1);
  ds::GListElement e1 = g.get_at(1);                // ["get_at", 1] -> 2
  EXPECT_TRUE(e1.is_atom);
  EXPECT_EQ(e1.atom, 2);
  g.set_at(1, ds::atom_element(9));                 // ["set_at", 1, 9] -> null
  EXPECT_TRUE(AtomsMatch(g, {1, 9}));               // ["assert_items", [1,9]]
}

// ---- 矩阵 case 2：insert_at 头插/中间插逐步教学 ----
TEST(GListTest, MatrixCase2InsertAt) {
  ds::GList g;
  g.insert_at(0, ds::atom_element(1));        // ["insert_at", 0, 1] -> null
  EXPECT_TRUE(AtomsMatch(g, {1}));            // ["assert_items", [1]]
  g.insert_at(0, ds::atom_element(2));       // ["insert_at", 0, 2] -> null
  EXPECT_TRUE(AtomsMatch(g, {2, 1}));         // ["assert_items", [2,1]]
  g.insert_at(1, ds::atom_element(3));        // ["insert_at", 1, 3] -> null
  EXPECT_TRUE(AtomsMatch(g, {2, 3, 1}));      // ["assert_items", [2,3,1]]
  EXPECT_EQ(g.size(), 3u);                    // ["assert_size", 3]
}

// ---- 矩阵 case 3：insert_at(size, e) 尾插与 append 语义等价 ----
TEST(GListTest, MatrixCase3InsertAtTailEqualsAppend) {
  ds::GList g;
  g.append(ds::atom_element(1));
  g.append(ds::atom_element(2));
  g.append(ds::atom_element(3));
  g.insert_at(3, ds::atom_element(4));  // ["insert_at", 3, 4]（i == size：合法尾插）
  EXPECT_TRUE(AtomsMatch(g, {1, 2, 3, 4}));  // ["assert_items", [1,2,3,4]]
  EXPECT_EQ(g.size(), 4u);                    // ["assert_size", 4]
}

// ---- 矩阵 case 4：remove_at 返回被移除元素，删至空 ----
TEST(GListTest, MatrixCase4RemoveAtReturnsRemoved) {
  ds::GList g;
  g.append(ds::atom_element(1));                    // ["append", 1] -> null
  g.append(ds::atom_element(2));                    // ["append", 2] -> null
  ds::GListElement r0 = g.remove_at(0);             // ["remove_at", 0] -> 1
  EXPECT_TRUE(r0.is_atom);
  EXPECT_EQ(r0.atom, 1);
  EXPECT_EQ(g.size(), 1u);                           // ["assert_size", 1]
  EXPECT_TRUE(AtomsMatch(g, {2}));                   // ["assert_items", [2]]
  ds::GListElement r1 = g.remove_at(0);             // ["remove_at", 0] -> 2
  EXPECT_TRUE(r1.is_atom);
  EXPECT_EQ(r1.atom, 2);
  EXPECT_EQ(g.size(), 0u);                           // ["assert_size", 0]
  EXPECT_TRUE(AtomsMatch(g, {}));                    // ["assert_items", []]
  EXPECT_TRUE(g.empty());                            // ["empty"] -> true
}

// ---- 矩阵 case 5：contains 真假两分支 ----
TEST(GListTest, MatrixCase5Contains) {
  ds::GList g;
  g.append(ds::atom_element(1));
  g.append(ds::atom_element(2));
  EXPECT_TRUE(g.contains(ds::atom_element(2)));    // ["contains", 2] -> true
  EXPECT_FALSE(g.contains(ds::atom_element(9)));   // ["contains", 9] -> false
  EXPECT_FALSE(g.empty());                          // ["empty"] -> false
}

// ---- 矩阵 case 6：空表 contains 恒 false，不抛错 ----
TEST(GListTest, MatrixCase6ContainsOnEmpty) {
  ds::GList g;
  EXPECT_FALSE(g.contains(ds::atom_element(7)));  // 空表恒假（契约 §2 #4）
}

// ---- 矩阵 case 7：clear 后 size==0 且 empty ----
TEST(GListTest, MatrixCase7Clear) {
  ds::GList g;
  g.append(ds::atom_element(1));
  g.append(ds::atom_element(2));
  g.clear();
  EXPECT_EQ(g.size(), 0u);            // ["assert_size", 0]
  EXPECT_TRUE(AtomsMatch(g, {}));     // ["assert_items", []]
  EXPECT_TRUE(g.empty());            // ["empty"] -> true
}

// ---- 矩阵 case 8：空表 get_at(0) → error BOUNDS ----
TEST(GListTest, MatrixCase8GetAtOnEmptyThrowsBounds) {
  ds::GList g;
  try {
    (void)g.get_at(0);
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.BOUNDS")) << "message: " << ex.what();
  }
  EXPECT_EQ(g.size(), 0u);  // fail before mutate：抛错后状态不变
}

// ---- 矩阵 case 9：remove_at 越界（i == size）→ error BOUNDS ----
TEST(GListTest, MatrixCase9RemoveAtOutOfBoundsThrows) {
  ds::GList g;
  g.append(ds::atom_element(1));
  try {
    (void)g.remove_at(1);
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.BOUNDS")) << "message: " << ex.what();
  }
  EXPECT_EQ(g.size(), 1u);  // fail before mutate：抛错后状态不变
}

// ---- 矩阵 case 10：insert_at 越界（i > size）→ error BOUNDS ----
TEST(GListTest, MatrixCase10InsertAtOutOfBoundsThrows) {
  ds::GList g;
  try {
    g.insert_at(2, ds::atom_element(1));  // 空表上 i == 2 > size == 0
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.BOUNDS")) << "message: " << ex.what();
  }
  EXPECT_EQ(g.size(), 0u);  // fail before mutate：抛错后状态不变
}

// ---- 矩阵 case 11：get_at 负下标 → error INVALID ----
TEST(GListTest, MatrixCase11GetAtNegativeThrowsInvalid) {
  ds::GList g;
  try {
    (void)g.get_at(-1);
    FAIL() << "expected std::invalid_argument";
  } catch (const std::invalid_argument& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.INVALID")) << "message: " << ex.what();
  }
  EXPECT_EQ(g.size(), 0u);
}

// ---- 矩阵 case 12：insert_at 负下标 → error INVALID ----
TEST(GListTest, MatrixCase12InsertAtNegativeThrowsInvalid) {
  ds::GList g;
  try {
    g.insert_at(-1, ds::atom_element(1));
    FAIL() << "expected std::invalid_argument";
  } catch (const std::invalid_argument& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.INVALID")) << "message: " << ex.what();
  }
  EXPECT_EQ(g.size(), 0u);
}

// ---- 契约 §4 #6：contains 子表形态入参恒 false（子表不参与相等比较）----
TEST(GListTest, ContainsSublistAlwaysFalse) {
  ds::GList g;
  g.append(ds::atom_element(1));
  ds::GList sub;
  sub.append(ds::atom_element(1));  // 子表内含同值原子——仍不参与顶层比较
  EXPECT_FALSE(g.contains(ds::to_glist_element(sub)));  // 子表形态入参恒假
}

// ---- 契约 §2 不变量 2 / §3 嵌套场景：子表整体计 1，(()) 的 size()==1 ----
//（矩阵级嵌套观测属 runner 深度观测扩展后的增强项，契约 §7；此处单元级验证）
TEST(GListTest, NestedSublistTopLevelCounting) {
  ds::GList g;
  g.append(ds::atom_element(1));
  ds::GList sub;                       // 空子表
  g.append(ds::to_glist_element(sub)); // (())：顶层有 1 个空子表
  g.append(ds::atom_element(2));
  EXPECT_EQ(g.size(), 3u);              // 顶层长度：原子 1、子表（整体）、原子 2
  EXPECT_FALSE(g.empty());              // (()) 不空（契约 §4 #8）
  // 顶层快照形态（契约 §5 教学演示口径）：[1, null, 2]（null 即子表哨兵）。
  const std::vector<ItemView> expected = {
      ItemView{false, 1}, ItemView{true, 0}, ItemView{false, 2}};
  EXPECT_EQ(snapshot(g), (std::vector<ItemView>(expected)));

  // 子表元素的观测路径：get_at 取回子表元素 → to_glist 装载 → 继续调用 glist 方法。
  ds::GListElement e = g.get_at(1);
  ASSERT_FALSE(e.is_atom);
  ds::GList sub_view = ds::to_glist(e);
  EXPECT_EQ(sub_view.size(), 0u);   // 空子表自身的 size
  EXPECT_TRUE(sub_view.empty());
  sub_view.append(ds::atom_element(7));  // 装载视图可继续调用 glist 方法
  EXPECT_EQ(sub_view.size(), 1u);
  EXPECT_EQ(g.size(), 3u);  // 原表不受装载视图操作影响（值拷贝语义，契约 §3）
}

// ---- 契约 §2 递归闭合：嵌套子表内再嵌子表，观测递归可达 ----
TEST(GListTest, DeeplyNestedSublists) {
  ds::GList inner;
  inner.append(ds::atom_element(5));
  ds::GList middle;
  middle.append(ds::to_glist_element(inner));  // middle = ((5))
  middle.append(ds::atom_element(6));          // middle = ((5), 6)
  ds::GList outer;
  outer.append(ds::atom_element(1));
  outer.append(ds::to_glist_element(middle));  // outer = (1, ((5), 6))
  EXPECT_EQ(outer.size(), 2u);                  // 顶层长度：原子 + 子表各计 1

  ds::GListElement e = outer.get_at(1);
  ds::GList middle_view = ds::to_glist(e);
  EXPECT_EQ(middle_view.size(), 2u);  // 子表观测：((5), 6) 的顶层长度
  ds::GListElement inner_e = middle_view.get_at(0);
  ds::GList inner_view = ds::to_glist(inner_e);
  EXPECT_EQ(inner_view.size(), 1u);              // ((5)) 内层：原子 5
  EXPECT_TRUE(inner_view.contains(ds::atom_element(5)));
}

// ---- 契约 §3 C++ 条目：子表按值拷贝入表，插入后与原对象独立 ----
TEST(GListTest, SublistInsertedByValueIsIndependent) {
  ds::GList sub;
  sub.append(ds::atom_element(1));
  sub.append(ds::atom_element(2));
  ds::GList g;
  g.append(ds::to_glist_element(sub));  // 按值拷贝入表
  sub.append(ds::atom_element(3));      // 原对象后续变更
  EXPECT_EQ(sub.size(), 3u);
  EXPECT_EQ(g.size(), 1u);  // 表内子表不受影响（独立性）
  ds::GList view = ds::to_glist(g.get_at(0));
  EXPECT_EQ(view.size(), 2u);  // 插入时的状态：{1, 2}
  EXPECT_TRUE(view.contains(ds::atom_element(1)));
  EXPECT_FALSE(view.contains(ds::atom_element(3)));
}

// ---- 契约 §3：拷贝构造/赋值为递归深拷贝（无共享结点）----
TEST(GListTest, ValueSemanticsDeepCopy) {
  ds::GList inner;
  inner.append(ds::atom_element(5));
  ds::GList a;
  a.append(ds::atom_element(1));
  a.append(ds::to_glist_element(inner));  // a = (1, (5))
  ds::GList b = a;                        // 拷贝构造：递归深拷贝
  ds::GList b_inner = ds::to_glist(b.get_at(1));
  b_inner.append(ds::atom_element(6));     // 副本的子表装载视图上追加
  EXPECT_EQ(b_inner.size(), 2u);
  EXPECT_EQ(a.size(), 2u);  // 原表顶层不变
  ds::GList a_inner = ds::to_glist(a.get_at(1));
  EXPECT_EQ(a_inner.size(), 1u);  // 原表的内层子表不受副本影响（无共享结点）

  ds::GList c;
  c = a;  // 拷贝赋值：递归深拷贝
  EXPECT_EQ(c.size(), 2u);
  (void)c.remove_at(0);
  EXPECT_EQ(a.size(), 2u);  // 原表不受副本变更影响
}

// ---- 契约 §4 #9：clear 不递归清空子表内部（装载视图在 clear 前已独立）----
TEST(GListTest, ClearDoesNotTouchDetachedViews) {
  ds::GList g;
  ds::GList sub;
  sub.append(ds::atom_element(5));
  g.append(ds::to_glist_element(sub));
  ds::GList detached = ds::to_glist(g.get_at(0));  // clear 前取独立装载视图
  g.clear();
  EXPECT_EQ(g.size(), 0u);
  EXPECT_TRUE(g.empty());
  EXPECT_EQ(detached.size(), 1u);  // 被移除子表按 §3 语义生死（独立存活）
  EXPECT_TRUE(detached.contains(ds::atom_element(5)));
}

// ---- 契约 §2 不变量 2：反复头插/头删后顶层长度一致 ----
TEST(GListTest, InvariantTopLevelLength) {
  ds::GList g;
  for (int e = 0; e < 5; ++e) {
    g.insert_at(0, ds::atom_element(e));
    EXPECT_EQ(g.size(), static_cast<std::size_t>(e) + 1u);
  }
  EXPECT_TRUE(AtomsMatch(g, {4, 3, 2, 1, 0}));  // 头插倒序
  for (int k = 0; k < 5; ++k) {
    ds::GListElement removed = g.remove_at(0);
    EXPECT_TRUE(removed.is_atom);
    EXPECT_EQ(removed.atom, 4 - k);
    EXPECT_EQ(g.size(), static_cast<std::size_t>(4 - k));
  }
  EXPECT_TRUE(g.empty());
}

// ---- 契约 §3：新构造的广义表 size()==0 且 empty()（五语言初值一致）----
TEST(GListTest, InitialState) {
  ds::GList g;
  EXPECT_EQ(g.size(), 0u);
  EXPECT_TRUE(g.empty());
}

// ---- 契约 §6：SPEC_ID 与矩阵 spec_version 对账（开发文档 §3.4）----
TEST(GListTest, SpecIdMatchesMatrix) {
  EXPECT_STREQ(ds::GList::SPEC_ID, "dslib.glist@1");
}
