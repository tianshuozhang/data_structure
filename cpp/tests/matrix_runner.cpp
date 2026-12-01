// dslib C++ 矩阵 runner — 读 spec/tests/*.json，对已注册 ADT 实现执行操作序列，
// 跑通「同一契约 + 同一矩阵」的 C++ 端跨语言一致性链路（开发文档 §4、FORMAT.md）。
//
// 教学定位（本文件是两部分教学素材，WP-005 交付物）：
//   1. 极简 JSON 解析器（namespace json）：递归下降解析的经典入门范例——只覆盖
//      矩阵白名单类型（FORMAT.md §2：整数/短字符串/布尔/null/同质数组/对象），
//      浮点在词法层直接拒绝（「解析器即规范」：矩阵格式禁止项由解析器兜底）。
//      语法参考 ECMA-404 的最小子集；不支持注释、不支持 \u 转义（白名单思维）。
//   2. ADT 注册表 + case 执行器（namespace matrix）：数据驱动测试——新 ADT 接入
//      = 在注册表加一行工厂函数，runner 主体零改动（开发文档 §10 演进规则）。
//
// 行为契约（FORMAT.md）：
//   - 启动对账：矩阵文件头 spec_version 必须与实现 SPEC_ID（"dslib.<adt>@<version>"
//     的 @version 部分）一致，不一致即失败（FORMAT.md §5、开发文档 §3.4）；
//   - 逐 case 逐 op：普通方法捕获返回值，与 "out" 数组逐位精确比对；保留断言
//     操作 assert_size / assert_items 由 runner 层实现，result 恒记 null；
//   - "error" case 断言「某 op 抛出携带 "dslib.<CODE>" 的异常」，不做任何 out
//     比对——以此区分「真的抛了错」与「返回值碰巧等于预期」（FORMAT.md §4）。
//
// 本文件注册 stack（WP-005）；seqlist / linklist / doublylinklist / queue / deque
// 五结构由 WP-005b 接入完毕——六结构矩阵链路全线贯通；M2 三结构 string /
// sparsematrix / glist（WP-M2-CPP）按同一三步接入——九结构全注册；M3 树族
// 三结构 binarytree / bst / heap（LANE-CPP-M3a）接入——十二结构全注册，
// 树遍历保留断言词 assert_preorder / assert_inorder / assert_postorder
//（FORMAT.md §3）一并在此实现（run_op，经各树会话的 traverse 观测入口）。

#include "ds/stack.hpp"

#include "ds/binarytree.hpp"
#include "ds/bst.hpp"
#include "ds/avl.hpp"
#include "ds/rbtree.hpp"
#include "ds/huffman.hpp"
#include "ds/deque.hpp"
#include "ds/doublylinklist.hpp"
#include "ds/glist.hpp"
#include "ds/heap.hpp"
#include "ds/linklist.hpp"
#include "ds/queue.hpp"
#include "ds/seqlist.hpp"
#include "ds/sparsematrix.hpp"
#include "ds/string.hpp"
// M3 尾批 + M4/M5/M6 剩余结构（LANE-CPP-REMAINING）：
// unionfind / trie / graph / hash / skiplist / bloomfilter / sorting
#include "ds/bloomfilter.hpp"
#include "ds/graph.hpp"
#include "ds/hash.hpp"
#include "ds/skiplist.hpp"
#include "ds/sorting.hpp"
#include "ds/trie.hpp"
#include "ds/unionfind.hpp"

// M3 树族白盒观测探针（tests/tree_probe.hpp）：树形态快照（层序 + 三种深度
// 优先遍历）不走实现公开 API（00-naming §1.6），经 friend 探针取只读快照。
#include "tree_probe.hpp"

#include <gtest/gtest.h>

#include <cstddef>    // std::size_t
#include <exception>  // std::exception
#include <fstream>    // std::ifstream
#include <functional>  // std::function
#include <iterator>   // std::istreambuf_iterator
#include <map>        // std::map
#include <memory>     // std::make_shared
#include <optional>   // std::optional
#include <stdexcept>  // std::runtime_error
#include <string>
#include <utility>    // std::move, std::pair
#include <vector>

namespace dslib_test {

// runner 层错误（矩阵文件不可读 / 格式非法 / 词表外方法 / 参数个数不符）。
// 注意与 ADT 错误（"dslib.<CODE>"，spec/errors.json）区分：后者是被测实现的行为
// （error case 的断言对象），前者是 runner 或矩阵自身的缺陷（直接判失败）。
struct RunnerError : std::runtime_error {
  using std::runtime_error::runtime_error;
};

// ============================================================================
// namespace json — 极简 JSON 解析器（矩阵白名单类型的子集）
// ============================================================================
namespace json {

// JSON 值：矩阵白名单共 6 种（FORMAT.md §2）。用「标签 + 全成员」的朴素表示而
// 不是 union/variant：可读性优先（开发文档 §5.5.1 第 1 条），矩阵规模很小，
// 空间代价可忽略；学生读这个结构不需要任何模板知识。
struct Value {
  enum class Kind { Null, Bool, Int, Str, Arr, Obj };

  Kind kind = Kind::Null;
  bool bool_v = false;
  long long int_v = 0;
  std::string str_v;
  std::vector<Value> arr_v;                              // 同质数组（矩阵约定）
  std::vector<std::pair<std::string, Value>> obj_v;      // 对象：键值对序列

  // 工厂函数：构造处即标明类型，避免「先默认构造再补字段」的中间状态。
  static Value null_value() { return Value{}; }
  static Value boolean(bool b) {
    Value v;
    v.kind = Kind::Bool;
    v.bool_v = b;
    return v;
  }
  static Value integer(long long i) {
    Value v;
    v.kind = Kind::Int;
    v.int_v = i;
    return v;
  }
  static Value str(std::string s) {
    Value v;
    v.kind = Kind::Str;
    v.str_v = std::move(s);
    return v;
  }
  static Value array(std::vector<Value> a) {
    Value v;
    v.kind = Kind::Arr;
    v.arr_v = std::move(a);
    return v;
  }
  static Value object(std::vector<std::pair<std::string, Value>> members) {
    Value v;
    v.kind = Kind::Obj;
    v.obj_v = std::move(members);
    return v;
  }
};

// 在对象里按键查找，找不到返回 nullptr（调用方判空给错误消息）。
const Value* find_field(const Value& object_value, const std::string& key) {
  for (const auto& member : object_value.obj_v) {
    if (member.first == key) {
      return &member.second;
    }
  }
  return nullptr;
}

// 精确相等（FORMAT.md §2：数值一律精确 ==，矩阵不含浮点）。
// 递归比较数组；对象不参与矩阵值域比较（仅用于文件结构），返回 false。
bool equal(const Value& a, const Value& b) {
  if (a.kind != b.kind) {
    return false;
  }
  switch (a.kind) {
    case Value::Kind::Null:
      return true;
    case Value::Kind::Bool:
      return a.bool_v == b.bool_v;
    case Value::Kind::Int:
      return a.int_v == b.int_v;
    case Value::Kind::Str:
      return a.str_v == b.str_v;
    case Value::Kind::Arr: {
      if (a.arr_v.size() != b.arr_v.size()) {
        return false;
      }
      for (std::size_t i = 0; i < a.arr_v.size(); ++i) {
        if (!equal(a.arr_v[i], b.arr_v[i])) {
          return false;
        }
      }
      return true;
    }
    case Value::Kind::Obj:
      return false;  // 矩阵值域不含对象比较
  }
  return false;  // 兜底：所有 Kind 分支已覆盖
}

// 诊断用文本化（仅给 gtest 失败消息定位用，不是完整 JSON 序列化）。
std::string to_text(const Value& v) {
  switch (v.kind) {
    case Value::Kind::Null:
      return "null";
    case Value::Kind::Bool:
      return v.bool_v ? "true" : "false";
    case Value::Kind::Int:
      return std::to_string(v.int_v);
    case Value::Kind::Str:
      return "\"" + v.str_v + "\"";
    case Value::Kind::Arr: {
      std::string out = "[";
      for (std::size_t i = 0; i < v.arr_v.size(); ++i) {
        if (i != 0) {
          out += ", ";
        }
        out += to_text(v.arr_v[i]);
      }
      return out + "]";
    }
    case Value::Kind::Obj:
      return "{...}";  // 对象仅出现在文件结构层，不进失败消息
  }
  return "?";  // 兜底：所有 Kind 分支已覆盖
}

// 递归下降解析器：一个位置指针 + 每种语法结构一个 parse_* 函数，与
// ECMA-404 文法一一对应。为什么手写而不用第三方库：本库 CI 零第三方依赖
// （开发文档 §5），且矩阵文法极小——这正是它的教学价值。
class Parser {
public:
  explicit Parser(std::string text) : text_(std::move(text)) {}

  // 入口：解析一个完整 JSON 值，并拒绝值尾部的多余字符。
  Value parse() {
    skip_ws();
    Value v = parse_value();
    skip_ws();
    if (pos_ != text_.size()) {
      fail("trailing characters after JSON value");
    }
    return v;
  }

private:
  std::string text_;
  std::size_t pos_ = 0;  // 当前读入位置（只前进，不回溯）

  [[noreturn]] void fail(const std::string& msg) const {
    throw RunnerError("matrix json parse error at offset " + std::to_string(pos_) + ": " + msg);
  }

  // 前瞻（不消费）：文件已读完仍需要字符 = 格式错误。
  char peek() const {
    if (pos_ >= text_.size()) {
      fail("unexpected end of input");
    }
    return text_[pos_];
  }

  // 安全前瞻（不消费）：读完返回 '\0'，供「可能到结尾」的判断用。
  char peek_or_end() const { return pos_ < text_.size() ? text_[pos_] : '\0'; }

  bool is_digit(char c) const { return c >= '0' && c <= '9'; }

  void skip_ws() {
    while (pos_ < text_.size()) {
      char c = text_[pos_];
      if (c == ' ' || c == '\t' || c == '\n' || c == '\r') {
        ++pos_;
      } else {
        break;
      }
    }
  }

  // 字面量匹配（null / true / false），不匹配即报错。
  void expect_word(const std::string& word) {
    if (text_.compare(pos_, word.size(), word) != 0) {
      fail("invalid literal, expected '" + word + "'");
    }
    pos_ += word.size();
  }

  // 文法入口：<value> := null | true | false | <int> | <string> | <array> | <object>
  Value parse_value() {
    char c = peek();
    if (c == 'n') {
      expect_word("null");
      return Value::null_value();
    }
    if (c == 't') {
      expect_word("true");
      return Value::boolean(true);
    }
    if (c == 'f') {
      expect_word("false");
      return Value::boolean(false);
    }
    if (c == '"') {
      return Value::str(parse_string());
    }
    if (c == '[') {
      return parse_array();
    }
    if (c == '{') {
      return parse_object();
    }
    if (c == '-' || is_digit(c)) {
      return parse_int();
    }
    fail(std::string("unexpected character '") + c + "'");
  }

  // 整数：可选负号 + 数字串。矩阵禁止浮点（FORMAT.md §2），故在词法层直接
  // 拒绝 '.'/'e'/'E'——「解析器即规范」，非法矩阵在这里就死掉而不是带病比对。
  Value parse_int() {
    std::string digits;
    if (peek() == '-') {
      digits.push_back('-');
      ++pos_;
    }
    if (!is_digit(peek_or_end())) {
      fail("digit expected");
    }
    while (is_digit(peek_or_end())) {
      digits.push_back(text_[pos_]);
      ++pos_;
    }
    char next = peek_or_end();
    if (next == '.' || next == 'e' || next == 'E') {
      fail("floating-point numbers are not allowed in the matrix (FORMAT.md section 2)");
    }
    long long value = 0;
    try {
      value = std::stoll(digits);
    } catch (const std::exception&) {
      fail("integer '" + digits + "' out of range");
    }
    return Value::integer(value);
  }

