"""dslib.binarytree — 裸二叉树（无键值语义、无排序不变量，完全二叉树补位插入
+ 按值删除），dslib 三语言实现之 Python 版。

教材对应（契约 binarytree.md §1）：
  - 严蔚敏《数据结构（C 语言版）》§6.1 二叉树的定义（递归定义、五种基本
    形态）、§6.2 二叉树的性质与存储结构（§6.2.2 顺序存储与二叉链表存储）、
    §6.3 遍历二叉树（先序/中序/后序递归算法——由矩阵保留断言词承载，
    不进公开 API）。
  - 王道《数据结构考研复习指导》（2026 版）第 5 章树与二叉树：5.2.1 二叉树
    的定义及其主要特性、5.2.2 存储结构、5.2.3 遍历。

0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1/§2）：
  教材完全二叉树位序为 1-based（位序 i 的孩子为 2i/2i+1、双亲为 floor(i/2)）；
  本库内部一律 0-based：位序 i 的孩子为 2i+1/2i+2、双亲为 (i-1)//2（整除
  下取）。insert 补位即 0-based 位序 size 起填，erase 末结点即位序 size-1。

裁剪决策（契约 §1「词表缺口与裁剪决策」，本版关键约定）：
  - insert(e) 语义定为「按完全二叉树补位插入」：插入位置取层序遍历遇到的
    第一个空缺子结点位；从空树起逐次补位 ⇒ 树恒为完全二叉树（不变量 4）；
  - erase(e) 按值删除：删层序序列中第一个值为 e 的结点，层序最末结点
    （完全树中必为叶——位序 n 的孩子位序 2n、2n+1 恒大于 n）摘下填补被删位；
    删不存在值抛 dslib.NOT_FOUND（KeyError）；
  - 遍历观测（先序/中序/后序）不走公开 API：由矩阵保留断言词
    assert_preorder/assert_inorder/assert_postorder 承载（FORMAT.md §3，
    runner 统一实现，00-naming §1.6）；层序快照由 assert_items 承载（§5）；
  - find 不提供（无序结构上 find 返回值语义退化，走 contains 谓词）；
  - 值域：结点值为整数（FORMAT.md §2 白名单）。

复杂度表（契约 §4；顺序载体）：
  | 方法     | best | avg      | worst | space | 备注                              |
  |----------|------|----------|-------|-------|-----------------------------------|
  | insert   | O(1) | O(1)     | O(1)  | O(1)  | 顺序载体位序直达（尾接）          |
  | erase    | O(1) | O(n)     | O(n)  | O(1)  | 层序扫描定位 + O(1) 末结点填补    |
  | contains | O(1) | O(n)     | O(n)  | O(1)  | 全树扫描                          |
  | size     | O(1) | O(1)     | O(1)  | O(1)  |                                   |
  | empty    | O(1) | O(1)     | O(1)  | O(1)  |                                   |
  | clear    | O(1) | O(n)     | O(n)  | O(1)  | list.clear 逐元素释放 O(n)        |

存储载体（契约 §1：层序补位 insert 与末结点填补 erase 采用顺序载体最自然，
下标即完全二叉树位序，本实现选定 list 顺序载体；二叉链表/顺序为实现细节，
契约只约束行为）：
  _items[i] 即 0-based 位序 i 的结点值；孩子 2i+1/2i+2、双亲 (i-1)//2。
  完全树恒成立（不变量 4：结点恒占位序 0..size-1，无空洞），全部四种遍历
  快照（层序/先序/中序/后序）可由 runner 对本载体直接递归推演（§5）。

引用语义（契约 §3 Python 条目）：
  Python 对象默认引用语义：赋值（b = a）为别名，不复制；深拷贝须显式
  copy.deepcopy(a)。

契约：spec/containers/binarytree.md @ spec_version 1（SPEC_ID 见类内常量）。
"""

from collections.abc import Iterator
from typing import ClassVar


class BinaryTree:
    """裸二叉树（恒完全二叉树：insert 层序补位 / erase 末结点填补）。

    规范顺序为层序（= 位序正序）；错误码见 spec/errors.json。无唯一性
    不变量（允许同值结点，insert 不查重——与 BST 的 KEY_EXISTS 对照）。
    """

    SPEC_ID: ClassVar[str] = "dslib.binarytree@1"

    def __init__(self) -> None:
        """构造空树（契约 §3：不接受参数；结点用 insert 逐个层序补位构建）。"""
        self._items: list[int] = []

    def insert(self, e: int) -> None:
        """层序补位插入：e 放入位序 size+1（0-based 位序 size）处，size 增 1。

        O(1)（顺序载体位序直达尾接）。无错误路径（接受任意整数结点值，
        允许同值结点，契约 §2 不变量 6）。
        """
        self._items.append(e)

    def erase(self, e: int) -> None:
        """按值删除：删层序序列中第一个值为 e 的结点。

        层序最末结点（位序 size-1，完全树中必为叶——契约 §1 论证）摘下、
        填补被删位；被删结点恰为最末结点则直接摘下；其余结点位序不变，
        树仍为完全二叉树。定位 O(n)（层序扫描）+ 填补 O(1)。

        空树或不存在值为 e 的结点抛 KeyError，消息含 "dslib.NOT_FOUND"
        （errors.json 的 python 列）；先检查后变更（fail before mutate：
        抛错路径下 size 与树结构不变，契约 §2 不变量 5）。
        """
        n = len(self._items)
        if n == 0:
            raise KeyError("dslib.NOT_FOUND: erase from empty binary tree")
        target = -1  # 层序序列中第一个命中位（0-based；哨兵 -1：合法位恒 ≥ 0）
        for i, x in enumerate(self._items):
            if x == e:
                target = i
                break  # 第一个命中即定位（层序确定口径，契约 §2 不变量 4）
        if target == -1:
            raise KeyError("dslib.NOT_FOUND: erase: value not found in binary tree")
        if target == n - 1:
            self._items.pop()  # 恰为最末结点：直接摘下
        else:
            # 末结点值写入被删位、尾位移除——其余位序不变（末结点必为叶，
            # 无子树搬移问题）。
            self._items[target] = self._items[-1]
            self._items.pop()

    def contains(self, e: int) -> bool:
        """树中存在值为 e 的结点返回真，否则假；空树恒假，不抛错。O(n)。

        不区分同值结点个数（谓词，契约 §4 #3）。
        """
        return e in self._items

    def size(self) -> int:
        """结点个数。O(1)。契约 §2 不变量 2 的直接对应物（载体长度）。"""
        return len(self._items)

    def empty(self) -> bool:
        """空树返回真，否则假。O(1)。契约 §2 不变量 3。"""
        return not self._items

    def clear(self) -> None:
        """清空全部结点，size == 0。O(n)（list.clear 逐元素释放，契约 §4 #6）。"""
        self._items.clear()

    # ---- 惯用别名（契约 §3.1 别名规则：不进入矩阵等价测试的核心断言） ----

    def __iter__(self) -> Iterator[int]:
        """只读迭代：按规范顺序（层序，契约 §5）产出结点值。

        迭代器只读，不暴露可变内部状态。
        """
        return iter(list(self._items))

    def __len__(self) -> int:
        """惯用别名：len(t) == t.size()（§3.1，非矩阵规范方法）。"""
        return len(self._items)
