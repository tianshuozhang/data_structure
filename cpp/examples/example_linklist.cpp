// example_linklist — 单链表教学演示程序（dslib C++ 教学交付物，开发文档 §6）。
//
// 教材对应（与实现头 cpp/include/ds/linklist.hpp 同源，契约 spec/containers/linklist.md §1）：
//   严蔚敏《数据结构（C 语言版）》§2.3（单链表：GetElem / ListInsert / ListDelete / 头插法与尾插法）；
//   王道《数据结构考研复习指导》第 2 章 2.3（带头结点单链表）。
//
// 演示结构（三部分；输出格式统一为「操作 → 结果 → 快照」，下标一律 0-based）：
//   第 1 部分：insert_at / remove_at / get_at / append 逐步演示，
//              重点旁白定位行走步数 vs 改链 O(1)（链式存储与顺序表的本质差异：改链不搬元素）；
//   第 2 部分：错误路径——get_at 越界（BOUNDS）、insert_at 负参（INVALID）；
//   第 3 部分：教材经典应用——头插法建表（逆序排列，严蔚敏 §2.3 头插法）。
//
// 内部快照说明：ds::LinkList<T> 尚无 debug_repr 方法（开发文档 §6 双 repr 约定，后续版本补齐），
//   本演示用公开 API 组合表达快照：循环 get_at 沿链输出（演示用，O(n²)——真实实现中沿链
//   一次遍历即可，但公开 API 只有 get_at，教学快照以正确性优先）。

#include <iostream>
#include <stdexcept>  // std::out_of_range / std::invalid_argument（errors.json 映射）
#include <string>

#include "ds/linklist.hpp"

namespace {

// 内部快照：打印逻辑顺序 [首元, ..., 尾元]（契约 §5：沿哑头 next 的下标正序）。仅演示用。
std::string snapshot(const ds::LinkList<int>& a) {
  std::string out = "[";
  for (int i = 0; i < static_cast<int>(a.size()); ++i) {
    if (i != 0) {
      out += ", ";
    }
    out += std::to_string(a.get_at(i));
  }
  out += "]";
  return out;
}

}  // namespace

int main() {
  std::cout << "ds::LinkList<int> 逐步教学演示（带头结点单链表；下标 0-based）\n";
  std::cout << "==============================================================\n";

  // ── 第 1 部分：逐步演示（重点：定位行走步数 vs 改链 O(1)）──────────
  std::cout << "\n[第 1 部分] 逐步演示\n";
  ds::LinkList<int> a;
  std::cout << "LinkList<int> a;     → 构造空表（哑头就位，尾指针指向哑头）→ " << snapshot(a) << "\n";

  a.append(1);
  std::cout << "a.append(1);          → 尾插：尾指针缓存直达尾，改链 1 步（严格 O(1)，不搬任何元素）\n";
  a.append(2);
  std::cout << "a.append(2);          → 尾插：严格 O(1)               → " << snapshot(a) << "\n";
  a.append(4);
  std::cout << "a.append(4);          → 尾插：严格 O(1)               → " << snapshot(a) << "\n";

  a.insert_at(2, 3);
  std::cout << "a.insert_at(2, 3);    → 在下标 2 插入 3：定位沿 next 走 2 步 + 改链 2 次指针（O(1)）→ "
            << snapshot(a) << "\n";
  std::cout << "   与顺序表对比：顺序表此处需搬移 size-i 个元素，链表只改 2 根指针——\n";
  std::cout << "   链式插入/删除的代价在「定位 O(n)」，不在「改链 O(1)」（严蔚敏 §2.3）\n";

  a.insert_at(0, 0);
  std::cout << "a.insert_at(0, 0);    → 头插：前驱=哑头，走 0 步即定位（best O(1)），改链 O(1)→ "
            << snapshot(a) << "\n";

  const int got = a.get_at(3);
  std::cout << "a.get_at(3);          → 返回 " << got << "（定位沿 next 走 3 步，然后直达数据）→ "
            << snapshot(a) << " 不变\n";

  const int removed = a.remove_at(1);
  std::cout << "a.remove_at(1);       → 返回被移除元素 " << removed << "：定位前驱走 1 步 + 摘链（改 1 根指针）→ "
            << snapshot(a) << "\n";
  std::cout << "   顺序表同位置删除需左移 size-1-i 个元素；链表删的是结点本身，不搬任何元素\n";

  // ── 第 2 部分：错误路径（BOUNDS / INVALID）────────────────────────
  std::cout << "\n[第 2 部分] 错误路径（消息携带错误码 dslib.BOUNDS / dslib.INVALID）\n";
  try {
    a.get_at(99);  // 越界：i > size-1
  } catch (const std::out_of_range& e) {
    std::cout << "a.get_at(99);         → 捕获 std::out_of_range: " << e.what() << "\n";
  }
  try {
    a.insert_at(-2, 5);  // 负参数：INVALID
  } catch (const std::invalid_argument& e) {
    std::cout << "a.insert_at(-2, 5);   → 捕获 std::invalid_argument: " << e.what() << "\n";
  }
  std::cout << "抛错之后表仍为 " << snapshot(a) << "  size=" << a.size()
            << "（fail before mutate，契约 §2 不变量 4）\n";

  // ── 第 3 部分：教材经典应用——头插法建表 ────────────────────────────
  std::cout << "\n[第 3 部分] 教材经典应用：头插法建表（逆序排列，严蔚敏 §2.3）\n";
  std::cout << "思路：头插法每次插在表头，先插入的元素被不断向后推——按 a₁,a₂,...,aₙ 读入\n";
  std::cout << "      头插建表，得到的是 (aₙ,...,a₂,a₁) 的逆序表；尾插法才是正序。\n\n";
  ds::LinkList<int> headBuilt;
  for (int e : {1, 2, 3, 4, 5}) {
    headBuilt.insert_at(0, e);  // i==0 头插：前驱=哑头，无需行走——链表头插的天然优势
    std::cout << "insert_at(0, " << e << ") → " << snapshot(headBuilt) << "\n";
  }
  std::cout << "顺序读入 [1,2,3,4,5]，头插法建表结果为 " << snapshot(headBuilt)
            << "——恰好整体逆序（教材结论验证）\n";
  return 0;
}