  // 字符串：双引号包裹；仅支持 JSON 常见转义，\u 转义按白名单思维直接拒绝。
  std::string parse_string() {
    if (peek() != '"') {
      fail("string must start with '\"'");
    }
    ++pos_;  // consume 开引号
    std::string out;
    while (true) {
      if (pos_ >= text_.size()) {
        fail("unterminated string");
      }
      char c = text_[pos_];
      ++pos_;
      if (c == '"') {
        return out;  // 闭引号：字符串结束
      }
      if (c != '\\') {
        out.push_back(c);
        continue;
      }
      if (pos_ >= text_.size()) {
        fail("unterminated escape");
      }
      char e = text_[pos_];
      ++pos_;
      switch (e) {
        case '"': out.push_back('"'); break;
        case '\\': out.push_back('\\'); break;
        case '/': out.push_back('/'); break;
        case 'n': out.push_back('\n'); break;
        case 't': out.push_back('\t'); break;
        case 'r': out.push_back('\r'); break;
        case 'b': out.push_back('\b'); break;
        case 'f': out.push_back('\f'); break;
        default: fail("unsupported escape '\\" + std::string(1, e) + "'");
      }
    }
  }

  // 数组：'[' (<value> (',' <value>)*)? ']'；空数组与尾随逗号（后者会被
  // 下一轮 parse_value 的 'unexpected character' 自然拒绝）都正确处理。
  Value parse_array() {
    ++pos_;  // consume '['
    std::vector<Value> elements;
    skip_ws();
    if (peek_or_end() == ']') {  // 空数组
      ++pos_;
      return Value::array(std::move(elements));
    }
    while (true) {
      skip_ws();
      elements.push_back(parse_value());
      skip_ws();
      char c = peek();
      if (c == ']') {
        ++pos_;
        return Value::array(std::move(elements));
      }
      if (c != ',') {
        fail("expected ',' or ']' inside array");
      }
      ++pos_;  // consume ','，进入下一元素
    }
  }

  // 对象：'{' (<string> ':' <value> (',' <string> ':' <value>)*)? '}'。
  // 对象只出现在矩阵文件结构层（文件头 / case 头），矩阵值域不含对象。
  Value parse_object() {
    ++pos_;  // consume '{'
    std::vector<std::pair<std::string, Value>> members;
    skip_ws();
    if (peek_or_end() == '}') {  // 空对象
      ++pos_;
      return Value::object(std::move(members));
    }
    while (true) {
      skip_ws();
      std::string key = parse_string();
      skip_ws();
      if (peek() != ':') {
        fail("expected ':' after object key");
      }
      ++pos_;  // consume ':'
      skip_ws();
      Value v = parse_value();
      members.emplace_back(std::move(key), std::move(v));
      skip_ws();
      char c = peek();
      if (c == '}') {
        ++pos_;
        return Value::object(std::move(members));
      }
      if (c != ',') {
        fail("expected ',' or '}' inside object");
      }
      ++pos_;  // consume ','，进入下一键值对
    }
  }
};

// json::Value 的元素级相等（供 contains 分派用：实现层 contains(const T&) 需要
// T 可 ==，T 即 Value）。为什么放在 namespace json 内且用自由函数：contains 是
// 模板方法，x == e 是依赖表达式，只走实参关联命名空间查找（ADL）——operator==
// 必须与 Value 同属 namespace json 才能被找到；语义上只转发 json::equal
// （相等语义的唯一权威定义，单一事实源），矩阵元素值域（整数/字符串/布尔/null）
// 恰在其完整覆盖内。
inline bool operator==(const Value& a, const Value& b) { return equal(a, b); }

// json::Value 的全序（M3 树族起用：BST 的键比较 / heap 的堆序比较需要对
// Value 排序——同 operator== 一样必须放 namespace json 内走 ADL）。序的定义：
// 按类型种类（Null < Bool < Int < Str < Arr——枚举声明序）先比 kind，同
// kind 再比载荷；矩阵 ops 的树结构元素参数全为整数（FORMAT.md §2 白名单 +
// 各树契约 §1 值域），跨 kind 比较在合法矩阵中不出现，此序仅为其提供
// 确定性兜底（同 equal 的「单一事实源」取向：语义权威在此，不散落各处）。
inline bool operator<(const Value& a, const Value& b) {
  if (a.kind != b.kind) {
    return static_cast<int>(a.kind) < static_cast<int>(b.kind);
  }
  switch (a.kind) {
    case Value::Kind::Null:
      return false;  // 同为 null：等价（不小于）
    case Value::Kind::Bool:
      return static_cast<int>(a.bool_v) < static_cast<int>(b.bool_v);
    case Value::Kind::Int:
      return a.int_v < b.int_v;
    case Value::Kind::Str:
      return a.str_v < b.str_v;
    case Value::Kind::Arr: {
      // 数组：字典序（std::vector 的 operator< 同构——元素间递归用本 operator<，
      // ADL 命中）。
      return a.arr_v < b.arr_v;
    }
    case Value::Kind::Obj:
      return false;  // 对象不参与矩阵值域比较（与 equal 同口径）
  }
  return false;  // 兜底：所有 Kind 分支已覆盖
}

// json::Value 的加法（M3 次批 huffman 起用：Huffman<T> 的合并规则需要 T 支持
// operator+ 以计算新内部结点权 = 两子树根权之和，契约 §4 方法 1 / §2 不变量 3）。
// 同 operator== / operator< 一样必须放 namespace json 内走 ADL——Huffman<Value>
// 的模板方法 merge_two_min 中 left_node->key + right_node->key 的依赖表达式
// 经 ADL 命中本函数。矩阵 huffman.json 的权值全为正整数（契约 §1 值域），
// 故仅 Int kind 有意义；非 Int kind 在合法矩阵中不出现，此处兜底返回 null
// （与 operator< 的「确定性兜底」取向一致）。
inline Value operator+(const Value& a, const Value& b) {
  if (a.kind == Value::Kind::Int && b.kind == Value::Kind::Int) {
    return Value::integer(a.int_v + b.int_v);
  }
  return Value::null_value();  // 非 Int 兜底（合法矩阵不触发）
}

}  // namespace json

// std::hash<json::Value> 特化（M5 hash/bloomfilter 起用：Hash<T> 与 BloomFilter<T>
// 内部用 std::hash<T> 将键/元素映射到桶/位位置，T = Value 需要本特化才能实例化）。
// 特化必须放 namespace std（标准库特化规则），不能放 namespace json——但可以
// 在 json::Value 完整定义之后定义。哈希值由 kind + 载荷组合决定（与 operator==
// /operator< 的「单一事实源」取向一致：合法矩阵元素为整数/字符串/布尔/null，
// 此处覆盖完整值域）。Str 哈希用 std::hash<std::string>，Int 用 std::hash<long long>，
// Bool 用 std::hash<bool>，Arr 递归累加元素哈希，Null 固定种子。
namespace std {
template <> struct hash<dslib_test::json::Value> {
  std::size_t operator()(const dslib_test::json::Value& v) const noexcept {
    // FNV-1a 风格组合：kind 种子 + 载荷哈希
    std::size_t h = static_cast<std::size_t>(v.kind);
    switch (v.kind) {
      case dslib_test::json::Value::Kind::Null:
        h ^= 0x0;  // 固定
        break;
      case dslib_test::json::Value::Kind::Bool:
        h ^= std::hash<bool>{}(v.bool_v) + 0x9e3779b9 + (h << 6) + (h >> 2);
        break;
      case dslib_test::json::Value::Kind::Int:
        h ^= std::hash<long long>{}(v.int_v) + 0x9e3779b9 + (h << 6) + (h >> 2);
        break;
      case dslib_test::json::Value::Kind::Str:
        h ^= std::hash<std::string>{}(v.str_v) + 0x9e3779b9 + (h << 6) + (h >> 2);
        break;
      case dslib_test::json::Value::Kind::Arr: {
        for (const auto& elem : v.arr_v) {
          h ^= operator()(elem) + 0x9e3779b9 + (h << 6) + (h >> 2);
        }
        break;
      }
      case dslib_test::json::Value::Kind::Obj:
        break;  // 对象不参与矩阵值域（与 equal/operator< 同口径）
    }
    return h;
  }
};
}  // namespace std

// ============================================================================
// namespace matrix — ADT 注册表 + case 执行器
// ============================================================================
namespace matrix {

using json::Value;

// 一个 ADT 会话：一个 case 构造一个新实例（case 之间状态独立），runner 通过
// 四个观测入口驱动它。元素类型统一用 json::Value——矩阵元素白名单是
// 整数/字符串/布尔/null（FORMAT.md §2），用 Value 承载即可让同一 runner
// 支持任意 ADT 的任意标量元素，无需为每种元素类型实例化不同的 Stack<T>。
struct AdtSession {
  std::string spec_id;  // 实现声明的 SPEC_ID，形如 "dslib.stack@1"

  // assert_size 的观测入口：当前元素个数。
  std::function<std::size_t()> size;

  // assert_items 的观测入口：规范顺序元素快照（各契约 §5 的迭代顺序）。
  std::function<std::vector<Value>()> items;

  // assert_preorder / assert_inorder / assert_postorder 的观测入口
  //（FORMAT.md §3 树遍历保留断言词，M3 树族起用）：深度优先遍历快照，
  // "preorder" / "inorder" / "postorder" 分派三种次序。仅树结构会话提供
  //（线性结构无遍历语义）；空的可调用对象 = 本结构不支持遍历断言
  //（矩阵对线性结构用这三个断言词即矩阵缺陷，run_op 报错）。
  std::function<std::vector<Value>(const std::string&)> traverse;

