// ds::Queue<T> — 队列（FIFO 受限线性表），dslib 五语言参考实现之 C++ 版。
//
// 教材对应（契约 spec/containers/queue.md §1）：
//   - 严蔚敏《数据结构（C 语言版）》§3.4 队列（抽象数据类型队列的定义、
//     链队列与循环队列）。
//   - 王道《数据结构考研复习指导》第 3 章栈和队列，3.2 队列（约 P64 起）：
//     队列的基本操作、循环队列与链式存储。
//
// 0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
//   教材伪码为 1-based 下标（如循环队列 front/rear 的 1-based 环绕取模），
//   本库队列无下标类公开方法，此差异仅体现在内部载体下标本就 0-based。
//
// 复杂度表（与契约 §4 逐条一致；顺序实现按均摊）：
//   | 方法    | best | avg  | worst | space | 备注                              |
//   |---------|------|------|-------|-------|-----------------------------------|
//   | enqueue | O(1) | O(1) | O(1)  | O(1)  | 顺序实现按均摊（std::deque 分摊摊薄）|
//   | dequeue | O(1) | O(1) | O(1)  | O(1)  |                                  |
//   | front   | O(1) | O(1) | O(1)  | O(1)  |                                  |
//   | size    | O(1) | O(1) | O(1)  | O(1)  |                                  |
//   | empty   | O(1) | O(1) | O(1)  | O(1)  |                                  |
//   | clear   | O(1) | O(n) | O(n)  | O(1)  | 元素析构遍历 O(n)                |
//
// 存储载体（契约 §1：载体是实现细节，只约束行为不指定载体）：
//   教材 §3.4 的循环队列（顺序载体、front/rear 环绕取模、判空判满技巧）是
//   数据结构课的经典教学内容，但本实现选用现成载体 std::deque<T>：
//     - deque 两端操作均为 O(1)（均摊），头删尾插恰好是队列的两个端点；
//     - 教材循环数组的「牺牲一个格子判满」等内部技巧不进入行为契约
//       （契约 §1 明示），故载体替换不影响任何可观测行为；
//     - 教材循环队列的完整实现留作 examples/ 演示（教学赛道交付物）。
//   std::deque 的其余能力（中插/随机访问）不外泄，公开 API 严格六方法。
//
// 契约：spec/containers/queue.md @ spec_version 1（SPEC_ID 见类内常量）。

#pragma once

#include <cstddef>   // std::size_t
#include <deque>     // 顺序载体（两端 O(1)，头删尾插即队列两端）
#include <stdexcept>  // std::out_of_range（errors.json: EMPTY 的 cpp 映射）

namespace ds {

// 教学实现：行为全部对契约 queue.md §4 六方法；错误码见 spec/errors.json。
// 状态不变量（契约 §2）在本类的对应物：
//   1. size() == items_.size()（规模即载体长度，直接对应物）；
//   2. 队头 = items_. 首元素（规范顺序 = 队头→队尾，契约 §5）；
//   3. empty() == (size() == 0)，空队列 front()/dequeue() 抛 dslib.EMPTY；
//   4. 抛错路径不改任何状态（fail before mutate，见 dequeue/front 的先检查后变更）。
template <typename T> class Queue {
public:
  // 与测试矩阵 spec/tests/queue.json 头部 spec_version 对账（开发文档 §3.4）。
  static constexpr const char* SPEC_ID = "dslib.queue@1";

  // 构造空队列（契约 §3：默认值语义；拷贝构造/赋值为元素深拷贝，由载体自然获得）。
  Queue() = default;

  // 入队：e 成为新队尾，size 增 1。均摊 O(1)（deque 偶发分块扩容摊薄）。
  // 前置条件：无；错误行为：无（本版不定义容量上限，契约 §4 #1）。
  void enqueue(const T& e) { items_.push_back(e); }

  // 出队：移除队头元素并「返回被移除元素」，size 减 1。O(1)。
  // 前置条件：队列非空；空队列抛 std::out_of_range，消息含 "dslib.EMPTY"。
  // 先检查后变更：抛错路径下 size 与元素序列保持不变（fail before mutate）。
  T dequeue() {
    if (empty()) {
      throw std::out_of_range("dslib.EMPTY: dequeue from empty queue");
    }
    T e = items_.front();  // 先取出被移除元素（元素在变更载体前离开队头）
    items_.pop_front();
    return e;
  }

  // 只读队头：返回 items_. 首元素的 const 引用，不改状态。O(1)。
  // 前置条件：队列非空；空队列抛 std::out_of_range，消息含 "dslib.EMPTY"。
  // 注意：本方法存在抛错路径，故不能标 noexcept（size/empty 才是纯 noexcept 观测）。
  const T& front() const {
    if (empty()) {
      throw std::out_of_range("dslib.EMPTY: front from empty queue");
    }
    return items_.front();
  }

  // 元素个数。O(1)。只读观测，noexcept（契约 §2 不变量 1 的直接对应物）。
  std::size_t size() const noexcept { return items_.size(); }

  // 空返回真，否则假。O(1)。只读观测，noexcept（契约 §2 不变量 3）。
  bool empty() const noexcept { return items_.empty(); }

  // 清空全部元素，size == 0。O(1)/O(n)：按元素析构遍历（契约 §4 #6）。
  void clear() { items_.clear(); }

private:
  // 顺序载体：队头在 deque 首、队尾在 deque 尾（规范顺序 = 队头→队尾，契约 §5）。
  std::deque<T> items_;
};

}  // namespace ds
