"""dslib.matrix_runner — 矩阵 runner：读 spec/tests/*.json，对已注册 ADT 的
Python 实现执行操作序列，跑通「同一契约 + 同一矩阵」的 Python 端跨语言一致性
链路（开发文档 §4、FORMAT.md；行为对齐 cpp/tests/matrix_runner.cpp 与
r/R/matrix_runner.R，只参照行为语义，不搬 C++/R 结构）。

教学定位（本文件是两部分教学素材，WP-T1 交付物）：
  1. 极简 JSON 解析器（类 JsonParser）：递归下降解析的经典入门范例——只覆盖矩阵
     白名单类型（FORMAT.md §2：整数/短字符串/布尔/null/同质数组/对象），浮点在词法层
     直接拒绝（「解析器即规范」：矩阵格式禁止项由解析器兜底）。有意不使用标准库
     json——教学解析器是交付物，与 C++/R 版同构。
  2. ADT 注册表 + case 执行器：数据驱动测试——新 ADT 接入 = 注册表加一行工厂，
     runner 主体零改动（开发文档 §10 演进规则）。

行为契约（FORMAT.md，逐条对齐 C++/R 版矩阵 runner）：
  - 启动对账：矩阵文件头 spec_version 必须与实现 SPEC_ID（"dslib.<adt>@<version>"
    的 @ 后数字）一致，不一致即失败（FORMAT.md §5）；
  - 逐 op 分派：方法名 + 参数个数校验（词表封闭，个数不符即矩阵缺陷）；
  - out 逐位精确比对：类型敏感——Python 注意 True == 1 的坑：本 runner 的元素与比对
    载体是「标签 + 载荷」的 Json 值（对齐 C++ 的 json::Value 作元素类型），相等必先过
    kind 门（bool/int 是不同 kind），坑在表示层面被切断；
  - error case：断言「某 op 抛出异常且消息含 "dslib.<CODE>"」，不做任何 out 比对
    （FORMAT.md §4——以此区分「真的抛了错」与「返回值碰巧等于预期」）；
  - assert_size / assert_items 保留词：runner 层实现，不进入实现公开 API
    （00-naming §1.6）；断言 op 的 result 恒记 null（FORMAT.md §3），快照按各契约
    §5 的规范迭代顺序收集；
  - 树遍历保留断言词 assert_preorder / assert_inorder / assert_postorder
    （FORMAT.md §3，M3 树族起用）：由 runner 统一实现（对齐 R 版 run_op 的三分支
    + 会话 traverse 观测入口；未提供 traverse 的结构（线性结构）用此断言词即矩阵
    缺陷）；
  - 失败累积：普通 case 内值不匹配/断言失败只记录、不中断本 case（状态仍有效，继续
    收集后续 op 的失败信息——对齐 C++ 的 ADD_FAILURE 非致命语义）；case 级失败不影响
    其他 case；矩阵级缺陷（文件不可读 / JSON 非法 / spec_version 对不上 / 词表外方法 /
    参数个数不符）同样走失败通道。run_matrix 汇总全部失败返回 False，全部通过返回
    True（失败明细逐行打印到 stderr，供 CI 定位）。

注册表二十二结构全量接入：M1 六结构 stack / seqlist / linklist / doublylinklist /
queue / deque（WP-T1）+ M2 三结构 string / sparsematrix / glist + M3 首批树族
三结构 binarytree / bst / heap + M3 次批三结构 avl / rbtree / huffman + M3 尾批 /
M4 / M5 / M6 七结构 unionfind / trie / hash / skiplist / bloomfilter / graph /
sorting（按同一三步接入：工厂 + 注册行 + 测试函数）。

本机无 Python 环境——按 WP-T1 DOD #5 语法人工自查（重点：类型注解、异常处理、
Json 相等的 kind 门）。本文件只追加（演进规则 §10），不触碰六实现模块。
"""

import copy
import sys
from collections.abc import Callable
from dataclasses import dataclass, field
from pathlib import Path
from typing import Final, Literal, NoReturn, TypeAlias

from dslib.avl import Avl
from dslib.avl import _Node as _AvlNode
from dslib.binarytree import BinaryTree
from dslib.bloomfilter import BloomFilter
from dslib.bst import BST
from dslib.bst import _Node as _BSTNode
from dslib.deque import Deque
from dslib.doublylinklist import DoublyLinkList
from dslib.glist import GList
from dslib.graph import Graph
from dslib.hash import Hash
from dslib.heap import Heap
from dslib.huffman import Huffman
from dslib.huffman import _Node as _HuffNode
from dslib.linklist import LinkList
from dslib.queue import Queue
from dslib.rbtree import RbTree
from dslib.rbtree import _Node as _RbNode
from dslib.seqlist import SeqList
from dslib.skiplist import SkipList
from dslib.sorting import SPEC_ID as _SortingSpecId
from dslib.sorting import sort as _sort_func
from dslib.sparsematrix import SparseMatrix
from dslib.stack import Stack
from dslib.string import Str
from dslib.trie import Trie
from dslib.unionfind import UnionFind


class MatrixRunnerError(Exception):
    """runner 层错误（矩阵文件不可读 / 格式非法 / 浮点词法拒绝 / 词表外方法 / 参数个数不符）。

    注意与 ADT 错误（"dslib.<CODE>"，spec/errors.json）区分：后者是被测实现的行为
    （error case 的断言对象），前者是 runner 或矩阵自身的缺陷（直接判失败）。自定义异常类
    供 error case 执行器区分「矩阵/词表缺陷」与「实现抛的 ADT 异常」（对齐 C++ 的
    RunnerError / std::exception 二分捕获，与 R 的 "dslib_matrix_runner" 自定义类）。
    """


# ============================================================================
# json 值构造（对照 C++ 版 json::Value 的工厂函数 / R 版 json_value_*）——
# 「标签 + 全成员」的朴素表示（可读性优先；矩阵规模很小，空间代价可忽略）：
#   kind = "null" → 无载荷
#   kind = "bool" → bool_v：True / False
#   kind = "int"  → int_v：整数（矩阵禁止浮点，FORMAT.md §2）
#   kind = "str"  → str_v：短字符串
#   kind = "arr"  → arr_v：同质数组（矩阵约定）
#   kind = "obj"  → obj_v：键值对序列（对象仅出现在矩阵文件结构层，不进值域比较）
#
# 为什么不直接复用 Python 原生值（None/bool/int/str/list）作比对载体：
#   (1) 矩阵的类型敏感精确比对需要 kind 门——Python 中 True == 1、1 == 1.0，
#       原生 == 无法区分，标签表示把坑切断在表示层面；
#   (2) 作元素类型进入泛型实现（Stack[Json] 等）时，严格分型的 __eq__（转发
#       json_equal）让 contains 的 in 比较同样类型敏感（对齐 C++ 版 operator==
#       转发 json::equal 的注记——相等的唯一权威定义，单一事实源）。
# ============================================================================

JsonKind: TypeAlias = Literal["null", "bool", "int", "str", "arr", "obj"]


@dataclass(eq=False)
class Json:
    """json 值：矩阵白名单共 6 种（FORMAT.md §2）。所有字段对每种 kind 均合法存在，
    载荷按 kind 取用（无载荷的 kind 用字段默认值占位）。
    """

    kind: JsonKind = "null"
    bool_v: bool = False
    int_v: int = 0
    str_v: str = ""
    arr_v: list["Json"] = field(default_factory=list)  # 同质数组（矩阵约定）
    obj_v: list[tuple[str, "Json"]] = field(default_factory=list)  # 键值对序列

    # 工厂函数：构造处即标明类型，避免「先默认构造再补字段」的中间状态。
    # 注：object 工厂改名 object_value——类体内定义名为 object 的方法会遮蔽内建
    # object，污染同类后续注解（other: object）与代码。

    @classmethod
    def null_value(cls) -> "Json":
        """null 值（void 操作的 result 恒记 null，FORMAT.md §1）。"""
        return cls(kind="null")

    @classmethod
    def boolean(cls, b: bool) -> "Json":
        """布尔值（empty/contains 等谓词方法的观测形态）。"""
        return cls(kind="bool", bool_v=b)

    @classmethod
    def integer(cls, i: int) -> "Json":
        """整数值（size 观测与下标/整数元素的承载形态）。"""
        return cls(kind="int", int_v=i)

    @classmethod
    def string(cls, s: str) -> "Json":
        """短字符串值。"""
        return cls(kind="str", str_v=s)

    @classmethod
    def array(cls, items: list["Json"]) -> "Json":
        """同质数组（assert_items 快照与嵌套元素的承载形态）。"""
        return cls(kind="arr", arr_v=items)

    @classmethod
    def object_value(cls, members: list[tuple[str, "Json"]]) -> "Json":
        """对象（仅矩阵文件结构层：文件头 / case 头）。"""
        return cls(kind="obj", obj_v=members)

    def __eq__(self, other: object) -> bool:
        """元素级相等（contains 分派的 == 依据）：Json == Json 转发 json_equal
        （相等语义的唯一权威定义，单一事实源）；与非 Json 值恒不等。定义 __eq__
        使本类不可散列——本 runner 的用法中不需要散列。
        """
        if not isinstance(other, Json):
            return False
        return json_equal(self, other)


def json_equal(a: Json, b: Json) -> bool:
    """精确相等（FORMAT.md §2：数值比较一律精确 ==，矩阵不含浮点）。

    类型敏感：kind 不同恒不等（bool/int 是不同 kind——Python 的 True == 1 坑被
    kind 门切断）；数组递归比较；对象不参与矩阵值域比较（仅文件结构层），返回 False。
    """
    if a.kind != b.kind:
        return False
    if a.kind == "null":
        return True
    if a.kind == "bool":
        return a.bool_v == b.bool_v
    if a.kind == "int":
        return a.int_v == b.int_v
    if a.kind == "str":
        return a.str_v == b.str_v
    if a.kind == "arr":
        if len(a.arr_v) != len(b.arr_v):
            return False
        return all(json_equal(x, y) for x, y in zip(a.arr_v, b.arr_v))
    return False  # obj 不参与矩阵值域比较


def json_find(obj: Json, key: str) -> Json | None:
    """在对象里按键查找，找不到返回 None（调用方判 None 给错误消息）。

    键值对序列线性查（矩阵文件键不重复，第一次命中即返回）。
    """
    for k, v in obj.obj_v:
        if k == key:
            return v
    return None


