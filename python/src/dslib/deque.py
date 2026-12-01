"""dslib.deque — 双端队列（double-ended queue），dslib 五语言实现之 Python 版。

教材对应（契约 spec/containers/deque.md §1）：
  - 严蔚敏《数据结构（C 语言版）》§3.4 队列（双端队列为队列的拓展形态，
    对照阅读其队列定义与受限讨论）。
  - 王道《数据结构考研复习指导》第 3 章栈和队列，3.2 队列（双端队列/受限
    双端队列考点，约 P64 起）。

0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
  教材伪码为 1-based 下标，本库一律 0-based。双端队列无下标类公开操作，
  本条体现为内部载体一律 0-based（本实现内部即首尾两端）。

复杂度表（契约 §4；两端操作均摊 O(1)）：
  | 方法       | best | avg  | worst | space | 备注                       |
  |------------|------|------|-------|-------|------------------------------|
  | push_front | O(1) | O(1) | O(1)  | O(1)  | 顺序实现按均摊（扩容摊薄）   |
  | push_back  | O(1) | O(1) | O(1)  | O(1)  | 同上                         |
  | pop_front  | O(1) | O(1) | O(1)  | O(1)  |                              |
  | pop_back   | O(1) | O(1) | O(1)  | O(1)  |                              |
  | size       | O(1) | O(1) | O(1)  | O(1)  | 维护 _size 字段              |
  | empty      | O(1) | O(1) | O(1)  | O(1)  |                              |
  | clear      | O(1) | O(n) | O(n)  | O(1)  | list.clear 逐元素释放 O(n)   |

存储载体（契约 §1：载体是实现细节，本实现选顺序存储）：
  内部用 list 作顺序载体，规范顺序 = 载体正序（头→尾）：push_front 对应
  首端插入（list.insert(0, e)，均摊语义由列表承载）、push_back 对应末端
  追加；pop_front/pop_back 对应首端/末端弹出。头端 push 的 O(1) 按均摊
  （契约 §4：顺序实现按均摊）。

两端只读观测的边界裁定（契约 §4：本版不提供 front/back 只读观测方法）：
  头端语义通过 pop_front 返回值承载，尾端语义通过 pop_back 返回值承载；
  测试矩阵中观测两端元素一律用「push 后立即 pop」观测法。

引用语义（契约 §3 Python 条目）：
  Python 对象默认引用语义：赋值（b = a）为别名，不复制；深拷贝须显式
  copy.deepcopy(a)。

契约：spec/containers/deque.md @ spec_version 1（SPEC_ID 见类内常量）。
"""

from collections.abc import Iterator
from typing import ClassVar, Generic, TypeVar

T = TypeVar("T")


class Deque(Generic[T]):
    """双端队列。规范顺序为头→尾（push_back 次序视角）；错误码见 spec/errors.json。"""

    SPEC_ID: ClassVar[str] = "dslib.deque@1"

    def __init__(self) -> None:
        """构造空队列（契约 §3：不接受参数，本版不提供容量参数）。"""
        self._items: list[T] = []

    def push_front(self, e: T) -> None:
        """头端压入：e 成为规范顺序第一个元素，size 增 1。均摊 O(1)。无错误路径。"""
        self._items.insert(0, e)

    def push_back(self, e: T) -> None:
        """尾端压入：e 成为规范顺序最后一个元素，size 增 1。均摊 O(1)。无错误路径。"""
        self._items.append(e)

    def pop_front(self) -> T:
        """移除头端元素并返回被移除元素（规范顺序第一个），size 减 1。O(1)。

        前置条件：队列非空；空队列抛 IndexError，消息含 "dslib.EMPTY"
        （errors.json 的 python 列）。先检查后变更（fail before mutate）。
        """
        if not self._items:
            raise IndexError("dslib.EMPTY: pop_front from empty deque")
        return self._items.pop(0)

    def pop_back(self) -> T:
        """移除尾端元素并返回被移除元素（规范顺序最后一个），size 减 1。O(1)。

        前置条件：队列非空；空队列抛 IndexError，消息含 "dslib.EMPTY"。
        先检查后变更（fail before mutate）。
        """
        if not self._items:
            raise IndexError("dslib.EMPTY: pop_back from empty deque")
        return self._items.pop()

    def size(self) -> int:
        """元素个数。O(1)。契约 §2 不变量 1 的直接对应物（载体长度）。"""
        return len(self._items)

    def empty(self) -> bool:
        """空返回真，否则假。O(1)。契约 §2 不变量 3。"""
        return not self._items

    def clear(self) -> None:
        """清空全部元素，size == 0。O(n)（list.clear 逐元素释放，契约 §4 #7）。"""
        self._items.clear()

    # ---- 惯用别名（契约 §3.1 别名规则：不进入矩阵等价测试的核心断言） ----

    def __iter__(self) -> Iterator[T]:
        """只读迭代：按规范顺序（头→尾）产出元素（契约 §5）。

        对内部序列做快照后迭代，不暴露可变内部状态。
        """
        return iter(list(self._items))

    def __len__(self) -> int:
        """惯用别名：len(d) == d.size()（§3.1，非矩阵规范方法）。"""
        return len(self._items)
