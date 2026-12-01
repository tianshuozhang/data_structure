"""binarytree 测试：spec/tests/binarytree.json 矩阵逐 case 转写 + 契约附加用例。

覆盖（契约 §7）：
  - 矩阵 case 1~10：空树构造 + insert 逐个补位的四断言对账（层序
    assert_items + assert_preorder/assert_inorder/assert_postorder）+ erase
    三情形（删中间/删末结点/删根）+ contains 两分支 + clear；
  - 矩阵 error case 11~12：NOT_FOUND×2（FORMAT.md §4 门禁）；
  - SPEC_ID 对账；引用语义；fail-before-mutate。

遍历快照（先/中/后序）由测试辅助函数对实现内部载体（完全二叉树顺序表示）
递归推演——与矩阵保留断言词同一算法形态（FORMAT.md §3：断言词由 runner
统一实现，不进入实现公开 API，00-naming §1.6）。
"""

import copy

import pytest

from dslib.binarytree import BinaryTree

ADT = "binarytree"
SPEC_VERSION = 1


def _dfs(items: list[int], i: int, order: str, out: list[int]) -> None:
    """完全二叉树数组载体的深度优先遍历（测试辅助，与 runner 同一算法形态）。

    i 为 0-based 位序（孩子 2i+1/2i+2）。order = "preorder"/"inorder"/
    "postorder"。
    """
    n = len(items)
    if i >= n:
        return
    if order == "preorder":
        out.append(items[i])
    _dfs(items, 2 * i + 1, order, out)
    if order == "inorder":
        out.append(items[i])
    _dfs(items, 2 * i + 2, order, out)
    if order == "postorder":
        out.append(items[i])


def levelorder(t: BinaryTree) -> list[int]:
    """层序快照（契约 §5 规范顺序，assert_items 口径）。

    实现不公开 get_at（词表内无此方法）——__iter__ 即层序（契约 §5：可迭代
    构造按规范顺序产出），list(t) 即层序快照。
    """
    return list(t)


def preorder(t: BinaryTree) -> list[int]:
    out: list[int] = []
    _dfs(t._items, 0, "preorder", out)
    return out


def inorder(t: BinaryTree) -> list[int]:
    out: list[int] = []
    _dfs(t._items, 0, "inorder", out)
    return out


def postorder(t: BinaryTree) -> list[int]:
    out: list[int] = []
    _dfs(t._items, 0, "postorder", out)
    return out


class TestBinaryTreeMatrix:
    """矩阵 case 逐个转写。"""

    def test_case_1_empty_tree(self) -> None:
        """case 1：空树构造 + assert_size/assert_items([]) + empty。"""
        t = BinaryTree()
        assert t.size() == 0
        assert levelorder(t) == []
        assert t.empty() is True

    def test_case_2_single_node_four_snapshots(self) -> None:
        """case 2：单结点树的四种快照全 [1]。"""
        t = BinaryTree()
        t.insert(1)
        assert t.size() == 1
        assert levelorder(t) == [1]
        assert preorder(t) == [1]
        assert inorder(t) == [1]
        assert postorder(t) == [1]
        assert t.empty() is False

    def test_case_3_five_nodes_cross_level(self) -> None:
        """case 3：5 结点跨层树（3 层）的四快照对账。"""
        t = BinaryTree()
        for e in (1, 2, 3, 4, 5):
            t.insert(e)
        assert t.size() == 5
        assert levelorder(t) == [1, 2, 3, 4, 5]
        assert preorder(t) == [1, 2, 4, 5, 3]
        assert inorder(t) == [4, 2, 5, 1, 3]
        assert postorder(t) == [4, 5, 2, 3, 1]
        assert t.empty() is False

    def test_case_4_three_nodes(self) -> None:
        """case 4：3 结点树（根 + 两叶）的四快照对账。"""
        t = BinaryTree()
        for e in (1, 2, 3):
            t.insert(e)
        assert levelorder(t) == [1, 2, 3]
        assert preorder(t) == [1, 2, 3]
        assert inorder(t) == [2, 1, 3]
        assert postorder(t) == [2, 3, 1]

    def test_case_5_four_nodes(self) -> None:
        """case 5：4 结点树（根 + 左右子各挂左叶）的四快照对账。"""
        t = BinaryTree()
        for e in (1, 2, 3, 4):
            t.insert(e)
        assert t.size() == 4
        assert levelorder(t) == [1, 2, 3, 4]
        assert preorder(t) == [1, 2, 4, 3]
        assert inorder(t) == [4, 2, 1, 3]
        assert postorder(t) == [4, 2, 3, 1]

    def test_case_6_erase_middle_node(self) -> None:
        """case 6：删中间结点（末结点填补）——erase(3)。"""
        t = BinaryTree()
        for e in (1, 2, 3, 4):
            t.insert(e)
        t.erase(3)  # 层序首命中位 2；末结点 4 填补
        assert t.size() == 3
        assert levelorder(t) == [1, 2, 4]
        assert preorder(t) == [1, 2, 4]
        assert inorder(t) == [2, 1, 4]
        assert postorder(t) == [2, 4, 1]

    def test_case_7_erase_last_node(self) -> None:
        """case 7：删层序最末结点（直接摘下）——erase(3)。"""
        t = BinaryTree()
        for e in (1, 2, 3):
            t.insert(e)
        t.erase(3)  # 恰为末结点：直接摘下
        assert t.size() == 2
        assert levelorder(t) == [1, 2]
        assert preorder(t) == [1, 2]
        assert inorder(t) == [2, 1]
        assert postorder(t) == [2, 1]

    def test_case_8_erase_root(self) -> None:
        """case 8：删根（末结点填补到根位）。"""
        t = BinaryTree()
        for e in (1, 2, 3, 4):
            t.insert(e)
        t.erase(1)  # 根被删；末结点 4 填补根位
        assert t.size() == 3
        assert levelorder(t) == [4, 2, 3]
        assert preorder(t) == [4, 2, 3]
        assert inorder(t) == [2, 4, 3]
        assert postorder(t) == [2, 3, 4]

    def test_case_9_contains(self) -> None:
        """case 9：contains 真假两分支（含同值结点）。"""
        t = BinaryTree()
        for e in (1, 2, 2):
            t.insert(e)  # 同值结点允许并存（不变量 6）
        assert t.contains(2) is True
        assert t.contains(3) is False
        assert t.contains(1) is True

    def test_case_10_contains_on_empty(self) -> None:
        """case 10：空树 contains 恒假，不抛错。"""
        t = BinaryTree()
        assert t.contains(7) is False
        assert t.empty() is True

    def test_case_10b_clear_and_reinsert(self) -> None:
        """case 10（后半）：clear 后可继续 insert（回到空树补位）。"""
        t = BinaryTree()
        t.insert(5)
        t.insert(6)
        t.clear()
        assert t.size() == 0
        assert levelorder(t) == []
        assert t.empty() is True
        t.insert(7)
        assert t.size() == 1
        assert levelorder(t) == [7]

    def test_case_11_error_erase_empty(self) -> None:
        """case 11：空树 erase → KeyError（dslib.NOT_FOUND）。"""
        t = BinaryTree()
        with pytest.raises(KeyError, match="dslib.NOT_FOUND"):
            t.erase(1)
        assert t.size() == 0  # fail before mutate

    def test_case_12_error_erase_not_found(self) -> None:
        """case 12：非空树 erase 不存在值 → KeyError（dslib.NOT_FOUND）。"""
        t = BinaryTree()
        t.insert(1)
        t.insert(2)
        with pytest.raises(KeyError, match="dslib.NOT_FOUND"):
            t.erase(9)
        assert t.size() == 2
        assert levelorder(t) == [1, 2]

    def test_case_13_error_erase_repeated_value(self) -> None:
        """补充：同值结点的 erase 口径——删层序第一个（不变量 4/6）。"""
        t = BinaryTree()
        for e in (1, 2, 2, 3):
            t.insert(e)  # 层序 [1,2,2,3]：位序 1、2 同值 2
        t.erase(2)  # 删位序 1（层序第一个 2）；末结点 3 填补
        assert levelorder(t) == [1, 3, 2]


