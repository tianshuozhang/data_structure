"""dslib.linklist — 单链表（singly linked list），dslib 五语言实现之 Python 版。

教材对应（契约 spec/containers/linklist.md §1）：
  - 严蔚敏《数据结构（C 语言版）》§2.3 线性表的链式表示和实现（单链表：
    GetElem / ListInsert / ListDelete / 头插法与尾插法建表）。
  - 王道《数据结构考研复习指导》第 2 章线性表，2.3 线性表的链式表示
    （单链表基本操作、带头结点单链表）。

0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
  教材伪码为 1-based 下标，本库一律 0-based：合法读/写/删下标为
  [0, size-1]，插入合法下标为 [0, size]（i==size 即尾插）。

复杂度表（契约 §4；与 seqlist 的唯一契约级差异：定位靠遍历，改链 O(1)）：
  | 方法       | best | avg  | worst | space | 备注                                    |
  |------------|------|------|-------|-------|-----------------------------------------|
  | get_at     | O(1) | O(n) | O(n)  | O(1)  | 定位须沿链遍历 i 步                     |
  | set_at     | O(1) | O(n) | O(n)  | O(1)  | 定位遍历后原位改写                      |
  | insert_at  | O(1) | O(n) | O(n)  | O(1)  | i==0 头插 best O(1)；定位 O(n)+改链 O(1) |
  | remove_at  | O(1) | O(n) | O(n)  | O(1)  | i==0 best O(1)；定位 O(n)+改链 O(1)     |
  | append     | O(1) | O(1) | O(1)  | O(1)  | 本实现维护尾指针缓存（实现细节不外泄）  |
  | size       | O(1) | O(1) | O(1)  | O(1)  | 维护 _size 字段（契约 §4 #6 要求 O(1)） |
  | empty      | O(1) | O(1) | O(1)  | O(1)  |                                         |
  | clear      | O(n) | O(n) | O(n)  | O(1)  | 逐结点解除链接                          |
  | contains   | O(1) | O(n) | O(n)  | O(1)  | 沿链顺序比较                            |

存储载体（契约 §1：载体为实现细节，本实现为带头结点单链表）：
  带头结点（dummy head）是教材标准形制，属内部表示，任何公开方法不外泄
  结点/指针/头结点；对外可观测的只有下标定位的元素序列。维护尾指针缓存
  使 append 严格 O(1)（契约 §4 #5 允许）。

引用语义（契约 §3 Python 条目）：
  Python 对象默认引用语义：赋值（b = a）为别名，不复制；深拷贝须显式
  copy.deepcopy(a)。

契约：spec/containers/linklist.md @ spec_version 1（SPEC_ID 见类内常量）。
"""

from collections.abc import Iterator
from typing import ClassVar, Generic, TypeVar

T = TypeVar("T")


class _Node(Generic[T]):
    """内部结点（data + next）：单链表存储载体，非公开 API（契约 §1）。"""

    __slots__ = ("data", "next")

    def __init__(self, data: T, next: "_Node[T] | None" = None) -> None:
        self.data = data
        self.next = next