  // 方法分派入口：按契约第 4 节调用实现方法，返回被观测的返回值
  //（void 操作返回 null；实现抛出的异常原样向上传播，由 case 执行器断言）。
  std::function<Value(const std::string&, const std::vector<Value>&)> call;
};

// 注册表条目类型：无状态工厂函数指针（adt 名 → 构造实例 + 方法分派器）。
using SessionFactory = AdtSession (*)();

// 参数个数校验（词表封闭：方法签名由契约定死，个数不符即矩阵缺陷）。
void require_args(const std::string& method, const std::vector<Value>& args, std::size_t n) {
  if (args.size() != n) {
    throw RunnerError("op '" + method + "': expected " + std::to_string(n) + " argument(s), got " +
                      std::to_string(args.size()));
  }
}

// stack 会话工厂：每个 case 调用一次，构造全新的 ds::Stack<json::Value>。
// shared_ptr 只为让三个 lambda 共享同一实例——runner 不用手写生命周期。
AdtSession make_stack_session() {
  auto stack = std::make_shared<ds::Stack<Value>>();

  AdtSession session;
  session.spec_id = ds::Stack<Value>::SPEC_ID;

  session.size = [stack] { return stack->size(); };

  // 规范顺序快照（栈底→栈顶，契约 stack.md §5）：Stack 不公开迭代器
  //（assert_items 是 runner 层保留词，不进入实现公开 API，00-naming §1.6），
  // 与 stack_test.cpp 的 snapshot 同思路：拷贝副本逐次 pop 得到 栈顶→栈底，
  // 反转即规范顺序。副本操作不影响原栈（C++ 值语义深拷贝，契约 §3）。
  session.items = [stack] {
    ds::Stack<Value> copy = *stack;
    std::vector<Value> top_to_bottom;
    while (!copy.empty()) {
      top_to_bottom.push_back(copy.pop());
    }
    return std::vector<Value>(top_to_bottom.rbegin(), top_to_bottom.rend());
  };

  // 方法分派：方法名与参数个数严格按契约 stack.md §4（六方法，无重载）。
  session.call = [stack](const std::string& method, const std::vector<Value>& args) -> Value {
    if (method == "push") {
      require_args(method, args, 1);
      stack->push(args[0]);
      return Value::null_value();  // void 操作 result 恒 null（FORMAT.md §1）
    }
    if (method == "pop") {
      require_args(method, args, 0);
      return stack->pop();  // 返回被移除元素（FORMAT.md §1）
    }
    if (method == "top") {
      require_args(method, args, 0);
      return stack->top();  // const T& 拷贝入 Value
    }
    if (method == "size") {
      require_args(method, args, 0);
      return Value::integer(static_cast<long long>(stack->size()));
    }
    if (method == "empty") {
      require_args(method, args, 0);
      return Value::boolean(stack->empty());
    }
    if (method == "clear") {
      require_args(method, args, 0);
      stack->clear();
      return Value::null_value();
    }
    throw RunnerError("stack: method '" + method + "' is not in the matrix word list");
  };

  return session;
}

// ---- 线性表三结构共用分派说明（写一次，三个工厂共用）----
// 方法集与各契约 §4 一一对应（get_at/set_at/insert_at/remove_at 带下标参数；
// contains 带元素参数；其余无参）。下标统一 int 承接：seqlist/linklist 公开签名
// 本就是 int；doublylinklist 的 get_at/set_at/remove_at 签名为 std::size_t、
// insert_at 为 int——负下标在实现内转为 size_t 后必然 >= size_ 而走 BOUNDS，
// 与 seqlist/linklist 的 INVALID 行为不同，矩阵 doublylinklist.json 的负下标
// error case 仅出现在 insert_at（其签名本就是 int，直接 INVALID），不冲突。
// get_at 返回 const T&：const Value& 被拷入新 Value 后返回（函数返回临时拷贝，
// 与 stack 工厂 top() 同思路），无悬垂。

// seqlist 会话工厂（契约 seqlist.md §4 九方法 / §5 规范顺序 = 下标正序）。
AdtSession make_seqlist_session() {
  auto list = std::make_shared<ds::SeqList<Value>>();

  AdtSession session;
  session.spec_id = ds::SeqList<Value>::SPEC_ID;

  session.size = [list] { return list->size(); };

  // 规范顺序快照（下标正序，seqlist.md §5）：get_at 逐位取——快照不消耗
  // 状态（对照 stack 用副本 pop 的写法：顺序表只读观测 get_at 恰是 O(1)×n）。
  session.items = [list] {
    std::vector<Value> items;
    const int n = static_cast<int>(list->size());
    for (int i = 0; i < n; ++i) {
      items.push_back(list->get_at(i));
    }
    return items;
  };

  session.call = [list](const std::string& method, const std::vector<Value>& args) -> Value {
    if (method == "get_at") {
      require_args(method, args, 1);
      return list->get_at(static_cast<int>(args[0].int_v));
    }
    if (method == "set_at") {
      require_args(method, args, 2);
      list->set_at(static_cast<int>(args[0].int_v), args[1]);
      return Value::null_value();
    }
    if (method == "insert_at") {
      require_args(method, args, 2);
      list->insert_at(static_cast<int>(args[0].int_v), args[1]);
      return Value::null_value();
    }
    if (method == "remove_at") {
      require_args(method, args, 1);
      return list->remove_at(static_cast<int>(args[0].int_v));  // 返回被移除元素
    }
    if (method == "append") {
      require_args(method, args, 1);
      list->append(args[0]);
      return Value::null_value();
    }
    if (method == "contains") {
      require_args(method, args, 1);
      return Value::boolean(list->contains(args[0]));
    }
    if (method == "size") {
      require_args(method, args, 0);
      return Value::integer(static_cast<long long>(list->size()));
    }
    if (method == "empty") {
      require_args(method, args, 0);
      return Value::boolean(list->empty());
    }
    if (method == "clear") {
      require_args(method, args, 0);
      list->clear();
      return Value::null_value();
    }
    throw RunnerError("seqlist: method '" + method + "' is not in the matrix word list");
  };

  return session;
}

// linklist 会话工厂（契约 linklist.md §4 九方法 / §5 规范顺序 = 下标正序）。
// 快照与分派结构与 seqlist 同（行为对契约而非实现：两实现 get_at 均只读）。
AdtSession make_linklist_session() {
  auto list = std::make_shared<ds::LinkList<Value>>();

  AdtSession session;
  session.spec_id = ds::LinkList<Value>::SPEC_ID;

  session.size = [list] { return list->size(); };

  session.items = [list] {
    std::vector<Value> items;
    const int n = static_cast<int>(list->size());
    for (int i = 0; i < n; ++i) {
      items.push_back(list->get_at(i));
    }
    return items;
  };

  session.call = [list](const std::string& method, const std::vector<Value>& args) -> Value {
    if (method == "get_at") {
      require_args(method, args, 1);
      return list->get_at(static_cast<int>(args[0].int_v));
    }
    if (method == "set_at") {
      require_args(method, args, 2);
      list->set_at(static_cast<int>(args[0].int_v), args[1]);
      return Value::null_value();
    }
    if (method == "insert_at") {
      require_args(method, args, 2);
      list->insert_at(static_cast<int>(args[0].int_v), args[1]);
      return Value::null_value();
    }
    if (method == "remove_at") {
      require_args(method, args, 1);
      return list->remove_at(static_cast<int>(args[0].int_v));
    }
    if (method == "append") {
      require_args(method, args, 1);
      list->append(args[0]);
      return Value::null_value();
    }
    if (method == "contains") {
      require_args(method, args, 1);
      return Value::boolean(list->contains(args[0]));
    }
    if (method == "size") {
      require_args(method, args, 0);
      return Value::integer(static_cast<long long>(list->size()));
    }
    if (method == "empty") {
      require_args(method, args, 0);
      return Value::boolean(list->empty());
    }
    if (method == "clear") {
      require_args(method, args, 0);
      list->clear();
      return Value::null_value();
    }
    throw RunnerError("linklist: method '" + method + "' is not in the matrix word list");
  };

  return session;
}

// doublylinklist 会话工厂（契约 doublylinklist.md §4 九方法 / §5 正序）。
// 注意与 seqlist/linklist 的签名差异：get_at/set_at/remove_at 参数为
// std::size_t（无负值域）——负下标按 unsigned 回绕成大正数，恒判越界 → BOUNDS，
// 这与该契约矩阵的 error case 分布一致（INVALID 仅 insert_at 负参）。
AdtSession make_doublylinklist_session() {
  auto list = std::make_shared<ds::DoublyLinkList<Value>>();

  AdtSession session;
  session.spec_id = ds::DoublyLinkList<Value>::SPEC_ID;

  session.size = [list] { return list->size(); };

  session.items = [list] {
    std::vector<Value> items;
    const std::size_t n = list->size();
    for (std::size_t i = 0; i < n; ++i) {
      items.push_back(list->get_at(i));
    }
    return items;
  };

  session.call = [list](const std::string& method, const std::vector<Value>& args) -> Value {
    if (method == "get_at") {
      require_args(method, args, 1);
      return list->get_at(static_cast<std::size_t>(args[0].int_v));
    }
    if (method == "set_at") {
      require_args(method, args, 2);
      list->set_at(static_cast<std::size_t>(args[0].int_v), args[1]);
      return Value::null_value();
    }
    if (method == "insert_at") {
      require_args(method, args, 2);
      list->insert_at(static_cast<int>(args[0].int_v), args[1]);
      return Value::null_value();
    }
    if (method == "remove_at") {
      require_args(method, args, 1);
      return list->remove_at(static_cast<std::size_t>(args[0].int_v));
    }
    if (method == "append") {
      require_args(method, args, 1);
      list->append(args[0]);
      return Value::null_value();
    }
    if (method == "contains") {
      require_args(method, args, 1);
      return Value::boolean(list->contains(args[0]));
    }
    if (method == "size") {
      require_args(method, args, 0);
      return Value::integer(static_cast<long long>(list->size()));
    }
    if (method == "empty") {
      require_args(method, args, 0);
      return Value::boolean(list->empty());
    }
    if (method == "clear") {
      require_args(method, args, 0);
      list->clear();
      return Value::null_value();
    }
    throw RunnerError("doublylinklist: method '" + method + "' is not in the matrix word list");
  };

  return session;
}

// queue 会话工厂（契约 queue.md §4 六方法 / §5 规范顺序 = 队头→队尾）。
// 快照用副本逐次 dequeue（对照 stack 工厂：消耗型结构无只读遍历，值语义深
// 拷贝副本上出队不影响原队列）。
AdtSession make_queue_session() {
  auto queue = std::make_shared<ds::Queue<Value>>();

  AdtSession session;
  session.spec_id = ds::Queue<Value>::SPEC_ID;

  session.size = [queue] { return queue->size(); };

  session.items = [queue] {
    ds::Queue<Value> copy = *queue;
    std::vector<Value> head_to_tail;
    while (!copy.empty()) {
      head_to_tail.push_back(copy.dequeue());  // 出队序恰是队头→队尾
    }
    return head_to_tail;
  };

  session.call = [queue](const std::string& method, const std::vector<Value>& args) -> Value {
    if (method == "enqueue") {
      require_args(method, args, 1);
      queue->enqueue(args[0]);
      return Value::null_value();
    }
    if (method == "dequeue") {
      require_args(method, args, 0);
      return queue->dequeue();  // 返回被移除元素
    }
    if (method == "front") {
      require_args(method, args, 0);
      return queue->front();
    }
    if (method == "size") {
      require_args(method, args, 0);
      return Value::integer(static_cast<long long>(queue->size()));
    }
    if (method == "empty") {
      require_args(method, args, 0);
      return Value::boolean(queue->empty());
    }
    if (method == "clear") {
      require_args(method, args, 0);
      queue->clear();
      return Value::null_value();
    }
    throw RunnerError("queue: method '" + method + "' is not in the matrix word list");
  };

  return session;
}

// deque 会话工厂（契约 deque.md §4 七方法：无 front/back 只读观测，两端观测
// 由 pop 返回值承载 / §5 规范顺序 = 头→尾）。快照用副本逐次 pop_front。
AdtSession make_deque_session() {
  auto deque = std::make_shared<ds::Deque<Value>>();

  AdtSession session;
  session.spec_id = ds::Deque<Value>::SPEC_ID;

  session.size = [deque] { return deque->size(); };

  session.items = [deque] {
    ds::Deque<Value> copy = *deque;
    std::vector<Value> head_to_tail;
    while (!copy.empty()) {
      head_to_tail.push_back(copy.pop_front());  // 头出序恰是头→尾
    }
    return head_to_tail;
  };

  session.call = [deque](const std::string& method, const std::vector<Value>& args) -> Value {
    if (method == "push_front") {
      require_args(method, args, 1);
      deque->push_front(args[0]);
      return Value::null_value();
    }
    if (method == "push_back") {
      require_args(method, args, 1);
      deque->push_back(args[0]);
      return Value::null_value();
    }
    if (method == "pop_front") {
      require_args(method, args, 0);
      return deque->pop_front();
    }
    if (method == "pop_back") {
      require_args(method, args, 0);
      return deque->pop_back();
    }
    if (method == "size") {
      require_args(method, args, 0);
      return Value::integer(static_cast<long long>(deque->size()));
    }
    if (method == "empty") {
      require_args(method, args, 0);
      return Value::boolean(deque->empty());
    }
    if (method == "clear") {
      require_args(method, args, 0);
      deque->clear();
      return Value::null_value();
    }
    throw RunnerError("deque: method '" + method + "' is not in the matrix word list");
  };

  return session;
}

// ============================================================================
// M2 三结构会话工厂（WP-M2-CPP）：string / sparsematrix / glist
//（同样按「工厂 + 注册行 + TEST 块」三步接入，参考 make_seqlist_session 写法）
// ============================================================================

// string 会话工厂（契约 string.md §4 九方法 / §5 规范顺序 = 下标正序）。
// 矩阵字符值用短字符串承载（"a" 等，契约 §7）而 C++ 实现元素载体为 char
//（string.hpp 载体取舍注记）——本工厂承担「短字符串 ↔ char」的跨形态转换：
// 入参短字符串取唯一字符（非单字符短字符串属矩阵缺陷，校验后报 RunnerError），
// 出参 char 包装回短字符串（json::Value 的 Str 形态，与矩阵 out 对账）。
AdtSession make_string_session() {
  auto str = std::make_shared<ds::Str>();

  AdtSession session;
  session.spec_id = ds::Str::SPEC_ID;

  session.size = [str] { return str->size(); };

  // 规范顺序快照（字符正序，string.md §5）：逐下标 get_at 收集为
  // 「单字符短字符串」数组（与矩阵 assert_items 的 ["a","b"] 形态对齐）。
  session.items = [str] {
    std::vector<Value> items;
    const int n = static_cast<int>(str->size());
    for (int i = 0; i < n; ++i) {
      items.push_back(Value::str(std::string(1, str->get_at(i))));
    }
    return items;
  };

  // 短字符串（矩阵元素承载）→ char（实现元素承载）：长度必须恰为 1
  //（「一元一字符」的矩阵侧形态约束；违者属矩阵缺陷而非 ADT 错误）。
  auto char_arg = [](const Value& v) -> char {
    if (v.kind != Value::Kind::Str || v.str_v.size() != 1) {
      throw RunnerError("string: element argument must be a single-character string");
    }
    return v.str_v[0];
  };

  session.call = [str, char_arg](const std::string& method, const std::vector<Value>& args) -> Value {
    if (method == "get_at") {
      require_args(method, args, 1);
      // char → 短字符串（矩阵观测形态）。
      return Value::str(std::string(1, str->get_at(static_cast<int>(args[0].int_v))));
    }
    if (method == "set_at") {
      require_args(method, args, 2);
      str->set_at(static_cast<int>(args[0].int_v), char_arg(args[1]));
      return Value::null_value();
    }
    if (method == "insert_at") {
      require_args(method, args, 2);
      str->insert_at(static_cast<int>(args[0].int_v), char_arg(args[1]));
      return Value::null_value();
    }
    if (method == "remove_at") {
      require_args(method, args, 1);
      return Value::str(std::string(1, str->remove_at(static_cast<int>(args[0].int_v))));
    }
    if (method == "append") {
      require_args(method, args, 1);
      str->append(char_arg(args[0]));
      return Value::null_value();
    }
    if (method == "contains") {
      require_args(method, args, 1);
      return Value::boolean(str->contains(char_arg(args[0])));
    }
    if (method == "size") {
      require_args(method, args, 0);
      return Value::integer(static_cast<long long>(str->size()));
    }
    if (method == "empty") {
      require_args(method, args, 0);
      return Value::boolean(str->empty());
    }
    if (method == "clear") {
      require_args(method, args, 0);
      str->clear();
      return Value::null_value();
    }
    throw RunnerError("string: method '" + method + "' is not in the matrix word list");
  };

  return session;
}

// sparsematrix 会话工厂（契约 sparsematrix.md §4 九方法 / §5 规范顺序 =
// 三元组 (row, col) 字典序严格递增）。矩阵三元组用 [row, col, value] 整数数组
// 承载而 C++ 实现单项为 ds::Triple 聚合体——本工厂承担两形态的互转：
// 入参 [r,c,v] 数组 → Triple（结构非法属矩阵缺陷，校验后报 RunnerError）；
// get_at/remove_at 返回 Triple → [r,c,v] 数组（与矩阵 out / assert_items 的
// [[r,c,v],...] 形态对齐，任务单 DOD #4 的转数组要求）。
AdtSession make_sparsematrix_session() {
  auto matrix = std::make_shared<ds::SparseMatrix>();

  AdtSession session;
  session.spec_id = ds::SparseMatrix::SPEC_ID;

  session.size = [matrix] { return matrix->size(); };

  // Triple → [row, col, value] 整数数组（矩阵比对形态）；get_at 返回的
  // const Triple& 被拷入 Value（函数返回临时拷贝，无悬垂）。
  auto triple_to_value = [](const ds::Triple& t) -> Value {
    std::vector<Value> triple;
    triple.push_back(Value::integer(t.row));
    triple.push_back(Value::integer(t.col));
    triple.push_back(Value::integer(t.value));
    return Value::array(std::move(triple));
  };

  // 规范顺序快照（字典序三元组表，sparsematrix.md §5）：逐下标 get_at。
  session.items = [matrix, triple_to_value] {
    std::vector<Value> items;
    const int n = static_cast<int>(matrix->size());
    for (int i = 0; i < n; ++i) {
      items.push_back(triple_to_value(matrix->get_at(i)));
    }
    return items;
  };

  // 矩阵 [r,c,v] 数组 → ds::Triple（结构形态校验：恰三整数；坐标/值的
  // 语义合法性由实现校验并抛 INVALID——error case 的断言对象）。
  auto triple_arg = [](const Value& v) -> ds::Triple {
    if (v.kind != Value::Kind::Arr || v.arr_v.size() != 3 ||
        v.arr_v[0].kind != Value::Kind::Int || v.arr_v[1].kind != Value::Kind::Int ||
        v.arr_v[2].kind != Value::Kind::Int) {
      throw RunnerError("sparsematrix: triple argument must be [row, col, value] integers");
    }
    return ds::Triple{static_cast<int>(v.arr_v[0].int_v), static_cast<int>(v.arr_v[1].int_v),
                      static_cast<int>(v.arr_v[2].int_v)};
  };

  session.call = [matrix, triple_to_value, triple_arg](const std::string& method,
                                                       const std::vector<Value>& args) -> Value {
    if (method == "get_at") {
      require_args(method, args, 1);
      return triple_to_value(matrix->get_at(static_cast<int>(args[0].int_v)));
    }
    if (method == "set_at") {
      require_args(method, args, 2);
      matrix->set_at(static_cast<int>(args[0].int_v), triple_arg(args[1]));
      return Value::null_value();
    }
    if (method == "insert_at") {
      require_args(method, args, 2);
      matrix->insert_at(static_cast<int>(args[0].int_v), triple_arg(args[1]));
      return Value::null_value();
    }
    if (method == "remove_at") {
      require_args(method, args, 1);
      return triple_to_value(matrix->remove_at(static_cast<int>(args[0].int_v)));
    }
    if (method == "append") {
      require_args(method, args, 1);
      matrix->append(triple_arg(args[0]));
      return Value::null_value();
    }
    if (method == "contains") {
      require_args(method, args, 1);
      return Value::boolean(matrix->contains(triple_arg(args[0])));
    }
    if (method == "size") {
      require_args(method, args, 0);
      return Value::integer(static_cast<long long>(matrix->size()));
    }
    if (method == "empty") {
      require_args(method, args, 0);
      return Value::boolean(matrix->empty());
    }
    if (method == "clear") {
      require_args(method, args, 0);
      matrix->clear();
      return Value::null_value();
    }
    throw RunnerError("sparsematrix: method '" + method + "' is not in the matrix word list");
  };

  return session;
}

// glist 会话工厂（契约 glist.md §4 九方法 / §5 规范顺序 = 顶层下标正序）。
// 矩阵值域不含对象（FORMAT.md §2），本版矩阵 ops 的元素参数仅允许整数原子
//（契约 §4 补充约定：子表不可作为参数出现在矩阵 ops 中）——故本工厂的元素
// 参数一律按原子元素装载：整数 → atom_element(int)。矩阵无子表参数/子表观测
// 的 case（子表观测属 runner 深度观测扩展后的增强项，契约 §7）。
AdtSession make_glist_session() {
  auto glist = std::make_shared<ds::GList>();

  AdtSession session;
  session.spec_id = ds::GList::SPEC_ID;

  session.size = [glist] { return glist->size(); };

  // 规范顺序快照（顶层下标正序，glist.md §5）：本版矩阵 assert_items 的预期值
  // 均为纯原子数组（FORMAT.md §2 同质数组约束），快照按「原子 → 整数、
  // 子表 → null 哨兵」收集（glist.md §5 顶层快照形态；本版矩阵不出现子表项，
  // 该分支为口径完备性保留）。
  session.items = [glist] {
    std::vector<Value> items;
    const int n = static_cast<int>(glist->size());
    for (int i = 0; i < n; ++i) {
      ds::GListElement e = glist->get_at(i);
      if (e.is_atom) {
        items.push_back(Value::integer(e.atom));
      } else {
        items.push_back(Value::null_value());  // 子表哨兵（glist.md §5）
      }
    }
    return items;
  };

  session.call = [glist](const std::string& method, const std::vector<Value>& args) -> Value {
    if (method == "get_at") {
      require_args(method, args, 1);
      ds::GListElement e = glist->get_at(static_cast<int>(args[0].int_v));
      // 原子 → 整数（矩阵观测形态）；子表 → null 哨兵（矩阵值域不含对象，
      // glist.md §5——子表对象的矩阵级观测属增强项，本版矩阵不出现）。
      if (e.is_atom) {
        return Value::integer(e.atom);
      }
      return Value::null_value();
    }
    if (method == "set_at") {
      require_args(method, args, 2);
      glist->set_at(static_cast<int>(args[0].int_v),
                    ds::atom_element(static_cast<int>(args[1].int_v)));
      return Value::null_value();
    }
    if (method == "insert_at") {
      require_args(method, args, 2);
      glist->insert_at(static_cast<int>(args[0].int_v),
                       ds::atom_element(static_cast<int>(args[1].int_v)));
      return Value::null_value();
    }
    if (method == "remove_at") {
      require_args(method, args, 1);
      ds::GListElement removed = glist->remove_at(static_cast<int>(args[0].int_v));
      if (removed.is_atom) {
        return Value::integer(removed.atom);
      }
      return Value::null_value();  // 子表哨兵（同 get_at 口径）
    }
    if (method == "append") {
      require_args(method, args, 1);
      glist->append(ds::atom_element(static_cast<int>(args[0].int_v)));
      return Value::null_value();
    }
    if (method == "contains") {
      require_args(method, args, 1);
      return Value::boolean(glist->contains(ds::atom_element(static_cast<int>(args[0].int_v))));
    }
    if (method == "size") {
      require_args(method, args, 0);
      return Value::integer(static_cast<long long>(glist->size()));
    }
    if (method == "empty") {
      require_args(method, args, 0);
      return Value::boolean(glist->empty());
    }
    if (method == "clear") {
      require_args(method, args, 0);
      glist->clear();
      return Value::null_value();
    }
    throw RunnerError("glist: method '" + method + "' is not in the matrix word list");
  };

  return session;
}

// ============================================================================
// M3 树族三结构会话工厂（LANE-CPP-M3a）：binarytree / bst / heap
//（同样按「工厂 + 注册行 + TEST 块」三步接入）
//
// 树遍历观测的承载（FORMAT.md §3：assert_preorder / assert_inorder /
// assert_postorder 由 runner 统一实现，不进入实现公开 API——00-naming §1.6）：
//   遍历算法 = ds::TreeProbe（tree_probe.hpp，与单元测试共享的白盒探针，
//   数组载体按完全二叉树位序递归 / bst 链式结点沿 left/right 递归）；
//   观测入口 = 会话的 traverse(order)（本结构树形态的只读快照，元素包装为
//   json::Value 与 assert_items 同形态比对）。与 R 版 runner 的
//   session$traverse(order) 同构（R 版白盒通道 .__enclos_env__$private 的
//   C++ 对应机制是 friend 探针）。
// ============================================================================

// 遍历次序名 → TreeProbe::Order（合法名仅三个，来自矩阵断言词后缀——
// run_op 已按断言词分派，非法名即 runner 内部缺陷）。
ds::TreeProbe::Order dfs_order_of(const std::string& order) {
  if (order == "preorder") {
    return ds::TreeProbe::Order::preorder;
  }
  if (order == "inorder") {
    return ds::TreeProbe::Order::inorder;
  }
  return ds::TreeProbe::Order::postorder;  // "postorder"（唯一剩余合法名）
}

// 数组载体（binarytree / heap 共用）的深度优先遍历快照：层序快照 + 次序 →
// 按完全二叉树位序递归（探针 dfs_array）。两个树工厂的 traverse 共用。
std::vector<Value> dfs_array_snapshot(std::vector<Value> items, const std::string& order) {
  return ds::TreeProbe::dfs_array(items, 0, dfs_order_of(order));
}

// binarytree 会话工厂（契约 binarytree.md §4 六方法 / §5 规范顺序 = 层序，
// 即数组顺序本身）。insert = 层序补位、erase = 层序首命中 + 末结点填补，
// 全部由实现内部载体语义承载；快照 = items_ 正序（探针只读值拷贝）。
AdtSession make_binarytree_session() {
  auto tree = std::make_shared<ds::BinaryTree<Value>>();

  AdtSession session;
  session.spec_id = ds::BinaryTree<Value>::SPEC_ID;

  session.size = [tree] { return tree->size(); };

  // 规范顺序快照（层序 = 位序正序，binarytree.md §5）。
  session.items = [tree] { return ds::TreeProbe::items(*tree); };

  // 深度优先遍历快照（完全二叉树位序递归，FORMAT.md §3 口径）。
  session.traverse = [tree](const std::string& order) {
    return dfs_array_snapshot(ds::TreeProbe::items(*tree), order);
  };

  // 方法分派：方法名与参数个数严格按契约 binarytree.md §4（六方法）。
  session.call = [tree](const std::string& method, const std::vector<Value>& args) -> Value {
    if (method == "insert") {
      require_args(method, args, 1);
      tree->insert(args[0]);
      return Value::null_value();
    }
    if (method == "erase") {
      require_args(method, args, 1);
      tree->erase(args[0]);
      return Value::null_value();
    }
    if (method == "contains") {
      require_args(method, args, 1);
      return Value::boolean(tree->contains(args[0]));
    }
    if (method == "size") {
      require_args(method, args, 0);
      return Value::integer(static_cast<long long>(tree->size()));
    }
    if (method == "empty") {
      require_args(method, args, 0);
      return Value::boolean(tree->empty());
    }
    if (method == "clear") {
      require_args(method, args, 0);
      tree->clear();
      return Value::null_value();
    }
    throw RunnerError("binarytree: method '" + method + "' is not in the matrix word list");
  };

  return session;
}

// bst 会话工厂（契约 bst.md §4 九方法 / §5 规范顺序 = 中序，即有序键序列
// ——assert_items 与 assert_inorder 在本结构下语义一致）。
// 快照/遍历 = root_ 结点递归（探针 dfs_bst，只读）。
AdtSession make_bst_session() {
  auto tree = std::make_shared<ds::Bst<Value>>();

  AdtSession session;
  session.spec_id = ds::Bst<Value>::SPEC_ID;

  session.size = [tree] { return tree->size(); };

  // 规范顺序快照（中序 = 有序键序列，bst.md §5）。
  session.items = [tree] {
    return ds::TreeProbe::dfs_bst(*tree, ds::TreeProbe::Order::inorder);
  };

  session.traverse = [tree](const std::string& order) {
    return ds::TreeProbe::dfs_bst(*tree, dfs_order_of(order));
  };

  // 方法分派：方法名与参数个数严格按契约 bst.md §4（九方法）。
  session.call = [tree](const std::string& method, const std::vector<Value>& args) -> Value {
    if (method == "insert") {
      require_args(method, args, 1);
      tree->insert(args[0]);
      return Value::null_value();
    }
    if (method == "erase") {
      require_args(method, args, 1);
      tree->erase(args[0]);
      return Value::null_value();
    }
    if (method == "find") {
      require_args(method, args, 1);
      return tree->find(args[0]);  // key-only：返回键本身（契约 §4 #3）
    }
    if (method == "contains") {
      require_args(method, args, 1);
      return Value::boolean(tree->contains(args[0]));
    }
    if (method == "min") {
      require_args(method, args, 0);
      return tree->min();
    }
    if (method == "max") {
      require_args(method, args, 0);
      return tree->max();
    }
    if (method == "size") {
      require_args(method, args, 0);
      return Value::integer(static_cast<long long>(tree->size()));
    }
    if (method == "empty") {
      require_args(method, args, 0);
      return Value::boolean(tree->empty());
    }
    if (method == "clear") {
      require_args(method, args, 0);
      tree->clear();
      return Value::null_value();
    }
    throw RunnerError("bst: method '" + method + "' is not in the matrix word list");
  };

  return session;
}

// heap 会话工厂（契约 heap.md §4 七方法 / §5 规范顺序 = 层序 = 数组顺序，
// 快照即内部数组本身）。min = 堆顶只读观测（erase(堆顶值) 即删堆顶场景）。
AdtSession make_heap_session() {
  auto heap = std::make_shared<ds::Heap<Value>>();

  AdtSession session;
  session.spec_id = ds::Heap<Value>::SPEC_ID;

  session.size = [heap] { return heap->size(); };

  // 规范顺序快照（层序 = 数组顺序，heap.md §5）。
  session.items = [heap] { return ds::TreeProbe::items(*heap); };

  session.traverse = [heap](const std::string& order) {
    return dfs_array_snapshot(ds::TreeProbe::items(*heap), order);
  };

  // 方法分派：方法名与参数个数严格按契约 heap.md §4（七方法）。
  session.call = [heap](const std::string& method, const std::vector<Value>& args) -> Value {
    if (method == "insert") {
      require_args(method, args, 1);
      heap->insert(args[0]);
      return Value::null_value();
    }
    if (method == "erase") {
      require_args(method, args, 1);
      heap->erase(args[0]);
      return Value::null_value();
    }
    if (method == "contains") {
      require_args(method, args, 1);
      return Value::boolean(heap->contains(args[0]));
    }
    if (method == "min") {
      require_args(method, args, 0);
      return heap->min();
    }
    if (method == "size") {
      require_args(method, args, 0);
      return Value::integer(static_cast<long long>(heap->size()));
    }
    if (method == "empty") {
      require_args(method, args, 0);
      return Value::boolean(heap->empty());
    }
    if (method == "clear") {
      require_args(method, args, 0);
      heap->clear();
      return Value::null_value();
    }
    throw RunnerError("heap: method '" + method + "' is not in the matrix word list");
  };

  return session;
}

// ============================================================================
// M3 次批三结构会话工厂（LANE-CPP-M3b）：avl / rbtree / huffman
//（同样按「工厂 + 注册行 + TEST 块」三步接入；链式树遍历复用 TreeProbe 的
// dfs_avl / dfs_rbtree / dfs_huffman，huffman 层序 = TreeProbe::items(Huffman) BFS）
// ============================================================================

// avl 会话工厂（契约 avl.md §4 九方法 / §5 规范顺序 = 中序，与 bst 同构）。
// 快照/遍历 = root_ 结点递归（探针 dfs_avl，只读——avl.hpp 同款 friend 探针）。
AdtSession make_avl_session() {
  auto tree = std::make_shared<ds::Avl<Value>>();

  AdtSession session;
  session.spec_id = ds::Avl<Value>::SPEC_ID;

  session.size = [tree] { return tree->size(); };

  // 规范顺序快照（中序 = 有序键序列，avl.md §5）。
  session.items = [tree] {
    return ds::TreeProbe::dfs_avl(*tree, ds::TreeProbe::Order::inorder);
  };

  session.traverse = [tree](const std::string& order) {
    return ds::TreeProbe::dfs_avl(*tree, dfs_order_of(order));
  };

  // 方法分派：方法名与参数个数严格按契约 avl.md §4（九方法，与 bst 同构）。
  session.call = [tree](const std::string& method, const std::vector<Value>& args) -> Value {
    if (method == "insert") {
      require_args(method, args, 1);
      tree->insert(args[0]);
      return Value::null_value();
    }
    if (method == "erase") {
      require_args(method, args, 1);
      tree->erase(args[0]);
      return Value::null_value();
    }
    if (method == "find") {
      require_args(method, args, 1);
      return tree->find(args[0]);
    }
    if (method == "contains") {
      require_args(method, args, 1);
      return Value::boolean(tree->contains(args[0]));
    }
    if (method == "min") {
      require_args(method, args, 0);
      return tree->min();
    }
    if (method == "max") {
      require_args(method, args, 0);
      return tree->max();
    }
    if (method == "size") {
      require_args(method, args, 0);
      return Value::integer(static_cast<long long>(tree->size()));
    }
    if (method == "empty") {
      require_args(method, args, 0);
      return Value::boolean(tree->empty());
    }
    if (method == "clear") {
      require_args(method, args, 0);
      tree->clear();
      return Value::null_value();
    }
    throw RunnerError("avl: method '" + method + "' is not in the matrix word list");
  };

  return session;
}

// rbtree 会话工厂（契约 rbtree.md §4 九方法 / §5 规范顺序 = 中序）。
AdtSession make_rbtree_session() {
  auto tree = std::make_shared<ds::RbTree<Value>>();

  AdtSession session;
  session.spec_id = ds::RbTree<Value>::SPEC_ID;

  session.size = [tree] { return tree->size(); };

  session.items = [tree] {
    return ds::TreeProbe::dfs_rbtree(*tree, ds::TreeProbe::Order::inorder);
  };

  session.traverse = [tree](const std::string& order) {
    return ds::TreeProbe::dfs_rbtree(*tree, dfs_order_of(order));
  };

  session.call = [tree](const std::string& method, const std::vector<Value>& args) -> Value {
    if (method == "insert") {
      require_args(method, args, 1);
      tree->insert(args[0]);
      return Value::null_value();
    }
    if (method == "erase") {
      require_args(method, args, 1);
      tree->erase(args[0]);
      return Value::null_value();
    }
    if (method == "find") {
      require_args(method, args, 1);
      return tree->find(args[0]);
    }
    if (method == "contains") {
      require_args(method, args, 1);
      return Value::boolean(tree->contains(args[0]));
    }
    if (method == "min") {
      require_args(method, args, 0);
      return tree->min();
    }
    if (method == "max") {
      require_args(method, args, 0);
      return tree->max();
    }
    if (method == "size") {
      require_args(method, args, 0);
      return Value::integer(static_cast<long long>(tree->size()));
    }
    if (method == "empty") {
      require_args(method, args, 0);
      return Value::boolean(tree->empty());
    }
    if (method == "clear") {
      require_args(method, args, 0);
      tree->clear();
      return Value::null_value();
    }
    throw RunnerError("rbtree: method '" + method + "' is not in the matrix word list");
  };

  return session;
}

// huffman 会话工厂（契约 huffman.md §4 五方法 / §5 规范顺序 = 层序 BFS）。
// insert = 哈夫曼语义（叶入森林 + 归一合并），contains 只匹配叶权值。
// 快照 = TreeProbe::items(Huffman)（层序 BFS，非完全树）；遍历 = dfs_huffman。
AdtSession make_huffman_session() {
  auto tree = std::make_shared<ds::Huffman<Value>>();

  AdtSession session;
  session.spec_id = ds::Huffman<Value>::SPEC_ID;

  session.size = [tree] { return tree->size(); };

  // 规范顺序快照（层序 BFS，huffman.md §5）。
  session.items = [tree] { return ds::TreeProbe::items(*tree); };

  session.traverse = [tree](const std::string& order) {
    return ds::TreeProbe::dfs_huffman(*tree, dfs_order_of(order));
  };

  // 方法分派：方法名与参数个数严格按契约 huffman.md §4（五方法最小集）。
  session.call = [tree](const std::string& method, const std::vector<Value>& args) -> Value {
    if (method == "insert") {
      require_args(method, args, 1);
      tree->insert(args[0]);
      return Value::null_value();
    }
    if (method == "contains") {
      require_args(method, args, 1);
      return Value::boolean(tree->contains(args[0]));
    }
    if (method == "size") {
      require_args(method, args, 0);
      return Value::integer(static_cast<long long>(tree->size()));
    }
    if (method == "empty") {
      require_args(method, args, 0);
      return Value::boolean(tree->empty());
    }
    if (method == "clear") {
      require_args(method, args, 0);
      tree->clear();
      return Value::null_value();
    }
    throw RunnerError("huffman: method '" + method + "' is not in the matrix word list");
  };

  return session;
}

// ============================================================================
// M3 尾批 + M4/M5/M6 剩余结构会话工厂（LANE-CPP-REMAINING）：
// unionfind / trie / graph / hash / skiplist / bloomfilter / sorting
//（同样按「工厂 + 注册行 + TEST 块」三步接入）
// ============================================================================

// unionfind 会话工厂（契约 unionfind.md §4 六方法 / §5 规范顺序 = 元素值升序，
// 每元素对应其 find 根代表元）。本版无 union，find 恒返回 e 自身。
// 快照 = snapshot_items()（元素值升序，每元素 find 根——本版 = 元素自身）。
AdtSession make_unionfind_session() {
  auto uf = std::make_shared<ds::UnionFind<Value>>();

  AdtSession session;
  session.spec_id = ds::UnionFind<Value>::SPEC_ID;

  session.size = [uf] { return uf->size(); };

  // 规范顺序快照（元素值升序 + find 根代表元，unionfind.md §5）。
  // snapshot_items 内部按 map 键升序遍历，每元素 find 根——本版无 union，
  // 快照恒等于元素值升序列表（每元素 find 返回自身）。
  session.items = [uf] {
    std::vector<Value> raw = uf->snapshot_items();
    return raw;
  };

  session.call = [uf](const std::string& method, const std::vector<Value>& args) -> Value {
    if (method == "insert") {
      require_args(method, args, 1);
      uf->insert(args[0]);
      return Value::null_value();
    }
    if (method == "find") {
      require_args(method, args, 1);
      return uf->find(args[0]);  // 返回根代表元（本版 = e 自身）
    }
    if (method == "contains") {
      require_args(method, args, 1);
      return Value::boolean(uf->contains(args[0]));
    }
    if (method == "size") {
      require_args(method, args, 0);
      return Value::integer(static_cast<long long>(uf->size()));
    }
    if (method == "empty") {
      require_args(method, args, 0);
      return Value::boolean(uf->empty());
    }
    if (method == "clear") {
      require_args(method, args, 0);
      uf->clear();
      return Value::null_value();
    }
    throw RunnerError("unionfind: method '" + method + "' is not in the matrix word list");
  };

  return session;
}

// trie 会话工厂（契约 trie.md §4 六方法 / §5 规范顺序 = 字典序）。
// 快照 = snapshot_items()（字典序 DFS，字符串数组）。
AdtSession make_trie_session() {
  auto trie = std::make_shared<ds::Trie>();

  AdtSession session;
  session.spec_id = ds::Trie::SPEC_ID;

  session.size = [trie] { return trie->size(); };

  // 规范顺序快照（字典序，trie.md §5）：snapshot_items 返回字符串数组，
  // 包装为 json::Value Str 数组与矩阵 assert_items 形态对齐。
  session.items = [trie] {
    std::vector<std::string> raw = trie->snapshot_items();
    std::vector<Value> items;
    items.reserve(raw.size());
    for (const auto& s : raw) {
      items.push_back(Value::str(s));
    }
    return items;
  };

  session.call = [trie](const std::string& method, const std::vector<Value>& args) -> Value {
    if (method == "insert") {
      require_args(method, args, 1);
      if (args[0].kind != Value::Kind::Str) {
        throw RunnerError("trie: insert argument must be a string");
      }
      trie->insert(args[0].str_v);
      return Value::null_value();
    }
    if (method == "find") {
      require_args(method, args, 1);
      if (args[0].kind != Value::Kind::Str) {
        throw RunnerError("trie: find argument must be a string");
      }
      return Value::str(trie->find(args[0].str_v));  // 返回字符串本身
    }
    if (method == "contains") {
      require_args(method, args, 1);
      if (args[0].kind != Value::Kind::Str) {
        throw RunnerError("trie: contains argument must be a string");
      }
      return Value::boolean(trie->contains(args[0].str_v));
    }
    if (method == "size") {
      require_args(method, args, 0);
      return Value::integer(static_cast<long long>(trie->size()));
    }
    if (method == "empty") {
      require_args(method, args, 0);
      return Value::boolean(trie->empty());
    }
    if (method == "clear") {
      require_args(method, args, 0);
      trie->clear();
      return Value::null_value();
    }
    throw RunnerError("trie: method '" + method + "' is not in the matrix word list");
  };

  return session;
}

// graph 会话工厂（契约 graph.md §4 五方法 / §5 规范顺序 = 顶点编号升序）。
// 快照 = snapshot_items()（顶点编号升序）。
AdtSession make_graph_session() {
  auto graph = std::make_shared<ds::Graph<Value>>();

  AdtSession session;
  session.spec_id = ds::Graph<Value>::SPEC_ID;

  session.size = [graph] { return graph->size(); };

  // 规范顺序快照（顶点编号升序，graph.md §5）。
  session.items = [graph] {
    return graph->snapshot_items();
  };

  session.call = [graph](const std::string& method, const std::vector<Value>& args) -> Value {
    if (method == "insert") {
      require_args(method, args, 1);
      graph->insert(args[0]);
      return Value::null_value();
    }
    if (method == "contains") {
      require_args(method, args, 1);
      return Value::boolean(graph->contains(args[0]));
    }
    if (method == "size") {
      require_args(method, args, 0);
      return Value::integer(static_cast<long long>(graph->size()));
    }
    if (method == "empty") {
      require_args(method, args, 0);
      return Value::boolean(graph->empty());
    }
    if (method == "clear") {
      require_args(method, args, 0);
      graph->clear();
      return Value::null_value();
    }
    throw RunnerError("graph: method '" + method + "' is not in the matrix word list");
  };

  return session;
}

// hash 会话工厂（契约 hash.md §4 七方法 / §5 规范顺序 = 插入序）。
// 快照 = snapshot_items()（插入序，erase 后保持剩余键原始插入相对序）。
AdtSession make_hash_session() {
  auto hash = std::make_shared<ds::Hash<Value>>();

  AdtSession session;
  session.spec_id = ds::Hash<Value>::SPEC_ID;

  session.size = [hash] { return hash->size(); };

  // 规范顺序快照（插入序，hash.md §5）。
  session.items = [hash] {
    return hash->snapshot_items();
  };

  session.call = [hash](const std::string& method, const std::vector<Value>& args) -> Value {
    if (method == "insert") {
      require_args(method, args, 1);
      hash->insert(args[0]);
      return Value::null_value();
    }
    if (method == "erase") {
      require_args(method, args, 1);
      hash->erase(args[0]);
      return Value::null_value();
    }
    if (method == "find") {
      require_args(method, args, 1);
      return hash->find(args[0]);  // 返回键本身
    }
    if (method == "contains") {
      require_args(method, args, 1);
      return Value::boolean(hash->contains(args[0]));
    }
    if (method == "size") {
      require_args(method, args, 0);
      return Value::integer(static_cast<long long>(hash->size()));
    }
    if (method == "empty") {
      require_args(method, args, 0);
      return Value::boolean(hash->empty());
    }
    if (method == "clear") {
      require_args(method, args, 0);
      hash->clear();
      return Value::null_value();
    }
    throw RunnerError("hash: method '" + method + "' is not in the matrix word list");
  };

  return session;
}

// skiplist 会话工厂（契约 skiplist.md §4 九方法 / §5 规范顺序 = 升序）。
// 快照 = snapshot_items()（底层有序链表升序，不依赖概率索引层）。
AdtSession make_skiplist_session() {
  auto sl = std::make_shared<ds::SkipList<Value>>();

  AdtSession session;
  session.spec_id = ds::SkipList<Value>::SPEC_ID;

  session.size = [sl] { return sl->size(); };

  // 规范顺序快照（升序，skiplist.md §5）。
  session.items = [sl] {
    return sl->snapshot_items();
  };

  session.call = [sl](const std::string& method, const std::vector<Value>& args) -> Value {
    if (method == "insert") {
      require_args(method, args, 1);
      sl->insert(args[0]);
      return Value::null_value();
    }
    if (method == "erase") {
      require_args(method, args, 1);
      sl->erase(args[0]);
      return Value::null_value();
    }
    if (method == "find") {
      require_args(method, args, 1);
      return sl->find(args[0]);  // 返回键本身
    }
    if (method == "contains") {
      require_args(method, args, 1);
      return Value::boolean(sl->contains(args[0]));
    }
    if (method == "min") {
      require_args(method, args, 0);
      return sl->min();
    }
    if (method == "max") {
      require_args(method, args, 0);
      return sl->max();
    }
    if (method == "size") {
      require_args(method, args, 0);
      return Value::integer(static_cast<long long>(sl->size()));
    }
    if (method == "empty") {
      require_args(method, args, 0);
      return Value::boolean(sl->empty());
    }
    if (method == "clear") {
      require_args(method, args, 0);
      sl->clear();
      return Value::null_value();
    }
    throw RunnerError("skiplist: method '" + method + "' is not in the matrix word list");
  };

  return session;
}

// bloomfilter 会话工厂（契约 bloomfilter.md §4 五方法 / §5 规范顺序 = 恒空数组）。
// 快照 = snapshot_items()（恒空 []，布隆过滤器不存储元素本身）。
AdtSession make_bloomfilter_session() {
  auto bf = std::make_shared<ds::BloomFilter<Value>>();

  AdtSession session;
  session.spec_id = ds::BloomFilter<Value>::SPEC_ID;

  session.size = [bf] { return bf->size(); };

  // 规范顺序快照（恒空 []，bloomfilter.md §5——布隆过滤器不存储元素本身）。
  session.items = [bf] {
    return bf->snapshot_items();  // 恒返回空 vector
  };

  session.call = [bf](const std::string& method, const std::vector<Value>& args) -> Value {
    if (method == "insert") {
      require_args(method, args, 1);
      bf->insert(args[0]);
      return Value::null_value();
    }
    if (method == "contains") {
      require_args(method, args, 1);
      return Value::boolean(bf->contains(args[0]));
    }
    if (method == "size") {
      require_args(method, args, 0);
      return Value::integer(static_cast<long long>(bf->size()));
    }
    if (method == "empty") {
      require_args(method, args, 0);
      return Value::boolean(bf->empty());
    }
    if (method == "clear") {
      require_args(method, args, 0);
      bf->clear();
      return Value::null_value();
    }
    throw RunnerError("bloomfilter: method '" + method + "' is not in the matrix word list");
  };

  return session;
}

// sorting 会话工厂（契约 sorting.md §4：sort 纯函数，非容器——无实例化对象，
// 无 assert_items/assert_size）。
// 矩阵格式适配（sorting.md §4 补充约定）：op 为 ["sort",[乱序数组]]，out 为
// [有序数组]——直接在 op 参数和 out 中记录数组，不需要 assert_items/assert_size。
// 本会话的 size/items 仅用于满足 AdtSession 结构（sorting 矩阵不使用这两个
// 断言词）；call 直接调用 ds::sort 纯函数。
AdtSession make_sorting_session() {
  AdtSession session;
  // 函数库层声明（非对象常量——runner 对账用，sorting.md §6）。
  session.spec_id = ds::kSortingSpecId;

  // sorting 无 size 概念（非容器）——矩阵不使用 assert_size。
  // 提供空实现以防 run_op 误调用（矩阵缺陷时报 RunnerError）。
  session.size = [] { return std::size_t{0}; };

  // sorting 无 assert_items 概念（非容器）——矩阵不使用 assert_items。
  session.items = [] { return std::vector<Value>{}; };

  // 方法分派：sort 纯函数。输入同质整数数组，返回升序新数组（不修改输入）。
  session.call = [](const std::string& method, const std::vector<Value>& args) -> Value {
    if (method == "sort") {
      require_args(method, args, 1);
      if (args[0].kind != Value::Kind::Arr) {
        throw RunnerError("sorting: sort argument must be an array");
      }
      // json::Value 数组 → std::vector<Value> → ds::sort → json::Value 数组
      std::vector<Value> input = args[0].arr_v;
      std::vector<Value> sorted = ds::sort(input);
      return Value::array(std::move(sorted));
    }
    throw RunnerError("sorting: method '" + method + "' is not in the matrix word list");
  };

  return session;
}

// ADT 注册表（开发文档 §10 演进规则：新 ADT = 加一行注册，runner 主体零改动）。
// 五结构接入（WP-005b）：seqlist / linklist / doublylinklist / queue / deque
// 的实现已落地（WP-011 M1 交付），按原 TODO 三步接入完毕——六结构全注册。
// M2 三结构接入（WP-M2-CPP）：string / sparsematrix / glist 实现落地后按同一
// 三步接入（工厂 + 注册行 + TEST 块），九结构全注册。
// M3 树族三结构接入（LANE-CPP-M3a）：binarytree / bst / heap——十二结构全注册。
// M3 次批三结构接入（LANE-CPP-M3b）：avl / rbtree / huffman——十五结构全注册。
const std::map<std::string, SessionFactory>& registry() {
  static const std::map<std::string, SessionFactory> r = {
      {"stack", &make_stack_session},
      {"seqlist", &make_seqlist_session},
      {"linklist", &make_linklist_session},
      {"doublylinklist", &make_doublylinklist_session},
      {"queue", &make_queue_session},
      {"deque", &make_deque_session},
      {"string", &make_string_session},
      {"sparsematrix", &make_sparsematrix_session},
      {"glist", &make_glist_session},
      {"binarytree", &make_binarytree_session},
      {"bst", &make_bst_session},
      {"heap", &make_heap_session},
      {"avl", &make_avl_session},
      {"rbtree", &make_rbtree_session},
      {"huffman", &make_huffman_session},
      {"unionfind", &make_unionfind_session},
      {"trie", &make_trie_session},
      {"graph", &make_graph_session},
      {"hash", &make_hash_session},
      {"skiplist", &make_skiplist_session},
      {"bloomfilter", &make_bloomfilter_session},
      {"sorting", &make_sorting_session},
  };
  return r;
}

// 每条 op 的解析视图：op 即 [方法名, 参数...]（FORMAT.md §3；无参则仅方法名）。
struct Op {
  std::string method;
  std::vector<Value> args;
};

// 把 JSON 数组形态的 op 拆成 method + args；结构非法时报失败并返回 false。
bool split_op(const Value& op_value, Op* op, int case_index, int op_index) {
  if (op_value.kind != Value::Kind::Arr || op_value.arr_v.empty() ||
      op_value.arr_v[0].kind != Value::Kind::Str) {
    ADD_FAILURE() << "[case " << case_index << "] op " << op_index
                  << ": expected [method, args...] array";
    return false;
  }
  op->method = op_value.arr_v[0].str_v;
  op->args.assign(op_value.arr_v.begin() + 1, op_value.arr_v.end());
  return true;
}

// 执行一条 op（保留断言 op 或普通方法），把被观测返回值写入 *result。
// 抛 RunnerError = 矩阵/词表缺陷；实现抛出的 ADT 异常原样向上传播（由
// error case 执行器断言，普通 case 执行器判「意外异常」）。
void run_op(AdtSession& session, const Op& op, Value* result) {
  *result = Value::null_value();  // 断言 op 的 result 恒 null（FORMAT.md §3）
  if (op.method == "assert_size") {
    if (op.args.size() != 1 || op.args[0].kind != Value::Kind::Int) {
      throw RunnerError("assert_size expects exactly one integer argument");
    }
    long long actual = static_cast<long long>(session.size());
    if (actual != op.args[0].int_v) {
      ADD_FAILURE() << "assert_size: expected " << op.args[0].int_v << ", actual " << actual;
    }
    return;
  }
  if (op.method == "assert_items") {
    if (op.args.size() != 1 || op.args[0].kind != Value::Kind::Arr) {
      throw RunnerError("assert_items expects exactly one array argument");
    }
    Value actual = Value::array(session.items());
    if (!json::equal(actual, op.args[0])) {
      ADD_FAILURE() << "assert_items: expected " << json::to_text(op.args[0]) << ", actual "
                    << json::to_text(actual);
    }
    return;
  }
  // 树遍历保留断言词（FORMAT.md §3，M3 树族起用）：断言深度优先遍历快照与
  // 预期数组逐位相等。实现公开面不出现遍历方法名（00-naming §1.6）——
  // 遍历快照由各树会话的 traverse 观测入口承载（TreeProbe 白盒探针）；
  // 未提供 traverse 的结构（线性结构）对这三个断言词即矩阵缺陷。
  if (op.method == "assert_preorder" || op.method == "assert_inorder" ||
      op.method == "assert_postorder") {
    if (op.args.size() != 1 || op.args[0].kind != Value::Kind::Arr) {
      throw RunnerError(op.method + " expects exactly one array argument");
    }
    if (!session.traverse) {
      throw RunnerError(op.method + ": this adt has no traversal observation (tree-only)");
    }
    const std::string order = op.method.substr(std::string("assert_").size());
    Value actual = Value::array(session.traverse(order));
    if (!json::equal(actual, op.args[0])) {
      ADD_FAILURE() << op.method << ": expected " << json::to_text(op.args[0]) << ", actual "
                    << json::to_text(actual);
    }
    return;
  }
  *result = session.call(op.method, op.args);  // 普通方法
}

// error case 执行：断言「某 op 抛出携带 "dslib.<CODE>" 的异常」，且不做任何
// out 比对——以此区分「真的抛了错」与「返回值碰巧等于预期」（FORMAT.md §4）。
void run_error_case(const Value& ops, AdtSession& session, const std::string& code,
                    int case_index) {
  bool thrown = false;
  for (std::size_t j = 0; j < ops.arr_v.size(); ++j) {
    Op op;
    if (!split_op(ops.arr_v[j], &op, case_index, static_cast<int>(j))) {
      return;
    }
    try {
      Value result;
      run_op(session, op, &result);  // result 有意不比对（FORMAT.md §4）
    } catch (const RunnerError& e) {
      ADD_FAILURE() << "[case " << case_index << "] op " << j << ": " << e.what();
      return;  // 矩阵/词表缺陷：case 即败
    } catch (const std::exception& ex) {
      const std::string message = ex.what();
      if (message.find("dslib." + code) == std::string::npos) {
        ADD_FAILURE() << "[case " << case_index << "] op " << j << " (" << op.method
                      << "): expected exception carrying \"dslib." << code << "\", got: "
                      << message;
      }
      thrown = true;
      break;  // 异常抛出即 case 语义结束（后续 op 的前置状态已不成立）
    }
  }
  if (!thrown) {
    ADD_FAILURE() << "[case " << case_index << "]: expected error \"dslib." << code
                  << "\" but no exception was thrown";
  }
}

// 普通 case 执行：逐 op 取被观测返回值，与 "out" 数组逐位精确比对
//（FORMAT.md §1：out 与 ops 等长、一一对应）。
void run_normal_case(const Value& ops, const Value& out, AdtSession& session, int case_index) {
  for (std::size_t j = 0; j < ops.arr_v.size(); ++j) {
    Op op;
    if (!split_op(ops.arr_v[j], &op, case_index, static_cast<int>(j))) {
      return;
    }
    try {
      Value result;
      run_op(session, op, &result);
      const Value& expected = out.arr_v[j];
      if (!json::equal(result, expected)) {
        ADD_FAILURE() << "[case " << case_index << "] op " << j << " (" << op.method
                      << "): expected " << json::to_text(expected) << ", got "
                      << json::to_text(result);
      }
      // 值不匹配不中断：状态仍有效，继续收集后续 op 的失败信息
    } catch (const RunnerError& e) {
      ADD_FAILURE() << "[case " << case_index << "] op " << j << ": " << e.what();
      return;  // 矩阵/词表缺陷：后续 op 语义已不可信
    } catch (const std::exception& e) {
      ADD_FAILURE() << "[case " << case_index << "] op " << j << " (" << op.method
                    << "): unexpected exception (case has no \"error\" field): " << e.what();
      return;  // 未预期的异常：状态不明，中止本 case
    }
  }
}

// 单个 case 分派：有 "error" 字段走错误断言路径，否则走 out 比对路径。
void run_case(const Value& case_obj, SessionFactory factory, int case_index) {
  const Value* ops = json::find_field(case_obj, "ops");
  if (ops == nullptr || ops->kind != Value::Kind::Arr) {
    ADD_FAILURE() << "[case " << case_index << "]: missing \"ops\" array";
    return;
  }
  const Value* error_code = json::find_field(case_obj, "error");
  if (error_code != nullptr) {
    if (error_code->kind != Value::Kind::Str) {
      ADD_FAILURE() << "[case " << case_index << "]: \"error\" must be a string";
      return;
    }
    AdtSession session = factory();  // 每 case 新实例：case 之间状态独立
    run_error_case(*ops, session, error_code->str_v, case_index);
    return;
  }
  const Value* out = json::find_field(case_obj, "out");
  if (out == nullptr || out->kind != Value::Kind::Arr) {
    ADD_FAILURE() << "[case " << case_index << "]: missing \"out\" array";
    return;
  }
  if (out->arr_v.size() != ops->arr_v.size()) {
    ADD_FAILURE() << "[case " << case_index << "]: \"out\" length " << out->arr_v.size()
                  << " != \"ops\" length " << ops->arr_v.size() << " (FORMAT.md section 1)";
    return;
  }
  AdtSession session = factory();
  run_normal_case(*ops, *out, session, case_index);
}

// 从测试工作目录逐级向上定位并读取 spec/tests/<adt>.json。
// 为什么不用 std::filesystem：C++17 下部分工具链（GCC 8）需要额外链接
// stdc++fs，而本项目 CI 已固定零额外依赖；「向上试探打开」只需 <fstream>，
// 足以覆盖任意深度的构建目录（cpp/build/... 到仓库根）。
std::optional<std::string> read_matrix_text(const std::string& adt) {
  const int kMaxUpLevels = 6;
  for (int depth = 0; depth <= kMaxUpLevels; ++depth) {
    std::string path;
    for (int i = 0; i < depth; ++i) {
      path += "../";
    }
    path += "spec/tests/" + adt + ".json";
    std::ifstream in(path, std::ios::binary);
    if (!in) {
      continue;  // 这一层级没有仓库根，继续向上
    }
    return std::string(std::istreambuf_iterator<char>(in), std::istreambuf_iterator<char>());
  }
  return std::nullopt;
}

// 读文件 + 解析 + 文件头校验（adt 字段与文件名一致，FORMAT.md §6）。
json::Value load_matrix(const std::string& adt) {
  std::optional<std::string> text = read_matrix_text(adt);
  if (!text.has_value()) {
    throw RunnerError("cannot find spec/tests/" + adt +
                      ".json (searched upward from the test working directory)");
  }
  json::Value root = json::Parser(std::move(*text)).parse();
  if (root.kind != Value::Kind::Obj) {
    throw RunnerError("matrix root must be an object");
  }
  const Value* adt_field = json::find_field(root, "adt");
  if (adt_field == nullptr || adt_field->kind != Value::Kind::Str) {
    throw RunnerError("matrix must have a string \"adt\" field (FORMAT.md section 3)");
  }
  if (adt_field->str_v != adt) {
    throw RunnerError("matrix adt '" + adt_field->str_v + "' does not match file name '" +
                      adt + ".json' (FORMAT.md section 6)");
  }
  return root;
}

// 启动对账（FORMAT.md §5、开发文档 §3.4）：矩阵 spec_version 必须等于实现
// SPEC_ID（"dslib.<adt>@<version>"）中 @ 后的版本号。返回 false = 对账失败
//（失败消息已由 ADD_FAILURE 记录，调用方应中止本矩阵执行）。
bool check_spec_version(const json::Value& root, const AdtSession& session,
                        const std::string& adt) {
  const Value* sv = json::find_field(root, "spec_version");
  if (sv == nullptr || sv->kind != Value::Kind::Int) {
    throw RunnerError("matrix must have an integer \"spec_version\" field (FORMAT.md section 3)");
  }
  const std::string& spec_id = session.spec_id;
  std::size_t at = spec_id.find('@');
  if (at == std::string::npos) {
    ADD_FAILURE() << "[adt " << adt << "] malformed SPEC_ID '" << spec_id
                  << "' (expected dslib.<adt>@<version>)";
    return false;
  }
  long long impl_version = 0;
  try {
    impl_version = std::stoll(spec_id.substr(at + 1));
  } catch (const std::exception&) {
    ADD_FAILURE() << "[adt " << adt << "] malformed SPEC_ID version '" << spec_id << "'";
    return false;
  }
  if (impl_version != sv->int_v) {
    ADD_FAILURE() << "[adt " << adt << "] matrix spec_version=" << sv->int_v
                  << " does not match implementation SPEC_ID '" << spec_id
                  << "' (dev doc section 3.4: bump requires five-language sync)";
    return false;
  }
  return true;
}

// 跑一个矩阵文件：对账 + 逐 case 执行。文件/注册表层缺陷抛 RunnerError；
// case 级失败以 gtest 非致命断言记录，不中断同文件其他 case。
void run_matrix(const std::string& adt) {
  auto it = registry().find(adt);
  if (it == registry().end()) {
    throw RunnerError("no registered C++ implementation for adt '" + adt + "'");
  }
  json::Value root = load_matrix(adt);
  if (!check_spec_version(root, it->second(), adt)) {
    return;  // 对账失败即 CI 失败（FORMAT.md §5），不再执行 case
  }
  const Value* cases = json::find_field(root, "cases");
  if (cases == nullptr || cases->kind != Value::Kind::Arr) {
    throw RunnerError("matrix must have a \"cases\" array");
  }
  for (std::size_t i = 0; i < cases->arr_v.size(); ++i) {
    if (cases->arr_v[i].kind != Value::Kind::Obj) {
      throw RunnerError("case " + std::to_string(i) + " must be an object");
    }
    run_case(cases->arr_v[i], it->second, static_cast<int>(i));
  }
}

}  // namespace matrix

}  // namespace dslib_test

