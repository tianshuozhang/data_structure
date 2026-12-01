"""dslib.unionfind — 并查集（Union-Find / DSU / 等价类关系管理），dslib 五语言
实现之 Python 版。

教材对应（契约 unionfind.md §1）：
  - 严蔚敏《数据结构（C 语言版）》§6.2 树和森林——等价类问题（MFSet 集合表示：
    树形表示、find/union 操作、路径压缩与按秩合并的优化讨论）。
    **本契约核准口径：并查集对应严蔚敏 §6.2。**
  - 王道《数据结构考研复习指导》（2026 版）第 5 章树与二叉树：5.5 树与森林——
    5.5.2 并查集（并查集定义、find、union，路径压缩与 Union-by-rank 优化）。
    **本契约核准口径：并查集对应王道 5.5.2。**

词表契合度注记（本结构是 M3 尾批词表契合度最低的结构）：
  并查集的核心操作 union(a, b) 不在 00-naming.md 词表内，本版诚实裁剪不提供。
  本版最小集：insert / find / contains / size / empty / clear。insert(e) 语义
  为「初始化单元素等价类」（parent[e] = e），与 bst 的有序插入语义不同（§1）。
  本版无 union 故 find(e) 恒返回 e 自身（e 即根），但 find 语义定义为根代表元
  返回，以备 union 提案后一致。

0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
  教材伪码为 1-based 下标，本库内部一律 0-based；并查集用父指针映射（dict），
  不存在数组下标，「0-based」在本类对应「整数元素值直接作键（无下标偏移）」。

状态不变量（契约 §2，本类的对应物）：
  1. 森林不变量：每个已 insert 的元素 e 存在于 parent 映射中；从 e 沿 parent
     链向上追溯有限步必到达根 r 满足 parent[r] == r（无环、无悬挂）。
  2. 元素唯一性：parent 映射键集无重复；insert 对已存在元素抛 KEY_EXISTS。
  3. 根自身父指针不变量：根 r 满足 parent[r] == r；非根元素 x 满足 parent[x] != x。
  4. size() == parent 映射中元素个数 == 已初始化元素个数。
  5. empty() == (size() == 0)；空并查集上 find 抛 NOT_FOUND、contains 返回 False。
  6. fail before mutate：insert（KEY_EXISTS）抛错路径下 size 与 parent 映射不变。

存储载体（契约 §1：存储载体为实现细节，本实现选父指针映射）：
  dict[int, int]：parent[e] 为元素 e 的父指针；根满足 parent[r] == r。
  assert_items 快照 = 元素值升序 × 每元素 find 根代表元（本版恒 = 自身）。

复杂度表（契约 §4；n = 元素个数）：
  | 方法     | best | avg      | worst    | space | 备注                                  |
  |----------|------|----------|----------|-------|---------------------------------------|
  | insert   | O(1) | O(1)     | O(1)     | O(1)  | 哈希映射插入                          |
  | find     | O(1) | O(α(n))  | O(α(n))  | O(1)  | 路径压缩（本版无 union 退化至 O(1)）  |
  | contains | O(1) | O(1)     | O(1)     | O(1)  | 哈希映射成员判定                      |
  | size     | O(1) | O(1)     | O(1)     | O(1)  | _size 字段                            |
  | empty    | O(1) | O(1)     | O(1)     | O(1)  |                                       |
  | clear    | O(1) | O(n)     | O(n)     | O(1)  | dict.clear 逐项释放 O(n)              |

引用语义（契约 §3 Python 条目）：
  Python 对象默认引用语义：赋值（b = a）为别名，不复制；深拷贝须显式
  copy.deepcopy(a)。

契约：spec/containers/unionfind.md @ spec_version 1（SPEC_ID 见类内常量）。
"""

from collections.abc import Iterator
from typing import ClassVar


class UnionFind:
    """并查集（等价类关系管理，本版最小集——无 union）。

    规范顺序为元素值升序 × find 根代表元；错误码见 spec/errors.json。
    本版无 union：insert(e) 初始化单元素集合（e 自身为根），find(e) 恒返回 e。
    """

    SPEC_ID: ClassVar[str] = "dslib.unionfind@1"

    def __init__(self) -> None:
        """构造空并查集（空 parent 映射），不接受参数（契约 §3）。

        元素用 insert 逐个初始化单元素集合构建。
        """
        self._parent: dict[int, int] = {}
        self._size: int = 0

    def insert(self, e: int) -> None:
        """初始化单元素等价类：parent[e] = e（根自指），size 增 1。

        O(1)。e 已存在抛 ValueError，消息含 "dslib.KEY_EXISTS"（fail before mutate，
        映射不变——契约 §2 不变量 2/6）。本版无 union，insert 后 e 自成一类。
        """
        if e in self._parent:
            raise ValueError(f"dslib.KEY_EXISTS: element {e} already initialized")
        self._parent[e] = e  # 根自指（不变量 3）
        self._size += 1

    def find(self, e: int) -> int:
        """只读返回 e 所属集合的根代表元（沿 parent 链至 parent[r] == r）。

        O(α(n))（路径压缩 + 按秩合并下近似常数；本版无 union 退化至 O(1)——
        单元素集合根即自身）。可启用路径压缩但不改变根返回语义。e 不存在抛
        KeyError，消息含 "dslib.NOT_FOUND"（只读观测，无状态变更）。
        """
        if e not in self._parent:
            raise KeyError(f"dslib.NOT_FOUND: element {e} not initialized")
        # 路径压缩：沿 parent 链向上至根，路径上结点直接挂到根（优化，不改语义）。
        root = e
        while self._parent[root] != root:
            root = self._parent[root]
        # 路径压缩（本版单元素集合下无优化效果，根即自身；优化口径完备性保留）。
        cur = e
        while self._parent[cur] != root:
            nxt = self._parent[cur]
            self._parent[cur] = root
            cur = nxt
        return root

    def contains(self, e: int) -> bool:
        """e 已初始化（在 parent 映射中）返回真，否则假；空并查集恒假。O(1)。"""
        return e in self._parent

    def size(self) -> int:
        """已初始化元素个数。O(1)。契约 §2 不变量 4。"""
        return self._size

    def empty(self) -> bool:
        """空返回真，否则假。O(1)。契约 §2 不变量 5。"""
        return self._size == 0

    def clear(self) -> None:
        """清空全部元素，size == 0，parent 映射清空。O(n)（dict.clear 逐项释放）。"""
        self._parent.clear()
        self._size = 0

    # ---- 惯用别名（契约 §3.1 别名规则：不进入矩阵等价测试的核心断言） ----

    def __iter__(self) -> Iterator[int]:
        """只读迭代：按元素值升序产出元素（契约 §5 规范顺序）。

        本版无 union，每元素自身即根，find 返回自身——迭代产出元素值升序。
        """
        return iter(sorted(self._parent.keys()))

    def __len__(self) -> int:
        """惯用别名：len(uf) == uf.size()（§3.1，非矩阵规范方法）。"""
        return self._size
