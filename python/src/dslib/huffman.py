"""dslib.huffman — 哈夫曼树（在线归一哈夫曼：森林归一 + 贪心合并），dslib 三语言
实现之 Python 版。

教材对应（契约 huffman.md §1）：
  - 王道《数据结构考研复习指导》（2026 版）第 5 章树与二叉树：5.5 树与森林
    ——5.5.1 哈夫曼树（带权路径长度、哈夫曼树定义、构造算法、哈夫曼编码）。
    **本契约核准口径：哈夫曼树对应王道 5.5.1。**
  - 严蔚敏《数据结构（C 语言版）》§6.1–6.3 同源基础 + 哈夫曼树及其应用
    （严著归入 §6.3 遍历二叉树之后的应用讨论；以王道 5.5.1 为核准口径）。

0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
  教材伪码为 1-based 下标，本库内部一律 0-based；Huffman 本实现用二叉链表
  （结点引用导航），不存在数组下标，「0-based」在本类对应「引用式导航
  （无下标语义）」。

insert 语义设计决策（契约 §1 核心决策记录）：
  - 候选方案 A（静态工厂）矩阵不可测（构造输入是权值序列列表，矩阵 op 只能
    逐个传标量）；B（只观测不构造）无意义；**A'（定稿）= 无参构造 + 逐权值
    insert(w)，insert 语义重绑定为「哈夫曼语义」**（与 M2a sparsematrix 无参
    构造 + append 强制约束的同类先例——矩阵工厂模式的适配）。
  - **insert(w) 的哈夫曼语义定义**：① 新建权值 w 的孤儿叶入森林；② **立即
    归一**——森林中的树 ≥ 2 棵时，反复合并两棵根权最小的树（教材合并规则：
    新根权 = 两树根权之和），直至森林只剩一棵。即每次 insert 后森林恒归一
    （0 或 1 棵树），树形快照确定可对账。
  - 与其他结构 insert 的语义差异：bst/avl/rbtree 的 insert(e) 是「单键有序
    插入」（size 增 1）；huffman 的 insert(w) 是「权值叶入森林 + 合并归一」
    （size 增量为 1 或 2）。
  - **教学定位注记**：「立即归一」的在线哈夫曼在部分权值序列下不等于教材
    「全部权值就位后一次构造」的最优哈夫曼树（WPL 可能次优）——本容器承载
    的是哈夫曼「合并规则」的在线化演示；WPL 最优性依赖全部权值就位，属一次
    性构造语义——待词表扩展提案。

状态不变量（契约 §2，本类的对应物）：
  1. 哈夫曼形态不变量（结构性）：森林中每棵树为二叉树；非空且已归一
     （size() > 0 时森林恰 1 棵树）。叶结点 = 历次 insert 的权值叶（叶值 =
     用户插入的权值，允许同值）；内部结点 = 合并产生的和值结点（非用户数据，
     contains 不匹配内部和值）；
  2. 结点计数不变量（本结构特有口径）：size() == 树中全部结点个数（叶 + 内部
     和值结点——与 bst/avl/rbtree 的「键个数」语义不同）。推论：k 次 insert
     后 size() == 2k − 1；
  3. 父权和不变量（合并正确性，判定性）：对每个内部结点 x，x.key ==
     x.left 子树根权 + x.right 子树根权；
  4. 归一合并不变量（确定性口径，三语言行为一致的关键）：每轮归一中「取两棵
     根权最小的树」的并列打破规则——根权相同时先入森林者优先（插入次序早的
     树优先被取）；左右位分配——两树中根权较小者为左子树，根权并列时**后入
     森林者**（较晚进入森林的那棵）为左子树（先入者优先被取作第二棵即右子树）。
     教材未规定并列情形（哈夫曼树不唯一），本契约定死该全序规则以保证五语言
     树形逐位一致；
  5. empty() == (size() == 0)。空容器上 contains 恒 false，不抛错；
  6. fail before mutate：本结构无抛错方法（insert 不查重——权值允许重复；
     无 erase/find/min/max），不变量以「任何公开方法不产生半归一状态」为口径：
     insert 的归一循环原子完成。

载体（契约 §1：存储载体为实现细节，本实现选二叉链表）：结点为
_Node(key, left, right)，key 为权值（叶 = 用户权值；内部 = 两子树根权和）；
森林在归一语义下至多 1 棵树，_root 即当前整树根（None = 空森林）。规范顺序
（assert_items 口径）为层序，由矩阵 runner 对 _root 广度优先推演（不进公开 API，
00-naming §1.6）。

裁剪决策（契约 §1「词表缺口与裁剪决策」，本版最小集）：
  - erase / find / min / max 本版不提供（哈夫曼树无序，find/min/max 语义错位；
    erase 待词表扩展提案）；
  - WPL 计算、按权值序列一次构造（build）、哈夫曼编码、取叶/取根、深度：均待
    词表扩展提案；
  - 父权和不变量（不变量 3）的白盒校验列为单元测试实现层职责；
  - 值域：权值为正整数（FORMAT.md §2 白名单；w ≥ 1）。

复杂度表（契约 §4；归一语义下森林规模 ≤ 2）：
  | 方法     | best | avg  | worst | space | 备注                                      |
  |----------|------|------|-------|-------|-------------------------------------------|
  | insert   | O(1) | O(1) | O(1)  | O(1)  | 归一循环每轮 O(k)（k ≤ 2）→ O(1)          |
  | contains | O(1) | O(n) | O(n)  | O(1)  | 全树叶扫描（叶数 = insert 次数）          |
  | size     | O(1) | O(1) | O(1)  | O(1)  | _size 字段                                |
  | empty    | O(1) | O(1) | O(1)  | O(1)  |                                           |
  | clear    | O(1) | O(n) | O(n)  | O(1)  | root 置空 + 计数清零                      |

引用语义（契约 §3 Python 条目）：
  Python 对象默认引用语义：赋值（b = a）为别名，不复制；深拷贝须显式
  copy.deepcopy(a)（递归复制子树）。

契约：spec/containers/huffman.md @ spec_version 1（SPEC_ID 见类内常量）。
"""

