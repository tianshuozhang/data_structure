// ds::SparseMatrix 单元测试 — 覆盖 spec/tests/sparsematrix.json 全部 16 个 case
// 的等价场景 + 契约不变量补充场景。
//
// 矩阵 op → 测试映射说明：
//   - assert_size / empty / get_at / remove_at 的返回值直接用 gtest 断言；
//   - assert_items（规范顺序 = (row, col) 字典序严格递增，契约 §5）：C++ 实现
//     不公开迭代器（矩阵保留词 assert_items 由 runner 实现，不进入实现公开 API，
//     00-naming §1.6），这里用「逐下标 get_at 收集」取快照，仅测试内部使用，
//     不构成实现的公开接口；
//   - 矩阵三元组值用 [row, col, value] 数组承载：C++ 端对应 Triple{row, col,
//     value} 聚合体（三元组顺序表的单项），get_at/remove_at 返回 Triple；
//   - "error": "BOUNDS" / "INVALID" → 断言抛对应异常类型（errors.json 的 cpp
//     映射：BOUNDS → std::out_of_range，INVALID → std::invalid_argument）且
//     消息含 "dslib.<CODE>"，并断言异常抛出后状态未变（fail before mutate）。

#include "ds/sparsematrix.hpp"

#include <gtest/gtest.h>

#include <stdexcept>  // std::out_of_range / std::invalid_argument（errors.json 映射）
#include <string>
#include <vector>

namespace {

// 快照项：三元组的对账形态（对应矩阵 assert_items 的 [[r,c,v],...] 数组项；
// gtest 对聚合体无 operator==，故包一层可比较包装）。
struct TripleView {
  int row;
  int col;
  int value;
};

// Triple → 对账视图（含 ==，供 EXPECT_EQ 逐项比对）。
bool operator==(const TripleView& a, const TripleView& b) {
  return a.row == b.row && a.col == b.col && a.value == b.value;
}

// 取三元组顺序表的规范顺序快照（(row, col) 字典序严格递增，契约 §5）：
// 逐下标 get_at 收集。仅测试辅助，不进入实现公开 API。
std::vector<TripleView> snapshot(const ds::SparseMatrix& m) {
  std::vector<TripleView> items;
  for (std::size_t i = 0; i < m.size(); ++i) {
    const ds::Triple& t = m.get_at(static_cast<int>(i));
    items.push_back(TripleView{t.row, t.col, t.value});
  }
  return items;
}

bool message_has(const std::exception& ex, const char* code) {
  return std::string(ex.what()).find(code) != std::string::npos;
}

}  // namespace

// ---- 矩阵 case 1：构造空表 + append 逐三元组构建，快照对账（行序为主序）----
TEST(SparseMatrixTest, MatrixCase1StepByStep) {
  ds::SparseMatrix m;
  EXPECT_EQ(m.size(), 0u);                       // ["assert_size", 0]
  EXPECT_EQ(snapshot(m), (std::vector<TripleView>{}));  // ["assert_items", []]
  EXPECT_TRUE(m.empty());                       // ["empty"] -> true
  m.append(ds::Triple{0, 1, 5});                 // ["append", [0,1,5]] -> null
  EXPECT_EQ(m.size(), 1u);                       // ["assert_size", 1]
  EXPECT_EQ(snapshot(m), (std::vector<TripleView>{{0, 1, 5}}));  // ["assert_items"]
  m.append(ds::Triple{2, 0, 3});                 // ["append", [2,0,3]] -> null
  EXPECT_EQ(m.size(), 2u);                       // ["assert_size", 2]
  EXPECT_EQ(snapshot(m), (std::vector<TripleView>{{0, 1, 5}, {2, 0, 3}}));  // 字典序
}

