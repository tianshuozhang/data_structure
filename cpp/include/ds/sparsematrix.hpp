// ds::SparseMatrix — 稀疏矩阵（三元组顺序表），dslib 五语言参考实现之 C++ 版。
//
// 教材对应（契约 spec/containers/sparsematrix.md §1）：
//   - 严蔚敏《数据结构（C 语言版）》§5.3 矩阵的压缩存储——§5.3.2 稀疏矩阵
//     （TSMatrix 三元组顺序表：行号/列号/值按行序为主序存放非零元）。
//     §5.2 数组的顺序表示（地址计算基础）；§5.3.1 特殊矩阵不在本契约范围。
//   - 王道《数据结构考研复习指导》（2026 版）第 5 章数组和广义表：5.2 矩阵的
//     压缩存储——5.2.2 稀疏矩阵的压缩存储（三元组表）。
//
// 0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
//   教材 TSMatrix 三元组的行号/列号为 1-based（1 ≤ i ≤ mu、1 ≤ j ≤ nu），
//   本库一律 0-based：row/col 只要求非负（本版无形状上界，契约 §2 #3）。
//   使用教材例题时行号/列号须整体减一。
//
// 裁剪决策注记（契约 §1「词表缺口与裁剪决策」）：
//   - 按位观测按「一维展开下标」处理：get_at(i) 读三元组顺序表第 i 个非零元
//     （i ∈ [0, nnz-1]）；二维封装 get_at(i, j) 双下标语义待词表扩展提案；
//   - 不设形状参数（rows/cols）：本版一律无参构造，行/列号只要求非负，
//     矩阵形状由内容隐含（教学口径：行数 = 最大行号+1、列数 = 最大列号+1）；
//   - 导入靠 append/insert_at 逐三元组构建，读出靠 size/get_at 只读观测
//     （不用任何导入导出方法名——词表无对应）；
//   - 转置等矩阵算法待 M6 算法函数库词表提案，本版不提供；
//   - 值域：三元组值为非零整数（零元隐含不存——稀疏矩阵表示法的根本约定）。
//
// 复杂度表（与契约 §4 逐条一致；「移动项数」即三元组顺序表的搬移代价）：
//   | 方法       | best | avg  | worst | space | 备注                                        |
//   |------------|------|------|-------|-------|---------------------------------------------|
//   | get_at     | O(1) | O(1) | O(1)  | O(1)  | 下标直接寻址（顺序存储独有优势）            |
//   | set_at     | O(1) | O(1) | O(n)  | O(1)  | 邻居校验 O(1)（实现取邻居比较方案）          |
//   | insert_at  | O(1) | O(n) | O(n)  | O(1)  | 移动 size-i 项；i==size 时 0 次移动          |
//   | remove_at  | O(1) | O(n) | O(n)  | O(1)  | 移动 size-1-i 项                             |
//   | append     | O(1) | O(1) | O(1)  | O(1)  | 表尾 O(1) 校验 + vector 均摊扩容            |
//   | contains   | O(1) | O(n) | O(n)  | O(1)  | 顺序扫描（三元组三者皆等的比较）            |
//   | size       | O(1) | O(1) | O(1)  | O(1)  | 返回 nnz（非 rows*cols，见方法注释）        |
//   | empty      | O(1) | O(1) | O(1)  | O(1)  |                                             |
//   | clear      | O(1) | O(n) | O(n)  | O(1)  | 顺序载体：三元组析构遍历 O(n)               |
//
// 契约：spec/containers/sparsematrix.md @ spec_version 1（SPEC_ID 见类内常量）。

#pragma once

#include <cstddef>    // std::size_t
#include <stdexcept>  // std::out_of_range / std::invalid_argument（errors.json 映射）
#include <vector>     // 三元组顺序表载体

namespace ds {

// 三元组（教材 TSMatrix 的 Triple）：row 行号、col 列号（皆 0-based、非负），
// value 非零元值（零元隐含不存）。聚合体：braced init Triple{r, c, v} 可用。
struct Triple {
  int row;
  int col;
  int value;
};

// (row, col) 字典序严格比较（约定 §2 不变量 2 的「行序为主序」排列依据）：
// 先比行号、同行再比列号。供合法性与顺序校验共用（单一事实源）。
inline bool less_rc(const Triple& a, const Triple& b) {
  return a.row != b.row ? a.row < b.row : a.col < b.col;
}

// 教学实现：行为全部对契约 sparsematrix.md §4 九方法；错误码见 spec/errors.json。
// 状态不变量（契约 §2）在本类的对应物：
//   1. size() == items_.size() == 非零元个数 nnz（直接对应物）；
//   2. 三元组按 (row, col) 字典序严格递增（行序为主序，教材 TSMatrix 约定）：
//      对任意相邻 k、k+1 项严格递增 ⇒ 无重复坐标；
//   3. 每个三元组 row ≥ 0、col ≥ 0、value != 0（零元不进三元组表）；
//   4. empty() == (size() == 0)（全零矩阵即空三元组表）；空表上
//      get_at/set_at/remove_at 必抛错，contains 恒 false 不抛错；
//   5. 抛错路径不改任何状态（fail before mutate，先检查后变更）；
//   6. 本版无形状状态（无 rows/cols，契约 §1 裁剪）。
class SparseMatrix {
public:
  // 与测试矩阵 spec/tests/sparsematrix.json 头部 spec_version 对账（开发文档 §3.4）。
  static constexpr const char* SPEC_ID = "dslib.sparsematrix@1";

