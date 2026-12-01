"""dslib.graph — 图（Graph：顶点集管理），dslib 五语言实现之 Python 版。

教材对应（契约 graph.md §1）：
  - 严蔚敏《数据结构（C 语言版）》第 7 章 图：§7.1 定义和术语、§7.2 存储结构
    （邻接矩阵/邻接表/十字链表/邻接多重表）、§7.3 遍历（DFS/BFS）、§7.4 最小
    生成树、§7.5 有向无环图及拓扑排序、§7.6 最短路径。
    **本契约核准口径：图对应严蔚敏第 7 章。**
  - 王道《数据结构考研复习指导》（2026 版）第 6 章 图：6.1 基本概念、6.2 存储、
    6.3 遍历、6.4 应用。**本契约核准口径：图对应王道第 6 章。**

词表契合度注记（本结构是全库词表契合度最低的结构）：
  图的核心操作——add_vertex / add_edge / remove_edge / neighbors / degree /
  has_edge——全部不在 00-naming.md 词表内，一律禁止自创方法名承载。本版诚实
  裁剪：不提供任何边操作，容器只承载「顶点集管理」最小子集。
  BFS/DFS/最短路/MST/拓扑排序 = 算法函数库（归 M6 同类，非容器契约）。

insert 语义：insert(e) = 添加顶点 e（初始无邻接边，本版无边操作，顶点孤立）；
e 已存在抛 KEY_EXISTS。本版无边操作，顶点孤立（度为 0）。

assert_items 快照口径：顶点编号升序序列。本版无边操作，快照恒为顶点编号升序。

0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
  教材伪码为 1-based 顶点编号（1..n），本库内部一律 0-based；但顶点编号为
  元素值本身（非负整数 ≥ 0，契约 §1 值域），无下标偏移——顶点编号即元素值。

状态不变量（契约 §2，本类的对应物）：
  1. 顶点唯一性：顶点集中不存在重复顶点编号；insert 对已存在顶点抛 KEY_EXISTS。
  2. 顶点编号非负：每个顶点编号 ≥ 0（非负整数，§1 值域）。
  3. size() == 顶点集中实际顶点个数。
  4. empty() == (size() == 0)；空图 contains 对任意 e 恒 False（不抛错）。
  5. fail before mutate：insert（KEY_EXISTS）抛错路径下 size 与顶点集不变。
  本版无其他抛错方法（无 find/erase/min/max）。

存储载体（契约 §1：存储载体为实现细节，本版不指定邻接矩阵 vs 邻接表——
本版无边操作，邻接结构为预留空位）：
  本实现选顶点集（set[int]）——本版无边操作，无需邻接结构（顶点孤立）。
  assert_items 快照 = sorted(顶点集)（升序，确定性口径）。

复杂度表（契约 §4；n = 顶点个数）：
  | 方法     | best | avg  | worst | space | 备注                            |
  |----------|------|------|-------|-------|---------------------------------|
  | insert   | O(1) | O(1) | O(1)  | O(1)  | 集合插入                        |
  | contains | O(1) | O(1) | O(1)  | O(1)  | 集合成员判定                    |
  | size     | O(1) | O(1) | O(1)  | O(1)  | _size 字段                      |
  | empty    | O(1) | O(1) | O(1)  | O(1)  |                                 |
  | clear    | O(1) | O(n) | O(n)  | O(1)  | set.clear 逐项释放 O(n)         |

引用语义（契约 §3 Python 条目）：
  Python 对象默认引用语义：赋值（b = a）为别名，不复制；深拷贝须显式
  copy.deepcopy(a)。

契约：spec/containers/graph.md @ spec_version 1（SPEC_ID 见类内常量）。
"""

from collections.abc import Iterator
from typing import ClassVar


class Graph:
    """图（顶点集管理，本版最小集——无边操作）。

    规范顺序为顶点编号升序；错误码见 spec/errors.json。
    本版退化为「顶点集管理器」——图的教材核心（边集、邻接、遍历、算法）全部
    不在本版契约范围内（§1 诚实注记）。顶点编号为非负整数（≥ 0）。
    """

    SPEC_ID: ClassVar[str] = "dslib.graph@1"

    def __init__(self) -> None:
        """构造空图（空顶点集），不接受参数（契约 §3）。

        顶点用 insert 逐个添加构建。本版不提供「按顶点数/边表构造」重载。
        """
        self._vertices: set[int] = set()
        self._size: int = 0

    def insert(self, e: int) -> None:
        """添加顶点 e（初始无邻接边——本版无边操作，顶点孤立）；size 增 1。

        O(1)。e 已存在抛 ValueError（dslib.KEY_EXISTS，fail before mutate——
        顶点集不变，契约 §2 不变量 1/5）。
        """
        if e in self._vertices:
            raise ValueError(f"dslib.KEY_EXISTS: vertex {e} already in graph")
        self._vertices.add(e)
        self._size += 1

    def contains(self, e: int) -> bool:
        """顶点 e 存在返回真，否则假；空图恒假。O(1)。契约 §2 不变量 4。"""
        return e in self._vertices

    def size(self) -> int:
        """顶点个数。O(1)。契约 §2 不变量 3。"""
        return self._size

    def empty(self) -> bool:
        """空返回真，否则假。O(1)。契约 §2 不变量 4。"""
        return self._size == 0

    def clear(self) -> None:
        """顶点集清空，size == 0。O(n)（set.clear 逐项释放——契约 §4 #5）。"""
        self._vertices.clear()
        self._size = 0

    # ---- 惯用别名（契约 §3.1 别名规则：不进入矩阵等价测试的核心断言） ----

    def __iter__(self) -> Iterator[int]:
        """只读迭代：按顶点编号升序产出顶点（契约 §5 规范顺序）。

        对顶点集做 sorted 快照后迭代，不暴露可变内部状态。
        """
        return iter(sorted(self._vertices))

    def __len__(self) -> int:
        """惯用别名：len(g) == g.size()（§3.1，非矩阵规范方法）。"""
        return self._size
