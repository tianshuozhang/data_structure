"""dslib.queue — 队列（queue）：FIFO 受限线性表，dslib 五语言实现之 Python 版。

教材对应（契约 spec/containers/queue.md §1）：
  - 严蔚敏《数据结构（C 语言版）》§3.4 队列（抽象数据类型队列的定义、
    链队列与循环队列）。
  - 王道《数据结构考研复习指导》第 3 章栈和队列，3.2 队列（约 P64 起）：
    队列的基本操作、循环队列与链式存储。

0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
  教材伪码（循环队列）为 1-based 下标（front==rear 表示空、牺牲一格判满
  等哨兵技巧），本库内部一律 0-based，且这些内部技巧不进入行为契约（契约
  §1）；对外可观测的只有「队头→队尾」的元素序列。

复杂度表（契约 §4；链式载体严格 O(1)）：
  | 方法     | best | avg  | worst | space | 备注                       |
  |----------|------|------|-------|-------|----------------------------|
  | enqueue  | O(1) | O(1) | O(1)  | O(1)  | 链式尾入严格 O(1)          |
  | dequeue  | O(1) | O(1) | O(1)  | O(1)  | 链式头出严格 O(1)          |
  | front    | O(1) | O(1) | O(1)  | O(1)  |                            |
  | size     | O(1) | O(1) | O(1)  | O(1)  | 维护 _size 字段            |
  | empty    | O(1) | O(1) | O(1)  | O(1)  |                            |
  | clear    | O(1) | O(n) | O(n)  | O(1)  | 逐结点解除链接 O(n)        |

存储载体（契约 §1：载体为实现细节，本实现选链式——带尾指针的单链）：
  教材「链队列」形制：头出尾入各 O(1)；不使用循环队列的顺序载体与判满/
  判空哨兵技巧（契约 §1：不进入行为契约）。

引用语义（契约 §3 Python 条目）：
  Python 对象默认引用语义：赋值（b = a）为别名，不复制；深拷贝须显式
  copy.deepcopy(a)。

契约：spec/containers/queue.md @ spec_version 1（SPEC_ID 见类内常量）。
"""

from collections.abc import Iterator
from typing import ClassVar, Generic, TypeVar

T = TypeVar("T")


class _Node(Generic[T]):
    """内部结点（data + next）：链队列存储载体，非公开 API（契约 §1）。"""

    __slots__ = ("data", "next")

    def __init__(self, data: T, next: "_Node[T] | None" = None) -> None:
        self.data = data
        self.next = next


class Queue(Generic[T]):
    """队列（FIFO）。规范顺序为队头→队尾（入队次序）；错误码见 spec/errors.json。"""

    SPEC_ID: ClassVar[str] = "dslib.queue@1"

    def __init__(self) -> None:
        """构造空队列（契约 §3：不接受参数，不提供定容循环队列容量参数）。"""
        self._head: _Node[T] | None = None  # 队头（首结点）
        self._tail: _Node[T] | None = None  # 队尾（尾结点缓存，enqueue O(1)）
        self._size = 0

    def enqueue(self, e: T) -> None:
        """入队：e 成为新队尾，size 增 1。链式尾入严格 O(1)。无错误路径（契约 §4 #1）。"""
        node = _Node(data=e)
        if self._tail is None:  # 空队列：头尾同时指向新结点
            self._head = node
        else:
            self._tail.next = node
        self._tail = node
        self._size += 1

    def dequeue(self) -> T:
        """出队：移除队头元素并返回被移除元素，size 减 1。链式头出严格 O(1)。

        前置条件：队列非空；空队列抛 IndexError，消息含 "dslib.EMPTY"
        （errors.json 的 python 列）。先检查后变更（fail before mutate）。
        """
        if self._head is None:
            raise IndexError("dslib.EMPTY: dequeue from empty queue")
        node = self._head
        self._head = node.next
        if self._head is None:  # 队列已取空：尾指针一并复位，避免悬挂
            self._tail = None
        self._size -= 1
        return node.data

    def front(self) -> T:
        """只读返回队头元素，不改状态。O(1)。

        前置条件：队列非空；空队列抛 IndexError，消息含 "dslib.EMPTY"。
        """
        if self._head is None:
            raise IndexError("dslib.EMPTY: front from empty queue")
        return self._head.data

    def size(self) -> int:
        """元素个数。O(1)：维护 _size 字段（契约 §2 不变量 1 的直接对应物）。"""
        return self._size

    def empty(self) -> bool:
        """空返回真，否则假。O(1)。契约 §2 不变量 3。"""
        return self._size == 0

    def clear(self) -> None:
        """清空全部元素，size == 0。O(n)：逐结点解除链接（契约 §4 #6）。"""
        self._head = None
        self._tail = None
        self._size = 0

    # ---- 惯用别名（契约 §3.1 别名规则：不进入矩阵等价测试的核心断言） ----

    def __iter__(self) -> Iterator[T]:
        """只读迭代：按规范顺序（队头→队尾）产出元素（契约 §5）。

        逐结点收集后迭代，不暴露结点/next 指针。
        """
        items: list[T] = []
        p = self._head
        while p is not None:
            items.append(p.data)
            p = p.next
        return iter(items)

    def __len__(self) -> int:
        """惯用别名：len(q) == q.size()（§3.1，非矩阵规范方法）。"""
        return self._size
