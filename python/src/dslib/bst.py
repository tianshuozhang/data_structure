"""dslib.bst — 二叉排序树（二叉查找树，纯键集），dslib 三语言实现之 Python 版。

教材对应（契约 bst.md §1）：
  - 严蔚敏《数据结构（C 语言版）》§9.2 动态查找表——§9.2.1 二叉排序树
    （定义、插入、删除、查找）。
  - 王道《数据结构考研复习指导》（2026 版）第 5 章 5.4.1 二叉排序树
    （含删除三情形）。

0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
  教材伪码为 1-based 下标，本库内部一律 0-based；BST 本实现用二叉链表
  （结点引用导航），不存在数组下标，「0-based」在本类对应「引用式导航
  （无下标语义）」。

状态不变量（契约 §2，本类的对应物）：
  1. BST 性质（判定性，递归）：任意结点的左子树键全 < 根键 < 右子树键
     （严格不等，递归闭合）——中序遍历严格递增（assert_inorder 可验证的
     等价形态）；
  2. 键唯一性：insert 对已存在键抛 KEY_EXISTS（fail before mutate），
     树中不存在重复键；
  3. size() == 结点计数（O(1) 观测的 _size 字段）；
  4. empty() == (size() == 0)；空树 erase/find 抛 NOT_FOUND、min/max 抛
     EMPTY；contains 空树恒 False 不抛错；
  5. 抛错路径不改任何状态（fail before mutate）。

载体（契约 §1：存储载体为实现细节，本实现选二叉链表——BST 的教材本体
表示）：结点为 _Node(key, left, right)，left/right 为 _Node 或 None
（空孩子）；规范顺序（assert_items/assert_inorder 口径）为中序，
由矩阵 runner 对 _root 递归推演（不进公开 API，00-naming §1.6）。

裁剪决策（契约 §1「词表缺口与裁剪决策」）：
  - 中序遍历（BST 有序性的直接呈现）不在词表：由矩阵保留断言词
    assert_inorder 承载；先序/后序快照断言（assert_preorder/assert_postorder）
    同样可用，用于对账删除后的树形结构；
  - floor/ceil/range_query 在词表但本版不实现（返回值/哨兵口径随 M3 后续
    批次统一裁定，首版三语言一致禁提供——契约 §1/§6）；
  - 本版纯键集（key-only 不携带卫星数据）：find(e) 只读返回键本身（返回值
    的信息量在「找到 vs 抛错」二值性，契约 §4 #3 决策）。

复杂度表（契约 §4；树高支配：平衡 ~log n、退化单枝 n）：
  | 方法     | best | avg      | worst | space | 备注                        |
  |----------|------|----------|-------|-------|-----------------------------|
  | insert   | O(1) | O(log n) | O(n)  | O(1)  | 沿性质下降到空位（新叶插入）|
  | erase    | O(1) | O(log n) | O(n)  | O(1)  | 定位 + 双孩子双下降          |
  | find     | O(1) | O(log n) | O(n)  | O(1)  | 同一下降路径，出口换返回    |
  | contains | O(1) | O(log n) | O(n)  | O(1)  | 同 find，出口换谓词          |
  | min      | O(1) | O(log n) | O(n)  | O(1)  | 沿左链下降                  |
  | max      | O(1) | O(log n) | O(n)  | O(1)  | 沿右链下降                  |
  | size     | O(1) | O(1)     | O(1)  | O(1)  | _size 字段                  |
  | empty    | O(1) | O(1)     | O(1)  | O(1)  |                             |
  | clear    | O(1) | O(n)     | O(n)  | O(1)  | root 置空 + 计数清零        |

引用语义（契约 §3 Python 条目）：
  Python 对象默认引用语义：赋值（b = a）为别名，不复制；深拷贝须显式
  copy.deepcopy(a)（递归复制子树）。

契约：spec/containers/bst.md @ spec_version 1（SPEC_ID 见类内常量）。
"""

from collections.abc import Iterator
from typing import ClassVar


class _Node:
    """内部结点（key + left/right）：二叉链表存储载体，非公开 API（契约 §1）。"""

    __slots__ = ("key", "left", "right")

    def __init__(self, key: int) -> None:
        self.key = key
        self.left: _Node | None = None
        self.right: _Node | None = None