// ---- 矩阵 case 2：get_at 返回三元组、set_at 替换后仍字典序 ----
TEST(SparseMatrixTest, MatrixCase2GetAtSetAt) {
  ds::SparseMatrix m;
  m.append(ds::Triple{0, 1, 5});
  m.append(ds::Triple{2, 0, 3});
  const ds::Triple& t0 = m.get_at(0);           // ["get_at", 0] -> [0,1,5]
  EXPECT_EQ(t0.row, 0);
  EXPECT_EQ(t0.col, 1);
  EXPECT_EQ(t0.value, 5);
  const ds::Triple& t1 = m.get_at(1);           // ["get_at", 1] -> [2,0,3]
  EXPECT_EQ(t1.row, 2);
  EXPECT_EQ(t1.col, 0);
  EXPECT_EQ(t1.value, 3);
  m.set_at(1, ds::Triple{2, 2, 7});              // ["set_at", 1, [2,2,7]] -> null
  EXPECT_EQ(snapshot(m), (std::vector<TripleView>{{0, 1, 5}, {2, 2, 7}}));
}

// ---- 矩阵 case 3：insert_at 中间插入、remove_at 返回被移除三元组 ----
TEST(SparseMatrixTest, MatrixCase3InsertRemove) {
  ds::SparseMatrix m;
  m.append(ds::Triple{0, 1, 5});
  m.append(ds::Triple{2, 2, 7});
  m.insert_at(1, ds::Triple{1, 0, 2});           // ["insert_at", 1, [1,0,2]] -> null
  EXPECT_EQ(snapshot(m), (std::vector<TripleView>{{0, 1, 5}, {1, 0, 2}, {2, 2, 7}}));
  ds::Triple removed = m.remove_at(1);           // ["remove_at", 1] -> [1,0,2]
  EXPECT_EQ(removed.row, 1);
  EXPECT_EQ(removed.col, 0);
  EXPECT_EQ(removed.value, 2);
  EXPECT_EQ(snapshot(m), (std::vector<TripleView>{{0, 1, 5}, {2, 2, 7}}));
  EXPECT_EQ(m.size(), 2u);                       // ["assert_size", 2]
}

// ---- 矩阵 case 4：insert_at(size, e) 表尾追加（与 append 等价）----
TEST(SparseMatrixTest, MatrixCase4InsertAtTailEqualsAppend) {
  ds::SparseMatrix m;
  m.append(ds::Triple{0, 0, 1});
  m.insert_at(1, ds::Triple{1, 1, 2});  // ["insert_at", 1, [1,1,2]]（i == size：表尾）
  EXPECT_EQ(m.size(), 2u);              // ["assert_size", 2]
  EXPECT_EQ(snapshot(m), (std::vector<TripleView>{{0, 0, 1}, {1, 1, 2}}));
}

// ---- 矩阵 case 5：contains 三元组全等比较真假两分支 ----
TEST(SparseMatrixTest, MatrixCase5Contains) {
  ds::SparseMatrix m;
  m.append(ds::Triple{0, 0, 1});
  m.append(ds::Triple{0, 2, 3});
  EXPECT_TRUE(m.contains(ds::Triple{0, 2, 3}));    // ["contains", [0,2,3]] -> true
  EXPECT_FALSE(m.contains(ds::Triple{0, 2, 9}));   // 值不同 -> false
  EXPECT_FALSE(m.contains(ds::Triple{1, 0, 1}));  // 坐标不同 -> false
  EXPECT_FALSE(m.empty());                         // ["empty"] -> false
}

// ---- 矩阵 case 6：全零矩阵（空表）contains 恒 false，不抛错 ----
TEST(SparseMatrixTest, MatrixCase6ContainsOnEmpty) {
  ds::SparseMatrix m;
  EXPECT_FALSE(m.contains(ds::Triple{0, 0, 1}));  // 空表恒假（契约 §2 #4）
}