def json_to_text(v: Json) -> str:
    """诊断用文本化（仅给失败消息定位用，不是完整 JSON 序列化）。"""
    if v.kind == "null":
        return "null"
    if v.kind == "bool":
        return "true" if v.bool_v else "false"
    if v.kind == "int":
        return str(v.int_v)
    if v.kind == "str":
        return f'"{v.str_v}"'
    if v.kind == "arr":
        return "[" + ", ".join(json_to_text(e) for e in v.arr_v) + "]"
    return "{...}"  # 对象仅出现在文件结构层，不进失败消息


# ============================================================================
# 极简 JSON 解析器（递归下降，矩阵白名单类型的子集）
# ============================================================================

# 字符串转义白名单（JSON 常见转义；\u 转义按白名单思维直接拒绝）。查表是
# Python 惯用的白名单形制（对照 C++ 版的 switch 白名单 / R 版的 if-else 链）。
_ESCAPES: Final[dict[str, str]] = {
    '"': '"',
    "\\": "\\",
    "/": "/",
    "n": "\n",
    "t": "\t",
    "r": "\r",
    "b": "\b",
    "f": "\f",
}


class JsonParser:
    """极简 JSON 解析器：一个位置下标 + 每种语法结构一个 _parse_* 函数，与
    ECMA-404 文法子集一一对应。为什么手写而不用标准库 json：教学解析器是交付物
    （与 C++/R 版同构），且矩阵文法极小——这正是它的教学价值；同时浮点在词法层
    死掉（「解析器即规范」）。

    位置推进用整数下标 self._pos（只前进，不回溯）：Python 方法级 self._pos += 1
    即是对同一份共享状态的改写，恰好等价于 C++ 的 pos_++ 与 R 的 cursor 环境
    引用语义（R 版注释里讨论的「嵌套函数 <- 只建局部副本」陷阱在 Python 方法上
    不存在——方法对属性的赋值本就是实例级改写）。
    """

    def __init__(self, text: str) -> None:
        self._text = text
        self._pos = 0  # 当前读取位置（0-based；越过文本末尾即到尽头，只前进不回退）

    def parse(self) -> Json:
        """入口：解析一个完整 JSON 值，并拒绝值尾部的多余字符。"""
        self._skip_ws()
        value = self._parse_value()
        self._skip_ws()
        if self._pos != len(self._text):
            self._fail("trailing characters after JSON value")
        return value

    def _fail(self, message: str) -> NoReturn:
        """词法/语法错误统一出口：携带偏移量抛 runner 层错误。"""
        raise MatrixRunnerError(f"matrix json parse error at offset {self._pos}: {message}")

    def _peek(self) -> str:
        """严格前瞻（不消费）：已到末尾仍想要字符 = 格式错误。"""
        if self._pos >= len(self._text):
            self._fail("unexpected end of input")
        return self._text[self._pos]

    def _peek_or_end(self) -> str:
        """安全前瞻（不消费）：已到末尾返回空串，供「可能到结尾」的判断用。"""
        if self._pos >= len(self._text):
            return ""
        return self._text[self._pos]

    @staticmethod
    def _is_digit(ch: str) -> bool:
        """一位十进制数字判定（比较形而非 str.isdigit：isdigit 会接受 '²' 等
        Unicode 数字；矩阵文件全部为 ASCII——FORMAT.md 值编码表，码点比较安全；
        空串在比较形下恒 False，恰好安全）。"""
        return "0" <= ch <= "9"

    def _skip_ws(self) -> None:
        """空白跳过：逐字符判断 + 每轮前移一位（对照 C++ 的 ++pos_）。"""
        while self._pos < len(self._text) and self._text[self._pos] in " \t\n\r":
            self._pos += 1

    def _expect_word(self, word: str) -> None:
        """字面量匹配（null / true / false），不匹配即报错。切片越过末尾自动
        截短成短串，与字面量必然不等——不会错读，只会按格式错误报错。"""
        if self._text[self._pos : self._pos + len(word)] != word:
            self._fail(f"invalid literal, expected '{word}'")
        self._pos += len(word)  # 整词消费（一次推进 n 格）

    def _parse_value(self) -> Json:
        """文法入口：<value> := null | true | false | <int> | <string> | <array> | <object>。"""
        ch = self._peek()
        if ch == "n":
            self._expect_word("null")
            return Json.null_value()
        if ch == "t":
            self._expect_word("true")
            return Json.boolean(True)
        if ch == "f":
            self._expect_word("false")
            return Json.boolean(False)
        if ch == '"':
            return Json.string(self._parse_string())
        if ch == "[":
            return self._parse_array()
        if ch == "{":
            return self._parse_object()
        if ch == "-" or self._is_digit(ch):
            return self._parse_int()
        self._fail(f"unexpected character '{ch}'")

    def _parse_int(self) -> Json:
        """整数：可选负号 + 数字串。矩阵禁止浮点（FORMAT.md §2），故在词法层直接
        拒绝 '.'/'e'/'E'——「解析器即规范」，非法矩阵在这里就死掉而不是带病比对。
        Python int 任意精度，无需 C++ stoll / R as.integer 式的溢出检查。
        """
        start = self._pos
        if self._peek_or_end() == "-":
            self._pos += 1  # 消费负号
        if not self._is_digit(self._peek_or_end()):
            self._fail("digit expected")
        while self._is_digit(self._peek_or_end()):
            self._pos += 1  # 消费一位数字
        nxt = self._peek_or_end()
        if nxt in (".", "e", "E"):
            self._fail("floating-point numbers are not allowed in the matrix (FORMAT.md section 2)")
        return Json.integer(int(self._text[start : self._pos]))

    def _parse_string(self) -> str:
        """字符串：双引号包裹；仅支持 JSON 常见转义，\u 转义按白名单思维直接拒绝
        （转义白名单表 _ESCAPES）。缓冲用字符列表逐个尾接，闭引号处 join 拼接返回。
        """
        if self._peek() != '"':
            self._fail("string must start with '\"'")
        self._pos += 1  # 消费开引号
        out: list[str] = []
        while True:
            if self._pos >= len(self._text):
                self._fail("unterminated string")
            ch = self._text[self._pos]
            self._pos += 1
            if ch == '"':
                return "".join(out)  # 闭引号：字符串结束
            if ch != "\\":
                out.append(ch)  # 普通字符直接收集
                continue
            if self._pos >= len(self._text):
                self._fail("unterminated escape")
            esc = self._text[self._pos]
            self._pos += 1
            mapped = _ESCAPES.get(esc)
            if mapped is None:
                self._fail(f"unsupported escape '\\{esc}'")
            out.append(mapped)

    def _parse_array(self) -> Json:
        """数组：'[' (<value> (',' <value>)*)? ']'；空数组与尾随逗号（后者会被下一轮
        _parse_value 的 'unexpected character' 自然拒绝）都正确处理。
        """
        self._pos += 1  # 消费 '['
        elements: list[Json] = []
        self._skip_ws()
        if self._peek_or_end() == "]":
            self._pos += 1  # 空数组
            return Json.array(elements)
        while True:
            self._skip_ws()
            elements.append(self._parse_value())
            self._skip_ws()
            ch = self._peek()
            if ch == "]":
                self._pos += 1
                return Json.array(elements)
            if ch != ",":
                self._fail("expected ',' or ']' inside array")
            self._pos += 1  # 消费 ','，进入下一元素

    def _parse_object(self) -> Json:
        """对象：'{' (<string> ':' <value> (',' <string> ':' <value>)*)? '}'。

        对象只出现在矩阵文件结构层（文件头 / case 头），矩阵值域不含对象；成员以
        (键, 值) 元组序列存放（对照 C++ 的 vector<pair>），json_find 按名线性查。
        """
        self._pos += 1  # 消费 '{'
        members: list[tuple[str, Json]] = []
        self._skip_ws()
        if self._peek_or_end() == "}":
            self._pos += 1  # 空对象
            return Json.object_value(members)
        while True:
            self._skip_ws()
            key = self._parse_string()
            self._skip_ws()
            if self._peek() != ":":
                self._fail("expected ':' after object key")
            self._pos += 1  # 消费 ':'
            self._skip_ws()
            members.append((key, self._parse_value()))
            self._skip_ws()
            ch = self._peek()
            if ch == "}":
                self._pos += 1
                return Json.object_value(members)
            if ch != ",":
                self._fail("expected ',' or '}' inside object")
            self._pos += 1  # 消费 ','，进入下一键值对


# ============================================================================
# matrix 层 —— ADT 注册表 + case 执行器（行为对齐 C++/R 版矩阵 runner）
# ============================================================================


@dataclass
class AdtSession:
    """一个 ADT 会话：一个 case 构造一个新实例（case 之间状态独立），runner 通过
    三（+1）个观测入口驱动它。元素类型统一为 Json——矩阵元素白名单是整数/短字符串/
    布尔/null（FORMAT.md §2），对齐 C++（json::Value 作元素类型）：同一 runner 支持
    任意 ADT 的任意标量元素，无需为每种元素类型实例化不同的 Stack[T]。

    spec_id：实现声明的 SPEC_ID，形如 "dslib.stack@1"；
    size：  assert_size 的观测入口（当前元素个数）；
    items：  assert_items 的观测入口（规范顺序元素快照，按各契约 §5 迭代顺序，
             返回 Json 值的 list）；
    call：   方法分派入口（按各契约 §4 调用实现方法；void 操作返回 Json null
             ——FORMAT.md §1；实现抛出的异常原样向上传播，由 case 执行器断言）；
    traverse：树遍历保留断言词的观测入口（FORMAT.md §3，M3 树族起用；给定
             order（"preorder"/"inorder"/"postorder"）返回该遍历序的结点值
             快照，Json 值的 list）。线性结构不提供（None）——对线性结构使用
             assert_preorder 等断言词即矩阵缺陷（对齐 R 版 run_op 判空分支）。
    """

    spec_id: str
    size: Callable[[], int]
    items: Callable[[], list[Json]]
    call: Callable[[str, list[Json]], Json]
    traverse: Callable[[str], list[Json]] | None = None


# 注册表条目类型：无状态工厂（adt 名 → 构造全新实例 + 三个观测入口）。
SessionFactory: TypeAlias = Callable[[], AdtSession]


