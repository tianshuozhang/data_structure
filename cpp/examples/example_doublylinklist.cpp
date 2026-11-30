// example_doublylinklist — 双向链表教学演示程序（dslib C++ 教学交付物，开发文档 §6）。
//
// 教材对应（与实现头 cpp/include/ds/doublylinklist.hpp 同源，契约
// spec/containers/doublylinklist.md §1）：
//   严蔚敏《数据结构（C 语言版）》§2.3 双向链表小节（prior/next 双向指针、插入/删除指针修改顺序）；
//   王道《数据结构考研复习指导》第 2 章双链表小节（p->next->prior = s 等四步指针操作）。
//
// 演示结构（三部分；输出格式统一为「操作 → 结果 → 快照」，下标一律 0-based）：
//   第 1 部分：insert_at / remove_at / get_at / append 逐步演示，重点旁白
//              ① 双向性收益（尾端定位 O(1)——从尾哨兵沿 prev 回走）；
//              ② 双向指针修改顺序（王道四步操作）；
//   第 2 部分：错误路径——get_at 越界（BOUNDS）、insert_at 负参（INVALID）；
//   第 3 部分：教材经典应用——双向链表对称性演示（正序 = 下标正序；逆序 = 副本 pop 序列）。
//
// 内部快照说明：ds::DoublyLinkList<T> 尚无 debug_repr 方法（开发文档 §6 双 repr 约定，后续版本补齐），
//   本演示用公开 API 组合表达快照：循环 get_at 按下标正序输出。
//   注意：get_at 签名是 std::size_t（与 seqlist/linklist 的 int 签名不同——
//   该结构契约将负数检查放在 insert_at 的 int 入口，读/删的越界只可能是正数过界）。

#include <cstddef>  // std::size_t
#include <iostream>
#include <stdexcept>  // std::out_of_range / std::invalid_argument（errors.json 映射）
#include <string>

#include "ds/doublylinklist.hpp"

namespace {

// 内部快照：打印正序 [a[0], ..., a[size-1]]（契约 §5：规范顺序 = 头哨兵沿 next）。仅演示用。
std::string snapshot(const ds::DoublyLinkList<int>& a) {
  std::string out = "[";
  for (std::size_t i = 0; i < a.size(); ++i) {
    if (i != 0) {
      out += ", ";
    }
    out += std::to_string(a.get_at(i));
  }
  out += "]";
  return out;
}

// 逆序快照：值拷贝副本上持续 remove_at(size-1)（先删尾、后删头），得到 尾→头 序列。仅演示用。
// 借助双向性的尾端 O(1) 定位，本函数整体 O(n)。
std::string snapshot_reverse(const ds::DoublyLinkList<int>& a) {
  ds::DoublyLinkList<int> copy = a;  // 契约 §3：C++ 值语义深拷贝
  std::string out = "[";
  while (!copy.empty()) {
    out += std::to_string(copy.remove_at(copy.size() - 1));  // 尾端 remove：回走 O(1)
    if (!copy.empty()) {
      out += ", ";
    }
  }
  out += "]";
  return out;
}

}  // namespace

int main() {
  std::cout << "ds::DoublyLinkList<int> 逐步教学演示（头/尾双哨兵；下标 0-based）\n";
  std::cout << "================================================================\n";

  // ── 第 1 部分：逐步演示 ───────────────────────────────────────────
  std::cout << "\n[第 1 部分] 逐步演示\n";
  ds::DoublyLinkList<int> a;
  std::cout << "DoublyLinkList<int> a; → 构造空表（头尾哨兵互指，天然满足双向对称性）→ "
            << snapshot(a) << "\n";

  a.append(1);
  std::cout << "a.append(1);          → 严格 O(1)（持尾哨兵，无单链表走至尾的 O(n)）\n";
  a.append(2);
  std::cout << "a.append(2);          → 尾插：尾哨兵之前接线           → " << snapshot(a) << "\n";
  a.append(4);
  std::cout << "a.append(4);          → 尾插               → " << snapshot(a) << "\n";

  a.insert_at(2, 3);
  std::cout << "a.insert_at(2, 3);    → 在下标 2 插入 3：定位沿 next 走 2 步 + 四步指针操作（O(1)）→ "
            << snapshot(a) << "\n";
  std::cout << "   王道双链表插入四步（以 pred=前驱、succ=后继、s=新结点记）：\n";
  std::cout << "     ① s->prior = pred;  ② s->next = succ;  ③ succ->prior = s;  ④ pred->next = s;\n";
  std::cout << "   教材强调 ①② 先接新结点、③④ 再改两侧回接——本实现因 unique_ptr 所有权语义\n";
  std::cout << "   顺序调整为等价的安全写法（先 release 旧所有权再转移），语义不变（见实现头注释）\n";

  const int got = a.get_at(a.size() - 1);
  std::cout << "a.get_at(" << a.size() - 1 << ");     → 返回尾元素 " << got
            << "（下标在后半段：从尾哨兵沿 prev 回走，实际 O(1)——双向性收益）→ " << snapshot(a)
            << " 不变\n";

  const int removed = a.remove_at(1);
  std::cout << "a.remove_at(1);       → 返回被移除元素 " << removed << "：定位 + 两次回接（O(1) 改链）→ "
            << snapshot(a) << "\n";
  std::cout << "   删除回接：pred->next = succ;  succ->prior = pred;（两根指针修复双向对称性）\n";

  // ── 第 2 部分：错误路径（BOUNDS / INVALID）────────────────────────
  std::cout << "\n[第 2 部分] 错误路径（消息携带错误码 dslib.BOUNDS / dslib.INVALID）\n";
  try {
    a.get_at(99);  // 越界：i > size-1
  } catch (const std::out_of_range& e) {
    std::cout << "a.get_at(99);          → 捕获 std::out_of_range: " << e.what() << "\n";
  }
  try {
    a.insert_at(-1, 5);  // 负参数：INVALID（insert_at 签名为 int，承接负数检查）
  } catch (const std::invalid_argument& e) {
    std::cout << "a.insert_at(-1, 5);    → 捕获 std::invalid_argument: " << e.what() << "\n";
  }
  std::cout << "抛错之后表仍为 " << snapshot(a) << "  size=" << a.size()
            << "（fail before mutate，契约 §2 不变量 4）\n";

  // ── 第 3 部分：教材经典应用——双向对称性演示 ─────────────────────────
  std::cout << "\n[第 3 部分] 教材经典应用：双向对称性（王道双链表核心性质）\n";
  ds::DoublyLinkList<int> d;
  for (int e : {10, 20, 30, 40}) {
    d.append(e);
  }
  std::cout << "建表（append）：         → " << snapshot(d) << "（正序 = 头沿 next）\n";
  std::cout << "逆序观察（副本从尾删起）： → " << snapshot_reverse(d) << "（逆序 = 尾沿 prev）\n";
  std::cout << "结论：正序 与逆序 互为反序——任意结点 node 满足\n";
  std::cout << "      node->next->prior == node 且 node->prev->next == node（契约 §2 不变量 2）\n";
  return 0;
}
