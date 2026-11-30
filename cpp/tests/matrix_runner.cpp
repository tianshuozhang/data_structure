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
// 本 WP（WP-005）只注册 stack；seqlist / linklist / doublylinklist / queue /
// deque 由 WP-011 完成实现后接入（接入点见 registry() 处 TODO）。

#include "ds/stack.hpp"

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

}  // namespace json

// ============================================================================
// namespace matrix — ADT 注册表 + case 执行器
// ============================================================================
namespace matrix {

using json::Value;

// 一个 ADT 会话：一个 case 构造一个新实例（case 之间状态独立），runner 通过
// 三个观测入口驱动它。元素类型统一用 json::Value——矩阵元素白名单是
// 整数/字符串/布尔/null（FORMAT.md §2），用 Value 承载即可让同一 runner
// 支持任意 ADT 的任意标量元素，无需为每种元素类型实例化不同的 Stack<T>。
struct AdtSession {
  std::string spec_id;  // 实现声明的 SPEC_ID，形如 "dslib.stack@1"

  // assert_size 的观测入口：当前元素个数。
  std::function<std::size_t()> size;

  // assert_items 的观测入口：规范顺序元素快照（各契约 §5 的迭代顺序）。
  std::function<std::vector<Value>()> items;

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

// ADT 注册表（开发文档 §10 演进规则：新 ADT = 加一行注册，runner 主体零改动）。
//
// TODO(WP-011): seqlist / linklist / doublylinklist / queue / deque 的 C++ 实现
// 落地 cpp/include/ds/<adt>.hpp 后，各自在此接入，共三步：
//   1. 仿照 make_stack_session 写 make_<adt>_session 工厂（方法分派按各契约
//      第 4 节；items 快照按各契约第 5 节的迭代顺序）；
//   2. 在下表加一行：{"<adt>", &make_<adt>_session},
//   3. 文件尾部仿照 MatrixRunnerStack 增加对应 TEST 块（读 spec/tests/<adt>.json）。
const std::map<std::string, SessionFactory>& registry() {
  static const std::map<std::string, SessionFactory> r = {
      {"stack", &make_stack_session},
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
// gtest 入口：stack 矩阵（spec/tests/stack.json，6 个 case）
// 其余 ADT 由 WP-011 接入后仿照此块增加（见 registry() 处 TODO）。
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
