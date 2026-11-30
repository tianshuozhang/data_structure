// ds::Str — 串（字符线性表），dslib 五语言参考实现之 C++ 版。
//
// 教材对应（契约 spec/containers/string.md §1）：
//   - 严蔚敏《数据结构（C 语言版）》§4.1 串类型的定义（串的逻辑结构、基本
//     操作集）、§4.2 串的表示和实现（定长顺序/堆分配/块链——本实现即
//     「堆分配顺序存储」形态）。§4.3 串的模式匹配算法（BF/KMP）不属本
//     容器契约（算法归 M6 算法函数库，见裁剪注记）。
//   - 王道《数据结构考研复习指导》（2026 版）第 4 章串：4.1 串的定义和实现
//     （4.1.1 定义、4.1.2 存储结构、4.1.3 基本操作）。
//
// 0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
//   教材伪码为 1-based 下标，本库公开方法一律 0-based：合法读/写/删下标为
//   [0, size-1]，合法插入下标为 [0, size]（i==0 头插、i==size 尾插）。
//   使用教材例题时下标须整体减一。
//
// 类名说明（契约 §1 / §3 五语言分立口径）：类名 Str 而非 String——
//   C++ 无独立顶层名空间，String 与 std::string 的惯用别名/类名极易混淆；
//   PHP 端 String 为保留字（五语言统一 PHP 类名 DsLib\Str），C++ 采用同名
//   Str 保持跨语言类名一致。Str 是「字符线性表」：元素类型限定为字符，
//   本 C++ 版元素载体为 char。
//
// 载体取舍（契约 §1「存储载体是实现细节」/ 任务单 DOD #3 自选项）：
//   选 std::string（堆分配顺序存储，对应教材 §4.2 堆分配存储表示）而不用
//   std::vector<std::string>：前者一元一 char 紧凑存储、O(1) 下标寻址、倍增
//   扩容摊薄 append，九个公开方法全部直接映射（substr/迭代器等 std::string
//   现成能力一律不外泄——契约 §4 方法集封闭）；后者每字符一次堆分配，
//   教学上反而模糊「串=字符序列」的直观。矩阵值域内「元素=短字符串」由
//   runner 工厂在 json::Value 层承载（工厂注释见 matrix_runner.cpp）。
//
// 裁剪决策注记（契约 §1「词表缺口与裁剪决策」）：
//   - 方法集裁剪到 00-naming 词表内九方法（get_at/set_at/insert_at/remove_at/
//     append/size/empty/clear/contains），即「字符线性表」全套；
//   - 子串 substr、拼接 concat、串比较 compare、按串定位 index、空白判断等
//     教材串操作无词表对应，一律不自创，待词表扩展提案（契约 §6）；
//   - KMP 匹配（含 BF、next 数组）属 M6 算法函数库范畴（开发文档 §9），
//     本容器不定义任何匹配入口。
//   - 本版不设最大串长上限（区别于教材定长 MAXSTRLEN 截断语义，契约 §2 #5）。
//
// 复杂度表（与契约 §4 逐条一致；「移动字符次数」即教材按位插入/删除的
// 代价分析对象）：
//   | 方法       | best | avg  | worst | space | 备注                                      |
//   |------------|------|------|-------|-------|-------------------------------------------|
//   | get_at     | O(1) | O(1) | O(1)  | O(1)  | 下标直接寻址（顺序存储独有优势）          |
//   | set_at     | O(1) | O(1) | O(1)  | O(1)  |                                           |
//   | insert_at  | O(1) | O(n) | O(n)  | O(1)  | 移动 size-i 个字符；i==size 时 0 次移动   |
//   | remove_at  | O(1) | O(n) | O(n)  | O(1)  | 移动 size-1-i 个字符                      |
//   | append     | O(1) | O(1) | O(n)  | O(1)  | best/avg 按均摊（string 扩容摊薄）        |
//   | contains   | O(1) | O(n) | O(n)  | O(1)  | 顺序扫描（按值定位的谓词化版本）          |
//   | size       | O(1) | O(1) | O(1)  | O(1)  |                                           |
//   | empty      | O(1) | O(1) | O(1)  | O(1)  |                                           |
//   | clear      | O(1) | O(n) | O(n)  | O(1)  | string::clear 按容量保留逐字符析构 O(n)   |
//
// 契约：spec/containers/string.md @ spec_version 1（SPEC_ID 见类内常量）。

#pragma once

#include <cstddef>    // std::size_t
#include <stdexcept>  // std::out_of_range / std::invalid_argument（errors.json 映射）
#include <string>     // 堆分配顺序载体

namespace ds {

// 教学实现：行为全部对契约 string.md §4 九方法；错误码见 spec/errors.json。
// 状态不变量（契约 §2）在本类的对应物：
//   1. size() == items_.size()（串长即载体长度，直接对应物；size() 即教材「串长」）；
//   2. 对任意合法 i：get_at(i) == items_[i]（元素唯一规范顺序即下标正序，契约 §5）；
//   3. empty() == (size() == 0)（空串 ∅ 即零个字符的串；空白字符与普通字符
//      同等对待——本契约不设字符集白名单）；空串 get_at/set_at/remove_at 必抛错，
//      contains 恒返回 false 不抛错；
//   4. 抛错路径不改任何状态（fail before mutate，各方法先检查后变更）；
//   5. 不设最大串长上限（超长属运行环境资源问题，契约 §2 #5）。
class Str {
public:
  // 元素（字符）载体类型：C++ 端一元一 char（契约 §4「载体是实现自由度，
  // 对外行为承诺一元一字符」；矩阵值域的短字符串由 runner 层转换）。
  using value_type = char;

