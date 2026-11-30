// ds::Deque<T> — 双端队列（两端受限插入/删除的线性表），dslib 五语言实现之 C++ 版。
//
// 教材对应（契约 spec/containers/deque.md §1）：
//   - 严蔚敏《数据结构（C 语言版）》§3.4 队列（双端队列为队列的拓展形态，
//     对照阅读其队列定义与受限讨论）。
//   - 王道《数据结构考研复习指导》第 3 章栈和队列，3.2 队列
//     （双端队列/受限双端队列考点，约 P64 起）。
//
// 0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
//   教材伪码为 1-based 下标（如循环数组版 Q[1..m]），本库内部一律 0-based：
//   本实现以 std::deque<T> 为载体，下标语义由载体内部承担（实现细节不外泄），
//   规范顺序（头→尾，契约 §5）即载体首元素→末元素，不存在教材的 1-based 哨兵位。
//
// 复杂度表（与契约 §4 逐条一致）：
//   | 方法        | best | avg  | worst | space | 备注                        |
//   |-------------|------|------|-------|-------|-----------------------------|
//   | push_front  | O(1) | O(1) | O(1)  | O(1)  |                             |
//   | push_back   | O(1) | O(1) | O(1)  | O(1)  |                             |
//   | pop_front   | O(1) | O(1) | O(1)  | O(1)  |                             |
//   | pop_back    | O(1) | O(1) | O(1)  | O(1)  |                             |
//   | size        | O(1) | O(1) | O(1)  | O(1)  |                             |
//   | empty       | O(1) | O(1) | O(1)  | O(1)  |                             |
//   | clear       | O(1) | O(n) | O(n)  | O(1)  | 元素析构遍历 O(n)            |
//
// 存储载体与教学说明（契约 §1：载体是实现细节，本契约只约束行为）：
//   教材讨论的双端队列常用循环数组（严蔚敏 §3.4 队列的循环存储）或块状 map
//   （std::deque 内部即分段连续的块数组）。本实现选 std::deque<T> 作载体：
//   两端 push/pop 均为严格 O(1) 复杂度承诺的最直接对应物。
//   教材循环数组版留作 example（后续 examples/ 阶段补环形缓冲教学演示）。
//   载体的其他能力（随机访问等）不外泄，公开 API 严格限于契约 §4 方法集。
//
// 契约：spec/containers/deque.md @ spec_version 1（SPEC_ID 见类内常量）。

#pragma once

#include <cstddef>   // std::size_t
#include <deque>     // 载体（教材循环数组版留作 example，见文件头说明）
#include <stdexcept>  // std::out_of_range（errors.json: EMPTY 的 cpp 映射）

namespace ds {

// 教学实现：行为全部对契约 deque.md §4 七方法；错误码见 spec/errors.json。
// 本版不提供 front/back 只读观测（契约 §4 裁定：词表未为双端行提供 back，
// 两端观测语义由 pop_front / pop_back 返回值承载，实现不得擅自补齐）。
// 状态不变量（契约 §2）在本类的对应物：
//   1. size() == items_.size()（规模即载体长度，直接对应物）；
//   2. 规范顺序（头→尾）= 载体首元素→末元素；pop_front 移除首元素、
//      pop_back 移除末元素；
//   3. empty() == (size() == 0)，空队列 pop_front/pop_back 抛 dslib.EMPTY；
//   4. 抛错路径不改任何状态（fail before mutate，见两个 pop 的先检查后变更）。
template <typename T> class Deque {
public:
  // 与测试矩阵 spec/tests/deque.json 头部 spec_version 对账（开发文档 §3.4）。
  static constexpr const char* SPEC_ID = "dslib.deque@1";

  // 构造空队列（契约 §3：默认值语义；拷贝构造/赋值为元素深拷贝，由载体自然获得）。
  Deque() = default;

  // 头端压入：e 成为规范顺序（头→尾）的第一个元素，size 增 1。O(1)。
  // 前置条件：无；错误行为：无（本版不定义容量上限错误，契约 §4 #1）。
  void push_front(const T& e) { items_.push_front(e); }

  // 尾端压入：e 成为规范顺序的最后一个元素，size 增 1。O(1)。
  // 前置条件：无；错误行为：无（契约 §4 #2）。
  void push_back(const T& e) { items_.push_back(e); }

  // 头端弹出：移除规范顺序第一个元素并「返回被移除元素」，size 减 1。O(1)。
  // 前置条件：队列非空；空队列抛 std::out_of_range，消息含 "dslib.EMPTY"。
  // 先检查后变更：抛错路径下 size 与元素序列保持不变（fail before mutate）。
  // 头端观测语义由本返回值承载（契约 §4 裁定：不提供 front 只读观测）。
  T pop_front() {
    if (empty()) {
      throw std::out_of_range("dslib.EMPTY: pop_front from empty deque");
    }
    T e = items_.front();  // 先取出被移除元素（元素在变更载体前离开队列）
    items_.pop_front();
    return e;
  }

  // 尾端弹出：移除规范顺序最后一个元素并「返回被移除元素」，size 减 1。O(1)。
  // 前置条件：队列非空；空队列抛 std::out_of_range，消息含 "dslib.EMPTY"。
  // 先检查后变更（fail before mutate）。
  // 尾端观测语义由本返回值承载（契约 §4 裁定：不提供 back 只读观测）。
  T pop_back() {
    if (empty()) {
      throw std::out_of_range("dslib.EMPTY: pop_back from empty deque");
    }
    T e = items_.back();  // 先取出被移除元素（元素在变更载体前离开队列）
    items_.pop_back();
    return e;
  }

  // 元素个数。O(1)。只读观测，noexcept（契约 §2 不变量 1 的直接对应物）。
  std::size_t size() const noexcept { return items_.size(); }

  // 空返回真，否则假。O(1)。只读观测，noexcept（契约 §2 不变量 3）。
  bool empty() const noexcept { return items_.empty(); }

  // 清空全部元素，size == 0。O(1)/O(n)：按元素析构遍历（契约 §4 #7）。
  void clear() { items_.clear(); }

private:
  // 载体：规范顺序（头→尾）= std::deque 首→末（契约 §5）。
  // 教材循环数组版留作 example，见文件头「存储载体与教学说明」。
  std::deque<T> items_;
};

}  // namespace ds