class TestBinaryTreeContract:
    """契约附加用例。"""

    def test_spec_id(self) -> None:
        """SPEC_ID 对账（契约 §6）。"""
        assert BinaryTree.SPEC_ID == f"dslib.{ADT}@{SPEC_VERSION}"

    def test_duplicate_insert_no_key_exists(self) -> None:
        """契约 §2 不变量 6：insert 不查重、不抛 KEY_EXISTS（与 BST 对照）。"""
        t = BinaryTree()
        t.insert(1)
        t.insert(1)
        assert t.size() == 2

    def test_canonical_order_example(self) -> None:
        """契约 §5 示例：insert 1..4 后四快照；erase(1) 后四快照。"""
        t = BinaryTree()
        for e in (1, 2, 3, 4):
            t.insert(e)
        assert levelorder(t) == [1, 2, 3, 4]
        assert preorder(t) == [1, 2, 4, 3]
        assert inorder(t) == [4, 2, 1, 3]
        assert postorder(t) == [4, 2, 3, 1]
        t.erase(1)
        assert levelorder(t) == [4, 2, 3]
        assert preorder(t) == [4, 2, 3]
        assert inorder(t) == [2, 4, 3]
        assert postorder(t) == [2, 3, 4]

    def test_invariant_complete_tree_shape(self) -> None:
        """契约 §2 不变量 4：任意 insert/erase 序列后树恒为完全二叉树
        （层序快照长度 == size，无空洞由构造保证）。"""
        t = BinaryTree()
        for e in (5, 3, 8, 1, 9, 2):
            t.insert(e)
        t.erase(3)
        t.erase(9)
        assert t.size() == 4
        assert len(levelorder(t)) == t.size()


class TestBinaryTreeReferenceSemantics:
    """引用语义（契约 §3 Python 条目）。"""

    def test_alias_is_reference(self) -> None:
        t = BinaryTree()
        b = t
        b.insert(1)
        assert t.size() == 1
        assert t is b

    def test_deepcopy_is_independent(self) -> None:
        t = BinaryTree()
        for e in (1, 2, 3):
            t.insert(e)
        b = copy.deepcopy(t)
        assert b is not t
        assert levelorder(b) == [1, 2, 3]
        b.insert(4)
        assert t.size() == 3
        assert b.size() == 4
        t.erase(1)
        assert b.size() == 4  # 副本不受原树删除影响

    def test_initial_state(self) -> None:
        t = BinaryTree()
        assert t.size() == 0
        assert t.empty() is True
