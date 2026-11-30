// example_seqlist — 顺序表教学演示程序（dslib C++ 教学交付物，开发文档 §6）。
//
// 教材对应（与实现头 cpp/include/ds/seqlist.hpp 同源，契约 spec/containers/seqlist.md §1）：
//   严蔚敏《数据结构（C 语言版）》§2.2（顺序表的插入/删除元素移动代价分析、LocateElem）；
//   王道《数据结构考研复习指导》第 2 章 2.2（顺序表按位操作与按值查找）。
//
// 演示结构（三部分；输出格式统一为「操作 → 结果 → 快照」，下标一律 0-based）：
//   第 1 部分：insert_at / remove_at / get_at / set_at / append 逐步演示，
//              重点旁白每步移动了多少个元素（教材按位插入/删除的代价分析对象）；
//   第 2 部分：错误路径——get_at 越界（BOUNDS）、insert_at 负参（INVALID），捕获打印；
//   第 3 部分：教材经典应用——LocateElem 按值查找示例（contains 谓词化）+ 按位访问定位对照。
//
// 内部快照说明：ds::SeqList<T> 尚无 debug_repr 方法（开发文档 §6 双 repr 约定，后续版本补齐），
//   本演示用公开 API 组合表达快照：循环 get_at 按下标正序输出（O(n²)，仅演示用）。

#include <iostream>
#include <stdexcept>  // std::out_of_range / std::invalid_argument（errors.json 映射）
#include <string>

#include "ds/seqlist.hpp"

namespace {

// 内部快照：打印下标正序 [a[0], a[1], ...]（契约 §5：规范顺序即下标正序）。仅演示用。
std::string snapshot(const ds::SeqList<int>& a) {
  std::string out = "[";
  for (int i = 0; i < static_cast<int>(a.size()); ++i) {  // 连续存储：get_at O(1)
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
  std::cout << "ds::SeqList<int> 逐步教学演示（规范顺序 = 下标正序；下标 0-based）\n";
  std::cout << "====================================================================\n";

  // ── 第 1 部分：逐步演示（重点：每步的元素移动次数）────────────────
  std::cout << "\n[第 1 部分] 逐步演示\n";
  ds::SeqList<int> a;
  std::cout << "SeqList<int> a;      → 构造空表                    → " << snapshot(a) << "\n";

  a.append(1);
  std::cout << "a.append(1);        → 尾插，移动 0 个元素（均摊 O(1)，无搬移）\n";
  a.append(2);
  std::cout << "a.append(2);         → 尾插，移动 0 个元素          → " << snapshot(a) << "\n";
  a.append(4);
  std::cout << "a.append(4);         → 尾插，移动 0 个元素          → " << snapshot(a) << "\n";

  a.insert_at(2, 3);
  std::cout << "a.insert_at(2, 3);   → 在下标 2 插入 3：4 右移一位（移动 1 个元素）→ " << snapshot(a)
            << "\n";
  std::cout << "   插在下标 i 需移动 size - i 个元素：此处 size=3、i=2 → 移动 3-2=1 个\n";

  a.insert_at(0, 0);
  std::cout << "a.insert_at(0, 0);   → 头插：全体右移一位（移动 4 个元素，最坏 O(n)）→ " << snapshot(a)
            << "\n";
  std::cout << "   教材结论：插入位置越靠前端、搬移越多，i==0 为最坏情形；尾插 i==size 移动 0 个\n";

  const int got = a.get_at(3);
  std::cout << "a.get_at(3);         → 返回 " << got << "（下标直接寻址 O(1)，顺序存储独有优势）→ "
            << snapshot(a) << " 不变\n";

  a.set_at(1, 9);
  std::cout << "a.set_at(1, 9);      → 下标 1 改写为 9（O(1)，无搬移）→ " << snapshot(a) << "\n";

  const int removed = a.remove_at(1);
  std::cout << "a.remove_at(1);      → 返回被移除元素 " << removed << "：其后 3 个元素各左移一位"
            << "（移动 size-1-i = 3 个）→ " << snapshot(a) << "\n";

  // ── 第 2 部分：错误路径（BOUNDS / INVALID）────────────────────────
  std::cout << "\n[第 2 部分] 错误路径（消息携带错误码 dslib.BOUNDS / dslib.INVALID）\n";
  try {
    a.get_at(99);  // 越界：i > size-1
  } catch (const std::out_of_range& e) {
    std::cout << "a.get_at(99);        → 捕获 std::out_of_range: " << e.what() << "\n";
  }
  try {
    a.insert_at(-1, 5);  // 负参数：INVALID
  } catch (const std::invalid_argument& e) {
    std::cout << "a.insert_at(-1, 5);  → 捕获 std::invalid_argument: " << e.what() << "\n";
  }
  std::cout << "抛错之后表仍为 " << snapshot(a) << "  size=" << a.size()
            << "（fail before mutate，契约 §2 不变量 4）\n";

  // ── 第 3 部分：教材经典应用——LocateElem 按值查找 ──────────────────
  std::cout << "\n[第 3 部分] 教材经典应用：按值查找 LocateElem（contains 谓词化）\n";
  a.clear();
  for (int e : {15, 22, 8, 41, 30, 17, 6}) {
    a.append(e);
  }
  std::cout << "建表（尾插法）：     → " << snapshot(a) << "\n";
  std::cout << "a.contains(30);      → " << (a.contains(30) ? "true" : "false")
            << "（30 存在于表中，顺序扫描第 5 次比较命中）\n";
  std::cout << "a.contains(23);      → " << (a.contains(23) ? "true" : "false")
            << "（23 不存在，扫全表 n 次比较后返回假）\n";
  std::cout << "注：contains 即教材 LocateElem 的谓词化版本（回答「在不在」，不回答「在第几位」）；\n";
  std::cout << "    顺序扫描平均比较 n/2 次，复杂度 O(n)（严蔚敏 §2.2 LocateElem）。\n";
  return 0;
}