// ============================================================================
// gtest 入口：各 ADT 矩阵（spec/tests/<adt>.json）
// stack（WP-005）；seqlist / linklist / doublylinklist / queue / deque（WP-005b）。
// ============================================================================

// ---- DOD3：启动对账——矩阵 spec_version 与实现 SPEC_ID 一致（FORMAT.md §5）----
TEST(MatrixRunnerStack, SpecVersionReconciliation) {
  using dslib_test::RunnerError;
  using dslib_test::json::Value;
  using dslib_test::matrix::AdtSession;
  try {
    Value root = dslib_test::matrix::load_matrix("stack");
    AdtSession session = dslib_test::matrix::registry().at("stack")();
    ASSERT_TRUE(dslib_test::matrix::check_spec_version(root, session, "stack"));
  } catch (const RunnerError& e) {
    FAIL() << e.what();
  }
}

// ---- DOD5：stack.json 全部 case 跑通（含对账 + 4 个普通 case + 2 个 EMPTY
// error case），C++ 端第一条跨语言一致性链路 ----
TEST(MatrixRunnerStack, AllMatrixCases) {
  try {
    dslib_test::matrix::run_matrix("stack");
  } catch (const dslib_test::RunnerError& e) {
    FAIL() << e.what();
  }
}

// ---- seqlist 矩阵（spec/tests/seqlist.json，13 个 case：8 普通 + 3 BOUNDS +
// 2 INVALID）----
TEST(MatrixRunnerSeqList, AllMatrixCases) {
  try {
    dslib_test::matrix::run_matrix("seqlist");
  } catch (const dslib_test::RunnerError& e) {
    FAIL() << e.what();
  }
}