  // 与测试矩阵 spec/tests/string.json 头部 spec_version 对账（开发文档 §3.4）。
  static constexpr const char* SPEC_ID = "dslib.string@1";

  // 构造空串（契约 §3：默认值语义；拷贝构造/赋值为字符深拷贝，由载体自然获得；
  // 本版不提供带初始串面值的构造重载，初始内容用 append 逐字符构建）。
  Str() = default;

  // 只读返回下标 i 的字符，不改状态。O(1)。
  // 前置条件：i ∈ [0, size-1]；i > size-1 抛 std::out_of_range（dslib.BOUNDS）、
  // i < 0 抛 std::invalid_argument（dslib.INVALID），消息含对应错误码字符串。
  char get_at(int i) const {
    check_read_index(i);
    return items_[static_cast<std::size_t>(i)];
  }

  // 下标 i 的字符替换为 e，size 不变。O(1)。
  // 前置条件与错误行为同 get_at（BOUNDS/INVALID 按下标过界方向区分）；
  // 先检查后改写（fail before mutate）。
  void set_at(int i, char e) {
    check_read_index(i);
    items_[static_cast<std::size_t>(i)] = e;
  }

  // 插入：e 成为新下标 i 的字符，原 [i, size-1] 各右移一位，size 增 1。
  // O(1)/O(n)/O(n)：移动 size-i 个字符（教材按位插入的移动代价分析）。
  // 前置条件：i ∈ [0, size]（含两端：i==0 头插、i==size 尾插，与 append 等价）；
  // i > size 抛 BOUNDS、i < 0 抛 INVALID；先检查后变更。
  void insert_at(int i, char e) {
    check_insert_index(i);
    // i == size 时迭代器恰为 end()，即尾插（best：0 次移动，契约 §4 #3）。
    items_.insert(items_.begin() + i, e);
  }

  // 删除：移除下标 i 的字符并「返回被移除字符」，其右字符各左移一位，size 减 1。
  // O(1)/O(n)/O(n)：移动 size-1-i 个字符（教材按位删除的移动代价分析）。
  // 前置条件：i ∈ [0, size-1]；越界（含空串任何 i）抛 BOUNDS、负数抛 INVALID；
  // 先检查后变更（fail before mutate）。
  char remove_at(int i) {
    check_read_index(i);
    // 先取出被移除字符（字符在变更载体前离开串），再左移搬移。
    char e = items_[static_cast<std::size_t>(i)];
    items_.erase(items_.begin() + i);
    return e;
  }

  // 追加：e 成为新末尾字符，size 增 1。均摊 O(1)（string 倍增扩容摊薄，
  // 单次扩容最坏 O(n)，契约 §4 #5）。前置条件：无；错误行为：无。
  // 与 insert_at(size, e) 语义等价（契约 §4 补充约定）。
  void append(char e) { items_.push_back(e); }

  // 按值查找（教材按值定位的谓词化）：串中存在与 e 相等的字符返回真，否则假。
  // O(1)/O(n)/O(n)：顺序扫描；空串恒 false，不抛错（契约 §2 #3）。
  bool contains(char e) const {
    for (char x : items_) {
      if (x == e) {
        return true;
      }
    }
    return false;
  }

  // 字符个数（即串长，教材「串长」）。O(1)。只读观测，noexcept（契约 §2 #1）。
  std::size_t size() const noexcept { return items_.size(); }

  // 空串返回真，否则假。O(1)。只读观测，noexcept（契约 §2 #3）。
  bool empty() const noexcept { return items_.empty(); }

  // 清空全部字符，size == 0。O(1)/O(n)：string::clear 按容量保留、逐字符
  // 重置为空（契约 §4 #9「按实现注明」）。
  void clear() { items_.clear(); }

private:
  // 读/写/删类合法下标 [0, size-1] 的统一前置检查（fail before mutate 的入口）。
  // 越界（i > size-1，含空串任何 i）→ BOUNDS（std::out_of_range）；
  // 负参数 → INVALID（std::invalid_argument）；消息含 "dslib.<CODE>"（errors.json）。
  void check_read_index(int i) const {
    if (i < 0) {
      throw std::invalid_argument("dslib.INVALID: negative index in Str");
    }
    if (i >= static_cast<int>(items_.size())) {
      throw std::out_of_range("dslib.BOUNDS: index out of range in Str");
    }
  }

  // 插入类合法下标 [0, size] 的统一前置检查（i == size 合法：尾插）。
  void check_insert_index(int i) const {
    if (i < 0) {
      throw std::invalid_argument("dslib.INVALID: negative index in Str");
    }
    if (i > static_cast<int>(items_.size())) {
      throw std::out_of_range("dslib.BOUNDS: index out of range in Str");
    }
  }

  // 堆分配顺序载体（教材 §4.2 堆分配存储表示的现代 C++ 对应物）：
  // 规范顺序即下标正序（契约 §5）；std::string 的其余能力（c_str/substr/
  // 迭代器/find 等）一律不外泄（契约 §4 方法集封闭）。
  std::string items_;
};

}  // namespace ds
