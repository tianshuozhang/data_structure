"""dslib.stack — 栈（stack）：LIFO 受限线性表，dslib 五语言实现之 Python 版。

教材对应（契约 spec/containers/stack.md §1）：
  - 严蔚敏《数据结构（C 语言版）》§3.1 抽象数据类型栈的定义、§3.2 栈的应用
    （数制转换 / 括号匹配）、§3.4 队列（对照阅读）。
  - 王道《数据结构考研复习指导》第 3 章栈和队列，3.1 栈（约 P57 起）：
    顺序栈与链栈基本操作。

0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
  教材伪码中栈顶指针采用 1-based 下标（top==0 表示空栈），本库内部一律
  0-based：栈顶恒为内部序列最后一个元素（下标 size-1），空栈即内部序列
  长度为 0，不使用教材的 top==0 哨兵约定。

复杂度表（契约 §4；顺序载体按均摊）：
  | 方法  | best | avg  | worst | space | 备注                       |
  |-------|------|------|-------|-------|----------------------------|
  | push  | O(1) | O(1) | O(1)  | O(1)  | 顺序实现按均摊（扩容摊薄） |
  | pop   | O(1) | O(1) | O(1)  | O(1)  |                            |
  | top   | O(1) | O(1) | O(1)  | O(1)  |                            |
  | size  | O(1) | O(1) | O(1)  | O(1)  |                            |
  | empty | O(1) | O(1) | O(1)  | O(1)  |                            |
  | clear | O(1) | O(n) | O(n)  | O(1)  | list.clear 逐元素释放 O(n)  |

存储载体（契约 §1：载体是实现细节，本实现选顺序存储）：
  内部用 list 作顺序载体，栈底在 list 头、栈顶在 list 尾；规范顺序 =
  栈底→栈顶（契约 §5），__iter__ 按该顺序只读产出元素。

引用语义（契约 §3 Python 条目）：
  Python 对象默认引用语义：赋值（b = a）为别名，不复制；深拷贝须显式
  copy.deepcopy(a)。

契约：spec/containers/stack.md @ spec_version 1（SPEC_ID 见类内常量）。
"""

from collections.abc import Iterator
from typing import ClassVar, Generic, TypeVar

T = TypeVar("T")


class Stack(Generic[T]):
    """栈（LIFO）。规范顺序为栈底→栈顶；错误码见 spec/errors.json。"""

    SPEC_ID: ClassVar[str] = "dslib.stack@1"

    def __init__(self) -> None:
        """构造空栈（契约 §3：不接受参数，本版不提供容量参数）。"""
        self._items: list[T] = []

    def push(self, e: T) -> None:
        """压栈：e 成为新栈顶，size 增 1。均摊 O(1)。无错误路径（契约 §4 #1）。"""
        self._items.append(e)

    def pop(self) -> T:
        """出栈：移除栈顶元素并返回被移除元素，size 减 1。O(1)。

        前置条件：栈非空；空栈抛 IndexError，消息含 "dslib.EMPTY"
        （errors.json 的 python 列）。先检查后变更（fail before mutate）。
        """
        if not self._items:
            raise IndexError("dslib.EMPTY: pop from empty stack")
        return self._items.pop()

    def top(self) -> T:
        """只读返回栈顶元素，不改状态。O(1)。空栈抛 IndexError（dslib.EMPTY）。"""
        if not self._items:
            raise IndexError("dslib.EMPTY: top from empty stack")
        return self._items[-1]

    def size(self) -> int:
        """元素个数。O(1)。契约 §2 不变量 1 的直接对应物（载体长度）。"""
        return len(self._items)

    def empty(self) -> bool:
        """空返回真，否则假。O(1)。契约 §2 不变量 3。"""
        return not self._items

    def clear(self) -> None:
        """清空全部元素，size == 0。O(n)（list.clear 逐元素释放，契约 §4 #6）。"""
        self._items.clear()

    # ---- 惯用别名（契约 §3.1 别名规则：不进入矩阵等价测试的核心断言） ----

    def __iter__(self) -> Iterator[T]:
        """只读迭代：按规范顺序（栈底→栈顶）产出元素（契约 §5）。

        对内部序列做快照后迭代，不暴露可变内部状态。
        """
        return iter(list(self._items))

    def __len__(self) -> int:
        """惯用别名：len(s) == s.size()（§3.1，非矩阵规范方法）。"""
        return len(self._items)