def require_args(method: str, args: list[Json], n: int) -> None:
    """参数个数校验（词表封闭：方法签名由契约定死，个数不符即矩阵缺陷）。"""
    if len(args) != n:
        raise MatrixRunnerError(f"op '{method}': expected {n} argument(s), got {len(args)}")


# —— 六结构的会话工厂 ——
# 每个 case 调用一次工厂：构造全新实例 + 返回观测入口。闭包持有实例引用
# （Python 引用语义，实例状态在 size/items/call 三个闭包间共享——与 R 版闭包
# 持 R6 实例同一机制）。下标参数直接取 .int_v（对齐 C++ 版裸取 int_v：词表保证
# 实参为整数；畸形矩阵由实现自身的 INVALID/BOUNDS 前置检查兜底）。
# 快照（items）的两种写法与 C++/R 版一致：
#   只读型（seqlist/linklist/doublylinklist）：get_at 逐位取，快照不消耗状态；
#   消耗型（stack/queue/deque）：结构无只读遍历，copy.deepcopy 副本上逐次弹出
#     （Python 显式深拷贝——契约 §3 Python 条目；副本操作不影响原实例）。


def make_stack_session() -> AdtSession:
    """stack 会话工厂（契约 stack.md §4 六方法 / §5 规范顺序 = 栈底→栈顶）。

    快照：深拷贝副本逐次 pop 得到 栈顶→栈底，反转即规范顺序（栈底→栈顶）。
    """
    s: Stack[Json] = Stack()

    def items() -> list[Json]:
        tmp: Stack[Json] = copy.deepcopy(s)
        top_to_bottom: list[Json] = []
        while not tmp.empty():
            top_to_bottom.append(tmp.pop())
        top_to_bottom.reverse()  # 栈顶→栈底 反转为 栈底→栈顶（规范顺序）
        return top_to_bottom

    def call(method: str, args: list[Json]) -> Json:
        if method == "push":
            require_args(method, args, 1)
            s.push(args[0])
            return Json.null_value()  # void 操作 result 恒 null（FORMAT.md §1）
        if method == "pop":
            require_args(method, args, 0)
            return s.pop()  # 返回被移除元素（FORMAT.md §1）
        if method == "top":
            require_args(method, args, 0)
            return s.top()
        if method == "size":
            require_args(method, args, 0)
            return Json.integer(s.size())
        if method == "empty":
            require_args(method, args, 0)
            return Json.boolean(s.empty())
        if method == "clear":
            require_args(method, args, 0)
            s.clear()
            return Json.null_value()
        raise MatrixRunnerError(f"stack: method '{method}' is not in the matrix word list")

    return AdtSession(spec_id=Stack.SPEC_ID, size=s.size, items=items, call=call)


# ---- 线性表三结构共用分派说明（写一次，三个工厂共用）----
# 方法集与各契约 §4 一一对应（get_at/set_at/insert_at/remove_at 带下标参数；
# contains 带元素参数；其余无参）。Python 三实现的下标前置检查一致：负数抛
# ValueError（INVALID）、越界抛 IndexError（BOUNDS）——签名统一 int，无 C++ 版
# doublylinklist 的 size_t 回绕差异（对齐 R 版注记；doublylinklist.json 的负下标
# error case 仅出现在 insert_at，恒 INVALID，与该分布一致）。
# contains 的实参是 Json：实现的 in 比较走 Json.__eq__（转发 json_equal，
# 类型敏感——对齐 C++ 版 operator== 的 ADL 注记）。
# 快照：get_at 只读观测（快照不消耗状态，对照 stack 工厂的深拷贝+pop 写法）。


def make_seqlist_session() -> AdtSession:
    """seqlist 会话工厂（契约 seqlist.md §4 九方法 / §5 规范顺序 = 下标正序）。"""
    lst: SeqList[Json] = SeqList()

    def items() -> list[Json]:
        snapshot: list[Json] = []
        for i in range(lst.size()):
            snapshot.append(lst.get_at(i))
        return snapshot

    def call(method: str, args: list[Json]) -> Json:
        if method == "get_at":
            require_args(method, args, 1)
            return lst.get_at(args[0].int_v)
        if method == "set_at":
            require_args(method, args, 2)
            lst.set_at(args[0].int_v, args[1])
            return Json.null_value()
        if method == "insert_at":
            require_args(method, args, 2)
            lst.insert_at(args[0].int_v, args[1])
            return Json.null_value()
        if method == "remove_at":
            require_args(method, args, 1)
            return lst.remove_at(args[0].int_v)  # 返回被移除元素
        if method == "append":
            require_args(method, args, 1)
            lst.append(args[0])
            return Json.null_value()
        if method == "contains":
            require_args(method, args, 1)
            return Json.boolean(lst.contains(args[0]))
        if method == "size":
            require_args(method, args, 0)
            return Json.integer(lst.size())
        if method == "empty":
            require_args(method, args, 0)
            return Json.boolean(lst.empty())
        if method == "clear":
            require_args(method, args, 0)
            lst.clear()
            return Json.null_value()
        raise MatrixRunnerError(f"seqlist: method '{method}' is not in the matrix word list")

    return AdtSession(spec_id=SeqList.SPEC_ID, size=lst.size, items=items, call=call)


def make_linklist_session() -> AdtSession:
    """linklist 会话工厂（契约 linklist.md §4 九方法 / §5 规范顺序 = 下标正序）。

    快照与分派结构与 seqlist 同（行为对契约而非实现：两实现 get_at 均只读）。
    """
    lst: LinkList[Json] = LinkList()

    def items() -> list[Json]:
        snapshot: list[Json] = []
        for i in range(lst.size()):
            snapshot.append(lst.get_at(i))
        return snapshot

    def call(method: str, args: list[Json]) -> Json:
        if method == "get_at":
            require_args(method, args, 1)
            return lst.get_at(args[0].int_v)
        if method == "set_at":
            require_args(method, args, 2)
            lst.set_at(args[0].int_v, args[1])
            return Json.null_value()
        if method == "insert_at":
            require_args(method, args, 2)
            lst.insert_at(args[0].int_v, args[1])
            return Json.null_value()
        if method == "remove_at":
            require_args(method, args, 1)
            return lst.remove_at(args[0].int_v)
        if method == "append":
            require_args(method, args, 1)
            lst.append(args[0])
            return Json.null_value()
        if method == "contains":
            require_args(method, args, 1)
            return Json.boolean(lst.contains(args[0]))
        if method == "size":
            require_args(method, args, 0)
            return Json.integer(lst.size())
        if method == "empty":
            require_args(method, args, 0)
            return Json.boolean(lst.empty())
        if method == "clear":
            require_args(method, args, 0)
            lst.clear()
            return Json.null_value()
        raise MatrixRunnerError(f"linklist: method '{method}' is not in the matrix word list")

    return AdtSession(spec_id=LinkList.SPEC_ID, size=lst.size, items=items, call=call)


def make_doublylinklist_session() -> AdtSession:
    """doublylinklist 会话工厂（契约 doublylinklist.md §4 九方法 / §5 头→尾正序）。"""
    lst: DoublyLinkList[Json] = DoublyLinkList()

    def items() -> list[Json]:
        snapshot: list[Json] = []
        for i in range(lst.size()):
            snapshot.append(lst.get_at(i))
        return snapshot

    def call(method: str, args: list[Json]) -> Json:
        if method == "get_at":
            require_args(method, args, 1)
            return lst.get_at(args[0].int_v)
        if method == "set_at":
            require_args(method, args, 2)
            lst.set_at(args[0].int_v, args[1])
            return Json.null_value()
        if method == "insert_at":
            require_args(method, args, 2)
            lst.insert_at(args[0].int_v, args[1])
            return Json.null_value()
        if method == "remove_at":
            require_args(method, args, 1)
            return lst.remove_at(args[0].int_v)
        if method == "append":
            require_args(method, args, 1)
            lst.append(args[0])
            return Json.null_value()
        if method == "contains":
            require_args(method, args, 1)
            return Json.boolean(lst.contains(args[0]))
        if method == "size":
            require_args(method, args, 0)
            return Json.integer(lst.size())
        if method == "empty":
            require_args(method, args, 0)
            return Json.boolean(lst.empty())
        if method == "clear":
            require_args(method, args, 0)
            lst.clear()
            return Json.null_value()
        raise MatrixRunnerError(
            f"doublylinklist: method '{method}' is not in the matrix word list"
        )

    return AdtSession(spec_id=DoublyLinkList.SPEC_ID, size=lst.size, items=items, call=call)


def make_queue_session() -> AdtSession:
    """queue 会话工厂（契约 queue.md §4 六方法 / §5 规范顺序 = 队头→队尾）。

    快照：深拷贝副本逐次 dequeue，出队序恰是队头→队尾（消耗型结构无只读遍历，
    副本上出队不影响原队列——对照 stack 工厂）。
    """
    q: Queue[Json] = Queue()

    def items() -> list[Json]:
        tmp: Queue[Json] = copy.deepcopy(q)
        head_to_tail: list[Json] = []
        while not tmp.empty():
            head_to_tail.append(tmp.dequeue())  # 出队序恰是队头→队尾
        return head_to_tail

    def call(method: str, args: list[Json]) -> Json:
        if method == "enqueue":
            require_args(method, args, 1)
            q.enqueue(args[0])
            return Json.null_value()
        if method == "dequeue":
            require_args(method, args, 0)
            return q.dequeue()  # 返回被移除元素
        if method == "front":
            require_args(method, args, 0)
            return q.front()
        if method == "size":
            require_args(method, args, 0)
            return Json.integer(q.size())
        if method == "empty":
            require_args(method, args, 0)
            return Json.boolean(q.empty())
        if method == "clear":
            require_args(method, args, 0)
            q.clear()
            return Json.null_value()
        raise MatrixRunnerError(f"queue: method '{method}' is not in the matrix word list")

    return AdtSession(spec_id=Queue.SPEC_ID, size=q.size, items=items, call=call)