class BST:
    """二叉排序树（纯键集、严格不等、键唯一）。

    规范顺序为中序（严格递增键序列）；错误码见 spec/errors.json。
    """

    SPEC_ID: ClassVar[str] = "dslib.bst@1"

    def __init__(self) -> None:
        """构造空树（契约 §3：不接受参数；结点用 insert 逐个插入构建）。"""
        self._root: _Node | None = None
        self._size: int = 0

    def insert(self, e: int) -> None:
        """e 沿 BST 性质下降到空位、作为新叶插入，size 增 1。

        O(树高)：平衡 ~log n / 退化单枝 n。已存在键 e 抛 ValueError，消息含
        "dslib.KEY_EXISTS"（errors.json 的 python 列）；fail before mutate：
        沿树下降先到重键或空位才动状态——检查与变更同一遍下降，抛错时树未动。
        """
        if self._root is None:
            self._root = _Node(e)
            self._size += 1
            return
        cur = self._root
        while True:
            if e == cur.key:
                raise ValueError("dslib.KEY_EXISTS: insert: key already exists in BST")
            if e < cur.key:
                if cur.left is None:
                    cur.left = _Node(e)
                    self._size += 1
                    return
                cur = cur.left
            else:
                if cur.right is None:
                    cur.right = _Node(e)
                    self._size += 1
                    return
                cur = cur.right

    def erase(self, e: int) -> None:
        """删除键为 e 的结点，教材三情形（王道 5.4.1 / 严蔚敏 §9.2.1）：
        叶——直接摘除；单孩子——孩子顶替；双孩子——直接前驱（左子树最右结点）
        的键填入被删结点，再删该前驱结点（前驱必无右孩子，归约叶/单孩子情形）。

        O(树高)（定位 + 双孩子情形的双下降）。空树或键不存在抛 KeyError，
        消息含 "dslib.NOT_FOUND"；fail before mutate：先定位、定位失败即
        抛错，树不动（不变量 5）。
        """
        # 定位被删结点及其父（沿性质下降一遍；root 的 parent 为 None）。
        parent: _Node | None = None
        cur: _Node | None = self._root
        while cur is not None and cur.key != e:
            parent = cur
            cur = cur.left if e < cur.key else cur.right
        if cur is None:
            raise KeyError("dslib.NOT_FOUND: erase: key not found in BST")
        # 接孩子：对 root 的情形 parent 为 None（child 直接成为新根）；
        # 双孩子走前驱替代分支。
        if cur.left is None or cur.right is None:
            child = cur.left if cur.right is None else cur.right
            self._graft(parent, cur, child)
            self._size -= 1
            return
        # 双孩子：直接前驱（左子树最右结点）的键填入被删结点，再摘前驱
        # （前驱必无右孩子，唯一可能的孩子是左——单孩子摘除复用同构代码）。
        pred_parent = cur
        pred = cur.left
        assert pred is not None  # 双孩子分支：cur.left 必非 None（为 mypy 收窄）
        while pred.right is not None:
            pred_parent = pred
            pred = pred.right
        cur.key = pred.key
        self._graft(pred_parent, pred, pred.left)
        self._size -= 1

    def find(self, e: int) -> int:
        """只读返回被找到的键（key-only：返回值恒等于 e 本身——返回值的信息量
        在「找到 vs 抛错」二值性，契约 §4 #3）。O(树高)。不改状态。

        空树或键不存在抛 KeyError，消息含 "dslib.NOT_FOUND"（哨兵路径以
        异常承载，00-naming §1.2）。
        """
        cur = self._root
        while cur is not None:
            if e == cur.key:
                return cur.key
            cur = cur.left if e < cur.key else cur.right
        raise KeyError("dslib.NOT_FOUND: find: key not found in BST")

    def contains(self, e: int) -> bool:
        """存在键 e 返回真，否则假；空树恒假，不抛错。O(树高)。

        与 find 同一下降路径，出口换谓词。
        """
        cur = self._root
        while cur is not None:
            if e == cur.key:
                return True
            cur = cur.left if e < cur.key else cur.right
        return False

    def min(self) -> int:
        """只读返回最小键（最左下结点）。O(树高)（沿左链下降）。

        空树抛 IndexError，消息含 "dslib.EMPTY"（errors.json 的 python 列）。
        """
        cur = self._root
        if cur is None:
            raise IndexError("dslib.EMPTY: min from empty BST")
        while cur.left is not None:
            cur = cur.left
        return cur.key

    def max(self) -> int:
        """只读返回最大键（最右下结点）。O(树高)（沿右链下降）。

        空树抛 IndexError，消息含 "dslib.EMPTY"。
        """
        cur = self._root
        if cur is None:
            raise IndexError("dslib.EMPTY: max from empty BST")
        while cur.right is not None:
            cur = cur.right
        return cur.key

    def size(self) -> int:
        """结点个数。O(1)。契约 §2 不变量 3 的直接对应物（_size 字段）。"""
        return self._size

    def empty(self) -> bool:
        """空树返回真，否则假。O(1)。契约 §2 不变量 4。"""
        return self._size == 0

    def clear(self) -> None:
        """清空全部结点，size == 0。O(1)（root 置空 + 计数清零；结点由 GC
        回收，对应 C++ 递归析构 / R 环境回收，契约 §4 #9）。
        """
        self._root = None
        self._size = 0

    def _graft(self, parent: _Node | None, node: _Node, child: _Node | None) -> None:
        """把 node 从树中摘下、把 child 顶替到 node 的位置（挂到 parent 的
        原方向；parent 为 None 即 node 是 root → child 直接成为新根）。

        erase 的情形 1+2（叶/单孩子）与双孩子分支的前驱摘除共用（单一
        事实源；对照 R 版 erase 的 parent 方向判断）。
        """
        if parent is None:
            self._root = child  # node 是 root：child 顶替为新根
        elif parent.left is node:
            parent.left = child
        else:
            parent.right = child

    # ---- 惯用别名（契约 §3.1 别名规则：不进入矩阵等价测试的核心断言） ----

    def __iter__(self) -> Iterator[int]:
        """只读迭代：按规范顺序（中序，契约 §5）产出键。

        中序产出用显式栈（无递归生成器的栈深问题）；迭代器只读，
        不暴露可变内部状态。
        """
        stack: list[_Node] = []
        cur = self._root
        while cur is not None or stack:
            while cur is not None:
                stack.append(cur)
                cur = cur.left
            cur = stack.pop()
            yield cur.key
            cur = cur.right

    def __len__(self) -> int:
        """惯用别名：len(t) == t.size()（§3.1，非矩阵规范方法）。"""
        return self._size