  // 无参构造全零矩阵（空三元组表，契约 §3：一律无参构造，与矩阵工厂模式
  // 对齐；初始三元组用 append/insert_at 逐个构建）。默认值语义：拷贝构造/
  // 赋值为三元组深拷贝（vector 自然获得）。
  SparseMatrix() = default;

  // 只读返回三元组顺序表第 i 项（一维展开下标，契约 §1 裁剪口径）。
  // O(1)。前置条件：i ∈ [0, size-1]；i > size-1 抛 std::out_of_range
  //（dslib.BOUNDS）、i < 0 抛 std::invalid_argument（dslib.INVALID），
  // 消息含对应错误码字符串。
  const Triple& get_at(int i) const {
    check_read_index(i);
    return items_[static_cast<std::size_t>(i)];
  }

  // 第 i 项三元组被 e 替换，size 不变。O(1)/O(1)/O(n)（实现取邻居比较方案：
  // 与前后邻居各比较一次即 O(1)；契约 §4 #2 如实注明）。
  // 前置条件：i ∈ [0, size-1] 且替换后仍满足 §2 全部不变量（坐标非负、
  // value != 0、与前后邻居字典序严格递增 ⇒ 无重复）。
  // 下标非法同 get_at；替换后违反不变量（含 value == 0）抛
  // std::invalid_argument（dslib.INVALID）；先检查后变更（fail before mutate）。
  void set_at(int i, const Triple& e) {
    check_read_index(i);
    check_triple(e);
    // 曻换项的字典序邻域：前驱（items_[i-1] < e）与后继（e < items_[i+1]）。
    // 校验只与左右邻居比较，替换后整体严格递增由不变量 2 传递保证。
    if (i > 0 && !less_rc(items_[static_cast<std::size_t>(i) - 1], e)) {
      throw std::invalid_argument("dslib.INVALID: triple out of lexicographic order in SparseMatrix");
    }
    if (i < static_cast<int>(items_.size()) - 1 &&
        !less_rc(e, items_[static_cast<std::size_t>(i) + 1])) {
      throw std::invalid_argument("dslib.INVALID: triple out of lexicographic order in SparseMatrix");
    }
    items_[static_cast<std::size_t>(i)] = e;
  }

  // 插入：e 成为三元组表第 i 项，原 [i, size-1] 各右移一位，size 增 1。
  // O(1)/O(n)/O(n)：移动 size-i 项（教材按位插入的移动代价分析）。
  // 前置条件：i ∈ [0, size]（含两端）；e 合法且插入后仍满足 §2 全部不变量
  //（e 与前后邻居字典序严格递增 ⇒ 无重复）。
  // i > size 抛 BOUNDS；i < 0 或 e 非法（负坐标 / 零值 / 乱序或重复）抛
  // INVALID；先检查后变更（fail before mutate）。
  void insert_at(int i, const Triple& e) {
    check_insert_index(i);
    check_triple(e);
    // e 的字典序邻域：严格大于前驱（items_[i-1] < e）、严格小于后继（e < items_[i]）。
    // 严格不等 ⇒ 无重复坐标；整体严格递增由不变量 2 传递保证。
    if (i > 0 && !less_rc(items_[static_cast<std::size_t>(i) - 1], e)) {
      throw std::invalid_argument("dslib.INVALID: triple out of lexicographic order in SparseMatrix");
    }
    if (i < static_cast<int>(items_.size()) && !less_rc(e, items_[static_cast<std::size_t>(i)])) {
      throw std::invalid_argument("dslib.INVALID: triple out of lexicographic order in SparseMatrix");
    }
    // i == size 时迭代器恰为 end()，即表尾追加（best：0 次移动，契约 §4 #3）。
    items_.insert(items_.begin() + i, e);
  }