def make_deque_session() -> AdtSession:
    """deque 会话工厂（契约 deque.md §4 七方法：无 front/back 只读观测，两端观测
    由 pop 返回值承载 / §5 规范顺序 = 头→尾）。

    快照：深拷贝副本逐次 pop_front，头出序恰是头→尾。
    """
    dq: Deque[Json] = Deque()

    def items() -> list[Json]:
        tmp: Deque[Json] = copy.deepcopy(dq)
        head_to_tail: list[Json] = []
        while not tmp.empty():
            head_to_tail.append(tmp.pop_front())  # 头出序恰是头→尾
        return head_to_tail

    def call(method: str, args: list[Json]) -> Json:
        if method == "push_front":
            require_args(method, args, 1)
            dq.push_front(args[0])
            return Json.null_value()
        if method == "push_back":
            require_args(method, args, 1)
            dq.push_back(args[0])
            return Json.null_value()
        if method == "pop_front":
            require_args(method, args, 0)
            return dq.pop_front()  # 返回被移除元素
        if method == "pop_back":
            require_args(method, args, 0)
            return dq.pop_back()  # 返回被移除元素
        if method == "size":
            require_args(method, args, 0)
            return Json.integer(dq.size())
        if method == "empty":
            require_args(method, args, 0)
            return Json.boolean(dq.empty())
        if method == "clear":
            require_args(method, args, 0)
            dq.clear()
            return Json.null_value()
        raise MatrixRunnerError(f"deque: method '{method}' is not in the matrix word list")

    return AdtSession(spec_id=Deque.SPEC_ID, size=dq.size, items=items, call=call)


# ============================================================================
# M2 三结构会话工厂（string / sparsematrix / glist，行为对齐 C++/R 版同名工厂）
# ============================================================================


def make_string_session() -> AdtSession:
    """string 会话工厂（契约 string.md §4 九方法 / §5 规范顺序 = 字符正序）。

    矩阵字符值用短字符串承载（"a" 等，契约 §7）——与本实现的逐字符 list 载体
    逐位一一对应（string.py 载体注记），无跨形态转换（对照 C++ 版 char 载体
    需单字符转换；R 版同本版天然一一对应）。「一元一字符」由实现自身的
    _check_char 入口校验兜底（fail before mutate）。
    """
    s: Str = Str()

    def items() -> list[Json]:
        snapshot: list[Json] = []
        for i in range(s.size()):
            snapshot.append(Json.string(s.get_at(i)))
        return snapshot

    def call(method: str, args: list[Json]) -> Json:
        if method == "get_at":
            require_args(method, args, 1)
            return Json.string(s.get_at(args[0].int_v))
        if method == "set_at":
            require_args(method, args, 2)
            s.set_at(args[0].int_v, args[1].str_v)
            return Json.null_value()
        if method == "insert_at":
            require_args(method, args, 2)
            s.insert_at(args[0].int_v, args[1].str_v)
            return Json.null_value()
        if method == "remove_at":
            require_args(method, args, 1)
            # 返回被移除字符（矩阵观测形态 = 短字符串 Json）。
            return Json.string(s.remove_at(args[0].int_v))
        if method == "append":
            require_args(method, args, 1)
            s.append(args[0].str_v)
            return Json.null_value()
        if method == "contains":
            require_args(method, args, 1)
            return Json.boolean(s.contains(args[0].str_v))
        if method == "size":
            require_args(method, args, 0)
            return Json.integer(s.size())
        if method == "empty":
            require_args(method, args, 0)
            return Json.boolean(s.empty())
        if method == "clear":
            require_args(method, args, 0)
            s.clear()
            return Json.null_value()
        raise MatrixRunnerError(f"string: method '{method}' is not in the matrix word list")

    return AdtSession(spec_id=Str.SPEC_ID, size=s.size, items=items, call=call)


def make_sparsematrix_session() -> AdtSession:
    """sparsematrix 会话工厂（契约 sparsematrix.md §4 九方法（一维展开下标）/
    §5 规范顺序 = 三元组 (row, col) 字典序严格递增）。

    三元组的 json 形态转换（对齐 C++ 版 triple_arg/triple_to_value / R 版
    triple_from_json/triple_to_json——本实现的元素载体即 tuple，转换收口在
    两端闭包内）：
      入端——矩阵 op 实参是 [row, col, value] 同质整数数组（kind = "arr"）→
      tuple：结构校验（恰三整数）在 arr → tuple 转换处做，坐标/值的语义
      合法性由实现 _check_triple 抛 INVALID 兜底（error case 的断言对象）；
      出端——get_at/remove_at 返回 tuple → [r, c, v] 整数数组（与矩阵 out /
      assert_items 的 [[r,c,v],...] 形态对齐）。
    """
    m: SparseMatrix = SparseMatrix()

    def triple_from_json(v: Json) -> tuple[int, int, int]:
        # 结构形态校验：恰三整数数组（语义合法性由实现校验并抛 INVALID）。
        if (
            v.kind != "arr"
            or len(v.arr_v) != 3
            or any(x.kind != "int" for x in v.arr_v)
        ):
            raise MatrixRunnerError(
                "sparsematrix: triple argument must be [row, col, value] integers"
            )
        return (v.arr_v[0].int_v, v.arr_v[1].int_v, v.arr_v[2].int_v)

    def triple_to_json(t: tuple[int, int, int]) -> Json:
        return Json.array([Json.integer(t[0]), Json.integer(t[1]), Json.integer(t[2])])

    def items() -> list[Json]:
        snapshot: list[Json] = []
        for i in range(m.size()):
            snapshot.append(triple_to_json(m.get_at(i)))
        return snapshot

    def call(method: str, args: list[Json]) -> Json:
        if method == "get_at":
            require_args(method, args, 1)
            return triple_to_json(m.get_at(args[0].int_v))
        if method == "set_at":
            require_args(method, args, 2)
            m.set_at(args[0].int_v, triple_from_json(args[1]))
            return Json.null_value()
        if method == "insert_at":
            require_args(method, args, 2)
            m.insert_at(args[0].int_v, triple_from_json(args[1]))
            return Json.null_value()
        if method == "remove_at":
            require_args(method, args, 1)
            return triple_to_json(m.remove_at(args[0].int_v))  # 返回被移除三元组
        if method == "append":
            require_args(method, args, 1)
            m.append(triple_from_json(args[0]))
            return Json.null_value()
        if method == "contains":
            require_args(method, args, 1)
            return Json.boolean(m.contains(triple_from_json(args[0])))
        if method == "size":
            require_args(method, args, 0)
            return Json.integer(m.size())
        if method == "empty":
            require_args(method, args, 0)
            return Json.boolean(m.empty())
        if method == "clear":
            require_args(method, args, 0)
            m.clear()
            return Json.null_value()
        raise MatrixRunnerError(
            f"sparsematrix: method '{method}' is not in the matrix word list"
        )

    return AdtSession(spec_id=SparseMatrix.SPEC_ID, size=m.size, items=items, call=call)


def make_glist_session() -> AdtSession:
    """glist 会话工厂（契约 glist.md §4 九方法（顶层）+ §4 补充约定：矩阵 ops
    的元素参数仅允许整数原子 / §5 规范顺序 = 顶层下标正序）。

    矩阵值域不含对象（FORMAT.md §2）——本版矩阵只覆盖纯原子顶层（契约 §7：
    嵌套 case 属 runner 深度观测扩展后的增强项），故：
      入端——元素实参只可能是整数标量（args[0].int_v 下沉，与六结构同构；
      子表不可作为参数出现在矩阵 ops 中）；
      出端——get_at/remove_at 顶层纯原子场景下返回整数标量（Json.integer
      提升即够；若返回子表（矩阵外的用例）则记 null 哨兵——「此处有一个子表、
      其内部不进入本层快照」的约定记号，契约 §5）。
    快照：assert_items 只比对纯原子顶层（json int 数组）；含子表的混合快照
    不进入矩阵比对（契约 §5）。
    """
    g: GList = GList()

    def element_out(e: int | GList) -> Json:
        # 原子 → 整数（矩阵观测形态）；子表 → null 哨兵（契约 §5 顶层快照
        # 形态；本版矩阵不出现子表项，该分支为口径完备性保留）。
        if isinstance(e, GList):
            return Json.null_value()
        return Json.integer(e)

    def items() -> list[Json]:
        snapshot: list[Json] = []
        for i in range(g.size()):
            snapshot.append(element_out(g.get_at(i)))
        return snapshot

    def call(method: str, args: list[Json]) -> Json:
        if method == "get_at":
            require_args(method, args, 1)
            return element_out(g.get_at(args[0].int_v))
        if method == "set_at":
            require_args(method, args, 2)
            g.set_at(args[0].int_v, args[1].int_v)
            return Json.null_value()
        if method == "insert_at":
            require_args(method, args, 2)
            g.insert_at(args[0].int_v, args[1].int_v)
            return Json.null_value()
        if method == "remove_at":
            require_args(method, args, 1)
            return element_out(g.remove_at(args[0].int_v))  # 返回被移除元素
        if method == "append":
            require_args(method, args, 1)
            g.append(args[0].int_v)
            return Json.null_value()
        if method == "contains":
            require_args(method, args, 1)
            return Json.boolean(g.contains(args[0].int_v))
        if method == "size":
            require_args(method, args, 0)
            return Json.integer(g.size())
        if method == "empty":
            require_args(method, args, 0)
            return Json.boolean(g.empty())
        if method == "clear":
            require_args(method, args, 0)
            g.clear()
            return Json.null_value()
        raise MatrixRunnerError(f"glist: method '{method}' is not in the matrix word list")

    return AdtSession(spec_id=GList.SPEC_ID, size=g.size, items=items, call=call)


# ============================================================================
# M3 树族三结构会话工厂（binarytree / bst / heap，行为对齐 R 版同名工厂）
#
# 树遍历保留断言词（FORMAT.md §3：assert_preorder / assert_inorder /
# assert_postorder 由**各 runner 统一实现**，不进入实现公开 API——
# 00-naming §1.6）。Python 端的两个通道问题与解法（对齐 R 版头注）：
#   1. 遍历算法放 runner（下方 _tree_dfs_* 函数，全部树结构共享），实现类
#      不写任何遍历方法（各契约 §5：遍历观测不走公开 API）；
#   2. 观测入口：树形态在实现实例的私有载体里（binarytree/heap 的 _items /
#      bst 的 _root/_Node），Python 无访问限制——会话工厂闭包直接取**只读
#      快照**后交 _tree_dfs_* 递归，不改任何内部状态（FORMAT.md §3：断言 op
#      只读观测）。
# ============================================================================