// ---- 矩阵 case 7：clear 后可继续 append（形状由内容隐含，无形状可清）----
TEST(SparseMatrixTest, MatrixCase7Clear) {
  ds::SparseMatrix m;
  m.append(ds::Triple{0, 0, 1});
  m.append(ds::Triple{1, 1, 2});
  m.clear();
  EXPECT_EQ(m.size(), 0u);                          // ["assert_size", 0]
  EXPECT_EQ(snapshot(m), (std::vector<TripleView>{}));  // ["assert_items", []]
  EXPECT_TRUE(m.empty());                            // ["empty"] -> true
  m.append(ds::Triple{0, 0, 9});                     // clear 后可继续 append
  EXPECT_EQ(m.size(), 1u);
  EXPECT_EQ(snapshot(m), (std::vector<TripleView>{{0, 0, 9}}));
}

// ---- 矩阵 case 8：空表 get_at(0) → error BOUNDS ----
TEST(SparseMatrixTest, MatrixCase8GetAtOnEmptyThrowsBounds) {
  ds::SparseMatrix m;
  try {
    (void)m.get_at(0);
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.BOUNDS")) << "message: " << ex.what();
  }
  EXPECT_EQ(m.size(), 0u);  // fail before mutate：抛错后状态不变
}

// ---- 矩阵 case 9：remove_at 越界（i == size）→ error BOUNDS ----
TEST(SparseMatrixTest, MatrixCase9RemoveAtOutOfBoundsThrows) {
  ds::SparseMatrix m;
  m.append(ds::Triple{0, 0, 1});
  try {
    (void)m.remove_at(1);
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.BOUNDS")) << "message: " << ex.what();
  }
  EXPECT_EQ(m.size(), 1u);  // fail before mutate：抛错后状态不变
  EXPECT_EQ(m.get_at(0).value, 1);
}

// ---- 矩阵 case 10：insert_at 越界（i > size）→ error BOUNDS ----
TEST(SparseMatrixTest, MatrixCase10InsertAtOutOfBoundsThrows) {
  ds::SparseMatrix m;
  try {
    m.insert_at(2, ds::Triple{0, 0, 1});  // 空表上 i == 2 > size == 0
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.BOUNDS")) << "message: " << ex.what();
  }
  EXPECT_EQ(m.size(), 0u);  // fail before mutate：抛错后状态不变
}

// ---- 矩阵 case 11：get_at 负下标 → error INVALID ----
TEST(SparseMatrixTest, MatrixCase11GetAtNegativeThrowsInvalid) {
  ds::SparseMatrix m;
  try {
    (void)m.get_at(-1);
    FAIL() << "expected std::invalid_argument";
  } catch (const std::invalid_argument& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.INVALID")) << "message: " << ex.what();
  }
  EXPECT_EQ(m.size(), 0u);
}

// ---- 矩阵 case 12：insert_at 负下标 → error INVALID ----
TEST(SparseMatrixTest, MatrixCase12InsertAtNegativeThrowsInvalid) {
  ds::SparseMatrix m;
  try {
    m.insert_at(-1, ds::Triple{0, 0, 1});
    FAIL() << "expected std::invalid_argument";
  } catch (const std::invalid_argument& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.INVALID")) << "message: " << ex.what();
  }
  EXPECT_EQ(m.size(), 0u);
}

// ---- 矩阵 case 13：append 重复坐标 → error INVALID（不大于表尾 = 重复/乱序）----
TEST(SparseMatrixTest, MatrixCase13AppendDuplicateThrowsInvalid) {
  ds::SparseMatrix m;
  m.append(ds::Triple{0, 0, 1});
  try {
    m.append(ds::Triple{0, 0, 2});  // (0,0) 不严格大于表尾 (0,0)：重复坐标
    FAIL() << "expected std::invalid_argument";
  } catch (const std::invalid_argument& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.INVALID")) << "message: " << ex.what();
  }
  EXPECT_EQ(m.size(), 1u);  // fail before mutate：抛错后三元组序列不变
  EXPECT_EQ(m.get_at(0).value, 1);
}

