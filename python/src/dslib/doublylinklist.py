"""dslib.doublylinklist — 双向链表（doubly linked list, 带头结点），dslib 五语言实现之 Python 版。

教材对应（契约 spec/containers/doublylinklist.md §1）：
  - 严蔚敏《数据结构（C 语言版）》§2.3 线性表的链式表示和实现——双向链表
    小节（带头结点、prior/next 双向指针及插入/删除指针修改顺序）。
  - 王道《数据结构考研复习指导》第 2 章线性表——双链表小节：带头结点双链表
    的建立、插入（p->next->prior = s 等四步指针操作）与删除。

0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
  教材伪码为 1-based 下标，本库一律 0-based：合法读/写/删下标为
  [0, size-1]，插入合法下标为 [0, size]（i==size 即尾插）。

复杂度表（契约 §4：上界承诺与 linklist 契约一致；双向性与尾哨兵是实现自由度）：
  | 方法       | best | avg  | worst | space | 备注                                     |
  |------------|------|------|-------|-------|------------------------------------------|
  | get_at     | O(1) | O(n) | O(n)  | O(1)  | 本实现头/尾两端就近走，尾端下标实际 O(1) |
  | set_at     | O(1) | O(n) | O(n)  | O(1)  | 同上（尾端下标实际 O(1)，上界仍 O(n)）   |
  | insert_at  | O(1) | O(n) | O(n)  | O(1)  | 定位 O(n) + 改链 O(1)；i==0/i==size O(1) |
  | remove_at  | O(1) | O(n) | O(n)  | O(1)  | 同上                                    |
  | append     | O(1) | O(1) | O(1)  | O(1)  | 持尾哨兵，严格 O(1)（与单链表差异点）   |
  | size       | O(1) | O(1) | O(1)  | O(1)  | 维护 _size 字段                         |
  | empty      | O(1) | O(1) | O(1)  | O(1)  |                                         |
  | clear      | O(n) | O(n) | O(n)  | O(1)  | 逐结点解除链接                          |
  | contains   | O(1) | O(n) | O(n)  | O(1)  | 沿链顺序比较                            |

存储载体（契约 §1：载体为实现细节，本实现为带头/尾哨兵双向循环链表）：
  头/尾哨兵结点不存数据；任意结点满足 node.next.prev is node（双向对称性，
  契约 §2 不变量 2）。头/尾两端就近行走使尾端下标操作实际 O(1)（契约 §4
  补充约定允许，上界不变）。结点/指针不外泄。

引用语义（契约 §3 Python 条目）：
  Python 对象默认引用语义：赋值（b = a）为别名，不复制；深拷贝须显式
  copy.deepcopy(a)。

契约：spec/containers/doublylinklist.md @ spec_version 1（SPEC_ID 见类内常量）。
"""

from collections.abc import Iterator
from typing import Any, ClassVar, Generic, TypeVar

T = TypeVar("T")


class _Node(Generic[T]):
    """内部结点（data + prev + next）：双向链表存储载体，非公开 API（契约 §1）。"""

    __slots__ = ("data", "prev", "next")

    def __init__(self, data: T, prev: "_Node[T]", next: "_Node[T]") -> None:
        self.data = data
        self.prev = prev
        self.next = next


def _sentinel() -> "_Node[Any]":
    """构造哨兵结点（data 无效载荷）：仅在头/尾哨兵互指前作占位，随后被回填。"""
    node: _Node[Any] = _Node(data=None, prev=None, next=None)  # type: ignore[arg-type]
    return node