def _tree_dfs_array(items: list[int], i: int, order: str) -> list[int]:
    """完全二叉树数组载体的深度优先遍历（binarytree / heap 共用；对齐 R 版
    tree_dfs_array）。

    items 为层序（数组顺序）快照，i 为 0-based 位序（孩子 2i+1/2i+2——教材
    1-based 的 0-based 换算，各契约 §1）。order = "preorder"（根左右）/
    "inorder"（左根右）/ "postorder"（左右根）。
    """
    n = len(items)
    if i >= n:
        return []  # 越界即空子树（完全树无洞，位序即存在性）
    left = _tree_dfs_array(items, 2 * i + 1, order)
    right = _tree_dfs_array(items, 2 * i + 2, order)
    root = [items[i]]
    if order == "preorder":
        return root + left + right
    if order == "inorder":
        return left + root + right
    return left + right + root  # postorder


def make_binarytree_session() -> AdtSession:
    """binarytree 会话工厂（契约 binarytree.md §4 六方法 / §5 规范顺序 = 层序，
    即数组顺序本身）。insert = 层序补位、erase = 层序首命中 + 末结点填补，
    全部由实现内部载体语义承载；快照 = _items 正序（只读）。

    遍历观测走 traverse 入口（_tree_dfs_array 递归推演四种快照，FORMAT.md §3
    ——层序由 assert_items 承载，先/中/后序由保留断言词承载）。
    """
    t: BinaryTree = BinaryTree()

    def items() -> list[Json]:
        return [Json.integer(x) for x in t._items]  # 只读快照（层序）

    def traverse(order: str) -> list[Json]:
        return [Json.integer(x) for x in _tree_dfs_array(t._items, 0, order)]

    def call(method: str, args: list[Json]) -> Json:
        if method == "insert":
            require_args(method, args, 1)
            t.insert(args[0].int_v)
            return Json.null_value()
        if method == "erase":
            require_args(method, args, 1)
            t.erase(args[0].int_v)
            return Json.null_value()
        if method == "contains":
            require_args(method, args, 1)
            return Json.boolean(t.contains(args[0].int_v))
        if method == "size":
            require_args(method, args, 0)
            return Json.integer(t.size())
        if method == "empty":
            require_args(method, args, 0)
            return Json.boolean(t.empty())
        if method == "clear":
            require_args(method, args, 0)
            t.clear()
            return Json.null_value()
        raise MatrixRunnerError(
            f"binarytree: method '{method}' is not in the matrix word list"
        )

    return AdtSession(
        spec_id=BinaryTree.SPEC_ID,
        size=t.size,
        items=items,
        call=call,
        traverse=traverse,
    )


def _tree_dfs_node(node: _BSTNode | None, order: str, out: list[int]) -> None:
    """二叉链表结点载体的深度优先遍历（bst 用；对齐 R 版 tree_dfs_node）。

    node 为实现内部结点（key/left/right，None = 空子树），order 语义同
    _tree_dfs_array。结果累积到 out（避免递归拼接的额外分配）。
    """
    if node is None:
        return
    if order == "preorder":
        out.append(node.key)
    _tree_dfs_node(node.left, order, out)
    if order == "inorder":
        out.append(node.key)
    _tree_dfs_node(node.right, order, out)
    if order == "postorder":
        out.append(node.key)


def make_bst_session() -> AdtSession:
    """bst 会话工厂（契约 bst.md §4 九方法 / §5 规范顺序 = 中序，即有序键序列
    ——assert_items 与 assert_inorder 在本结构下语义一致）。

    快照/遍历 = _root 结点递归（_tree_dfs_node，对实现私有载体的只读观测）。
    """
    t: BST = BST()

    def dfs(order: str) -> list[Json]:
        out: list[int] = []
        _tree_dfs_node(t._root, order, out)
        return [Json.integer(x) for x in out]

    def call(method: str, args: list[Json]) -> Json:
        if method == "insert":
            require_args(method, args, 1)
            t.insert(args[0].int_v)
            return Json.null_value()
        if method == "erase":
            require_args(method, args, 1)
            t.erase(args[0].int_v)
            return Json.null_value()
        if method == "find":
            require_args(method, args, 1)
            return Json.integer(t.find(args[0].int_v))  # 找到返回键本身（§4 #3）
        if method == "contains":
            require_args(method, args, 1)
            return Json.boolean(t.contains(args[0].int_v))
        if method == "min":
            require_args(method, args, 0)
            return Json.integer(t.min())
        if method == "max":
            require_args(method, args, 0)
            return Json.integer(t.max())
        if method == "size":
            require_args(method, args, 0)
            return Json.integer(t.size())
        if method == "empty":
            require_args(method, args, 0)
            return Json.boolean(t.empty())
        if method == "clear":
            require_args(method, args, 0)
            t.clear()
            return Json.null_value()
        raise MatrixRunnerError(f"bst: method '{method}' is not in the matrix word list")

    return AdtSession(
        spec_id=BST.SPEC_ID,
        size=t.size,
        items=lambda: dfs("inorder"),
        call=call,
        traverse=lambda order: dfs(order),
    )


def make_heap_session() -> AdtSession:
    """heap 会话工厂（契约 heap.md §4 七方法 / §5 规范顺序 = 层序 = 数组顺序，
    快照即内部数组本身）。min = 堆顶只读观测（erase(堆顶值) 即删堆顶场景）。

    遍历观测走 traverse 入口（_tree_dfs_array——堆是完整完全二叉树，三种
    深度优先遍历良定义，契约 §5）。
    """
    h: Heap = Heap()

    def items() -> list[Json]:
        return [Json.integer(x) for x in h._items]  # 只读快照（层序）

    def traverse(order: str) -> list[Json]:
        return [Json.integer(x) for x in _tree_dfs_array(h._items, 0, order)]

    def call(method: str, args: list[Json]) -> Json:
        if method == "insert":
            require_args(method, args, 1)
            h.insert(args[0].int_v)
            return Json.null_value()
        if method == "erase":
            require_args(method, args, 1)
            h.erase(args[0].int_v)
            return Json.null_value()
        if method == "contains":
            require_args(method, args, 1)
            return Json.boolean(h.contains(args[0].int_v))
        if method == "min":
            require_args(method, args, 0)
            return Json.integer(h.min())
        if method == "size":
            require_args(method, args, 0)
            return Json.integer(h.size())
        if method == "empty":
            require_args(method, args, 0)
            return Json.boolean(h.empty())
        if method == "clear":
            require_args(method, args, 0)
            h.clear()
            return Json.null_value()
        raise MatrixRunnerError(f"heap: method '{method}' is not in the matrix word list")

    return AdtSession(
        spec_id=Heap.SPEC_ID,
        size=h.size,
        items=items,
        call=call,
        traverse=traverse,
    )


# ============================================================================
# M3 次批三结构会话工厂（avl / rbtree / huffman，行为对齐 R 版同名工厂）
#
# avl/rbtree 与 bst 同构（九方法、二叉链表 _Node 载体、规范顺序 = 中序）——
# 会话工厂结构复用 bst 的 _tree_dfs_node 遍历推演（_Node.key/left/right 同构）。
# huffman 为五方法最小集 + 层序规范顺序（与 binarytree/heap 同口径的数组载体
# DFS 不适用——huffman 用二叉链表 _Node 载体，层序走 BFS 队列推演）。
# ============================================================================


def _tree_dfs_avl(node: _AvlNode | None, order: str, out: list[int]) -> None:
    """AVL 二叉链表结点载体的深度优先遍历（与 _tree_dfs_node 同构——_Node
    的 key/left/right 字段同构，独立函数仅为类型注解精确）。
    """
    if node is None:
        return
    if order == "preorder":
        out.append(node.key)
    _tree_dfs_avl(node.left, order, out)
    if order == "inorder":
        out.append(node.key)
    _tree_dfs_avl(node.right, order, out)
    if order == "postorder":
        out.append(node.key)


def make_avl_session() -> AdtSession:
    """avl 会话工厂（契约 avl.md §4 九方法 / §5 规范顺序 = 中序，与 bst 同构）。

    快照/遍历 = _root 结点递归（_tree_dfs_avl，对实现私有载体的只读观测）。
    """
    t: Avl = Avl()

    def dfs(order: str) -> list[Json]:
        out: list[int] = []
        _tree_dfs_avl(t._root, order, out)
        return [Json.integer(x) for x in out]

    def call(method: str, args: list[Json]) -> Json:
        if method == "insert":
            require_args(method, args, 1)
            t.insert(args[0].int_v)
            return Json.null_value()
        if method == "erase":
            require_args(method, args, 1)
            t.erase(args[0].int_v)
            return Json.null_value()
        if method == "find":
            require_args(method, args, 1)
            return Json.integer(t.find(args[0].int_v))
        if method == "contains":
            require_args(method, args, 1)
            return Json.boolean(t.contains(args[0].int_v))
        if method == "min":
            require_args(method, args, 0)
            return Json.integer(t.min())
        if method == "max":
            require_args(method, args, 0)
            return Json.integer(t.max())
        if method == "size":
            require_args(method, args, 0)
            return Json.integer(t.size())
        if method == "empty":
            require_args(method, args, 0)
            return Json.boolean(t.empty())
        if method == "clear":
            require_args(method, args, 0)
            t.clear()
            return Json.null_value()
        raise MatrixRunnerError(f"avl: method '{method}' is not in the matrix word list")

    return AdtSession(
        spec_id=Avl.SPEC_ID,
        size=t.size,
        items=lambda: dfs("inorder"),
        call=call,
        traverse=lambda order: dfs(order),
    )


def _tree_dfs_rbtree(node: _RbNode | None, order: str, out: list[int]) -> None:
    """红黑树二叉链表结点载体的深度优先遍历（与 _tree_dfs_node 同构——_Node
    的 key/left/right 字段同构，颜色域不参与遍历值；独立函数仅为类型注解精确）。
    """
    if node is None:
        return
    if order == "preorder":
        out.append(node.key)
    _tree_dfs_rbtree(node.left, order, out)
    if order == "inorder":
        out.append(node.key)
    _tree_dfs_rbtree(node.right, order, out)
    if order == "postorder":
        out.append(node.key)