// ---- linklist 矩阵（spec/tests/linklist.json，16 个 case：8 普通 + 6 BOUNDS +
// 2 INVALID）----
TEST(MatrixRunnerLinkList, AllMatrixCases) {
  try {
    dslib_test::matrix::run_matrix("linklist");
  } catch (const dslib_test::RunnerError& e) {
    FAIL() << e.what();
  }
}

// ---- doublylinklist 矩阵（spec/tests/doublylinklist.json，13 个 case：
// 7 普通 + 5 BOUNDS + 1 INVALID）----
TEST(MatrixRunnerDoublyLinkList, AllMatrixCases) {
  try {
    dslib_test::matrix::run_matrix("doublylinklist");
  } catch (const dslib_test::RunnerError& e) {
    FAIL() << e.what();
  }
}

// ---- queue 矩阵（spec/tests/queue.json，9 个 case：5 普通 + 4 EMPTY）----
TEST(MatrixRunnerQueue, AllMatrixCases) {
  try {
    dslib_test::matrix::run_matrix("queue");
  } catch (const dslib_test::RunnerError& e) {
    FAIL() << e.what();
  }
}

// ---- deque 矩阵（spec/tests/deque.json，7 个 case：4 普通 + 3 EMPTY）----
TEST(MatrixRunnerDeque, AllMatrixCases) {
  try {
    dslib_test::matrix::run_matrix("deque");
  } catch (const dslib_test::RunnerError& e) {
    FAIL() << e.what();
  }
}

