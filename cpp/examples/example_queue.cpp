// example_queue — 队列教学演示程序（dslib C++ 教学交付物，开发文档 §6）。
//
// 教材对应（与实现头 cpp/include/ds/queue.hpp 同源，契约 spec/containers/queue.md §1）：
//   严蔚敏《数据结构（C 语言版）》§3.4（队列的抽象数据类型、循环队列与链队列）；
//   王道《数据结构考研复习指导》第 3 章 3.2（队列基本操作、循环队列）。
//
// 演示结构（三部分；输出格式统一为「操作 → 结果 → 快照」）：
//   第 1 部分：enqueue / dequeue / front / size / empty 逐步演示，重点旁白 FIFO 次序；
//   第 2 部分：错误路径——空队列 dequeue / front（dslib.EMPTY）；
//   第 3 部分：教材经典应用——杨辉三角（王道 3.2 经典考法：队列逐行生成）。
//
// 内部快照说明：ds::Queue<T> 尚无 debug_repr 方法（开发文档 §6 双 repr 约定，后续版本补齐），
//   本演示用公开 API 组合表达快照：值拷贝队列后逐个 dequeue（恰好按队头→队尾顺序取出），
//   打印即得规范顺序「队头→队尾」（契约 §5）。仅为演示用途，O(n)，不是库能力。
//
// 错误码说明：队列契约只定义 EMPTY 一个错误码（dequeue/front 于空队列）；
//   实现载体为 std::deque（内部载体不外泄，契约 §1 载体是实现细节），
//   教材循环队列的「牺牲一个格子判满」等技巧留作课堂内容，不入行为契约。

#include <iostream>
#include <stdexcept>  // std::out_of_range（errors.json：EMPTY 的 cpp 映射）
#include <string>

#include "ds/queue.hpp"

namespace {

// 内部快照：打印规范顺序 [队头, ..., 队尾]（契约 §5）。每次调用 O(n)，仅演示用。
std::string snapshot(const ds::Queue<int>& q) {
  ds::Queue<int> copy = q;  // 值语义深拷贝（契约 §3 C++ 条目）
  std::string out = "[";
  while (!copy.empty()) {
    out += std::to_string(copy.dequeue());  // dequeue 序列 = 队头→队尾
    if (!copy.empty()) {
      out += ", ";
    }
  }
  out += "]";
  return out;
}

}  // namespace

int main() {
  std::cout << "ds::Queue<int> 逐步教学演示（规范顺序：队头 → 队尾；FIFO 先进先出）\n";
  std::cout << "================================================================\n";

  // ── 第 1 部分：逐步演示 ───────────────────────────────────────────
  std::cout << "\n[第 1 部分] 逐步演示\n";
  ds::Queue<int> q;
  std::cout << "Queue<int> q;    → 构造空队列                 → " << snapshot(q)
            << "  size=" << q.size() << "  empty=" << (q.empty() ? "true" : "false") << "\n";

  q.enqueue(1);
  std::cout << "q.enqueue(1);    → void（1 入队成为队尾）      → " << snapshot(q) << "\n";
  q.enqueue(2);
  std::cout << "q.enqueue(2);    → void（2 排在 1 之后）       → " << snapshot(q) << "\n";
  q.enqueue(3);
  std::cout << "q.enqueue(3);    → void（3 排在 2 之后）       → " << snapshot(q) << "\n";

  std::cout << "q.front();     → 返回队头 " << q.front() << "（只读，不改状态）→ " << snapshot(q)
            << "  size=" << q.size() << " 不变\n";

  const int first = q.dequeue();
  std::cout << "q.dequeue();     → 返回被移除的队头元素 " << first
            << "（最先入队的先出——FIFO）→ " << snapshot(q) << "\n";

  q.enqueue(4);
  std::cout << "q.enqueue(4);    → 新元素排在队尾，不影响队头出队次序 → " << snapshot(q) << "\n";

  // ── 第 2 部分：错误路径（空队列 dequeue / front → dslib.EMPTY）─────
  std::cout << "\n[第 2 部分] 错误路径（消息携带错误码 dslib.EMPTY）\n";
  ds::Queue<int> empty_q;
  try {
    empty_q.dequeue();
  } catch (const std::out_of_range& e) {
    std::cout << "空队列 dequeue();  → 捕获 std::out_of_range: " << e.what() << "\n";
  }
  try {
    empty_q.front();
  } catch (const std::out_of_range& e) {
    std::cout << "空队列 front();    → 捕获 std::out_of_range: " << e.what() << "\n";
  }
  std::cout << "抛错之后 size 仍为 " << empty_q.size()
            << "（fail before mutate：错误路径不产生任何状态变更，契约 §2 不变量 4）\n";

  // ── 第 3 部分：教材经典应用——杨辉三角 ─────────────────────────────
  std::cout << "\n[第 3 部分] 教材经典应用：杨辉三角（队列逐行生成）\n";
  std::cout << "思路：第 k 行可由第 k-1 行相邻两数之和得到。将上一行从头到尾扫一遍：\n";
  std::cout << "      取出队头两数 a、b，a 进结果行，a+b 入队；行末单独补 1（队尾再加一个行末 1）。\n";
  std::cout << "      队列的 FIFO 次序恰好保证相邻两数按行内顺序配对（王道 3.2 经典题）。\n\n";

  const int rows = 6;  // 演示前 6 行
  ds::Queue<int> line;
  line.enqueue(1);  // 第 1 行：[1]
  for (int r = 1; r <= rows; ++r) {
    std::cout << "第 " << r << " 行：" << snapshot(line) << "\n";
    // 由当前行生成下一行：逐对取相邻两数之和。行首先入 1。
    ds::Queue<int> next;
    int prev = 0;  // 上一行「当前处理位置之前」的数，行首视为 0
    while (!line.empty()) {
      const int cur = line.dequeue();     // 按 FIFO 顺序逐个出队
      next.enqueue(prev + cur);           // 相邻和：0+1=1（行首）、a+b（中间）
      prev = cur;
    }
    next.enqueue(prev + 0);  // 行末：最后一个数 + 0 = 补一个 1
    line = next;             // 契约 §3：赋值 = 深拷贝（值语义）
  }
  return 0;
}