// ---- 矩阵 case 14：append 零值三元组 → error INVALID（零元不进三元组表）----
TEST(SparseMatrixTest, MatrixCase14AppendZeroValueThrowsInvalid) {
  ds::SparseMatrix m;
  m.append(ds::Triple{0, 0, 1});
  try {
    m.append(ds::Triple{0, 0, 0});  // value == 0：零元隐含不存
    FAIL() << "expected std::invalid_argument";
  } catch (const std::invalid_argument& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.INVALID")) << "message: " << ex.what();
  }
  EXPECT_EQ(m.size(), 1u);
}

// ---- 矩阵 case 15：append 乱序（不大于表尾）→ error INVALID ----
TEST(SparseMatrixTest, MatrixCase15AppendOutOfOrderThrowsInvalid) {
  ds::SparseMatrix m;
  m.append(ds::Triple{1, 1, 5});
  try {
    m.append(ds::Triple{0, 2, 3});  // (0,2) < 表尾 (1,1)：字典序乱序
    FAIL() << "expected std::invalid_argument";
  } catch (const std::invalid_argument& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.INVALID")) << "message: " << ex.what();
  }
  EXPECT_EQ(m.size(), 1u);
}

// ---- 矩阵 case 16：set_at 零值替换 → error INVALID（替换后违反不变量）----
TEST(SparseMatrixTest, MatrixCase16SetAtZeroValueThrowsInvalid) {
  ds::SparseMatrix m;
  m.append(ds::Triple{0, 0, 1});
  try {
    m.set_at(0, ds::Triple{0, 0, 0});  // value == 0：替换后违反 §2 #3
    FAIL() << "expected std::invalid_argument";
  } catch (const std::invalid_argument& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.INVALID")) << "message: " << ex.what();
  }
  EXPECT_EQ(m.size(), 1u);  // fail before mutate：抛错后三元组序列不变
  EXPECT_EQ(m.get_at(0).value, 1);
}

// ---- 补充 error 场景：append 负坐标 / set_at 乱序与越界（矩阵门禁外补全）----
TEST(SparseMatrixTest, AdditionalInvalidPaths) {
  ds::SparseMatrix m;
  try {
    m.append(ds::Triple{-1, 0, 1});  // row < 0：坐标非负违反 §2 #3
    FAIL() << "expected std::invalid_argument";
  } catch (const std::invalid_argument& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.INVALID"));
  }
  try {
    m.append(ds::Triple{0, -2, 1});  // col < 0
    FAIL() << "expected std::invalid_argument";
  } catch (const std::invalid_argument& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.INVALID"));
  }
  EXPECT_EQ(m.size(), 0u);

  m.append(ds::Triple{0, 0, 1});
  m.append(ds::Triple{1, 1, 2});
  try {
    m.set_at(0, ds::Triple{2, 2, 9});  // 替换后 (2,2) 不小于后继 (1,1)：乱序
    FAIL() << "expected std::invalid_argument";
  } catch (const std::invalid_argument& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.INVALID"));
  }
  EXPECT_EQ(m.get_at(0).value, 1);  // fail before mutate：原三元组未变
  try {
    m.set_at(2, ds::Triple{0, 0, 9});  // i == size 越界（合法域 [0, size-1]）
    FAIL() << "expected std::out_of_range";
  } catch (const std::out_of_range& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.BOUNDS"));
  }
  // 合法替换：与前后邻居字典序严格递增（同行升列）。
  m.set_at(1, ds::Triple{1, 3, 7});
  EXPECT_EQ(snapshot(m), (std::vector<TripleView>{{0, 0, 1}, {1, 3, 7}}));
}

// ---- 补充：insert_at 乱序/重复（不处于字典序邻域）→ error INVALID ----
TEST(SparseMatrixTest, InsertAtOrderViolationThrowsInvalid) {
  ds::SparseMatrix m;
  m.append(ds::Triple{0, 1, 5});
  m.append(ds::Triple{2, 2, 7});
  try {
    m.insert_at(1, ds::Triple{2, 2, 9});  // 与后继 (2,2) 重复坐标
    FAIL() << "expected std::invalid_argument";
  } catch (const std::invalid_argument& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.INVALID"));
  }
  try {
    m.insert_at(1, ds::Triple{0, 0, 9});  // 不大于前驱 (0,1)：乱序
    FAIL() << "expected std::invalid_argument";
  } catch (const std::invalid_argument& ex) {
    EXPECT_TRUE(message_has(ex, "dslib.INVALID"));
  }
  EXPECT_EQ(m.size(), 2u);  // fail before mutate：抛错后三元组序列不变
  EXPECT_EQ(snapshot(m), (std::vector<TripleView>{{0, 1, 5}, {2, 2, 7}}));
}