// ============================================================================
// M2 三结构矩阵（WP-M2-CPP）：string / sparsematrix / glist
// ============================================================================

// ---- string 矩阵（spec/tests/string.json，12 个 case：
// 7 普通 + 3 BOUNDS + 2 INVALID）----
TEST(MatrixRunnerString, AllMatrixCases) {
  try {
    dslib_test::matrix::run_matrix("string");
  } catch (const dslib_test::RunnerError& e) {
    FAIL() << e.what();
  }
}

// ---- sparsematrix 矩阵（spec/tests/sparsematrix.json，16 个 case：
// 7 普通 + 3 BOUNDS + 6 INVALID）----
TEST(MatrixRunnerSparseMatrix, AllMatrixCases) {
  try {
    dslib_test::matrix::run_matrix("sparsematrix");
  } catch (const dslib_test::RunnerError& e) {
    FAIL() << e.what();
  }
}

// ---- glist 矩阵（spec/tests/glist.json，12 个 case：7 普通 + 3 BOUNDS +
// 2 INVALID）----
TEST(MatrixRunnerGList, AllMatrixCases) {
  try {
    dslib_test::matrix::run_matrix("glist");
  } catch (const dslib_test::RunnerError& e) {
    FAIL() << e.what();
  }
}

// ============================================================================
// M3 树族三结构矩阵（LANE-CPP-M3a）：binarytree / bst / heap
//（矩阵含树遍历保留断言词 assert_preorder / assert_inorder /
// assert_postorder，run_op 统一实现）
// ============================================================================

