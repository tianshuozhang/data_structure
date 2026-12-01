"""dslib.avl — 平衡二叉树（AVL：BST + 平衡因子维护），dslib 三语言实现之 Python 版。

教材对应（契约 avl.md §1）：
  - 王道《数据结构考研复习指导》（2026 版）第 5 章树与二叉树：5.4 树的应用
    ——5.4.2 平衡二叉树（AVL 定义、平衡因子、插入的 LL/RR/LR/RL 四种调整）。
    **本契约核准口径：AVL 对应王道 5.4.2。**
  - 严蔚敏《数据结构（C 语言版）》§9.2 动态查找表——§9.2.1 二叉排序树小节内的
    平衡二叉树（AVL 树）讨论（严著将 AVL 附于二叉排序树小节的应用讨论中，
    未独立成小节；408 备考以王道 5.4.2 为主要参考口径，严著作对照阅读）。

0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
  教材伪码为 1-based 下标，本库内部一律 0-based；AVL 本实现用二叉链表
  （结点引用导航），不存在数组下标，「0-based」在本类对应「引用式导航
  （无下标语义）」。

状态不变量（契约 §2，本类的对应物）：
  1. BST 性质不变量（继承 bst.md §2 不变量 1）：任意结点的左子树键全 < 根键 <
     右子树键（严格不等，递归闭合）——中序遍历严格递增；
  2. 平衡不变量（本结构判定性不变量，王道 5.4.2 定义）：对任意结点 x，
     其平衡因子 BF(x) = 左子树高度 − 右子树高度 ∈ {-1, 0, 1}（递归闭合）。
     推论：n 个结点的 AVL 树高度 h = O(log n)（insert/erase/find 的 O(log n)
     复杂度依据——与 BST 的 O(n) 退化情形的关键差异，正是 AVL 的存在意义）；
  3. 键唯一性：insert 对已存在键抛 KEY_EXISTS（fail before mutate）；
  4. size() == 结点计数（O(1) 观测的 _size 字段）；
  5. empty() == (size() == 0)；空树 erase/find 抛 NOT_FOUND、min/max 抛
     EMPTY；contains 空树恒 False 不抛错；
  6. fail before mutate：抛错路径不改任何状态。

载体（契约 §1：存储载体为实现细节，本实现选二叉链表 + 高度域）：结点为
_Node(key, left, right, height)，height 为以该结点为根的子树高度（空树高度 0、
单叶高度 1）；平衡因子由高度域换算 BF = height(left) − height(right)（工程实现
常用高度域换算，与教材的平衡因子域等价，契约 §1 注明的实现选择）。规范顺序
（assert_items/assert_inorder 口径）为中序，由矩阵 runner 对 _root 递归推演
（不进公开 API，00-naming §1.6）。

裁剪决策（契约 §1「词表缺口与裁剪决策」，与 bst.md §1 逐条对齐）：
  - 中序遍历由矩阵保留断言词 assert_inorder 承载；先序/后序快照断言
    （assert_preorder/assert_postorder）同样可用——先序快照是旋转形态对账的
    主通道（同一线性插入序列，AVL 与 BST 的先序快照差异即旋转效果的直接呈现）；
  - floor/ceil/range_query 在词表但本版不实现（与 bst 同理由，随 M3 后续批次
    统一裁定，首版三语言一致禁提供）；
  - 旋转不进公开方法集（00-naming §1.6：LL/RR/LR/RL 旋转是实现内部手段）；
  - 平衡不变量本身不可由保留断言词直接断言——列为单元测试实现层职责
    （白盒校验：随机/递增序列插入后全部结点 BF ∈ {-1,0,1}）；
  - 本版纯键集（key-only）：find(e) 只读返回键本身（契约 §4 #3 决策）。

复杂度表（契约 §4；AVL 树高恒 O(log n)——与 BST 的 O(n) 退化情形的关键差异）：
  | 方法     | best | avg      | worst    | space | 备注                          |
  |----------|------|----------|----------|-------|-------------------------------|
  | insert   | O(1) | O(log n) | O(log n) | O(1)  | 下降 + 至多一次旋转恢复       |
  | erase    | O(1) | O(log n) | O(log n) | O(1)  | 定位 + 回溯旋转（可能多处）   |
  | find     | O(1) | O(log n) | O(log n) | O(1)  | 同 BST 下降路径               |
  | contains | O(1) | O(log n) | O(log n) | O(1)  | 同 find，出口换谓词           |
  | min      | O(1) | O(log n) | O(log n) | O(1)  | 沿左链下降                    |
  | max      | O(1) | O(log n) | O(log n) | O(1)  | 沿右链下降                    |
  | size     | O(1) | O(1)     | O(1)     | O(1)  | _size 字段                    |
  | empty    | O(1) | O(1)     | O(1)     | O(1)  |                               |
  | clear    | O(1) | O(n)     | O(n)     | O(1)  | root 置空 + 计数清零          |

引用语义（契约 §3 Python 条目）：
  Python 对象默认引用语义：赋值（b = a）为别名，不复制；深拷贝须显式
  copy.deepcopy(a)（递归复制子树，含高度域）。

契约：spec/containers/avl.md @ spec_version 1（SPEC_ID 见类内常量）。
"""