def make_rbtree_session() -> AdtSession:
    """rbtree 会话工厂（契约 rbtree.md §4 九方法 / §5 规范顺序 = 中序，与 bst 同构）。

    快照/遍历 = _root 结点递归（_tree_dfs_rbtree，对实现私有载体的只读观测）。
    """
    t: RbTree = RbTree()

    def dfs(order: str) -> list[Json]:
        out: list[int] = []
        _tree_dfs_rbtree(t._root, order, out)
        return [Json.integer(x) for x in out]

    def call(method: str, args: list[Json]) -> Json:
        if method == "insert":
            require_args(method, args, 1)
            t.insert(args[0].int_v)
            return Json.null_value()
        if method == "erase":
            require_args(method, args, 1)
            t.erase(args[0].int_v)
            return Json.null_value()
        if method == "find":
            require_args(method, args, 1)
            return Json.integer(t.find(args[0].int_v))
        if method == "contains":
            require_args(method, args, 1)
            return Json.boolean(t.contains(args[0].int_v))
        if method == "min":
            require_args(method, args, 0)
            return Json.integer(t.min())
        if method == "max":
            require_args(method, args, 0)
            return Json.integer(t.max())
        if method == "size":
            require_args(method, args, 0)
            return Json.integer(t.size())
        if method == "empty":
            require_args(method, args, 0)
            return Json.boolean(t.empty())
        if method == "clear":
            require_args(method, args, 0)
            t.clear()
            return Json.null_value()
        raise MatrixRunnerError(f"rbtree: method '{method}' is not in the matrix word list")

    return AdtSession(
        spec_id=RbTree.SPEC_ID,
        size=t.size,
        items=lambda: dfs("inorder"),
        call=call,
        traverse=lambda order: dfs(order),
    )


def _tree_bfs_huffman(root: _HuffNode | None) -> list[int]:
    """哈夫曼树二叉链表结点载体的广度优先（层序）遍历——契约 §5 规范顺序。

    与 binarytree/heap 的 _tree_dfs_array（数组载体 DFS）不同：huffman 用二叉
    链表载体，层序走 BFS 队列推演（队列 = list + pop(0)，规模小无性能问题）。
    """
    if root is None:
        return []
    queue: list[_HuffNode] = [root]
    out: list[int] = []
    while queue:
        node = queue.pop(0)
        out.append(node.key)
        if node.left is not None:
            queue.append(node.left)
        if node.right is not None:
            queue.append(node.right)
    return out


def _tree_dfs_huffman(node: _HuffNode | None, order: str, out: list[int]) -> None:
    """哈夫曼树二叉链表结点载体的深度优先遍历（先/中/后序，与 _tree_dfs_node
    同构——_Node 的 key/left/right 字段同构；用于 assert_preorder 等保留断言词）。
    """
    if node is None:
        return
    if order == "preorder":
        out.append(node.key)
    _tree_dfs_huffman(node.left, order, out)
    if order == "inorder":
        out.append(node.key)
    _tree_dfs_huffman(node.right, order, out)
    if order == "postorder":
        out.append(node.key)


def make_huffman_session() -> AdtSession:
    """huffman 会话工厂（契约 huffman.md §4 五方法 / §5 规范顺序 = 层序）。

    快照（assert_items）= _root BFS 层序（_tree_bfs_huffman）；遍历（assert_preorder
    等）= _root DFS（_tree_dfs_huffman）。对实现私有载体的只读观测。
    """
    t: Huffman = Huffman()

    def items() -> list[Json]:
        return [Json.integer(x) for x in _tree_bfs_huffman(t._root)]

    def traverse(order: str) -> list[Json]:
        out: list[int] = []
        _tree_dfs_huffman(t._root, order, out)
        return [Json.integer(x) for x in out]

    def call(method: str, args: list[Json]) -> Json:
        if method == "insert":
            require_args(method, args, 1)
            t.insert(args[0].int_v)
            return Json.null_value()
        if method == "contains":
            require_args(method, args, 1)
            return Json.boolean(t.contains(args[0].int_v))
        if method == "size":
            require_args(method, args, 0)
            return Json.integer(t.size())
        if method == "empty":
            require_args(method, args, 0)
            return Json.boolean(t.empty())
        if method == "clear":
            require_args(method, args, 0)
            t.clear()
            return Json.null_value()
        raise MatrixRunnerError(f"huffman: method '{method}' is not in the matrix word list")

    return AdtSession(
        spec_id=Huffman.SPEC_ID,
        size=t.size,
        items=items,
        call=call,
        traverse=traverse,
    )


# ============================================================================
# M3 尾批 / M4 / M5 / M6 七结构会话工厂（unionfind / trie / hash / skiplist /
# bloomfilter / graph / sorting），行为对齐各契约 §4 方法集 + §5 规范顺序。
#
# 七结构的多样性（词表契合度从高到低）：
#   - hash / skiplist：词表契合度高（与 bst 同构的方法集）；
#   - trie / bloomfilter：词表契合度中等（insert/contains + 类型/语义特化）；
#   - unionfind / graph：词表契合度最低（核心操作裁剪，最小集 insert/contains/size/empty/clear）；
#   - sorting：算法函数库（非容器，sort 纯函数，无 assert_items/assert_size）。
#
# assert_items 快照口径因结构而异：
#   - unionfind：元素值升序 × find 根代表元（本版无 union，恒 = 元素值升序）；
#   - trie：字典序（深度优先 a-z 升序）；
#   - hash：插入序（按 insert 调用次序，erase 后保持剩余键相对序）；
#   - skiplist：升序（底层有序链表顺序）；
#   - bloomfilter：恒空数组 []（不存储元素本身）；
#   - graph：顶点编号升序；
#   - sorting：不适用（纯函数，无 assert_items）。
# ============================================================================


def make_unionfind_session() -> AdtSession:
    """unionfind 会话工厂（契约 unionfind.md §4 六方法 / §5 规范顺序 = 元素值升序
    × find 根代表元）。

    本版无 union，每元素自身即根，find 恒返回 e 本身——assert_items 快照 = 元素值
    升序列表（每元素 find 返回自身）。find 返回整数（Json.integer）。
    """
    uf: UnionFind = UnionFind()

    def items() -> list[Json]:
        # 元素值升序 × find 根代表元（本版无 union，find 恒返回自身 = 元素值升序）。
        return [Json.integer(x) for x in sorted(uf._parent.keys())]

    def call(method: str, args: list[Json]) -> Json:
        if method == "insert":
            require_args(method, args, 1)
            uf.insert(args[0].int_v)
            return Json.null_value()
        if method == "find":
            require_args(method, args, 1)
            return Json.integer(uf.find(args[0].int_v))
        if method == "contains":
            require_args(method, args, 1)
            return Json.boolean(uf.contains(args[0].int_v))
        if method == "size":
            require_args(method, args, 0)
            return Json.integer(uf.size())
        if method == "empty":
            require_args(method, args, 0)
            return Json.boolean(uf.empty())
        if method == "clear":
            require_args(method, args, 0)
            uf.clear()
            return Json.null_value()
        raise MatrixRunnerError(
            f"unionfind: method '{method}' is not in the matrix word list"
        )

    return AdtSession(spec_id=UnionFind.SPEC_ID, size=uf.size, items=items, call=call)


def make_trie_session() -> AdtSession:
    """trie 会话工厂（契约 trie.md §4 六方法 / §5 规范顺序 = 字典序）。

    元素类型为短字符串（FORMAT.md §2 白名单允许）。insert/find 带字符串参数
    （args[0].str_v）；contains 谓词路径不报参数错（对空/非 a-z 返回 false，
    与 insert/find 抛 INVALID 区分——§4 #3 补充约定）。
    assert_items 快照 = 字典序字符串序列（深度优先 a-z 升序）。
    """
    t: Trie = Trie()

    def items() -> list[Json]:
        return [Json.string(s) for s in t]  # __iter__ 即字典序（契约 §5）

    def call(method: str, args: list[Json]) -> Json:
        if method == "insert":
            require_args(method, args, 1)
            t.insert(args[0].str_v)
            return Json.null_value()
        if method == "find":
            require_args(method, args, 1)
            return Json.string(t.find(args[0].str_v))
        if method == "contains":
            require_args(method, args, 1)
            return Json.boolean(t.contains(args[0].str_v))
        if method == "size":
            require_args(method, args, 0)
            return Json.integer(t.size())
        if method == "empty":
            require_args(method, args, 0)
            return Json.boolean(t.empty())
        if method == "clear":
            require_args(method, args, 0)
            t.clear()
            return Json.null_value()
        raise MatrixRunnerError(f"trie: method '{method}' is not in the matrix word list")

    return AdtSession(spec_id=Trie.SPEC_ID, size=t.size, items=items, call=call)


def make_hash_session() -> AdtSession:
    """hash 会话工厂（契约 hash.md §4 七方法 / §5 规范顺序 = 插入序）。

    元素类型为整数（key-only）。assert_items 快照 = 插入序（按 insert 调用次序，
    erase 后保持剩余键原始插入相对序——不变量 5）。find 返回键本身（Json.integer）。
    """
    h: Hash = Hash()

    def items() -> list[Json]:
        return [Json.integer(x) for x in h]  # __iter__ 即插入序（契约 §5）

    def call(method: str, args: list[Json]) -> Json:
        if method == "insert":
            require_args(method, args, 1)
            h.insert(args[0].int_v)
            return Json.null_value()
        if method == "erase":
            require_args(method, args, 1)
            h.erase(args[0].int_v)
            return Json.null_value()
        if method == "find":
            require_args(method, args, 1)
            return Json.integer(h.find(args[0].int_v))
        if method == "contains":
            require_args(method, args, 1)
            return Json.boolean(h.contains(args[0].int_v))
        if method == "size":
            require_args(method, args, 0)
            return Json.integer(h.size())
        if method == "empty":
            require_args(method, args, 0)
            return Json.boolean(h.empty())
        if method == "clear":
            require_args(method, args, 0)
            h.clear()
            return Json.null_value()
        raise MatrixRunnerError(f"hash: method '{method}' is not in the matrix word list")

    return AdtSession(spec_id=Hash.SPEC_ID, size=h.size, items=items, call=call)


