// ds::SeqList<T> — 顺序表（线性表的顺序存储实现），dslib 五语言参考实现之 C++ 版。
//
// 教材对应（契约 spec/containers/seqlist.md §1）：
//   - 严蔚敏《数据结构（C 语言版）》§2.2 线性表的顺序表示和实现
//     （顺序表定义、InsertList/DeleteList 伪码、插入/删除的元素移动代价分析）。
//   - 王道《数据结构考研复习指导》第 2 章线性表，2.2 顺序表（约 P38 起）：
//     按位插入/删除、按值查找（LocateElem，即本契约 contains 的谓词化版本）。
//
// 0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
//   教材伪码为 1-based 下标（第 i 个元素记 L.elem[i-1]，ListInsert 的合法
//   i 为 [1, n+1]），本库公开方法一律 0-based：合法读/写/删下标为
//   [0, size-1]，合法插入下标为 [0, size]（i==0 头插、i==size 尾插）。
//   使用教材例题时下标须整体减一。
//
// 复杂度表（与契约 §4 逐条一致；「移动元素次数」即教材的代价分析对象）：
//   | 方法       | best | avg  | worst | space | 备注                                     |
//   |------------|------|------|-------|-------|------------------------------------------|
//   | get_at     | O(1) | O(1) | O(1)  | O(1)  | 下标直接寻址（顺序存储独有优势）         |
//   | set_at     | O(1) | O(1) | O(1)  | O(1)  |                                          |
//   | insert_at  | O(1) | O(n) | O(n)  | O(1)  | 移动 size-i 个元素；i==size 时 0 次移动   |
//   | remove_at  | O(1) | O(n) | O(n)  | O(1)  | 移动 size-1-i 个元素                     |
//   | append     | O(1) | O(1) | O(n)  | O(1)  | best/avg 按均摊（vector 倍增扩容摊薄）   |
//   | contains   | O(1) | O(n) | O(n)  | O(1)  | 顺序扫描（LocateElem 谓词化）             |
//   | size       | O(1) | O(1) | O(1)  | O(1)  |                                          |
//   | empty      | O(1) | O(1) | O(1)  | O(1)  |                                          |
//   | clear      | O(1) | O(n) | O(n)  | O(1)  | 顺序载体：元素析构遍历 O(n)               |
//
// 存储载体（契约 §1：载体是实现细节，扩容策略为实现自由度）：
//   内部用 std::vector<T> 作连续存储载体：vector 的倍增扩容恰好满足契约
//   「append 均摊 O(1)」的承诺；vector 下标本即 0-based，与公开下标语义同构。
//   vector 的其他能力（reserve/迭代器等）不外泄（契约 §4 方法集封闭）。
//
// 契约：spec/containers/seqlist.md @ spec_version 1（SPEC_ID 见类内常量）。

#pragma once

#include <cstddef>    // std::size_t
#include <stdexcept>  // std::out_of_range / std::invalid_argument（errors.json 映射）
#include <vector>     // 顺序载体