class DoublyLinkList(Generic[T]):
    """带头/尾哨兵双向循环链表。规范顺序为下标正序（头→尾）；错误码见 spec/errors.json。"""

    SPEC_ID: ClassVar[str] = "dslib.doublylinklist@1"

    def __init__(self) -> None:
        """构造空表（契约 §3：不接受参数）。空表即头/尾哨兵互指（对称性成立）。"""
        self._head: _Node[T] = _sentinel()
        self._tail: _Node[T] = _sentinel()
        self._head.next = self._tail
        self._head.prev = self._tail
        self._tail.prev = self._head
        self._tail.next = self._head
        self._size = 0

    # ---- 内部辅助（不外泄结点） ----

    def _node_at(self, i: int) -> _Node[T]:
        """返回下标 i 的结点（内部约定：0 <= i < _size）。头/尾两端就近走。"""
        if i < self._size // 2:  # 从头端沿 next 走 i+1 步（跳过头哨兵）
            p = self._head.next
            for _ in range(i):
                p = p.next
            return p
        from_tail_steps = self._size - i  # 从尾哨兵沿 prev 走 size-i 步
        p = self._tail
        for _ in range(from_tail_steps):
            p = p.prev
        return p

    # ---- 规范方法（契约 §4） ----

    def get_at(self, i: int) -> T:
        """只读返回下标 i 的元素。O(n) 上界（尾端下标实际 O(1)）。

        i < 0 抛 ValueError（dslib.INVALID）；i > size-1 抛 IndexError
        （dslib.BOUNDS）。fail before mutate：只读方法本无变更。
        """
        if i < 0:
            raise ValueError("dslib.INVALID: get_at with negative index")
        if i >= self._size:
            raise IndexError("dslib.BOUNDS: get_at out of range")
        return self._node_at(i).data

    def set_at(self, i: int, e: T) -> None:
        """下标 i 的元素被 e 替换，size 不变。O(n) 上界（尾端下标实际 O(1)）。

        越界抛 IndexError（dslib.BOUNDS）、负数抛 ValueError
        （dslib.INVALID）；先检查后改写（fail before mutate）。
        """
        if i < 0:
            raise ValueError("dslib.INVALID: set_at with negative index")
        if i >= self._size:
            raise IndexError("dslib.BOUNDS: set_at out of range")
        self._node_at(i).data = e

    def insert_at(self, i: int, e: T) -> None:
        """e 插入为下标 i 的元素，size 增 1。定位 O(n) + 改链 O(1)。

        i < 0 抛 ValueError（dslib.INVALID）；i > size 抛 IndexError
        （dslib.BOUNDS）；先检查后变更（fail before mutate）。
        改链为教材四步指针操作的 Python 对应（契约 §1）：
        node.prev = succ.prev; node.next = succ; succ.prev.next = node; succ.prev = node。
        """
        if i < 0:
            raise ValueError("dslib.INVALID: insert_at with negative index")
        if i > self._size:
            raise IndexError("dslib.BOUNDS: insert_at out of range")
        succ = self._tail if i == self._size else self._node_at(i)
        node = _Node(data=e, prev=succ.prev, next=succ)
        succ.prev.next = node
        succ.prev = node
        self._size += 1

    def remove_at(self, i: int) -> T:
        """移除下标 i 的元素并返回被移除元素，size 减 1。定位 O(n) + 改链 O(1)。

        i < 0 抛 ValueError（dslib.INVALID），其余越界（含空表任何 i）抛
        IndexError（dslib.BOUNDS）；先检查后变更（fail before mutate）。
        改链两步（教材删除指针操作的 Python 对应）：
        node.prev.next = node.next; node.next.prev = node.prev。
        """
        if i < 0:
            raise ValueError("dslib.INVALID: remove_at with negative index")
        if i >= self._size:
            raise IndexError("dslib.BOUNDS: remove_at out of range")
        node = self._node_at(i)
        node.prev.next = node.next
        node.next.prev = node.prev
        self._size -= 1
        return node.data

    def append(self, e: T) -> None:
        """e 成为新的尾部元素，size 增 1。持尾哨兵，严格 O(1)（契约 §4 #5）。"""
        succ = self._tail
        node = _Node(data=e, prev=succ.prev, next=succ)
        succ.prev.next = node
        succ.prev = node
        self._size += 1

    def size(self) -> int:
        """元素个数。O(1)：维护 _size 字段（不含哨兵，契约 §2 不变量 1）。"""
        return self._size

    def empty(self) -> bool:
        """空返回真，否则假。O(1)。契约 §2 不变量 3。"""
        return self._size == 0

    def clear(self) -> None:
        """清空全部元素，size == 0。O(n)：逐结点解除链接（契约 §4 #8）。"""
        self._head.next = self._tail
        self._head.prev = self._tail
        self._tail.prev = self._head
        self._tail.next = self._head
        self._size = 0

    def contains(self, e: T) -> bool:
        """沿链顺序比较：存在等值元素返回真，否则假。O(n)（契约 §4 #9）。"""
        p = self._head.next
        while p is not self._tail:
            if p.data == e:
                return True
            p = p.next
        return False

    # ---- 惯用别名（契约 §3.1 别名规则：不进入矩阵等价测试的核心断言） ----

    def __iter__(self) -> Iterator[T]:
        """只读迭代：按规范顺序（头→尾，下标 0..size-1）产出元素（契约 §5）。

        沿 next 逐结点收集后迭代，不暴露结点/prev/next 指针。
        """
        items: list[T] = []
        p = self._head.next
        while p is not self._tail:
            items.append(p.data)
            p = p.next
        return iter(items)

    def __len__(self) -> int:
        """惯用别名：len(l) == l.size()（§3.1，非矩阵规范方法）。"""
        return self._size
