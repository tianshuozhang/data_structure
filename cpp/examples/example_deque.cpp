// example_deque — 双端队列教学演示程序（dslib C++ 教学交付物，开发文档 §6）。
//
// 教材对应（与实现头 cpp/include/ds/deque.hpp 同源，契约 spec/containers/deque.md §1）：
//   严蔚敏《数据结构（C 语言版）》§3.4（双端队列为队列的拓展形态，对照阅读）；
//   王道《数据结构考研复习指导》第 3 章 3.2（双端队列/受限双端队列考点，约 P64 起）。
//
// 演示结构（三部分；输出格式统一为「操作 → 结果 → 快照」）：
//   第 1 部分：push_front / push_back / pop_front / pop_back 逐步演示，重点旁白
//              两端进出的自由组合（受限双端队列考点：输出受限/输入受限的对照基础）；
//   第 2 部分：错误路径——空队列 pop_front / pop_back（dslib.EMPTY）；
//   第 3 部分：教材经典应用——回文序列判定（两端同时弹出，天然利用双端特性）。
//
// 内部快照说明：ds::Deque<T> 尚无 debug_repr 方法（开发文档 §6 双 repr 约定，后续版本补齐），
//   本演示用公开 API 组合表达快照：值拷贝后逐个 pop_front（按 头→尾 顺序取出），
//   打印即得规范顺序「头→尾」（契约 §5）。注意本结构无 front/back 只读观测
//   （契约 §4 裁定：两端观测语义由 pop_front/pop_back 返回值承载），
//   快照只能以弹出副本的方式表达。仅为演示用途，O(n)，不是库能力。

#include <iostream>
#include <stdexcept>  // std::out_of_range（errors.json：EMPTY 的 cpp 映射）
#include <string>

#include "ds/deque.hpp"

namespace {

// 内部快照：打印规范顺序 [头, ..., 尾]（契约 §5）。每次调用 O(n)，仅演示用。
// 双端队列无只读观测方法（契约 §4），快照须在值拷贝副本上弹出取得。
std::string snapshot(const ds::Deque<int>& d) {
  ds::Deque<int> copy = d;  // 值语义深拷贝（契约 §3 C++ 条目）
  std::string out = "[";
  while (!copy.empty()) {
    out += std::to_string(copy.pop_front());  // pop_front 序列 = 头→尾
    if (!copy.empty()) {
      out += ", ";
    }
  }
  out += "]";
  return out;
}

// 回文判定（教材经典应用）：两端同时弹出「当前最外圈的一对」，逐对比较。
// dq 按值传入（契约 §3 值语义），弹出消费的是副本，不惊扰调用方的原序列。
bool is_palindrome(ds::Deque<int> dq) {
  while (dq.size() > 1) {          // 剩 0 或 1 个元素时无需再配对（单元素自成一圈）
    if (dq.pop_front() != dq.pop_back()) {
      return false;                // 最外圈一对不等：立即判非回文
    }
  }
  return true;
}

}  // namespace

int main() {
  std::cout << "ds::Deque<int> 逐步教学演示（规范顺序：头 → 尾；双端进出）\n";
  std::cout << "======================================================\n";

  // ── 第 1 部分：逐步演示 ───────────────────────────────────────────
  std::cout << "\n[第 1 部分] 逐步演示\n";
  ds::Deque<int> d;
  std::cout << "Deque<int> d;        → 构造空队列            → " << snapshot(d)
            << "  size=" << d.size() << "  empty=" << (d.empty() ? "true" : "false") << "\n";

  d.push_back(2);
  std::cout << "d.push_back(2);     → 2 从尾端入            → " << snapshot(d) << "\n";
  d.push_front(1);
  std::cout << "d.push_front(1);    → 1 从头端入（出现在最前）→ " << snapshot(d) << "\n";
  d.push_back(3);
  std::cout << "d.push_back(3);     → 3 从尾端入            → " << snapshot(d) << "\n";
  d.push_front(0);
  std::cout << "d.push_front(0);    → 0 从头端入            → " << snapshot(d) << "\n";
  std::cout << "   对照契约 §5 示例：push_back(1) push_back(2) push_front(0) → [0, 1, 2]\n";

  const int tail = d.pop_back();
  std::cout << "d.pop_back();       → 返回被移除的尾元素 " << tail << "        → " << snapshot(d)
            << "\n";
  const int head = d.pop_front();
  std::cout << "d.pop_front();      → 返回被移除的头元素 " << head
            << "（返回值即两端观测，契约 §4 裁定）→ " << snapshot(d) << "\n";

  // ── 第 2 部分：错误路径（空队列 pop_front / pop_back → dslib.EMPTY）─
  std::cout << "\n[第 2 部分] 错误路径（消息携带错误码 dslib.EMPTY）\n";
  ds::Deque<int> empty_d;
  try {
    empty_d.pop_front();
  } catch (const std::out_of_range& e) {
    std::cout << "空队列 pop_front();  → 捕获 std::out_of_range: " << e.what() << "\n";
  }
  try {
    empty_d.pop_back();
  } catch (const std::out_of_range& e) {
    std::cout << "空队列 pop_back();   → 捕获 std::out_of_range: " << e.what() << "\n";
  }
  std::cout << "抛错之后 size 仍为 " << empty_d.size()
            << "（fail before mutate：错误路径不产生任何状态变更，契约 §2 不变量 4）\n";

  // ── 第 3 部分：教材经典应用——回文判定 ─────────────────────────────
  std::cout << "\n[第 3 部分] 教材经典应用：回文序列判定（两端同时弹出）\n";
  std::cout << "思路：回文 = 正读反读相同的序列。双端队列两端同时各弹出一个元素，\n";
  std::cout << "      弹出的恰好是「当前最外圈的一对」——全部成对相等即为回文。\n\n";

  ds::Deque<int> a;
  for (int e : {1, 2, 3, 2, 1}) {
    a.push_back(e);
  }
  std::cout << "序列 " << snapshot(a) << "：逐对弹出最外圈 ";
  {
    ds::Deque<int> show = a;  // 演示配对过程用副本，不影响判定
    while (show.size() > 1) {
      std::cout << "(" << show.pop_front() << "," << show.pop_back() << ") ";
    }
    std::cout << "→ " << (is_palindrome(a) ? "是回文" : "不是回文") << "\n";
  }

  ds::Deque<int> b;
  for (int e : {1, 2, 3, 4, 1}) {
    b.push_back(e);
  }
  std::cout << "序列 " << snapshot(b) << "：逐对弹出最外圈 ";
  {
    ds::Deque<int> show = b;
    while (show.size() > 1) {
      std::cout << "(" << show.pop_front() << "," << show.pop_back() << ") ";
    }
    std::cout << "→ " << (is_palindrome(b) ? "是回文" : "不是回文") << "\n";
  }
  return 0;
}