class LinkList(Generic[T]):
    """带头结点单链表。规范顺序为下标正序（沿 next 链）；错误码见 spec/errors.json。"""

    SPEC_ID: ClassVar[str] = "dslib.linklist@1"

    def __init__(self) -> None:
        """构造空表（契约 §3：不接受参数；链表无容量概念）。"""
        self._head: _Node[T] = _Node(data=None)  # type: ignore[arg-type]
        self._tail: _Node[T] = self._head  # 尾指针缓存：append O(1)（实现细节）
        self._size = 0

    # ---- 内部辅助（不外泄结点） ----

    def _node_before(self, i: int) -> _Node[T]:
        """返回下标 i 结点的前驱结点（内部约定：0 <= i < _size）。"""
        p = self._head
        for _ in range(i):
            p = p.next  # type: ignore[assignment]  # 约定保证 p 非尾后 None
        return p

    # ---- 规范方法（契约 §4） ----

    def get_at(self, i: int) -> T:
        """只读返回下标 i 的元素。定位遍历 O(n)。

        i < 0 抛 ValueError（dslib.INVALID）；i > size-1 抛 IndexError
        （dslib.BOUNDS）。fail before mutate：只读方法本无变更。
        """
        if i < 0:
            raise ValueError("dslib.INVALID: get_at with negative index")
        if i >= self._size:
            raise IndexError("dslib.BOUNDS: get_at out of range")
        node = self._node_before(i).next
        assert node is not None  # 约定 0 <= i < _size 保证结点存在
        return node.data

    def set_at(self, i: int, e: T) -> None:
        """下标 i 的元素被 e 替换，size 不变。定位 O(n) + 改链 O(1)。

        越界抛 IndexError（dslib.BOUNDS）、负数抛 ValueError
        （dslib.INVALID）；先检查后改写（fail before mutate）。
        """
        if i < 0:
            raise ValueError("dslib.INVALID: set_at with negative index")
        if i >= self._size:
            raise IndexError("dslib.BOUNDS: set_at out of range")
        node = self._node_before(i).next
        assert node is not None  # 约定 0 <= i < _size 保证结点存在
        node.data = e

    def insert_at(self, i: int, e: T) -> None:
        """e 插入为下标 i 的元素，原 i 及其后元素右移，size 增 1。

        定位 O(n) + 改链 O(1)；i==0 头插 best O(1)。i < 0 抛 ValueError
        （dslib.INVALID）；i > size 抛 IndexError（dslib.BOUNDS）；
        先检查后变更（fail before mutate）。
        """
        if i < 0:
            raise ValueError("dslib.INVALID: insert_at with negative index")
        if i > self._size:
            raise IndexError("dslib.BOUNDS: insert_at out of range")
        prev = self._node_before(i)
        node = _Node(data=e, next=prev.next)
        prev.next = node
        if prev is self._tail:  # 尾插（i == size）：推进尾指针缓存
            self._tail = node
        self._size += 1

    def remove_at(self, i: int) -> T:
        """移除下标 i 的元素并返回被移除元素，size 减 1。

        定位 O(n) + 改链 O(1)；i==0 best O(1)。i < 0 抛 ValueError
        （dslib.INVALID），其余越界（含空表任何 i，空表非独立错误码场景）
        抛 IndexError（dslib.BOUNDS）；先检查后变更（fail before mutate）。
        """
        if i < 0:
            raise ValueError("dslib.INVALID: remove_at with negative index")
        if i >= self._size:
            raise IndexError("dslib.BOUNDS: remove_at out of range")
        prev = self._node_before(i)
        node = prev.next
        assert node is not None  # 约定 0 <= i < _size 保证结点存在
        prev.next = node.next
        if node is self._tail:  # 删的是尾结点：回退尾指针缓存
            self._tail = prev
        self._size -= 1
        return node.data

    def append(self, e: T) -> None:
        """e 成为新的尾部元素，size 增 1。本实现维护尾指针缓存，严格 O(1)。

        尾指针缓存是实现细节不外泄（契约 §1/§4 #5）。无错误路径。
        """
        node = _Node(data=e)
        self._tail.next = node
        self._tail = node
        self._size += 1

    def size(self) -> int:
        """元素个数。O(1)：维护 _size 字段（契约 §4 #6 要求）。"""
        return self._size

    def empty(self) -> bool:
        """空返回真，否则假。O(1)。契约 §2 不变量 3。"""
        return self._size == 0

    def clear(self) -> None:
        """清空全部元素，size == 0。O(n)：逐结点解除链接（契约 §4 #8）。"""
        self._head.next = None
        self._tail = self._head
        self._size = 0

    def contains(self, e: T) -> bool:
        """沿链顺序比较：存在等值元素返回真，否则假。O(n)（契约 §4 #9）。"""
        p = self._head.next
        while p is not None:
            if p.data == e:
                return True
            p = p.next
        return False

    # ---- 惯用别名（契约 §3.1 别名规则：不进入矩阵等价测试的核心断言） ----

    def __iter__(self) -> Iterator[T]:
        """只读迭代：按规范顺序（沿 next 链，下标 0..size-1）产出元素（契约 §5）。

        逐结点收集后迭代，不暴露结点/next 指针。
        """
        items: list[T] = []
        p = self._head.next
        while p is not None:
            items.append(p.data)
            p = p.next
        return iter(items)

    def __len__(self) -> int:
        """惯用别名：len(l) == l.size()（§3.1，非矩阵规范方法）。"""
        return self._size