// ---- 契约 §2 不变量 2：任意操作序列后字典序严格递增保持 ----
TEST(SparseMatrixTest, InvariantStrictLexicographicOrder) {
  ds::SparseMatrix m;
  m.append(ds::Triple{0, 0, 1});
  m.append(ds::Triple{0, 2, 2});
  m.append(ds::Triple{1, 0, 3});
  m.insert_at(0, ds::Triple{0, 1, 9});   // 头插：严格小于原表头 (0,2) 的坐标
  m.insert_at(4, ds::Triple{3, 3, 4});   // 表尾追加：严格大于表尾 (1,0)
  EXPECT_EQ(snapshot(m), (std::vector<TripleView>{{0, 0, 1}, {0, 1, 9}, {0, 2, 2},
                                                 {1, 0, 3}, {3, 3, 4}}));
  (void)m.remove_at(1);  // 删中间项不破坏其余项的严格递增
  EXPECT_EQ(snapshot(m), (std::vector<TripleView>{{0, 0, 1}, {0, 2, 2},
                                                 {1, 0, 3}, {3, 3, 4}}));
}

// ---- 契约 §5 示例：3×3 矩阵含 (0,1)=5、(2,0)=3 → [[0,1,5],[2,0,3]] ----
TEST(SparseMatrixTest, CanonicalOrderExample) {
  ds::SparseMatrix m;
  m.append(ds::Triple{0, 1, 5});
  m.append(ds::Triple{2, 0, 3});
  EXPECT_EQ(snapshot(m), (std::vector<TripleView>{{0, 1, 5}, {2, 0, 3}}));  // §5
}

// ---- 契约 §3：值语义深拷贝，副本互不影响 ----
TEST(SparseMatrixTest, ValueSemanticsDeepCopy) {
  ds::SparseMatrix a;
  a.append(ds::Triple{0, 0, 1});
  a.append(ds::Triple{1, 1, 2});
  ds::SparseMatrix b = a;  // 拷贝构造：三元组深拷贝
  b.append(ds::Triple{2, 2, 3});
  EXPECT_EQ(a.size(), 2u);
  EXPECT_EQ(b.size(), 3u);

  ds::SparseMatrix c;
  c = a;  // 拷贝赋值
  EXPECT_EQ(c.size(), 2u);
  (void)c.remove_at(0);
  EXPECT_EQ(a.size(), 2u);  // 原表不受副本变更影响
  EXPECT_EQ(a.get_at(0).value, 1);
}

// ---- 契约 §3：新构造的稀疏矩阵 size()==0 且 empty()（五语言初值一致）----
TEST(SparseMatrixTest, InitialState) {
  ds::SparseMatrix m;
  EXPECT_EQ(m.size(), 0u);
  EXPECT_TRUE(m.empty());
}

// ---- 契约 §6：SPEC_ID 与矩阵 spec_version 对账（开发文档 §3.4）----
TEST(SparseMatrixTest, SpecIdMatchesMatrix) {
  EXPECT_STREQ(ds::SparseMatrix::SPEC_ID, "dslib.sparsematrix@1");
}

// ---- snapshot 取规范顺序不改动原表 ----
TEST(SparseMatrixTest, SnapshotDoesNotMutateSource) {
  ds::SparseMatrix m;
  m.append(ds::Triple{0, 0, 1});
  EXPECT_EQ(snapshot(m), (std::vector<TripleView>{{0, 0, 1}}));
  EXPECT_EQ(m.size(), 1u);  // 原表未被快照操作改动
}
