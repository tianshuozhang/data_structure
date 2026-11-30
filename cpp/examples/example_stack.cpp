// example_stack — 栈教学演示程序（dslib C++ 教学交付物，开发文档 §6）。
//
// 教材对应（与实现头 cpp/include/ds/stack.hpp 同源，契约 spec/containers/stack.md §1）：
//   严蔚敏《数据结构（C 语言版）》§3.1（栈的抽象数据类型）、§3.2（栈的应用）；
//   王道《数据结构考研复习指导》第 3 章 3.1（顺序栈与链栈）。
//
// 演示结构（三部分；输出格式统一为「操作 → 结果 → 快照」）：
//   第 1 部分：push/pop/top/size/empty/clear 逐步演示，每步旁白说明发生了什么；
//   第 2 部分：错误路径——空栈 pop/top，捕获并打印（std::out_of_range 携带的 dslib.EMPTY），
//              同时验证 fail before mutate（抛错后栈状态不变，契约 §2 不变量 4）；
//   第 3 部分：教材经典应用——数制转换（严蔚敏 §3.2 例：(1348)_10 = (2504)_8）。
//
// 内部快照说明：ds::Stack<T> 尚无 debug_repr 方法（双 repr 约定，开发文档 §6——后续版本补齐），
//   本演示用公开 API 组合表达快照：值拷贝栈后逐个 pop（得到栈顶→栈底序列），再倒序打印
//   即得规范顺序「栈底→栈顶」（契约 §5）。仅为演示用途，O(n)，不是库能力。
//
// 错误码说明：栈契约只定义 EMPTY 一个错误码（pop/top 于空栈），
//   BOUNDS/INVALID 为下标类结构的错误码，在本例不出现（各结构 example 各自演示其契约错误码）。

#include <iostream>
#include <stdexcept>  // std::out_of_range（errors.json：EMPTY 的 cpp 映射）
#include <string>
#include <vector>

#include "ds/stack.hpp"

namespace {

// 内部快照：打印规范顺序 [栈底, ..., 栈顶]（契约 §5）。每次调用 O(n)，仅演示用。
std::string snapshot(const ds::Stack<int>& s) {
  ds::Stack<int> copy = s;  // 值语义深拷贝（契约 §3 C++ 条目），不打扰被演示的原栈
  std::vector<int> top_to_bottom;
  while (!copy.empty()) {
    top_to_bottom.push_back(copy.pop());  // pop 序列 = 栈顶→栈底
  }
  std::string out = "[";
  bool first = true;
  for (auto it = top_to_bottom.rbegin(); it != top_to_bottom.rend(); ++it) {  // 逆序 → 栈底→栈顶
    if (!first) {
      out += ", ";
    }
    out += std::to_string(*it);
    first = false;
  }
  out += "]";
  return out;
}

}  // namespace

int main() {
  std::cout << "ds::Stack<int> 逐步教学演示（规范顺序：栈底 → 栈顶）\n";
  std::cout << "====================================================\n";

  // ── 第 1 部分：逐步演示 ────────────────────────────────────────────
  std::cout << "\n[第 1 部分] 逐步演示\n";
  ds::Stack<int> s;
  std::cout << "Stack<int> s;  → 构造空栈                     → " << snapshot(s)
            << "  size=" << s.size() << "  empty=" << (s.empty() ? "true" : "false") << "\n";

  s.push(1);
  std::cout << "s.push(1);     → void（1 成为新栈顶）          → " << snapshot(s) << "\n";
  s.push(2);
  std::cout << "s.push(2);     → void（2 叠在 1 之上）          → " << snapshot(s) << "\n";
  s.push(3);
  std::cout << "s.push(3);     → void（3 叠在 2 之上）          → " << snapshot(s) << "\n";

  std::cout << "s.top();       → 返回栈顶 " << s.top() << "（只读，不改状态）  → " << snapshot(s)
            << "  size=" << s.size() << " 不变\n";

  const int popped = s.pop();
  std::cout << "s.pop();       → 返回被移除的栈顶元素 " << popped << "          → " << snapshot(s) << "\n";

  s.clear();
  std::cout << "s.clear();     → 清空全部元素                  → " << snapshot(s)
            << "  size=" << s.size() << "  empty=" << (s.empty() ? "true" : "false") << "\n";

  // ── 第 2 部分：错误路径（空栈 pop/top → dslib.EMPTY）────────────────
  std::cout << "\n[第 2 部分] 错误路径（空栈操作，消息携带错误码 dslib.EMPTY）\n";
  try {
    s.pop();  // s 已在上方 clear，为空栈
  } catch (const std::out_of_range& e) {
    std::cout << "s.pop();       → 捕获 std::out_of_range: " << e.what() << "\n";
  }
  try {
    s.top();
  } catch (const std::out_of_range& e) {
    std::cout << "s.top();       → 捕获 std::out_of_range: " << e.what() << "\n";
  }
  std::cout << "抛错之后 size 仍为 " << s.size()
            << "（fail before mutate：错误路径不产生任何状态变更，契约 §2 不变量 4）\n";

  // ── 第 3 部分：教材经典应用——数制转换 ─────────────────────────────
  std::cout << "\n[第 3 部分] 教材经典应用：数制转换（严蔚敏 §3.2）\n";
  std::cout << "思路：辗转除以基数，余数（低位数字）依次进栈；\n";
  std::cout << "      除法由低位到高位产生数字，而栈恰好后进先出、由高位到低位弹出——顺序天然匹配。\n\n";

  const int value = 1348;  // 严蔚敏教材算例：(1348)_10 = (2504)_8
  const int base = 8;
  ds::Stack<int> digits;
  int n = value;
  std::cout << "n = " << value << "，基数 = " << base << "：\n";
  while (n > 0) {
    const int r = n % base;  // 余数 = 当前最低位的基数制数字
    digits.push(r);          // 低位先进栈
    std::cout << "  " << n << " / " << base << " = " << n / base << " 余 " << r << "  → push(" << r
              << ")  栈内（栈底→栈顶）" << snapshot(digits) << "\n";
    n = n / base;            // 商去掉最低位，继续
  }
  std::string result;
  while (!digits.empty()) {
    result += std::to_string(digits.pop());  // 出栈序列：高位在前
  }
  std::cout << "出栈顺序连接（高位在前）：" << result << "\n";
  std::cout << "即 (" << value << ")_10 = (" << result << ")_8\n";
  return 0;
}