  // 删除：移除第 i 项三元组并「返回被移除三元组」，其右各项左移一位，size 减 1。
  // O(1)/O(n)/O(n)：移动 size-1-i 项。前置条件：i ∈ [0, size-1]；
  // 越界（含空表任何 i）抛 BOUNDS、负数抛 INVALID；先检查后变更。
  Triple remove_at(int i) {
    check_read_index(i);
    // 先取出被移除三元组（三元组在变更载体前离开顺序表），再左移搬移。
    Triple e = items_[static_cast<std::size_t>(i)];
    items_.erase(items_.begin() + i);
    return e;
  }

  // 表尾追加：e 成为新表尾，size 增 1。O(1) 均摊（表尾 O(1) 校验 + vector
  // 扩容均摊；契约 §4 #5）。前置条件：e 合法（坐标非负、value != 0）且
  // (row, col) 严格大于现有表尾（不大于即乱序或重复）。
  // e 非法抛 std::invalid_argument（dslib.INVALID）：重复坐标 / 零值 / 乱序
  // 三类（契约 §7）；先检查后变更（fail before mutate）。
  // 与 insert_at(size, e) 在 e 合法时语义等价（契约 §4 补充约定）。
  void append(const Triple& e) {
    check_triple(e);
    if (!items_.empty() && !less_rc(items_.back(), e)) {
      // 不严格大于表尾：或与表尾重复坐标，或字典序乱序——统一 INVALID。
      throw std::invalid_argument("dslib.INVALID: triple not strictly after the last one in SparseMatrix");
    }
    items_.push_back(e);
  }

  // 按值查找：表中存在与 e 完全相等（row、col、value 三者皆等）的三元组
  // 返回真，否则假。O(1)/O(n)/O(n)：顺序扫描；空表恒 false，不抛错（§2 #4）。
  bool contains(const Triple& e) const {
    for (const Triple& x : items_) {
      if (x.row == e.row && x.col == e.col && x.value == e.value) {
        return true;
      }
    }
    return false;
  }

  // 非零元个数 nnz。O(1)。只读观测，noexcept（契约 §2 #1 的直接对应物）。
  // 注意：返回的是三元组表长（教材矩阵「元素个数」= rows*cols 不在此——
  // 本版无形状状态，两个「个数」的区分即三元组表的根本约定，契约 §4 #7）。
  std::size_t size() const noexcept { return items_.size(); }

  // 全零矩阵（非零元个数为 0）返回真，否则假。O(1)。noexcept（契约 §2 #4）。
  bool empty() const noexcept { return items_.empty(); }

  // 清空全部三元组，size == 0（全零矩阵）。O(1)/O(n)：顺序载体按项析构遍历
  //（契约 §4 #9；本版无形状状态，无形状可清）。
  void clear() { items_.clear(); }

private:
  // 读/写/删类合法下标 [0, size-1] 的统一前置检查（fail before mutate 的入口）。
  // 越界（i > size-1，含空表任何 i）→ BOUNDS（std::out_of_range）；
  // 负参数 → INVALID（std::invalid_argument）；消息含 "dslib.<CODE>"（errors.json）。
  void check_read_index(int i) const {
    if (i < 0) {
      throw std::invalid_argument("dslib.INVALID: negative index in SparseMatrix");
    }
    if (i >= static_cast<int>(items_.size())) {
      throw std::out_of_range("dslib.BOUNDS: index out of range in SparseMatrix");
    }
  }

  // 插入类合法下标 [0, size] 的统一前置检查（i == size 合法：表尾追加）。
  void check_insert_index(int i) const {
    if (i < 0) {
      throw std::invalid_argument("dslib.INVALID: negative index in SparseMatrix");
    }
    if (i > static_cast<int>(items_.size())) {
      throw std::out_of_range("dslib.BOUNDS: index out of range in SparseMatrix");
    }
  }

  // 三元组内容合法性的统一前置检查（§2 不变量 3）：坐标非负、value != 0。
  //（字典序与无重复的位置相关性由各调用点对邻居比较，无法在此静态判定。）
  void check_triple(const Triple& e) const {
    if (e.row < 0 || e.col < 0) {
      throw std::invalid_argument("dslib.INVALID: negative coordinate in SparseMatrix");
    }
    if (e.value == 0) {
      throw std::invalid_argument("dslib.INVALID: zero value is not stored in SparseMatrix");
    }
  }

  // 三元组顺序表载体（教材 TSMatrix 的 data[] 数组 + tu 表长对应物）：
  // 规范顺序即 (row, col) 字典序严格递增（契约 §5，行序为主序），
  // 由 append/insert_at/set_at 的邻居校验共同维持（§2 不变量 2）。
  std::vector<Triple> items_;
};

}  // namespace ds
