"""dslib.seqlist — 顺序表（sequentially stored list），dslib 五语言实现之 Python 版。

教材对应（契约 spec/containers/seqlist.md §1）：
  - 严蔚敏《数据结构（C 语言版）》§2.2 线性表的顺序表示和实现（顺序表定义、
    InsertList/DeleteList 伪码、移动元素代价分析）。
  - 王道《数据结构考研复习指导》第 2 章线性表，2.2 顺序表（约 P38 起）：
    按位插入/删除、按值查找（LocateElem）。

0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
  教材伪码为 1-based 下标（第 i 个元素的下标 i），本库一律 0-based：合法读/
  写/删下标为 [0, size-1]，插入合法下标为 [0, size]（i==size 即尾插）。

复杂度表（契约 §4；动态数组倍增扩容下 append 均摊 O(1)）：
  | 方法       | best | avg  | worst  | space | 备注                                    |
  |------------|------|------|--------|-------|-----------------------------------------|
  | get_at     | O(1) | O(1) | O(1)   | O(1)  | 下标随机访问（顺序表独有优势）          |
  | set_at     | O(1) | O(1) | O(1)   | O(1)  |                                         |
  | insert_at  | O(1) | O(n) | O(n)   | O(1)  | avg/worst 移动 size-i 个元素            |
  | remove_at  | O(1) | O(n) | O(n)   | O(1)  | 移动 size-1-i 个元素                    |
  | append     | O(1) | O(1) | O(n)   | O(1)  | best/avg 为均摊；单次扩容最坏 O(n)      |
  | contains   | O(1) | O(n) | O(n)   | O(1)  | 顺序扫描（LocateElem 的谓词化版本）     |
  | size       | O(1) | O(1) | O(1)   | O(1)  |                                         |
  | empty      | O(1) | O(1) | O(1)   | O(1)  |                                         |
  | clear      | O(1) | O(n) | O(n)   | O(1)  | list.clear 逐元素释放 O(n)              |

存储载体（契约 §1：载体为实现细节，本实现选动态数组）：
  内部用 list 作顺序载体（Python list 即动态数组）；扩容策略是 CPython
  list 的实现细节，本模块只依赖「append 均摊 O(1)」的承诺（契约 §4 #5）。

引用语义（契约 §3 Python 条目）：
  Python 对象默认引用语义：赋值（b = a）为别名，不复制；深拷贝须显式
  copy.deepcopy(a)。

契约：spec/containers/seqlist.md @ spec_version 1（SPEC_ID 见类内常量）。
"""

from collections.abc import Iterator
from typing import ClassVar, Generic, TypeVar

T = TypeVar("T")


class SeqList(Generic[T]):
    """顺序表。规范顺序为下标正序 0..size-1；错误码见 spec/errors.json。"""

    SPEC_ID: ClassVar[str] = "dslib.seqlist@1"

    def __init__(self) -> None:
        """构造空表（契约 §3：不接受参数，本版不提供容量参数）。"""
        self._items: list[T] = []

    def get_at(self, i: int) -> T:
        """只读返回下标 i 的元素。O(1)。

        i < 0 抛 ValueError（dslib.INVALID）；i > size-1 抛 IndexError
        （dslib.BOUNDS）。fail before mutate：只读方法本无变更。
        """
        if i < 0:
            raise ValueError("dslib.INVALID: get_at with negative index")
        if i >= len(self._items):
            raise IndexError("dslib.BOUNDS: get_at out of range")
        return self._items[i]

    def set_at(self, i: int, e: T) -> None:
        """下标 i 的元素被 e 替换，size 不变。O(1)。

        越界抛 IndexError（dslib.BOUNDS）、负数抛 ValueError（dslib.INVALID）；
        先检查后变更（fail before mutate）。
        """
        if i < 0:
            raise ValueError("dslib.INVALID: set_at with negative index")
        if i >= len(self._items):
            raise IndexError("dslib.BOUNDS: set_at out of range")
        self._items[i] = e

    def insert_at(self, i: int, e: T) -> None:
        """e 成为新下标 i 的元素，原 [i, size-1] 右移一位，size 增 1。

        avg/worst O(n)（移动 size-i 个元素）；i==size 为 0 次移动（等价尾插）。
        i < 0 抛 ValueError（dslib.INVALID）；i > size 抛 IndexError
        （dslib.BOUNDS）；先检查后变更（fail before mutate）。
        """
        if i < 0:
            raise ValueError("dslib.INVALID: insert_at with negative index")
        if i > len(self._items):
            raise IndexError("dslib.BOUNDS: insert_at out of range")
        self._items.insert(i, e)

    def remove_at(self, i: int) -> T:
        """移除下标 i 的元素并返回被移除元素，size 减 1。

        avg/worst O(n)（移动 size-1-i 个元素）；i < 0 抛 ValueError
        （dslib.INVALID），其余越界（含空表任何 i）抛 IndexError（dslib.BOUNDS）；
        先检查后变更（fail before mutate）。
        """
        if i < 0:
            raise ValueError("dslib.INVALID: remove_at with negative index")
        if i >= len(self._items):
            raise IndexError("dslib.BOUNDS: remove_at out of range")
        return self._items.pop(i)

    def append(self, e: T) -> None:
        """e 成为新末尾元素，size 增 1。均摊 O(1)；无错误路径（契约 §4 #5）。"""
        self._items.append(e)

    def contains(self, e: T) -> bool:
        """按值查找（LocateElem 谓词化）：存在等值元素返回真，空表恒假。O(n)。"""
        return e in self._items

    def size(self) -> int:
        """元素个数。O(1)。契约 §2 不变量 1 的直接对应物（载体长度）。"""
        return len(self._items)

    def empty(self) -> bool:
        """空返回真，否则假。O(1)。契约 §2 不变量 3。"""
        return not self._items

    def clear(self) -> None:
        """清空全部元素，size == 0。O(n)（list.clear 逐元素释放，契约 §4 #9）。"""
        self._items.clear()

    # ---- 惯用别名（契约 §3.1 别名规则：不进入矩阵等价测试的核心断言） ----

    def __iter__(self) -> Iterator[T]:
        """只读迭代：按规范顺序（下标 0..size-1）产出元素（契约 §5）。"""
        return iter(list(self._items))

    def __len__(self) -> int:
        """惯用别名：len(s) == s.size()（§3.1，非矩阵规范方法）。"""
        return len(self._items)