def make_skiplist_session() -> AdtSession:
    """skiplist 会话工厂（契约 skiplist.md §4 九方法 / §5 规范顺序 = 升序）。

    元素类型为整数（key-only）。assert_items 快照 = 升序（底层有序链表顺序）。
    min/max 返回最小/最大键（Json.integer）。跳表非树结构，不提供 traverse
    （assert_preorder 等树遍历断言不适用——契约 §5）。
    """
    sl: SkipList = SkipList()

    def items() -> list[Json]:
        return [Json.integer(x) for x in sl]  # __iter__ 即升序（契约 §5）

    def call(method: str, args: list[Json]) -> Json:
        if method == "insert":
            require_args(method, args, 1)
            sl.insert(args[0].int_v)
            return Json.null_value()
        if method == "erase":
            require_args(method, args, 1)
            sl.erase(args[0].int_v)
            return Json.null_value()
        if method == "find":
            require_args(method, args, 1)
            return Json.integer(sl.find(args[0].int_v))
        if method == "contains":
            require_args(method, args, 1)
            return Json.boolean(sl.contains(args[0].int_v))
        if method == "min":
            require_args(method, args, 0)
            return Json.integer(sl.min())
        if method == "max":
            require_args(method, args, 0)
            return Json.integer(sl.max())
        if method == "size":
            require_args(method, args, 0)
            return Json.integer(sl.size())
        if method == "empty":
            require_args(method, args, 0)
            return Json.boolean(sl.empty())
        if method == "clear":
            require_args(method, args, 0)
            sl.clear()
            return Json.null_value()
        raise MatrixRunnerError(
            f"skiplist: method '{method}' is not in the matrix word list"
        )

    return AdtSession(spec_id=SkipList.SPEC_ID, size=sl.size, items=items, call=call)


def make_bloomfilter_session() -> AdtSession:
    """bloomfilter 会话工厂（契约 bloomfilter.md §4 五方法 / §5 规范顺序 = 恒空）。

    元素类型为整数。assert_items 快照恒为 []（布隆过滤器不存储元素本身——§5）。
    insert 幂等置位不查重（无 KEY_EXISTS）。contains 含假阳性语义（矩阵仅对已
    insert 元素断言 true——无假阴性保证）。无 error 用例（无抛错方法）。
    """
    bf: BloomFilter = BloomFilter()

    def items() -> list[Json]:
        return []  # 恒空数组（契约 §5：布隆过滤器不存储元素本身）

    def call(method: str, args: list[Json]) -> Json:
        if method == "insert":
            require_args(method, args, 1)
            bf.insert(args[0].int_v)
            return Json.null_value()
        if method == "contains":
            require_args(method, args, 1)
            return Json.boolean(bf.contains(args[0].int_v))
        if method == "size":
            require_args(method, args, 0)
            return Json.integer(bf.size())
        if method == "empty":
            require_args(method, args, 0)
            return Json.boolean(bf.empty())
        if method == "clear":
            require_args(method, args, 0)
            bf.clear()
            return Json.null_value()
        raise MatrixRunnerError(
            f"bloomfilter: method '{method}' is not in the matrix word list"
        )

    return AdtSession(spec_id=BloomFilter.SPEC_ID, size=bf.size, items=items, call=call)


def make_graph_session() -> AdtSession:
    """graph 会话工厂（契约 graph.md §4 五方法 / §5 规范顺序 = 顶点编号升序）。

    元素类型为非负整数（顶点编号 ≥ 0）。本版无边操作（词表契合度最低——§1 裁剪），
    顶点孤立（度为 0）。assert_items 快照 = 顶点编号升序列表。
    """
    g: Graph = Graph()

    def items() -> list[Json]:
        return [Json.integer(x) for x in g]  # __iter__ 即顶点编号升序（契约 §5）

    def call(method: str, args: list[Json]) -> Json:
        if method == "insert":
            require_args(method, args, 1)
            g.insert(args[0].int_v)
            return Json.null_value()
        if method == "contains":
            require_args(method, args, 1)
            return Json.boolean(g.contains(args[0].int_v))
        if method == "size":
            require_args(method, args, 0)
            return Json.integer(g.size())
        if method == "empty":
            require_args(method, args, 0)
            return Json.boolean(g.empty())
        if method == "clear":
            require_args(method, args, 0)
            g.clear()
            return Json.null_value()
        raise MatrixRunnerError(f"graph: method '{method}' is not in the matrix word list")

    return AdtSession(spec_id=Graph.SPEC_ID, size=g.size, items=items, call=call)


def make_sorting_session() -> AdtSession:
    """sorting 会话工厂（契约 sorting.md §4 一函数 sort / §5 不适用）。

    sorting 是算法函数库（非容器）：sort 为无状态纯函数（输入数组 → 输出有序数组）。
    矩阵 op 为 ["sort", [乱序数组]]，out 为 [有序数组]（直接在 op 参数和 out 中
    记录数组，不需要 assert_items/assert_size——契约 §4 矩阵格式适配）。

    会话工厂适配：无实例化对象，call 分派到 dslib.sorting.sort 纯函数；size 恒返回 0
    （无 size 概念，矩阵不安排 assert_size）；items 恒返回 []（无 assert_items 概念，
    矩阵不安排 assert_items）。SPEC_ID 为函数库层声明（非对象常量）。
    """

    def items() -> list[Json]:
        return []  # 不适用（算法函数库，无 assert_items——契约 §5）

    def call(method: str, args: list[Json]) -> Json:
        if method == "sort":
            require_args(method, args, 1)
            # 入端：op 实参是同质整数数组（kind = "arr"）→ list[int]；
            # 出端：sort 返回升序 list[int] → Json.array([Json.integer(x), ...])。
            arr_arg = args[0]
            if arr_arg.kind != "arr":
                raise MatrixRunnerError(
                    "sorting: sort argument must be an integer array"
                )
            int_arr: list[int] = []
            for elem in arr_arg.arr_v:
                if elem.kind != "int":
                    raise MatrixRunnerError(
                        "sorting: sort argument must be a homogeneous integer array"
                    )
                int_arr.append(elem.int_v)
            result = _sort_func(int_arr)  # 纯函数，不修改输入（契约 §2 不变量 3）
            return Json.array([Json.integer(x) for x in result])
        raise MatrixRunnerError(
            f"sorting: method '{method}' is not in the matrix word list"
        )

    return AdtSession(spec_id=_SortingSpecId, size=lambda: 0, items=items, call=call)


# ADT 注册表（开发文档 §10 演进规则：新 ADT = 加一行注册，runner 主体零改动）。
# M1 六结构（WP-T1）+ M2 三结构 + M3 首批树族三结构 + M3 次批三结构 +
# M3 尾批 / M4 / M5 / M6 七结构——二十二结构全注册。
REGISTRY: Final[dict[str, SessionFactory]] = {
    "stack": make_stack_session,
    "seqlist": make_seqlist_session,
    "linklist": make_linklist_session,
    "doublylinklist": make_doublylinklist_session,
    "queue": make_queue_session,
    "deque": make_deque_session,
    "string": make_string_session,
    "sparsematrix": make_sparsematrix_session,
    "glist": make_glist_session,
    "binarytree": make_binarytree_session,
    "bst": make_bst_session,
    "heap": make_heap_session,
    "avl": make_avl_session,
    "rbtree": make_rbtree_session,
    "huffman": make_huffman_session,
    "unionfind": make_unionfind_session,
    "trie": make_trie_session,
    "hash": make_hash_session,
    "skiplist": make_skiplist_session,
    "bloomfilter": make_bloomfilter_session,
    "graph": make_graph_session,
    "sorting": make_sorting_session,
}


@dataclass
class Op:
    """每条 op 的解析视图：op 即 [方法名, 参数...]（FORMAT.md §3；无参则仅方法名）。"""

    method: str
    args: list[Json]


def split_op(op_value: Json, case_index: int, op_index: int) -> Op:
    """把 JSON 数组形态的 op 拆成 method + args；结构非法（非数组/空数组/首元素非
    字符串）抛 runner 层错误（由 case 执行器捕获记录）。
    """
    if op_value.kind != "arr" or not op_value.arr_v or op_value.arr_v[0].kind != "str":
        raise MatrixRunnerError(
            f"[case {case_index}] op {op_index}: expected [method, args...] array"
        )
    return Op(method=op_value.arr_v[0].str_v, args=op_value.arr_v[1:])


def run_op(session: AdtSession, op: Op, failures: list[str], context: str) -> Json:
    """执行一条 op（保留断言 op 或普通方法），返回被观测的 result。

    断言 op 的 result 恒 null（FORMAT.md §3）；断言失败经 failures 记录后**继续**
    （对齐 C++ 的 ADD_FAILURE 非致命语义——矩阵与实现的漂移应一次报全）。
    普通 op 走 session.call；实现抛的 ADT 异常原样向上传播，由 case 执行器断言。
    context 为失败消息的定位前缀（"[case i] op j (method): "，由调用方拼好）。
    """
    if op.method == "assert_size":
        if len(op.args) != 1 or op.args[0].kind != "int":
            raise MatrixRunnerError("assert_size expects exactly one integer argument")
        actual = session.size()
        if actual != op.args[0].int_v:
            failures.append(f"{context}assert_size: expected {op.args[0].int_v}, actual {actual}")
        return Json.null_value()
    if op.method == "assert_items":
        if len(op.args) != 1 or op.args[0].kind != "arr":
            raise MatrixRunnerError("assert_items expects exactly one array argument")
        actual = Json.array(session.items())
        if not json_equal(actual, op.args[0]):
            failures.append(
                f"{context}assert_items: expected {json_to_text(op.args[0])}, "
                f"actual {json_to_text(actual)}"
            )
        return Json.null_value()
    # 树遍历保留断言词（FORMAT.md §3，M3 树族起用；实现公开面不出现遍历方法名
    # ——00-naming §1.6；session.traverse(order) 为各树会话的遍历观测入口，
    # 未提供 traverse 的结构（线性结构）用此断言词即矩阵缺陷——对齐 R 版分支）。
    if op.method in ("assert_preorder", "assert_inorder", "assert_postorder"):
        if len(op.args) != 1 or op.args[0].kind != "arr":
            raise MatrixRunnerError(f"{op.method} expects exactly one array argument")
        if session.traverse is None:
            raise MatrixRunnerError(
                f"{op.method}: adt target session has no traversal observation"
            )
        order = op.method[len("assert_"):]  # "preorder"/"inorder"/"postorder"
        actual = Json.array(session.traverse(order))
        if not json_equal(actual, op.args[0]):
            failures.append(
                f"{context}{op.method}: expected {json_to_text(op.args[0])}, "
                f"actual {json_to_text(actual)}"
            )
        return Json.null_value()
    return session.call(op.method, op.args)  # 普通方法