// ---- binarytree 矩阵（spec/tests/binarytree.json，13 个 case：
// 11 普通 + 2 NOT_FOUND）----
TEST(MatrixRunnerBinaryTree, AllMatrixCases) {
  try {
    dslib_test::matrix::run_matrix("binarytree");
  } catch (const dslib_test::RunnerError& e) {
    FAIL() << e.what();
  }
}

// ---- bst 矩阵（spec/tests/bst.json，17 个 case：
// 10 普通 + 2 KEY_EXISTS + 3 NOT_FOUND + 2 EMPTY）----
TEST(MatrixRunnerBst, AllMatrixCases) {
  try {
    dslib_test::matrix::run_matrix("bst");
  } catch (const dslib_test::RunnerError& e) {
    FAIL() << e.what();
  }
}

// ---- heap 矩阵（spec/tests/heap.json，14 个 case：
// 11 普通 + 2 NOT_FOUND + 1 EMPTY）----
TEST(MatrixRunnerHeap, AllMatrixCases) {
  try {
    dslib_test::matrix::run_matrix("heap");
  } catch (const dslib_test::RunnerError& e) {
    FAIL() << e.what();
  }
}

// ============================================================================
// M3 次批三结构矩阵（LANE-CPP-M3b）：avl / rbtree / huffman
// ============================================================================

