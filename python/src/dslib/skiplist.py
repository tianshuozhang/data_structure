"""dslib.skiplist — 跳表（Skip List：概率多层索引有序链表），dslib 五语言实现之
Python 版。

教材对应（契约 skiplist.md §1）：
  - 严蔚敏《数据结构（C 语言版）》不覆盖跳表（严著动态查找表 §9.2 以 BST/B 树
    为主）。**本结构以王道/教材外补充为核准口径**，严著不覆盖此结构。
  - 王道《数据结构考研复习指导》（2026 版）跳表属教材外补充（王道查找章第 7 章
    以散列表结尾，跳表未进入正文）。**本契约核准口径：跳表对应王道第 7 章查找的
    教材外补充（概率有序结构）。** 408 考纲对跳表无要求，本结构属 M5 教材外补充。

词表契合度注记（本结构词表契合度高）：
  insert / erase / find / contains / min / max / size / empty / clear 全部在
  00-naming.md 词表内。本结构无需任何词表外方法（与 bst/avl/rbtree 同为词表
  契合度最高的结构族——有序结构的词表天然适配）。

insert 语义：insert(e) = 在底层有序链表 L0 的正确位置插入 e（保持严格递增），
按概率（p = 1/2 抛硬币）决定提升层数构建 L1..Lmax 索引指针；e 已存在抛
KEY_EXISTS。find 语义：find(e) 返回找到的键本身（key-only 口径）。min/max 语义：
min() 返回最小键（底层链表头后继），max() 返回最大键（底层链表尾）。

概率层数的跨语言一致性：随机数序列跨语言/跨运行不同 → 多层索引结构快照跨语言
不一致。但 assert_items 快照口径为底层有序链表升序（不依赖索引层），跨语言一致。
跳表的 assert_preorder/assert_inorder/assert_postorder 树遍历断言不适用
（跳表非树结构）——矩阵只用 assert_items（升序）+ assert_size 对账。

0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
  教材伪码无显著 1-based 下标问题（链表导航），本库内部一律 0-based；跳表用
  多层链表 + 前进指针数组，不存在数组下标偏移。

状态不变量（契约 §2，本类的对应物）：
  1. 有序性不变量：底层链表 L0 的结点按键值严格递增排列。
  2. 键唯一性（由严格不等保证）：insert 对已存在键抛 KEY_EXISTS（fail before mutate）。
  3. 索引层不变量：每层索引 Lk 的结点是 L(k-1) 层结点的子集，按键值升序排列；
     索引层结构依赖随机数（概率性），但底层 L0 链表有序序列唯一确定。
  4. size() == 底层链表 L0 结点个数 == 键个数。
  5. empty() == (size() == 0)；空跳表 erase/find 抛 NOT_FOUND、min/max 抛 EMPTY；
     contains 空跳表恒 False。
  6. fail before mutate：insert（KEY_EXISTS）与 erase（NOT_FOUND）抛错路径下
     底层链表不变。

存储载体（契约 §1：存储载体为实现细节，本实现选多层链表 + 前进指针数组）：
  结点为 _Node(key, forward: list[_Node | None])；forward[k] 指向本层第 k 级的
  下一个结点。头结点 _head 的 forward 数组长度 = 最大层数。底层 forward[0]
  即完整有序链表。assert_items 快照 = 底层链表升序遍历。

复杂度表（契约 §4；n = 键个数）：
  | 方法     | best | avg      | worst | space  | 备注                                  |
  |----------|------|----------|-------|--------|---------------------------------------|
  | insert   | O(1) | O(log n) | O(n)  | O(log n) | 平均 O(log n) 概率平衡              |
  | erase    | O(1) | O(log n) | O(n)  | O(1)   | 平均 O(log n)                         |
  | find     | O(1) | O(log n) | O(n)  | O(1)   | 从最高层下降                          |
  | contains | O(1) | O(log n) | O(n)  | O(1)   | 同 find，出口换谓词                   |
  | min      | O(1) | O(1)     | O(1)  | O(1)   | 头结点 forward[0] 后继直接访问        |
  | max      | O(1) | O(log n) | O(n)  | O(1)   | 从最高层下降至尾                      |
  | size     | O(1) | O(1)     | O(1)  | O(1)   | _size 字段                            |
  | empty    | O(1) | O(1)     | O(1)  | O(1)   |                                       |
  | clear    | O(1) | O(n)     | O(n)  | O(1)   | 根重置（GC 回收 O(n)）                |

引用语义（契约 §3 Python 条目）：
  Python 对象默认引用语义：赋值（b = a）为别名，不复制；深拷贝须显式
  copy.deepcopy(a)（递归复制多层链表，拷贝层数与原一致）。

契约：spec/containers/skiplist.md @ spec_version 1（SPEC_ID 见类内常量）。
"""