namespace ds {

// 教学实现：行为全部对契约 seqlist.md §4 九方法；错误码见 spec/errors.json。
// 状态不变量（契约 §2）在本类的对应物：
//   1. size() == items_.size()（规模即载体长度，直接对应物）；
//   2. 对任意合法 i：get_at(i) == items_[i]（元素唯一规范顺序即下标正序，契约 §5）；
//   3. empty() == (size() == 0)；空表 get_at/set_at/remove_at 必抛错，
//      contains 恒返回 false 不抛错；
//   4. 抛错路径不改任何状态（fail before mutate，各方法先检查后变更）。
template <typename T> class SeqList {
public:
  // 与测试矩阵 spec/tests/seqlist.json 头部 spec_version 对账（开发文档 §3.4）。
  static constexpr const char* SPEC_ID = "dslib.seqlist@1";

  // 构造空表（契约 §3：默认值语义；拷贝构造/赋值为元素深拷贝，由载体自然获得）。
  SeqList() = default;

  // 只读返回下标 i 的元素，不改状态。O(1)。
  // 前置条件：i ∈ [0, size-1]；i > size-1 抛 std::out_of_range（dslib.BOUNDS）、
  // i < 0 抛 std::invalid_argument（dslib.INVALID），消息含对应错误码字符串。
  const T& get_at(int i) const {
    check_read_index(i);
    return items_[static_cast<std::size_t>(i)];
  }

  // 下标 i 的元素替换为 e，size 不变。O(1)。
  // 前置条件与错误行为同 get_at（BOUNDS/INVALID 按下标过界方向区分）；
  // 先检查后改写（fail before mutate）。
  void set_at(int i, const T& e) {
    check_read_index(i);
    items_[static_cast<std::size_t>(i)] = e;
  }

  // 插入：e 成为新下标 i 的元素，原 [i, size-1] 各右移一位，size 增 1。
  // O(1)/O(n)/O(n)：移动 size-i 个元素（教材按位插入的移动代价分析）。
  // 前置条件：i ∈ [0, size]（含两端：i==0 头插、i==size 尾插，与 append 等价）；
  // i > size 抛 BOUNDS、i < 0 抛 INVALID；先检查后变更。
  void insert_at(int i, const T& e) {
    check_insert_index(i);
    // i == size 时迭代器恰为 end()，即尾插（best：0 次移动，契约 §4 #3）。
    items_.insert(items_.begin() + i, e);
  }

  // 删除：移除下标 i 的元素并「返回被移除元素」，其右元素各左移一位，size 减 1。
  // O(1)/O(n)/O(n)：移动 size-1-i 个元素（教材按位删除的移动代价分析）。
  // 前置条件：i ∈ [0, size-1]；越界（含空表任何 i）抛 BOUNDS、负数抛 INVALID；
  // 先检查后变更（fail before mutate）。
  T remove_at(int i) {
    check_read_index(i);
    // 先取出被移除元素（元素在变更载体前离开顺序表），再左移搬移。
    T e = items_[static_cast<std::size_t>(i)];
    items_.erase(items_.begin() + i);
    return e;
  }

  // 追加：e 成为新末尾元素，size 增 1。均摊 O(1)（vector 倍增扩容摊薄，
  // 单次扩容最坏 O(n)，均摊进本操作的复杂度承诺，契约 §4 #5）。
  // 前置条件：无；错误行为：无（本版不定义容量上限）。
  // 与 insert_at(size, e) 语义等价（契约 §4 补充约定）。
  void append(const T& e) { items_.push_back(e); }

  // 按值查找（LocateElem 的谓词化）：存在与 e 相等的元素返回真，否则假。
  // O(1)/O(n)/O(n)：顺序扫描；空表恒 false，不抛错。
  bool contains(const T& e) const {
    for (const T& x : items_) {
      if (x == e) {
        return true;
      }
    }
    return false;
  }

  // 元素个数。O(1)。只读观测，noexcept（契约 §2 不变量 1 的直接对应物）。
  std::size_t size() const noexcept { return items_.size(); }

  // 空返回真，否则假。O(1)。只读观测，noexcept（契约 §2 不变量 3）。
  bool empty() const noexcept { return items_.empty(); }

  // 清空全部元素，size == 0。O(1)/O(n)：顺序载体按元素析构遍历（契约 §4 #9）。
  void clear() { items_.clear(); }

private:
  // 读/写/删类合法下标 [0, size-1] 的统一前置检查（fail before mutate 的入口）。
  // 越界（i > size-1，含空表任何 i）→ BOUNDS（std::out_of_range）；
  // 负参数 → INVALID（std::invalid_argument）；消息含 "dslib.<CODE>"（errors.json）。
  void check_read_index(int i) const {
    if (i < 0) {
      throw std::invalid_argument("dslib.INVALID: negative index in SeqList");
    }
    if (i >= static_cast<int>(items_.size())) {
      throw std::out_of_range("dslib.BOUNDS: index out of range in SeqList");
    }
  }

  // 插入类合法下标 [0, size] 的统一前置检查（i == size 合法：尾插）。
  void check_insert_index(int i) const {
    if (i < 0) {
      throw std::invalid_argument("dslib.INVALID: negative index in SeqList");
    }
    if (i > static_cast<int>(items_.size())) {
      throw std::out_of_range("dslib.BOUNDS: index out of range in SeqList");
    }
  }

  // 顺序载体：规范顺序即下标正序（契约 §5），元素在连续存储中物理相邻。
  std::vector<T> items_;
};

}  // namespace ds