// ---- avl 矩阵（spec/tests/avl.json，25 个 case：
// 17 普通 + 2 KEY_EXISTS + 3 NOT_FOUND + 2 EMPTY + case 10/11 删除后失衡恢复）----
TEST(MatrixRunnerAvl, AllMatrixCases) {
  try {
    dslib_test::matrix::run_matrix("avl");
  } catch (const dslib_test::RunnerError& e) {
    FAIL() << e.what();
  }
}

// ---- rbtree 矩阵（spec/tests/rbtree.json，24 个 case：
// 17 普通 + 2 KEY_EXISTS + 3 NOT_FOUND + 2 EMPTY。
// 已知差异：case 11（删 5 双黑修复）CLRS delete-fixup 给出先序 [25,10,20,30]，
// 矩阵预期 [10,25,20,30]——CLRS 情形 4 旋转上升是确定行为，差异待契约裁定）----
TEST(MatrixRunnerRbTree, AllMatrixCases) {
  try {
    dslib_test::matrix::run_matrix("rbtree");
  } catch (const dslib_test::RunnerError& e) {
    FAIL() << e.what();
  }
}

// ---- huffman 矩阵（spec/tests/huffman.json，9 个 case：
// 9 普通，无 error case——本结构无抛错方法，契约 §4）----
TEST(MatrixRunnerHuffman, AllMatrixCases) {
  try {
    dslib_test::matrix::run_matrix("huffman");
  } catch (const dslib_test::RunnerError& e) {
    FAIL() << e.what();
  }
}

// ============================================================================
// M3 尾批 + M4/M5/M6 剩余结构矩阵（LANE-CPP-REMAINING）：
// unionfind / trie / graph / hash / skiplist / bloomfilter / sorting
// ============================================================================

// ---- unionfind 矩阵（spec/tests/unionfind.json，10 个 case：
// 6 普通 + 2 KEY_EXISTS + 2 NOT_FOUND）----
TEST(MatrixRunnerUnionFind, AllMatrixCases) {
  try {
    dslib_test::matrix::run_matrix("unionfind");
  } catch (const dslib_test::RunnerError& e) {
    FAIL() << e.what();
  }
}

// ---- trie 矩阵（spec/tests/trie.json，13 个 case：
// 7 普通 + 2 KEY_EXISTS + 2 NOT_FOUND + 2 INVALID）----
TEST(MatrixRunnerTrie, AllMatrixCases) {
  try {
    dslib_test::matrix::run_matrix("trie");
  } catch (const dslib_test::RunnerError& e) {
    FAIL() << e.what();
  }
}

// ---- graph 矩阵（spec/tests/graph.json，8 个 case：
// 6 普通 + 2 KEY_EXISTS）----
TEST(MatrixRunnerGraph, AllMatrixCases) {
  try {
    dslib_test::matrix::run_matrix("graph");
  } catch (const dslib_test::RunnerError& e) {
    FAIL() << e.what();
  }
}

// ---- hash 矩阵（spec/tests/hash.json，13 个 case：
// 7 普通 + 2 KEY_EXISTS + 4 NOT_FOUND）----
TEST(MatrixRunnerHash, AllMatrixCases) {
  try {
    dslib_test::matrix::run_matrix("hash");
  } catch (const dslib_test::RunnerError& e) {
    FAIL() << e.what();
  }
}

// ---- skiplist 矩阵（spec/tests/skiplist.json，17 个 case：
// 10 普通 + 2 KEY_EXISTS + 3 NOT_FOUND + 2 EMPTY）----
TEST(MatrixRunnerSkipList, AllMatrixCases) {
  try {
    dslib_test::matrix::run_matrix("skiplist");
  } catch (const dslib_test::RunnerError& e) {
    FAIL() << e.what();
  }
}

// ---- bloomfilter 矩阵（spec/tests/bloomfilter.json，7 个 case：
// 7 普通，无 error case——本结构无抛错方法，契约 §4）----
TEST(MatrixRunnerBloomFilter, AllMatrixCases) {
  try {
    dslib_test::matrix::run_matrix("bloomfilter");
  } catch (const dslib_test::RunnerError& e) {
    FAIL() << e.what();
  }
}

// ---- sorting 矩阵（spec/tests/sorting.json，13 个 case：
// 13 普通，无 error case——纯函数不抛错，契约 §4）----
TEST(MatrixRunnerSorting, AllMatrixCases) {
  try {
    dslib_test::matrix::run_matrix("sorting");
  } catch (const dslib_test::RunnerError& e) {
    FAIL() << e.what();
  }
}
