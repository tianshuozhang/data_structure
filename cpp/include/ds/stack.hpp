// ds::Stack<T> — 栈（LIFO 受限线性表），dslib 五语言参考实现之 C++ 版。
//
// 教材对应（契约 spec/containers/stack.md §1）：
//   - 严蔚敏《数据结构（C 语言版）》§3.1 抽象数据类型栈的定义、§3.2 栈的应用
//     （数制转换 / 括号匹配）、§3.4 队列（对照阅读）。
//   - 王道《数据结构考研复习指导》第 3 章栈和队列，3.1 栈（约 P57 起）：
//     顺序栈与链栈基本操作。
//
// 0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
//   教材伪码中栈顶指针采用 1-based 下标（如 top==0 表示空栈、S[top] 为栈顶），
//   本库内部存储一律 0-based：栈顶恒为内部序列的最后一个元素（下标 size-1），
//   空栈判定即「内部序列长度为 0」，不使用教材的 top==0 哨兵约定。
//
// 复杂度表（与契约 §4 逐条一致；顺序载体按均摊）：
//   | 方法     | best | avg  | worst | space | 备注                         |
//   |----------|------|------|-------|-------|------------------------------|
//   | push     | O(1) | O(1) | O(1)  | O(1)  | 顺序实现按均摊（扩摊薄）     |
//   | pop      | O(1) | O(1) | O(1)  | O(1)  |                              |
//   | top      | O(1) | O(1) | O(1)  | O(1)  |                              |
//   | size     | O(1) | O(1) | O(1)  | O(1)  |                              |
//   | empty    | O(1) | O(1) | O(1)  | O(1)  |                              |
//   | clear    | O(1) | O(n) | O(n)  | O(1)  | 顺序载体：元素析构遍历 O(n)  |
//
// 存储载体（契约 §1：载体是实现细节，本实现选顺序存储）：
//   内部用 std::vector<T> 作顺序载体，栈顶即 vector 末尾元素；push 的 O(1) 为
//   均摊（vector 偶发扩容），与链式严格 O(1) 的均摊承诺一致（契约 §1）。
//   push/pop/top 的语义仍严格按栈契约，vector 的其他能力不外泄。
//
// 契约：spec/containers/stack.md @ spec_version 1（SPEC_ID 见类内常量）。

#pragma once

#include <cstddef>   // std::size_t
#include <stdexcept>  // std::out_of_range（errors.json: EMPTY 的 cpp 映射）
#include <vector>     // 顺序载体

namespace ds {

// 教学实现：行为全部对契约 stack.md §4 六方法；错误码见 spec/errors.json。
// 状态不变量（契约 §2）在本类的对应物：
//   1. size() == items_.size()（规模即载体长度，直接对应物）；
//   2. 栈顶 = items_ 末尾元素；
//   3. empty() == (size() == 0)，空栈 top()/pop() 抛 dslib.EMPTY；
//   4. 抛错路径不改任何状态（fail before mutate，见 pop/top 的先检查后变更）。
template <typename T> class Stack {
public:
  // 与测试矩阵 spec/tests/stack.json 头部 spec_version 对账（开发文档 §3.4）。
  static constexpr const char* SPEC_ID = "dslib.stack@1";

  // 构造空栈（契约 §3：默认值语义；拷贝构造/赋值为元素深拷贝，由载体自然获得）。
  Stack() = default;

  // 压栈：e 成为新栈顶，size 增 1。均摊 O(1)（vector 偶发扩容摊薄）。
  // 前置条件：无；错误行为：无（本版不定义容量上限，契约 §4 #1）。
  void push(const T& e) { items_.push_back(e); }

  // 出栈：移除栈顶元素并「返回被移除元素」，size 减 1。O(1)。
  // 前置条件：栈非空；空栈抛 std::out_of_range，消息含 "dslib.EMPTY"。
  // 先检查后变更：抛错路径下 size 与元素序列保持不变（fail before mutate）。
  T pop() {
    if (empty()) {
      throw std::out_of_range("dslib.EMPTY: pop from empty stack");
    }
    T e = items_.back();  // 先取出被移除元素（元素在变更载体前离开栈顶）
    items_.pop_back();
    return e;
  }

  // 只读栈顶：返回 items_ 末尾元素的 const 引用，不改状态。O(1)。
  // 前置条件：栈非空；空栈抛 std::out_of_range，消息含 "dslib.EMPTY"。
  // 注意：本方法存在抛错路径，故不能标 noexcept（只读观测的 size/empty 才是纯 noexcept）。
  const T& top() const {
    if (empty()) {
      throw std::out_of_range("dslib.EMPTY: top from empty stack");
    }
    return items_.back();
  }

  // 元素个数。O(1)。只读观测，noexcept（契约 §2 不变量 1 的直接对应物）。
  std::size_t size() const noexcept { return items_.size(); }

  // 空返回真，否则假。O(1)。只读观测，noexcept（契约 §2 不变量 3）。
  bool empty() const noexcept { return items_.empty(); }

  // 清空全部元素，size == 0。O(1)/O(n)：顺序载体按元素析构遍历（契约 §4 #6）。
  void clear() { items_.clear(); }

private:
  // 顺序载体：栈底在 vector 头、栈顶在 vector 尾（规范顺序 = 栈底→栈顶，契约 §5）。
  std::vector<T> items_;
};

}  // namespace ds