from collections.abc import Iterator
from typing import ClassVar


class _Node:
    """内部结点（key + left/right + height）：二叉链表 + 高度域存储载体，
    非公开 API（契约 §1）。height 为以该结点为根的子树高度（空树 0、单叶 1）。
    """

    __slots__ = ("key", "left", "right", "height")

    def __init__(self, key: int) -> None:
        self.key = key
        self.left: _Node | None = None
        self.right: _Node | None = None
        self.height: int = 1  # 新叶高度 1（空子树高度 0）


class Avl:
    """平衡二叉树（AVL：BST + 平衡因子维护，纯键集、严格不等、键唯一）。

    规范顺序为中序（严格递增键序列）；错误码见 spec/errors.json。AVL 四型旋转
    （LL/RR/LR/RL）为实现内部手段，不进公开方法集（00-naming §1.6）。
    """

    SPEC_ID: ClassVar[str] = "dslib.avl@1"

    def __init__(self) -> None:
        """构造空树（契约 §3：不接受参数；结点用 insert 逐个插入构建）。"""
        self._root: _Node | None = None
        self._size: int = 0

    # ---- 高度 / 平衡因子工具（BF 由高度域换算，契约 §1 实现选择）----

    @staticmethod
    def _height(node: _Node | None) -> int:
        """空树高度 0；非空返回 node.height（缓存的高度域，O(1)）。"""
        return node.height if node is not None else 0

    @staticmethod
    def _update_height(node: _Node) -> None:
        """重算 node.height = 1 + max(height(left), height(right))。

        旋转/替换后调用以保持高度域与子树实际高度一致（BF 正确性的基础）。
        """
        node.height = 1 + max(Avl._height(node.left), Avl._height(node.right))

    @staticmethod
    def _balance_factor(node: _Node) -> int:
        """BF(node) = height(left) − height(right)（王道 5.4.2 定义）。

        返回值 ∈ {-1, 0, 1} 时该结点平衡（不变量 2）；否则失衡，按四型旋转恢复。
        """
        return Avl._height(node.left) - Avl._height(node.right)

    # ---- 四型旋转（实现内部手段，不进公开方法集；王道 5.4.2）----

    @staticmethod
    def _rotate_right(y: _Node) -> _Node:
        """右旋（LL 型恢复）：y 的左孩子 x 上抬为新子树根，y 成为 x 的右孩子。

        返回新子树根（原 y 的左孩子 x）。旋转后调整 x、y 的高度（先 y 后 x——
        y 已成为 x 的子树，必须先更新下层再更新上层）。
        """
        x = y.left
        assert x is not None  # LL 型：y.left 必非 None（为 mypy 收窄）
        t2 = x.right
        x.right = y
        y.left = t2
        Avl._update_height(y)  # 先下层（y 已是 x 的子树）
        Avl._update_height(x)
        return x

    @staticmethod
    def _rotate_left(x: _Node) -> _Node:
        """左旋（RR 型恢复）：x 的右孩子 y 上抬为新子树根，x 成为 y 的左孩子。

        返回新子树根（原 x 的右孩子 y）。旋转后调整 x、y 的高度（先 x 后 y）。
        """
        y = x.right
        assert y is not None  # RR 型：x.right 必非 None
        t2 = y.left
        y.left = x
        x.right = t2
        Avl._update_height(x)
        Avl._update_height(y)
        return y

    def _rebalance(self, node: _Node) -> _Node:
        """检查 node 的平衡，失衡时按四型旋转恢复（王道 5.4.2）。

        返回（可能旋转后的）子树根。四型判定（BF = height(left) − height(right)）：
          - LL 型（BF > 1 且插入/删除在左孩子的左子树）：右旋；
          - RR 型（BF < -1 且在右孩子的右子树）：左旋；
          - LR 型（BF > 1 且在左孩子的右子树）：先左旋左孩子、再右旋 node；
          - RL 型（BF < -1 且在右孩子的左子树）：先右旋右孩子、再左旋 node。
        LR/RL 的子型判定用左/右孩子的 BF 符号（与 node 的 BF 符号相反即为双旋型）。
        """
        bf = self._balance_factor(node)
        if bf > 1:  # 左子树更高
            left = node.left
            assert left is not None  # bf > 1 ⇒ left 必非 None
            if self._balance_factor(left) < 0:  # LR 型：左孩子的右子树更深
                node.left = self._rotate_left(left)
            return self._rotate_right(node)  # LL 型或 LR 型第二步
        if bf < -1:  # 右子树更高
            right = node.right
            assert right is not None  # bf < -1 ⇒ right 必非 None
            if self._balance_factor(right) > 0:  # RL 型：右孩子的左子树更深
                node.right = self._rotate_right(right)
            return self._rotate_left(node)  # RR 型或 RL 型第二步
        return node  # 平衡：不动

    # ---- 九方法（与 bst.md §4 完全同构）----

    def insert(self, e: int) -> None:
        """e 沿 BST 性质下降到空位、作为新叶插入（染平衡默认），然后沿插入路径
        自下而上检查平衡：出现 BF ∉ {-1,0,1} 的最小失衡子树时，按四型旋转恢复
        （王道 5.4.2）。size 增 1。

        O(log n)（AVL 树高恒 O(log n)——与 BST 的 O(n) 退化情形的关键差异）。
        已存在键 e 抛 ValueError，消息含 "dslib.KEY_EXISTS"（errors.json 的 python
        列）；fail before mutate：沿树下降先到重键或空位才动状态——检查与变更
        同一遍下降，抛错时树未动。
        """
        self._root = self._insert(self._root, e)

    def _insert(self, node: _Node | None, e: int) -> _Node:
        """递归插入：返回（可能旋转后的）子树根。

        重键抛 ValueError（fail before mutate——抛错前未改任何状态）；新叶在
        空位处构造；回溯阶段逐层更新高度并检查平衡（至多一次旋转即恢复整树
        平衡——AVL 插入的性质）。
        """
        if node is None:
            self._size += 1
            return _Node(e)
        if e == node.key:
            raise ValueError("dslib.KEY_EXISTS: insert: key already exists in AVL")
        if e < node.key:
            node.left = self._insert(node.left, e)
        else:
            node.right = self._insert(node.right, e)
        self._update_height(node)
        return self._rebalance(node)

    def erase(self, e: int) -> None:
        """删除键为 e 的结点，教材三情形（王道 5.4.1 / bst.md §4 #2）：叶——直接
        摘除；单孩子——孩子顶替；双孩子——直接前驱（左子树最右结点）的键填入被删
        结点，再删该前驱结点。然后自被删位置沿父链向上逐结点检查平衡，每处失衡
        按四型旋转恢复（删除可能引发多处失衡，逐层向上处理——与插入「至多一处
        失衡」的差异点，王道 5.4.2 删除讨论）。size 减 1。

        O(log n)。空树或键不存在抛 KeyError，消息含 "dslib.NOT_FOUND"；fail
        before mutate：先定位、定位失败即抛错，树不动（不变量 6）。
        """
        self._root = self._erase(self._root, e)

    def _erase(self, node: _Node | None, e: int) -> _Node | None:
        """递归删除：返回（可能旋转后的）子树根，或 None（子树被摘空）。

        定位失败抛 KeyError（fail before mutate——抛错前未改任何状态）。双孩子
        走直接前驱填位 + 删前驱（前驱必无右孩子，归约叶/单孩子情形）。回溯阶段
        逐层更新高度并检查平衡（删除可能多处失衡，逐层处理）。
        """
        if node is None:
            raise KeyError("dslib.NOT_FOUND: erase: key not found in AVL")
        if e < node.key:
            node.left = self._erase(node.left, e)
        elif e > node.key:
            node.right = self._erase(node.right, e)
        else:
            # 命中：三情形摘除
            if node.left is None or node.right is None:
                child = node.left if node.right is None else node.right
                self._size -= 1
                return child  # 叶（None）或单孩子顶替
            # 双孩子：直接前驱（左子树最右结点）的键填入，再删前驱
            pred = node.left
            assert pred is not None  # 双孩子分支：node.left 必非 None
            while pred.right is not None:
                pred = pred.right
            node.key = pred.key
            node.left = self._erase(node.left, pred.key)  # 删前驱（必无右孩子）
        self._update_height(node)
        return self._rebalance(node)

    def find(self, e: int) -> int:
        """只读返回被找到的键（key-only：返回值恒等于 e 本身——找到 vs 抛错的
        二值性，契约 §4 #3）。O(log n)。不改状态。

        空树或键不存在抛 KeyError，消息含 "dslib.NOT_FOUND"。
        """
        cur = self._root
        while cur is not None:
            if e == cur.key:
                return cur.key
            cur = cur.left if e < cur.key else cur.right
        raise KeyError("dslib.NOT_FOUND: find: key not found in AVL")

    def contains(self, e: int) -> bool:
        """存在键 e 返回真，否则假；空树恒假，不抛错。O(log n)。

        与 find 同一下降路径，出口换谓词。
        """
        cur = self._root
        while cur is not None:
            if e == cur.key:
                return True
            cur = cur.left if e < cur.key else cur.right
        return False

    def min(self) -> int:
        """只读返回最小键（最左下结点）。O(log n)（沿左链下降）。

        空树抛 IndexError，消息含 "dslib.EMPTY"。
        """
        cur = self._root
        if cur is None:
            raise IndexError("dslib.EMPTY: min from empty AVL")
        while cur.left is not None:
            cur = cur.left
        return cur.key

    def max(self) -> int:
        """只读返回最大键（最右下结点）。O(log n)（沿右链下降）。

        空树抛 IndexError，消息含 "dslib.EMPTY"。
        """
        cur = self._root
        if cur is None:
            raise IndexError("dslib.EMPTY: max from empty AVL")
        while cur.right is not None:
            cur = cur.right
        return cur.key

    def size(self) -> int:
        """结点个数。O(1)。契约 §2 不变量 4 的直接对应物（_size 字段）。"""
        return self._size

    def empty(self) -> bool:
        """空树返回真，否则假。O(1)。契约 §2 不变量 5。"""
        return self._size == 0

    def clear(self) -> None:
        """清空全部结点，size == 0。O(1)（root 置空 + 计数清零；结点由 GC 回收，
        对应 C++ 递归析构 / R 环境回收，契约 §4 #9）。
        """
        self._root = None
        self._size = 0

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
