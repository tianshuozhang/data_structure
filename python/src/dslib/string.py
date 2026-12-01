"""dslib.string — 串（元素类型限定为字符的线性表），dslib 三语言实现之 Python 版。

类名与模块名注记（契约 string.md §1/§3 五语言分立口径 + 任务单 DOD #2）：
  - 类名 Str 而非 String：五语言跨语言统一口径——PHP 端 String 为保留字
    （五语言统一 PHP 类名 DsLib\Str），C++/R 版已采用同名 Str；Python 端无
    保留字冲突，仍随 C++/R 取 Str，避免跨语言类名分叉。
  - 模块名 string（= 矩阵 adt 名 "string"，与本库其余模块「模块名 = adt 名」
    的约定一致）；str 是 Python 内建名，模块不用 str.py（任务单注明项）。

教材对应（契约 §1）：
  - 严蔚敏《数据结构（C 语言版）》§4.1 串类型的定义、§4.2 串的表示和实现
    （定长顺序/堆分配/块链——本实现即顺序存储形态）、§4.3 串的模式匹配算法
    （BF/KMP 不属本容器契约，算法归 M6 算法函数库）。
  - 王道《数据结构考研复习指导》（2026 版）第 4 章串：4.1 串的定义和实现
    （4.1.1 定义、4.1.2 存储结构、4.1.3 基本操作）。

0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
  教材伪码为 1-based 下标，本库一律 0-based：合法读/写/删下标为
  [0, size-1]，插入合法下标为 [0, size]（i==0 头插、i==size 尾插）。

裁剪决策（契约 §1「词表缺口与裁剪决策」）：
  方法集裁剪到 00-naming 词表内九方法（get_at/set_at/insert_at/remove_at/
  append/size/empty/clear/contains，即字符线性表全套）；子串 substr、拼接
  concat、串比较 compare、按串定位 index / KMP 均无词表对应，一律不自创，
  待词表扩展提案（契约 §6）。本版不设最大串长上限（区别于教材定长
  MAXSTRLEN 截断语义，契约 §2 #5）。

复杂度表（契约 §4；「移动字符次数」即教材按位插入/删除的代价分析对象）：
  | 方法       | best | avg  | worst  | space | 备注                                    |
  |------------|------|------|--------|-------|-----------------------------------------|
  | get_at     | O(1) | O(1) | O(1)   | O(1)  | 下标随机访问（顺序存储独有优势）        |
  | set_at     | O(1) | O(1) | O(1)   | O(1)  |                                         |
  | insert_at  | O(1) | O(n) | O(n)   | O(1)  | 移动 size-i 个字符；i==size 0 次移动    |
  | remove_at  | O(1) | O(n) | O(n)   | O(1)  | 移动 size-1-i 个字符                    |
  | append     | O(1) | O(1) | O(n)   | O(1)  | best/avg 按均摊（list 扩容摊薄）        |
  | contains   | O(1) | O(n) | O(n)   | O(1)  | 顺序扫描（按值定位的谓词化版本）        |
  | size       | O(1) | O(1) | O(1)   | O(1)  |                                         |
  | empty      | O(1) | O(1) | O(1)   | O(1)  |                                         |
  | clear      | O(1) | O(n) | O(n)   | O(1)  | list.clear 逐元素释放 O(n)              |

存储载体（契约 §1：载体是实现细节，本实现选逐字符顺序表）：
  内部用 list[str] 逐位存单字符——矩阵值域内元素即长度 1 的短字符串，与本
  载体逐位一一对应（对照 C++ 版 std::string / R 版 character 向量）；
  「一元一字符」由入口校验保证（契约 §4 补充约定——动态类型上的防御性
  落地，对齐 R 版 check_char）。

引用语义（契约 §3 Python 条目）：
  Python 对象默认引用语义：赋值（b = a）为别名，不复制；深拷贝须显式
  copy.deepcopy(a)。

契约：spec/containers/string.md @ spec_version 1（SPEC_ID 见类内常量）。
"""

from collections.abc import Iterator
from typing import ClassVar