def run_error_case(
    ops: Json, session: AdtSession, code: str, case_index: int, failures: list[str]
) -> None:
    """error case 执行：断言「某 op 抛出异常且消息含 "dslib.<CODE>"」，且不做任何
    out 比对（FORMAT.md §4——以此区分「真的抛了错」与「返回值碰巧等于预期」；
    result 有意丢弃）。

    二分捕获（对齐 C++ 的 RunnerError / std::exception）：先判 MatrixRunnerError
    （矩阵/词表缺陷——记录后本 case 即败，后续 op 语义已不可信）；其余异常才做
    "dslib.<CODE>" 消息断言。捕到异常即 case 语义结束（后续 op 的前置状态已不
    成立，break）。全程无异常 = case 失败（方向性：error case 必须真的抛错）。
    """
    thrown = False
    for j, op_value in enumerate(ops.arr_v):
        op = split_op(op_value, case_index, j)
        context = f"[case {case_index}] op {j} ({op.method}): "
        try:
            run_op(session, op, failures, context)  # result 有意不比对（FORMAT.md §4）
        except MatrixRunnerError as e:
            failures.append(str(e))
            return  # 矩阵/词表缺陷：case 即败（对齐 C++ RunnerError 分支）
        except Exception as ex:
            message = str(ex)
            if f"dslib.{code}" not in message:
                failures.append(
                    f"{context}expected exception carrying \"dslib.{code}\", got: {message}"
                )
            thrown = True
            break  # 异常抛出即 case 语义结束
    if not thrown:
        failures.append(
            f"[case {case_index}]: expected error \"dslib.{code}\" but no exception was thrown"
        )


def run_normal_case(
    ops: Json, out: Json, session: AdtSession, case_index: int, failures: list[str]
) -> None:
    """普通 case 执行：逐 op 取被观测返回值，与 out 数组逐位精确比对（FORMAT.md §1：
    out 与 ops 等长、一一对应；比较走 json_equal——kind 门 + 精确载荷）。

    失败收集语义（对齐 C++ 的 ADD_FAILURE + 继续）：值不匹配/断言失败只记录、不中断
    （状态仍有效，继续收集后续 op 的失败信息）；未预期的异常（case 无 "error" 字段）
    状态不明——记录后中止本 case（对齐 C++ 的 return 分支）。
    """
    for j, op_value in enumerate(ops.arr_v):
        op = split_op(op_value, case_index, j)
        context = f"[case {case_index}] op {j} ({op.method}): "
        try:
            result = run_op(session, op, failures, context)
        except MatrixRunnerError as e:
            failures.append(str(e))
            return  # 矩阵/词表缺陷：后续 op 语义已不可信
        except Exception as ex:
            failures.append(f'{context}unexpected exception (case has no "error" field): {ex}')
            return  # 未预期的异常：状态不明，中止本 case
        expected = out.arr_v[j]
        if not json_equal(result, expected):
            failures.append(
                f"{context}expected {json_to_text(expected)}, got {json_to_text(result)}"
            )
        # 值不匹配不中断：状态仍有效，继续收集后续 op 的失败信息


def run_case(case_obj: Json, factory: SessionFactory, case_index: int, failures: list[str]) -> None:
    """单个 case 分派：有 "error" 字段走错误断言路径，否则走 out 比对路径。

    结构性缺陷（缺 ops/out、error 非字符串、out 与 ops 不等长）抛 runner 层错误
    （由 run_matrix 逐 case 捕获记录后继续下一个 case——对齐 C++ 的 ADD_FAILURE +
    return）。每 case 新实例（case 之间状态独立）。
    """
    ops = json_find(case_obj, "ops")
    if ops is None or ops.kind != "arr":
        raise MatrixRunnerError(f'[case {case_index}]: missing "ops" array')
    error_code = json_find(case_obj, "error")
    if error_code is not None:
        if error_code.kind != "str":
            raise MatrixRunnerError(f'[case {case_index}]: "error" must be a string')
        run_error_case(ops, factory(), error_code.str_v, case_index, failures)
        return
    out = json_find(case_obj, "out")
    if out is None or out.kind != "arr":
        raise MatrixRunnerError(f'[case {case_index}]: missing "out" array')
    if len(out.arr_v) != len(ops.arr_v):
        raise MatrixRunnerError(
            f'[case {case_index}]: "out" length {len(out.arr_v)} != "ops" length '
            f"{len(ops.arr_v)} (FORMAT.md section 1)"
        )
    run_normal_case(ops, out, factory(), case_index, failures)


def read_matrix_text(adt: str) -> str:
    """定位并读取 spec/tests/<adt>.json。

    为什么锚定本源文件位置（Path(__file__)）而非当前工作目录：pytest 的
    rootdir/cwd 在不同调用方式下行为有差异（直接运行 / rootdir 自动探测 / 自其他
    目录运行），而 runner 模块在仓库树中的位置固定（python/src/dslib/ → 上溯
    3 级即仓库根 spec/tests）。「锚定 + 向上试探 0..6 级」既对齐 C++/R 版的
    分级试探方案（覆盖任意深度的子目录起点），又对 cwd 差异免疫——最稳方案。
    """
    here = Path(__file__).resolve().parent  # python/src/dslib
    bases = [here, *here.parents][:7]  # 向上试探 0..6 级（对齐 C++ kMaxUpLevels / R 0:6）
    for base in bases:
        path = base / "spec" / "tests" / f"{adt}.json"
        if path.is_file():
            # 矩阵文件全部为 ASCII（FORMAT.md 值编码表），utf-8 对 ASCII 字节透明。
            return path.read_text(encoding="utf-8")
    raise MatrixRunnerError(
        f"cannot find spec/tests/{adt}.json (searched upward from {here}, up to 6 levels)"
    )


def load_matrix(adt: str) -> Json:
    """读文件 + 解析 + 文件头校验（adt 字段与文件名一致，FORMAT.md §6）。

    解析错误（含浮点词法拒绝）抛 MatrixRunnerError，由 run_matrix 失败通道统一
    汇报。返回矩阵根对象（含 adt / spec_version / cases）。
    """
    root = JsonParser(read_matrix_text(adt)).parse()
    if root.kind != "obj":
        raise MatrixRunnerError("matrix root must be an object")
    adt_field = json_find(root, "adt")
    if adt_field is None or adt_field.kind != "str":
        raise MatrixRunnerError('matrix must have a string "adt" field (FORMAT.md section 3)')
    if adt_field.str_v != adt:
        raise MatrixRunnerError(
            f"matrix adt '{adt_field.str_v}' does not match file name '{adt}.json' "
            "(FORMAT.md section 6)"
        )
    return root


def check_spec_version(root: Json, session: AdtSession, adt: str) -> None:
    """启动对账（FORMAT.md §5、开发文档 §3.4）：矩阵 spec_version 必须等于实现
    SPEC_ID（"dslib.<adt>@<version>"）中 @ 后的版本号。

    不一致直接抛 MatrixRunnerError（对账失败即 CI 失败，FORMAT.md §5——调用方
    不再执行 case）。版本号提取：分割 "@" 取后缀，int 解析（非数字 → malformed）。
    """
    sv = json_find(root, "spec_version")
    if sv is None or sv.kind != "int":
        raise MatrixRunnerError(
            'matrix must have an integer "spec_version" field (FORMAT.md section 3)'
        )
    spec_id = session.spec_id
    if "@" not in spec_id:
        raise MatrixRunnerError(
            f"[adt {adt}] malformed SPEC_ID '{spec_id}' (expected dslib.<adt>@<version>)"
        )
    try:
        impl_version = int(spec_id.split("@", 1)[1])
    except ValueError:
        raise MatrixRunnerError(f"[adt {adt}] malformed SPEC_ID version '{spec_id}'") from None
    if impl_version != sv.int_v:
        raise MatrixRunnerError(
            f"[adt {adt}] matrix spec_version={sv.int_v} does not match implementation "
            f"SPEC_ID '{spec_id}' (dev doc section 3.4: bump requires cross-language sync)"
        )


def run_matrix(adt: str) -> bool:
    """跑一个矩阵文件（Python 矩阵 runner 入口，行为对齐 C++/R 版矩阵 runner）：
    对账 + 逐 case 执行。

    读 ``spec/tests/<adt>.json``，对该 ADT 的 Python 实现执行全部 case：启动对账
    （spec_version 与实现 SPEC_ID）+ 逐 op 分派（方法名与参数个数校验）+ out 逐位
    精确比对（类型敏感：kind 门切断 True == 1 的坑）+ error case 断言（捕获异常且
    消息含 ``dslib.<CODE>``，不比对返回值）+ 保留断言 op（assert_size /
    assert_items）。

    Args:
        adt: 矩阵名（= 文件名 ``spec/tests/<adt>.json`` 的主名，如 ``"stack"``；
            必须已在注册表内）。

    Returns:
        全部 case 通过返回 True；任一失败返回 False（失败明细逐行打印到 stderr：
        ``[matrix <adt>] [case i] op j (method): ...`` 格式，一条一行）。

    失败语义：case 级失败不影响其他 case（值不匹配/断言失败只记录、不中断本
        case——对齐 C++ 的 ADD_FAILURE 非致命语义）；矩阵级缺陷（文件不可读 /
        JSON 非法 / spec_version 对不上 / 词表外方法 / 参数个数不符）同样走失败
        通道返回 False。
    """
    failures: list[str] = []
    try:
        factory = REGISTRY.get(adt)
        if factory is None:
            raise MatrixRunnerError(f"no registered Python implementation for adt '{adt}'")
        root = load_matrix(adt)
        # 对账失败即 CI 失败（FORMAT.md §5）：不再执行 case（异常走下方失败通道）。
        check_spec_version(root, factory(), adt)
        cases = json_find(root, "cases")
        if cases is None or cases.kind != "arr":
            raise MatrixRunnerError('matrix must have a "cases" array')
        for i, case_json in enumerate(cases.arr_v):
            if case_json.kind != "obj":
                failures.append(f"case {i} must be an object")
                continue
            try:
                run_case(case_json, factory, i, failures)
            except MatrixRunnerError as e:
                # case 级缺陷（缺 ops/out、词表外方法等）记录后继续下一个 case
                # （对齐 C++ 的 ADD_FAILURE + return）。
                failures.append(str(e))
    except MatrixRunnerError as e:
        failures.append(str(e))
    if failures:
        for line in failures:
            print(f"[matrix {adt}] {line}", file=sys.stderr)
        return False
    return True
