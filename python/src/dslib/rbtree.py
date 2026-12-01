"""dslib.rbtree — 红黑树（RBT：BST + 红黑性质维护），dslib 三语言实现之 Python 版。

教材对应（契约 rbtree.md §1）：
  - 王道《数据结构考研复习指导》（2026 版）第 7 章查找：7.3 查找——7.3.3 红黑树
    （7.3.3.1 定义和性质、7.3.3.2 插入、7.3.3.3 删除）。**本契约核准口径：
    红黑树对应王道 7.3.3。**（408 考纲中红黑树属查找章。）
  - 严蔚敏《数据结构（C 语言版）》不覆盖红黑树（严著仅 §9.2 二叉排序树与 B 树）。

  **本实现以 CLRS（Introduction to Algorithms）RB-INSERT / RB-DELETE-FIXUP
  为算法口径**，与王道 7.3.3 同源（叔红共染优先于旋转、叔黑按 LL/RR/LR/RL 旋转）；
  矩阵先序预期值锁定此标准修复算法的确定性行为（契约 §4 补充约定）。

0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
  教材伪码为 1-based 下标，本库内部一律 0-based；RbTree 本实现用二叉链表
  （结点引用导航 + 双亲指针），不存在数组下标，「0-based」在本类对应「引用式
  导航（无下标语义）」。

状态不变量（契约 §2，本类的对应物）：
  1. BST 性质不变量（继承 bst.md §2 不变量 1）：任意结点的左子树键全 < 根键 <
     右子树键（严格不等，递归闭合）——中序遍历严格递增；
  2. 红黑性质不变量（本结构判定性不变量，王道 7.3.3.1 五条性质）：
     (1) 每个结点非红即黑；
     (2) 根结点为黑；
     (3) 叶结点（实现中的空指针/外部结点 NIL）为黑；
     (4) 红结点的两个孩子必为黑（不存在连续两个红结点，「不红红」）；
     (5) 对每个结点，从该结点到其所有后代叶结点（NIL）的简单路径上含相同数目
         的黑结点（黑高相同，「黑路同」）。
     推论（王道 7.3.3.1 结论）：n 个内部结点的红黑树高度 h ≤ 2·log₂(n+1)——
     insert/erase/find 的 O(log n) 复杂度依据；
  3. 键唯一性：insert 对已存在键抛 KEY_EXISTS（fail before mutate）；
  4. size() == 树中实际结点个数（NIL/哨兵不计入 size——载体实现细节）；
  5. empty() == (size() == 0)；空树 erase/find 抛 NOT_FOUND、min/max 抛 EMPTY；
     contains 空树恒 False 不抛错；
  6. fail before mutate：抛错路径下 size() 与树结构（含颜色）保持不变。

载体（契约 §1：存储载体为实现细节，本实现选带双亲指针的二叉链表 + 颜色域）：
  结点为 _Node(key, color, left, right, parent)，color ∈ {"RED", "BLACK"}；
  外部结点（NIL）用 None 表示（性质 3：None 视为黑）。双亲指针用于插入/删除
  修复时沿父链上溯（CLRS 口径）。规范顺序（assert_items/assert_inorder 口径）
  为中序，由矩阵 runner 对 _root 递归推演（不进公开 API，00-naming §1.6）。

裁剪决策（契约 §1「词表缺口与裁剪决策」，与 bst.md / avl.md §1 逐条对齐）：
  - 中序遍历由矩阵保留断言词 assert_inorder 承载；先序快照用于插入/删除修复
    后的树形对账（assert_preorder）——红黑树不唯一，矩阵先序预期值锁定
    CLRS/王道标准修复算法的确定性行为；
  - floor/ceil/range_query 在词表但本版不实现（与 bst/avl 同理由）；
  - 变色 + 旋转不进公开方法集（00-naming §1.6）；
  - 五条红黑性质的验证列为单元测试实现层职责（白盒校验：每 case 后全树扫描
    五条性质）；
  - 本版纯键集（key-only）：find(e) 只读返回键本身（契约 §4 #3 决策）。

复杂度表（契约 §4；红黑树高 h ≤ 2·log₂(n+1)）：
  | 方法     | best | avg      | worst    | space | 备注                                |
  |----------|------|----------|----------|-------|-------------------------------------|
  | insert   | O(1) | O(log n) | O(log n) | O(1)  | 修复至多 O(log n) 变色 + ≤2 次旋转  |
  | erase    | O(1) | O(log n) | O(log n) | O(1)  | 双黑修复 ≤3 次旋转                  |
  | find     | O(1) | O(log n) | O(log n) | O(1)  | 同 BST 下降路径                     |
  | contains | O(1) | O(log n) | O(log n) | O(1)  | 同 find，出口换谓词                 |
  | min      | O(1) | O(log n) | O(log n) | O(1)  | 沿左链下降                          |
  | max      | O(1) | O(log n) | O(log n) | O(1)  | 沿右链下降                          |
  | size     | O(1) | O(1)     | O(1)     | O(1)  | _size 字段                          |
  | empty    | O(1) | O(1)     | O(1)     | O(1)  |                                     |
  | clear    | O(1) | O(n)     | O(n)     | O(1)  | root 置空 + 计数清零                |

引用语义（契约 §3 Python 条目）：
  Python 对象默认引用语义：赋值（b = a）为别名，不复制；深拷贝须显式
  copy.deepcopy(a)（递归复制子树，含颜色与双亲指针）。

契约：spec/containers/rbtree.md @ spec_version 1（SPEC_ID 见类内常量）。
"""