class Str:
    """串（字符线性表）。规范顺序为下标正序；错误码见 spec/errors.json。"""

    SPEC_ID: ClassVar[str] = "dslib.string@1"

    def __init__(self) -> None:
        """构造空串（契约 §3：不接受参数；初始内容用 append 逐字符构建）。"""
        self._items: list[str] = []

    def get_at(self, i: int) -> str:
        """只读返回下标 i 的字符，不改状态。O(1)。

        i < 0 抛 ValueError（dslib.INVALID）；i > size-1 抛 IndexError
        （dslib.BOUNDS）。只读方法本无变更（fail before mutate 自然成立）。
        """
        if i < 0:
            raise ValueError("dslib.INVALID: negative index in Str")
        if i >= len(self._items):
            raise IndexError("dslib.BOUNDS: index out of range in Str")
        return self._items[i]

    def set_at(self, i: int, e: str) -> None:
        """下标 i 的字符被 e 替换，size 不变。O(1)。

        越界抛 IndexError（dslib.BOUNDS）、负数抛 ValueError（dslib.INVALID）、
        e 非单字符抛 ValueError（dslib.INVALID）；先检查后变更。
        """
        if i < 0:
            raise ValueError("dslib.INVALID: negative index in Str")
        if i >= len(self._items):
            raise IndexError("dslib.BOUNDS: index out of range in Str")
        self._check_char(e)
        self._items[i] = e

    def insert_at(self, i: int, e: str) -> None:
        """e 成为新下标 i 的字符，原 [i, size-1] 右移一位，size 增 1。

        avg/worst O(n)（移动 size-i 个字符）；i==size 为 0 次移动（等价尾插，
        契约 §4 #3）。i < 0 或 e 非单字符抛 ValueError（dslib.INVALID）；
        i > size 抛 IndexError（dslib.BOUNDS）；先检查后变更。
        """
        if i < 0:
            raise ValueError("dslib.INVALID: negative index in Str")
        if i > len(self._items):
            raise IndexError("dslib.BOUNDS: index out of range in Str")
        self._check_char(e)
        self._items.insert(i, e)

    def remove_at(self, i: int) -> str:
        """移除下标 i 的字符并返回被移除字符，size 减 1。

        avg/worst O(n)（移动 size-1-i 个字符）；i < 0 抛 ValueError
        （dslib.INVALID），其余越界（含空串任何 i）抛 IndexError
        （dslib.BOUNDS）；先检查后变更。
        """
        if i < 0:
            raise ValueError("dslib.INVALID: negative index in Str")
        if i >= len(self._items):
            raise IndexError("dslib.BOUNDS: index out of range in Str")
        return self._items.pop(i)

    def append(self, e: str) -> None:
        """e 成为新末尾字符，size 增 1。均摊 O(1)；e 非单字符抛
        ValueError（dslib.INVALID）。与 insert_at(size, e) 语义等价（§4 补充约定）。
        """
        self._check_char(e)
        self._items.append(e)

    def contains(self, e: str) -> bool:
        """按值查找（教材按值定位的谓词化）：串中存在与 e 相等的字符返回真，
        否则假；空串恒假，不抛错（契约 §2 #3）。O(n)（顺序扫描）。

        谓词无前置条件、无错误路径：非单字符或非字符串实参恒返回假
        （contains 是谓词不是校验器——多字符 str 与单字符元素恒不等）。
        """
        return e in self._items

    def size(self) -> int:
        """字符个数（即串长，教材「串长」）。O(1)。

        契约 §2 不变量 1 的直接对应物（载体长度）。
        """
        return len(self._items)

    def empty(self) -> bool:
        """空串返回真，否则假。O(1)。契约 §2 不变量 3。"""
        return not self._items

    def clear(self) -> None:
        """清空全部字符，size == 0。O(n)（list.clear 逐元素释放，契约 §4 #9）。"""
        self._items.clear()

    @staticmethod
    def _check_char(e: object) -> None:
        """「一元一字符」入口校验（契约 §4 补充约定在动态类型上的防御性落地）。

        非字符串或长度非 1 抛 ValueError（dslib.INVALID）——fail before
        mutate：非法元素在入口即被拒，串状态不受影响（不变量 4）。
        注解取 object（防御性校验入口，实参类型不受注解约束——对齐 R 版
        check_char 在弱类型上的同等防御）。
        """
        if not isinstance(e, str) or len(e) != 1:
            raise ValueError("dslib.INVALID: element must be a single character in Str")

    # ---- 惯用别名（契约 §3.1 别名规则：不进入矩阵等价测试的核心断言） ----

    def __iter__(self) -> Iterator[str]:
        """只读迭代：按规范顺序（下标 0..size-1）产出字符（契约 §5）。"""
        return iter(list(self._items))

    def __len__(self) -> int:
        """惯用别名：len(s) == s.size()（§3.1，非矩阵规范方法）。"""
        return len(self._items)