from collections.abc import Iterator
from typing import ClassVar


class _Node:
    """内部结点（key + left/right）：二叉链表存储载体，非公开 API（契约 §1）。

    key 为权值：叶结点 = 用户 insert 的权值；内部结点 = 两子树根权之和
    （不变量 3）。无颜色/高度域（哈夫曼树无 BST 性质、无平衡约束）。
    """

    __slots__ = ("key", "left", "right")

    def __init__(self, key: int) -> None:
        self.key = key
        self.left: _Node | None = None
        self.right: _Node | None = None


class Huffman:
    """哈夫曼树（在线归一：insert(w) = 权值叶入森林 + 立即归一合并）。

    规范顺序为层序（广度优先）；错误码见 spec/errors.json（本结构无抛错方法）。
    size() == 全部结点个数（叶 + 内部和值结点，与 bst 的「键个数」语义不同）。
    contains 只匹配叶权值（内部和值结点非用户数据，不参与匹配）。
    """

    SPEC_ID: ClassVar[str] = "dslib.huffman@1"

    def __init__(self) -> None:
        """构造空森林（空容器，契约 §3：不接受参数；权值用 insert 逐个构建）。"""
        self._root: _Node | None = None
        self._size: int = 0
        # _seq: 森林中各树的入序（归一语义下至多 1 棵树，但合并时需判定
        # 「先入/后入」以执行并列打破规则——契约 §2 不变量 4）。每次 insert
        # 后森林归一为至多 1 棵，故 _seq 长度恒为 0 或 1。
        self._forest: list[_Node] = []

    def insert(self, e: int) -> None:
        """新建权值 e 的孤儿叶入森林，立即归一——森林 ≥ 2 棵时反复合并两棵
        根权最小的树（新根权 = 两子树根权之和），至森林恰 1 棵。

        合并列并列打破规则（契约 §2 不变量 4，确定性口径）：
          - 根权不同的两树取最小两棵；根权并列时先入森林者优先被取；
          - 左右位分配：根权较小者为左子树；根权并列时后入森林者为左子树
            （先入者优先被取作第二棵即右子树）。

        size 增量 = 1（此前森林为空）或 2（新叶 + 新内部结点；推论 k 次 insert
        后 size = 2k − 1）。无错误路径（允许重复权值，不查重——与 bst 对照）。

        归一循环原子完成（不变量 6：不产生半归一状态）。
        """
        leaf = _Node(e)
        forest = self._forest + [leaf]  # 新叶入森林（森林 = 已归一树 + 新叶）
        # 反复合并两棵根权最小的树，至森林恰 1 棵（归一语义）
        while len(forest) >= 2:
            # 取两棵根权最小的树（并列打破：根权相同时先入森林者优先——
            # 稳定排序：按 (root_weight, forest_index) 升序，forest_index 小者先取）
            # forest 保持入序；选最小两棵时按 (权值, 入序) 全序。
            idx_a, idx_b = self._pick_two_min(forest)
            a = forest[idx_a]
            b = forest[idx_b]
            # 左右位分配（不变量 4）：根权较小者为左；并列时后入森林者为左
            # （即 idx 大者为左——后入森林者）。
            wa = self._tree_weight(a)
            wb = self._tree_weight(b)
            if wa < wb:
                left, right = a, b  # a 根权小 → 左
            elif wb < wa:
                left, right = b, a  # b 根权小 → 左
            else:  # 并列：后入森林者（idx 大者）为左
                # idx_a < idx_b（_pick_two_min 保证）→ b 后入 → b 为左
                left, right = b, a
            inner = _Node(self._tree_weight(left) + self._tree_weight(right))
            inner.left = left
            inner.right = right
            # 从森林摘下 a、b（按 idx 大者先摘以避免 idx 漂移），加入新内部树
            # 新内部树的入序 = 森林中下一个位置（尾接——它是最晚入森林的）。
            new_forest = []
            for i, node in enumerate(forest):
                if i != idx_a and i != idx_b:
                    new_forest.append(node)
            new_forest.append(inner)
            forest = new_forest
            self._size += 1  # 新内部结点 +1（新叶的 +1 在末尾统一计）
        self._forest = forest
        self._root = forest[0] if forest else None
        self._size += 1  # 新叶 +1

    @staticmethod
    def _tree_weight(node: _Node) -> int:
        """树的根权 = 该结点的 key（叶 = 用户权值；内部 = 两子树根权和——
        不变量 3 保证 key 已是子树权和，无需递归）。

        注：内部结点构造时 key 即设为两子树根权和，故根权 = node.key（O(1)）。
        """
        return node.key

    @staticmethod
    def _pick_two_min(forest: list[_Node]) -> tuple[int, int]:
        """从森林中选两棵根权最小的树，返回它们的下标（idx_a 先取、idx_b 后取）。

        全序规则（契约 §2 不变量 4）：按 (根权, 入序) 升序——根权相同时入序早者
        （下标小者）优先被取。返回的两下标：idx_a = 最小权重的树（并列时先入者），
        idx_b = 次小权重的树（并列时后入者）。
        """
        # 枚举 (weight, index) 取最小两个（稳定排序：同权时下标小者优先）
        weighted = [(Huffman._tree_weight(n), i) for i, n in enumerate(forest)]
        weighted.sort()
        return (weighted[0][1], weighted[1][1])

    def contains(self, e: int) -> bool:
        """按**叶权值**匹配（叶 = 用户插入的权值；内部和值结点不是用户数据、
        不参与匹配——不变量 1）：存在值为 e 的叶返回真，否则假；空容器恒假。

        O(n)（全树叶扫描；叶数 = insert 次数 ≤ (size+1)/2）。
        """
        if self._root is None:
            return False
        # 栈式 DFS 扫描全部叶结点
        stack: list[_Node] = [self._root]
        while stack:
            node = stack.pop()
            if node.left is None and node.right is None:
                # 叶结点
                if node.key == e:
                    return True
                continue
            if node.left is not None:
                stack.append(node.left)
            if node.right is not None:
                stack.append(node.right)
        return False

    def size(self) -> int:
        """全部结点个数（叶 + 内部和值结点，不变量 2——与 bst 的「键个数」
        语义不同）。O(1)。
        """
        return self._size

    def empty(self) -> bool:
        """空容器返回真，否则假。O(1)。契约 §2 不变量 5。"""
        return self._size == 0

    def clear(self) -> None:
        """清空全部结点，森林清空，size == 0。O(1)（root/forest 置空 + 计数清零；
        结点由 GC 回收）。
        """
        self._root = None
        self._forest = []
        self._size = 0

    # ---- 惯用别名（契约 §3.1 别名规则：不进入矩阵等价测试的核心断言） ----

    def __iter__(self) -> Iterator[int]:
        """只读迭代：按规范顺序（层序，契约 §5）产出结点权值。

        层序用队列（广度优先）；迭代器只读，不暴露可变内部状态。
        """
        if self._root is None:
            return
        queue: list[_Node] = [self._root]
        while queue:
            node = queue.pop(0)
            yield node.key
            if node.left is not None:
                queue.append(node.left)
            if node.right is not None:
                queue.append(node.right)

    def __len__(self) -> int:
        """惯用别名：len(h) == h.size()（§3.1，非矩阵规范方法）。"""
        return self._size