import random
from collections.abc import Iterator
from typing import ClassVar

_MAX_LEVEL: int = 16  # 最大索引层数（实现内部选择，契约不指定）
_P: float = 0.5       # 提升概率（p = 1/2 抛硬币，契约 §1）


class _Node:
    """内部结点（键 + 前进指针数组）：多层链表存储载体，非公开 API（契约 §1）。

    forward[k] 指向本层第 k 级的下一个结点（None = 本层末尾）。forward[0]
    即底层链表的下一个结点。
    """

    __slots__ = ("key", "forward")

    def __init__(self, key: int, level: int) -> None:
        self.key = key
        self.forward: list[_Node | None] = [None] * (level + 1)


class SkipList:
    """跳表（概率多层索引有序链表，纯键集、严格递增、键唯一）。

    规范顺序为升序（底层有序链表顺序）；错误码见 spec/errors.json。
    assert_preorder/assert_inorder/assert_postorder 不适用（跳表非树结构）。
    """

    SPEC_ID: ClassVar[str] = "dslib.skiplist@1"

    def __init__(self) -> None:
        """构造空跳表（仅头结点 + 空底层链表），不接受参数（契约 §3）。

        头结点 _head 的 forward 数组长度 = _MAX_LEVEL（哨兵，键值无意义）。
        _level 记录当前最大有效索引层（0 = 仅底层）。
        """
        self._head: _Node = _Node(0, _MAX_LEVEL)  # 哨兵头结点（key 无意义）
        self._level: int = 0  # 当前最大有效索引层（0-based）
        self._size: int = 0

    def _random_level(self) -> int:
        """抛硬币（p = 1/2）决定提升层数。

        返回 0.._MAX_LEVEL-1：0 = 仅底层（不提升），越大 = 索引层越高。
        随机数序列跨语言/跨运行不同，但 assert_items 升序快照不依赖随机数。
        """
        lvl = 0
        while random.random() < _P and lvl < _MAX_LEVEL - 1:
            lvl += 1
        return lvl

    def _find_update(self, e: int) -> tuple[list[_Node], _Node | None]:
        """从最高层下降查找 e，返回各层前驱结点列表 + 命中结点（None = 未命中）。

        update[k] = 第 k 层中 e 的前驱结点（用于 insert/erase 时重建指针）。
        行为对齐教材跳表查找：从最高层开始，forward[k] 的键 < e 则前进，
        否则下降到 k-1 层。
        """
        update: list[_Node] = [self._head] * _MAX_LEVEL
        node: _Node = self._head
        for k in range(self._level, -1, -1):
            nxt: _Node | None = node.forward[k]
            while nxt is not None and nxt.key < e:
                node = nxt
                nxt = node.forward[k]
            update[k] = node
        candidate = node.forward[0]
        if candidate is not None and candidate.key == e:
            return update, candidate
        return update, None

    def insert(self, e: int) -> None:
        """在底层链表 L0 的正确有序位置插入 e，按概率构建多层索引指针；size 增 1。

        O(log n) 平均 / O(n) 最坏。e 已存在抛 ValueError（dslib.KEY_EXISTS，
        fail before mutate——跳表不变，契约 §2 不变量 2/6）。
        """
        update, found = self._find_update(e)
        if found is not None:
            raise ValueError(f"dslib.KEY_EXISTS: key {e} already in skiplist")
        lvl = self._random_level()
        if lvl > self._level:
            # 新结点层数超过当前最大层：头结点的前驱指针补齐到 lvl
            for k in range(self._level + 1, lvl + 1):
                update[k] = self._head
            self._level = lvl
        new_node = _Node(e, lvl)
        for k in range(lvl + 1):
            new_node.forward[k] = update[k].forward[k]
            update[k].forward[k] = new_node
        self._size += 1

    def erase(self, e: int) -> None:
        """在底层链表 L0 及所有索引层中删除键为 e 的结点；size 减 1。

        O(log n) 平均 / O(n) 最坏。空跳表或键不存在抛 KeyError（dslib.NOT_FOUND，
        fail before mutate——跳表不变，契约 §2 不变量 6）。
        """
        update, found = self._find_update(e)
        if found is None:
            raise KeyError(f"dslib.NOT_FOUND: key {e} not in skiplist")
        # 逐层摘除：update[k].forward[k] 从 found 改为 found.forward[k]
        for k in range(len(found.forward)):
            if update[k].forward[k] is not found:
                break  # 该层不经过 found（found 层数有限）
            update[k].forward[k] = found.forward[k]
        # 回收空顶层（降低 _level 至最高有效层）
        while self._level > 0 and self._head.forward[self._level] is None:
            self._level -= 1
        self._size -= 1

    def find(self, e: int) -> int:
        """只读返回被找到的键本身（key-only 口径，返回值恒等于 e）。

        O(log n) 平均 / O(n) 最坏。从最高层下降查找 e，命中则返回 e；
        空跳表或键不存在抛 KeyError（dslib.NOT_FOUND）。不改状态。
        """
        _, found = self._find_update(e)
        if found is None:
            raise KeyError(f"dslib.NOT_FOUND: key {e} not in skiplist")
        return e

    def contains(self, e: int) -> bool:
        """存在键 e 返回真，否则假；空跳表恒假。O(log n) 平均 / O(n) 最坏。"""
        _, found = self._find_update(e)
        return found is not None

    def min(self) -> int:
        """只读返回最小键（底层链表头结点的后继，即最左结点）。O(1)。

        空跳表抛 IndexError（dslib.EMPTY——契约 §4 #5）。
        """
        first = self._head.forward[0]
        if first is None:
            raise IndexError("dslib.EMPTY: min from empty skiplist")
        return first.key

    def max(self) -> int:
        """只读返回最大键（底层链表尾结点，即最右结点）。

        O(log n) 平均 / O(n) 最坏（从最高层下降至尾）。空跳表抛 IndexError
        （dslib.EMPTY——契约 §4 #6）。
        """
        if self._size == 0:
            raise IndexError("dslib.EMPTY: max from empty skiplist")
        node: _Node = self._head
        for k in range(self._level, -1, -1):
            nxt: _Node | None = node.forward[k]
            while nxt is not None:
                node = nxt
                nxt = node.forward[k]
        return node.key

    def size(self) -> int:
        """键个数。O(1)。契约 §2 不变量 4。"""
        return self._size

    def empty(self) -> bool:
        """空返回真，否则假。O(1)。契约 §2 不变量 5。"""
        return self._size == 0

    def clear(self) -> None:
        """全部结点移除（回到仅头结点的空跳表状态），size == 0。

        O(n)（头结点重置，GC 回收子树 O(n)——契约 §4 #9）。
        """
        self._head = _Node(0, _MAX_LEVEL)
        self._level = 0
        self._size = 0

    # ---- 惯用别名（契约 §3.1 别名规则：不进入矩阵等价测试的核心断言） ----

    def __iter__(self) -> Iterator[int]:
        """只读迭代：按升序（底层有序链表顺序）产出键（契约 §5 规范顺序）。

        底层链表 forward[0] 遍历即升序序列（不依赖概率索引层，跨语言一致）。
        """
        result: list[int] = []
        node = self._head.forward[0]
        while node is not None:
            result.append(node.key)
            node = node.forward[0]
        return iter(result)

    def __len__(self) -> int:
        """惯用别名：len(sl) == sl.size()（§3.1，非矩阵规范方法）。"""
        return self._size