from collections.abc import Iterator
from typing import ClassVar, Literal

_Color = Literal["RED", "BLACK"]


class _Node:
    """内部结点（key + color + left/right + parent）：带双亲指针的二叉链表 +
    颜色域，非公开 API（契约 §1）。外部结点（NIL）用 None 表示（性质 3：视为黑）。
    """

    __slots__ = ("key", "color", "left", "right", "parent")

    def __init__(self, key: int, color: _Color, parent: "_Node | None") -> None:
        self.key = key
        self.color: _Color = color
        self.left: _Node | None = None
        self.right: _Node | None = None
        self.parent: _Node | None = parent


class RbTree:
    """红黑树（RBT：BST + 红黑性质维护，纯键集、严格不等、键唯一）。

    规范顺序为中序（严格递增键序列）；错误码见 spec/errors.json。变色 + 旋转
    为实现内部手段，不进公开方法集（00-naming §1.6）。本实现以 CLRS RB-INSERT /
    RB-DELETE-FIXUP 为算法口径（叔红共染优先于旋转）。
    """

    SPEC_ID: ClassVar[str] = "dslib.rbtree@1"

    def __init__(self) -> None:
        """构造空树（契约 §3：不接受参数；结点用 insert 逐个插入构建）。"""
        self._root: _Node | None = None
        self._size: int = 0

    # ---- 颜色工具（性质 3：None 视为黑）----

    @staticmethod
    def _color(node: _Node | None) -> _Color:
        """结点颜色；None（NIL）视为黑（红黑性质 3）。"""
        return node.color if node is not None else "BLACK"

    @staticmethod
    def _is_red(node: _Node | None) -> bool:
        """红结点判定（None 视为黑，恒 False）。"""
        return node is not None and node.color == "RED"

    # ---- 双亲指针维护工具 ----

    def _set_left(self, parent: _Node, child: _Node | None) -> None:
        """挂左孩子并维护双亲指针（单一事实源，避免双亲指针失同步）。"""
        parent.left = child
        if child is not None:
            child.parent = parent

    def _set_right(self, parent: _Node, child: _Node | None) -> None:
        """挂右孩子并维护双亲指针。"""
        parent.right = child
        if child is not None:
            child.parent = parent

    def _replace_in_parent(self, old: _Node, new: _Node | None) -> None:
        """把 old 从其双亲处摘下、new 顶替到 old 的位置。

        old 为根时 new 直接成为新根（双亲指针置 None）。双亲指针同步维护。
        """
        parent = old.parent
        if parent is None:
            self._root = new
            if new is not None:
                new.parent = None
        elif parent.left is old:
            self._set_left(parent, new)
        else:
            self._set_right(parent, new)

    # ---- 旋转（实现内部手段；CLRS LEFT-ROTATE / RIGHT-ROTATE 口径）----

    def _rotate_left(self, x: _Node) -> None:
        """左旋：x 的右孩子 y 上抬为 x 的双亲位置，x 成为 y 的左孩子。

        y 的左子树（t2）移作 x 的右子树。双亲指针同步维护。
        """
        y = x.right
        assert y is not None  # 左旋前置：x.right 必非 None
        t2 = y.left
        # x 的双亲接管 y
        self._replace_in_parent(x, y)
        # y 接管 x 为左孩子；x 接管 t2 为右孩子
        self._set_left(y, x)
        self._set_right(x, t2)

    def _rotate_right(self, y: _Node) -> None:
        """右旋：y 的左孩子 x 上抬为 y 的双亲位置，y 成为 x 的右孩子。

        x 的右子树（t2）移作 y 的左子树。双亲指针同步维护。
        """
        x = y.left
        assert x is not None  # 右旋前置：y.left 必非 None
        t2 = x.right
        self._replace_in_parent(y, x)
        self._set_right(x, y)
        self._set_left(y, t2)

    # ---- 插入修复（CLRS RB-INSERT-FIXUP / 王道 7.3.3.2）----

    def _insert_fixup(self, z: _Node) -> None:
        """插入后修复：新结点染红，自下而上修复红黑性质。

        三类情形（CLRS 口径，叔红共染优先于旋转）：
          - 叔红共染：父红、叔红 → 父/叔变黑、祖变红，上溯到祖继续；
          - 叔黑旋转：父红、叔黑（或 NIL）→ 按 LL/RR/LR/RL 四型做 1-2 次旋转
            + 变色，修复终止。
        根恒染黑（性质 2，每次插入收尾）。
        """
        # 当 z 的父为红时持续修复（性质 4：不红红）
        while self._is_red(z.parent):
            parent = z.parent
            assert parent is not None  # _is_red(parent) ⇒ parent 非 None
            grand = parent.parent
            assert grand is not None  # parent 红 ⇒ parent 非根 ⇒ grand 非 None
            if parent is grand.left:
                uncle = grand.right
                if self._is_red(uncle):  # 叔红共染
                    parent.color = "BLACK"
                    uncle.color = "BLACK"
                    grand.color = "RED"
                    z = grand  # 上溯到祖继续
                    continue
                # 叔黑：z 是父的右孩子 → LR 型，先左旋父归约到 LL 型
                if z is parent.right:
                    z = parent
                    self._rotate_left(z)
                    # 旋转后 z/parent 角色更新
                    parent = z.parent
                    assert parent is not None
                # LL 型：父变黑、祖变红、右旋祖
                parent.color = "BLACK"
                grand.color = "RED"
                self._rotate_right(grand)
            else:  # parent is grand.right（对称分支）
                uncle = grand.left
                if self._is_red(uncle):  # 叔红共染
                    parent.color = "BLACK"
                    uncle.color = "BLACK"
                    grand.color = "RED"
                    z = grand
                    continue
                if z is parent.left:  # RL 型，先右旋父归约到 RR 型
                    z = parent
                    self._rotate_right(z)
                    parent = z.parent
                    assert parent is not None
                # RR 型：父变黑、祖变红、左旋祖
                parent.color = "BLACK"
                grand.color = "RED"
                self._rotate_left(grand)
        # 根恒染黑（性质 2）
        if self._root is not None:
            self._root.color = "BLACK"

    # ---- 删除修复（CLRS RB-DELETE-FIXUP / 王道 7.3.3.3）----

    def _delete_fixup(self, x: _Node | None, x_parent: _Node | None) -> None:
        """删除后双黑修复：被移除的是黑结点时出现「黑高不足（双黑）」。

        四类情形（王道 7.3.3.3 / CLRS）：
          - 兄弟红：兄变黑、父变红、朝 x 方向旋转父，更新兄弟后归约到兄黑分支；
          - 兄弟黑且两侄红：变色 + 一次旋转，终止；
          - 兄弟黑且一侄红（远离 x 的那侧红）：变色 + 一次旋转，终止；
          - 兄弟黑且全黑侄：兄变红、x 上溯到父继续（黑高不足上移）。
        x 为根或 x 变红即终止（x 红时直接染黑即恢复）。

        x 可能为 None（NIL 双重黑），此时用 x_parent 承载 NIL 的双亲；
        本实现用 None + 显式 x_parent 参数承载 NIL 双重黑，避免显式哨兵结点。
        调用方保证：x 为 None 时 x_parent 非 None；x 非 None 时 x_parent = x.parent。
        """
        # 循环条件：x 为双重黑（黑+黑或黑+NIL）。x 为根或 x 红即终止。
        while x is None or x.color == "BLACK":
            if x is not None and x is self._root:
                break  # x 是根：染黑收尾即可
            if x_parent is None:
                break  # 防御性：x 无双亲（不应发生，调用方保证）
            # 确定 x 是左孩子还是右孩子（x 为 None 时按 x_parent 的 NIL 侧判定）
            is_left = (x is not None and x is x_parent.left) or (
                x is None and x_parent.left is None
            )
            if is_left:
                sib = x_parent.right
                if sib is not None and sib.color == "RED":  # 兄红
                    sib.color = "BLACK"
                    x_parent.color = "RED"
                    self._rotate_left(x_parent)
                    sib = x_parent.right  # 旋转后新兄弟
                # 兄黑
                sib_l_red = sib is not None and self._is_red(sib.left)
                sib_r_red = sib is not None and self._is_red(sib.right)
                if sib is not None and not sib_l_red and not sib_r_red:
                    # 两侄全黑：兄变红，x 上溯到父
                    sib.color = "RED"
                    x = x_parent
                    x_parent = x_parent.parent
                    continue
                # 至少一侄红
                if sib is not None and not sib_r_red:
                    # 远侄黑、近侄红：近侄变黑、兄变红、右旋兄归约到远侄红
                    assert sib.left is not None
                    sib.left.color = "BLACK"
                    sib.color = "RED"
                    self._rotate_right(sib)
                    sib = x_parent.right
                # 远侄红：兄染父色、父变黑、远侄变黑、左旋父，终止
                if sib is not None:
                    sib.color = x_parent.color
                    x_parent.color = "BLACK"
                    if sib.right is not None:
                        sib.right.color = "BLACK"
                    self._rotate_left(x_parent)
                x = self._root  # 终止
                break
            else:  # x 是右孩子（对称分支）
                sib = x_parent.left
                if sib is not None and sib.color == "RED":  # 兄红
                    sib.color = "BLACK"
                    x_parent.color = "RED"
                    self._rotate_right(x_parent)
                    sib = x_parent.left
                sib_l_red = sib is not None and self._is_red(sib.left)
                sib_r_red = sib is not None and self._is_red(sib.right)
                if sib is not None and not sib_l_red and not sib_r_red:
                    sib.color = "RED"
                    x = x_parent
                    x_parent = x_parent.parent
                    continue
                if sib is not None and not sib_l_red:
                    # 远侄黑、近侄红：近侄变黑、兄变红、左旋兄归约
                    assert sib.right is not None
                    sib.right.color = "BLACK"
                    sib.color = "RED"
                    self._rotate_left(sib)
                    sib = x_parent.left
                if sib is not None:
                    sib.color = x_parent.color
                    x_parent.color = "BLACK"
                    if sib.left is not None:
                        sib.left.color = "BLACK"
                    self._rotate_right(x_parent)
                x = self._root
                break
        if x is not None:
            x.color = "BLACK"

    # ---- BST 辅助（删除用：取最小结点 / 移植顶替）----

    def _minimum(self, node: _Node) -> _Node:
        """以 node 为根的子树的最小结点（最左下）。"""
        while node.left is not None:
            node = node.left
        return node

    def _transplant(self, u: _Node, v: _Node | None) -> None:
        """把 v 顶替到 u 的位置（双亲指针同步维护）。v 可为 None（NIL 顶替）。"""
        self._replace_in_parent(u, v)

    # ---- 九方法（与 bst.md / avl.md §4 完全同构）----

    def insert(self, e: int) -> None:
        """e 按 BST 规则下降到空位、作为新叶插入（新结点染红，王道 7.3.3.2），
        然后按三类情形自下而上修复（叔红共染 / 叔黑旋转），根恒染黑。size 增 1。

        O(log n)（修复至多 O(log n) 次变色 + 至多 2 次旋转——旋转 O(1) 摊还，
        与 AVL 插入至多一次旋转对比）。已存在键 e 抛 ValueError，消息含
        "dslib.KEY_EXISTS"；fail before mutate：沿树下降先到重键或空位才动状态，
        抛错时树未动。
        """
        cur = self._root
        parent: _Node | None = None
        while cur is not None:
            parent = cur
            if e == cur.key:
                raise ValueError("dslib.KEY_EXISTS: insert: key already exists in RbTree")
            cur = cur.left if e < cur.key else cur.right
        z = _Node(e, "RED", parent)  # 新结点染红（王道 7.3.3.2）
        if parent is None:
            self._root = z
        elif e < parent.key:
            parent.left = z
        else:
            parent.right = z
        z.parent = parent  # 冗余赋值（构造已设），为可读性
        self._size += 1
        self._insert_fixup(z)

    def erase(self, e: int) -> None:
        """删除键为 e 的结点，BST 三情形定位（叶/单孩子顶替/双孩子取直接后继）。
        被移除结点继承被删结点的颜色（CLRS RB-DELETE 口径）；被移除是黑结点时
        出现「黑高不足（双黑）」，按四类情形修复（王道 7.3.3.3：兄弟红/兄弟黑
        且两侄红/一红/全黑——变色 + 至多 3 次旋转，上溯）；被移除是红结点则性质
        自动保持。size 减 1。

        O(log n)。空树或键不存在抛 KeyError，消息含 "dslib.NOT_FOUND"；fail
        before mutate。

        双孩子分支用**直接后继**（右子树最左结点）顶替——CLRS RB-DELETE 原版
        口径（矩阵先序预期值锁定此口径：case 11 erase 根 10 后 [30,5] 即后继
        30 顶替的形态）。注：bst/avl 用直接前驱，rbtree 按红黑树教材惯例
        用后继——实现文件头已注明此差异点。
        """
        # 定位被删结点（沿 BST 性质下降一遍）
        z = self._root
        while z is not None and z.key != e:
            z = z.left if e < z.key else z.right
        if z is None:
            raise KeyError("dslib.NOT_FOUND: erase: key not found in RbTree")
        # CLRS RB-DELETE 口径（后继版）
        # y = 即将物理移除的结点；y_original_color = 其颜色（决定是否需修复）
        y: _Node
        y_original_color: _Color
        # x = 顶替 y 的子结点（修复起点，可能为 None = NIL）
        x: _Node | None
        # x_parent = x 为 None 时承载 NIL 双亲；x 非 None 时等于 x.parent
        x_parent: _Node | None
        if z.left is None:
            # 左空：右孩子（或 None）顶替 z；物理移除 z
            y = z
            y_original_color = y.color
            x = z.right
            x_parent = z.parent
            self._transplant(z, z.right)
        elif z.right is None:
            # 右空：左孩子顶替 z；物理移除 z
            y = z
            y_original_color = y.color
            x = z.left
            x_parent = z.parent
            self._transplant(z, z.left)
        else:
            # 双孩子：直接后继（右子树最左结点）顶替键与颜色（CLRS 口径）
            succ = self._minimum(z.right)
            assert succ is not None
            y = succ  # 物理移除的结点 = 后继
            y_original_color = succ.color
            x = succ.right  # 后继必无左孩子，唯一可能的孩子是右
            if succ.parent is z:
                # 后继是 z 的直接右孩子：后继顶替 z 后，x 的双亲是后继（新位）
                x_parent = succ  # x（后继的右孩子）的双亲在顶替后是 succ
                self._transplant(z, succ)
                self._set_left(succ, z.left)
                # succ.right 保持原状（x 已是其右孩子）
                succ.color = z.color
            else:
                # 后继不是 z 的直接右孩子：先后继摘下（x 顶替后继），
                # 再让后继接管 z 的左右子树与位置
                x_parent = succ.parent  # x 的双亲 = 后继的原双亲
                self._transplant(succ, succ.right)  # 摘后继
                # 后继接管 z 的位置
                self._transplant(z, succ)
                self._set_left(succ, z.left)
                self._set_right(succ, z.right)
                succ.color = z.color
        self._size -= 1
        # 双亲指针同步：x 非 None 时 x_parent 应为 x.parent（顶替后实际双亲）
        if x is not None:
            x_parent = x.parent
        if y_original_color == "BLACK":
            # 被移除的是黑结点 → 双黑修复
            self._delete_fixup(x, x_parent)
        # 根恒染黑（性质 2 收尾）
        if self._root is not None:
            self._root.color = "BLACK"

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
        raise KeyError("dslib.NOT_FOUND: find: key not found in RbTree")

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
            raise IndexError("dslib.EMPTY: min from empty RbTree")
        while cur.left is not None:
            cur = cur.left
        return cur.key

    def max(self) -> int:
        """只读返回最大键（最右下结点）。O(log n)（沿右链下降）。

        空树抛 IndexError，消息含 "dslib.EMPTY"。
        """
        cur = self._root
        if cur is None:
            raise IndexError("dslib.EMPTY: max from empty RbTree")
        while cur.right is not None:
            cur = cur.right
        return cur.key

    def size(self) -> int:
        """结点个数。O(1)。契约 §2 不变量 4（NIL/哨兵不计入 size）。"""
        return self._size

    def empty(self) -> bool:
        """空树返回真，否则假。O(1)。契约 §2 不变量 5。"""
        return self._size == 0

    def clear(self) -> None:
        """清空全部结点，size == 0。O(1)（root 置空 + 计数清零；结点由 GC 回收）。"""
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
