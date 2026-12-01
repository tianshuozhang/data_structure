"""bst 测试：spec/tests/bst.json 矩阵逐 case 转写 + 契约附加用例。

覆盖（契约 §7）：
  - 矩阵 case 1~9：空树构造、乱序插入 → 中序有序性、insert 逐步教学、erase
    三情形（叶/单孩子/双孩子）、find 返回值、contains 两分支、min/max、clear；
  - 矩阵 error case 10~16：KEY_EXISTS×2 + NOT_FOUND×3 + EMPTY×2
    （FORMAT.md §4 门禁：本结构三码全覆盖）；
  - SPEC_ID 对账；引用语义；fail-before-mutate。

注（矩阵缺陷记录——已闭环）：车道会话早期读到 551af05 修复前的旧版
bst.json（case 4 assert_preorder [5,3,9,7] 为后继填位形态）。矩阵已在
551af05 修正为契约规定的直接前驱填位 [5,3,7,9]；本测试自始按契约正确值
转写，现与矩阵一致。
"""

import copy

import pytest

from dslib.bst import BST

ADT = "bst"
SPEC_VERSION = 1


def _dfs(node: object, order: str, out: list[int]) -> None:
    """二叉链结点载体的深度优先遍历（测试辅助，与 runner 同一算法形态）。

    node 为实现内部结点（key/left/right，None = 空子树）。
    """
    if node is None:
        return
    if order == "preorder":
        out.append(node.key)  # type: ignore[attr-defined]
    _dfs(node.left, order, out)  # type: ignore[attr-defined]
    if order == "inorder":
        out.append(node.key)  # type: ignore[attr-defined]
    _dfs(node.right, order, out)  # type: ignore[attr-defined]
    if order == "postorder":
        out.append(node.key)  # type: ignore[attr-defined]


def inorder(t: BST) -> list[int]:
    """中序快照（契约 §5 规范顺序，assert_items/assert_inorder 口径）。

    实现不公开遍历方法——__iter__ 即中序（契约 §5），list(t) 即中序快照。
    """
    return list(t)


def preorder(t: BST) -> list[int]:
    out: list[int] = []
    _dfs(t._root, "preorder", out)
    return out


class TestBSTMatrix:
    """矩阵 case 逐个转写。"""

    def test_case_1_empty_tree(self) -> None:
        """case 1：空树构造 + assert_size/assert_items/assert_inorder([]) + empty。"""
        t = BST()
        assert t.size() == 0
        assert inorder(t) == []
        assert t.empty() is True

    def test_case_2_out_of_order_insert_inorder(self) -> None:
        """case 2：乱序插入 7 键 → 中序严格递增 + 先序树形对账。"""
        t = BST()
        for e in (5, 3, 8, 1, 4, 7, 9):
            t.insert(e)
        assert inorder(t) == [1, 3, 4, 5, 7, 8, 9]
        assert t.size() == 7
        assert preorder(t) == [5, 3, 1, 4, 8, 7, 9]

    def test_case_2b_stepwise_inorder(self) -> None:
        """case 2 的逐步教学形态（契约 §7：每步有序性保持）。"""
        t = BST()
        t.insert(5)
        assert inorder(t) == [5]
        t.insert(3)
        assert inorder(t) == [3, 5]
        t.insert(8)
        assert inorder(t) == [3, 5, 8]
        t.insert(1)
        assert inorder(t) == [1, 3, 5, 8]
        t.insert(4)
        assert inorder(t) == [1, 3, 4, 5, 8]

    def test_case_3_erase_leaf(self) -> None:
        """case 3：erase 叶结点（情形 1：直接摘除）——erase(1)。"""
        t = BST()
        for e in (5, 3, 8, 1, 4):
            t.insert(e)
        t.erase(1)
        assert t.size() == 4
        assert inorder(t) == [3, 4, 5, 8]
        assert preorder(t) == [5, 3, 4, 8]

    def test_case_4_erase_two_children_right_subtree(self) -> None:
        """case 4：erase 双孩子结点（情形 3：直接前驱填位）——erase(8)。

        ops：insert 5,8,3,9,7 → 树 5(3,8(7,9))；erase(8) 双孩子——
        直接前驱 = 左子树（节点 7，叶）最右结点 7 填位 → 5(3,7((),9))。
        """
        t = BST()
        for e in (5, 8, 3, 9, 7):
            t.insert(e)
        t.erase(8)  # 双孩子：直接前驱 7 填位（契约 §4 #2）
        assert t.size() == 4
        assert inorder(t) == [3, 5, 7, 9]
        # 契约推演（前驱填位）：5(3,7((),9))——先序 [5,3,7,9]（矩阵已在
        # 551af05 修正为同一值，见文件头「矩阵缺陷记录——已闭环」）。
        assert preorder(t) == [5, 3, 7, 9]

    def test_case_5_erase_two_children(self) -> None:
        """case 5：erase 双孩子结点（情形 3：直接前驱填位）——erase(3)。

        树 5(3(1,4),8(7,9))：3 双孩子——直接前驱 1（左子树最右）填位。
        """
        t = BST()
        for e in (5, 3, 8, 1, 4, 7, 9):
            t.insert(e)
        t.erase(3)
        assert t.size() == 6
        assert inorder(t) == [1, 4, 5, 7, 8, 9]
        assert preorder(t) == [5, 1, 4, 8, 7, 9]

    def test_case_6_find_and_contains(self) -> None:
        """case 6：find 返回键本身（key-only §4 #3）+ contains 两分支。"""
        t = BST()
        for e in (5, 3, 8):
            t.insert(e)
        assert t.find(3) == 3
        assert t.find(8) == 8
        assert t.find(5) == 5
        assert t.contains(8) is True
        assert t.contains(6) is False

    def test_case_7_contains_on_empty(self) -> None:
        """case 7：空树 contains 恒假，不抛错。"""
        t = BST()
        assert t.contains(7) is False
        assert t.empty() is True

    def test_case_8_min_max(self) -> None:
        """case 8：多结点树的 min/max 返回值。"""
        t = BST()
        for e in (5, 3, 8, 1):
            t.insert(e)
        assert t.min() == 1
        assert t.max() == 8

    def test_case_8b_min_max_single(self) -> None:
        """case 9：单结点树 min == max。"""
        t = BST()
        t.insert(4)
        assert t.min() == 4
        assert t.max() == 4

    def test_case_10_clear_and_reinsert(self) -> None:
        """case 10：clear 后可继续 insert。"""
        t = BST()
        t.insert(5)
        t.insert(3)
        t.clear()
        assert t.size() == 0
        assert inorder(t) == []
        assert t.empty() is True
        t.insert(7)
        assert inorder(t) == [7]
        assert t.size() == 1

    def test_case_11_error_insert_duplicate(self) -> None:
        """case 11：重复键 insert → ValueError（dslib.KEY_EXISTS）。"""
        t = BST()
        t.insert(5)
        with pytest.raises(ValueError, match="dslib.KEY_EXISTS"):
            t.insert(5)
        assert t.size() == 1  # fail before mutate

    def test_case_12_error_insert_duplicate_midpath(self) -> None:
        """case 12：下降路径中途撞重键 → ValueError（dslib.KEY_EXISTS）。"""
        t = BST()
        t.insert(5)
        t.insert(3)
        with pytest.raises(ValueError, match="dslib.KEY_EXISTS"):
            t.insert(5)
        assert t.size() == 2

    def test_case_13_error_erase_empty(self) -> None:
        """case 13：空树 erase → KeyError（dslib.NOT_FOUND）。"""
        t = BST()
        with pytest.raises(KeyError, match="dslib.NOT_FOUND"):
            t.erase(1)
        assert t.size() == 0

    def test_case_14_error_erase_not_found(self) -> None:
        """case 14：非空树 erase 不存在键 → KeyError（dslib.NOT_FOUND）。"""
        t = BST()
        t.insert(5)
        with pytest.raises(KeyError, match="dslib.NOT_FOUND"):
            t.erase(9)
        assert t.size() == 1

    def test_case_15_error_find_not_found(self) -> None:
        """case 15：find 不存在键 → KeyError（dslib.NOT_FOUND，哨兵路径）。"""
        t = BST()
        t.insert(5)
        t.insert(3)
        with pytest.raises(KeyError, match="dslib.NOT_FOUND"):
            t.find(9)
        assert t.size() == 2  # 只读方法：状态不变

    def test_case_16_error_min_empty(self) -> None:
        """case 16a：空树 min → IndexError（dslib.EMPTY）。"""
        t = BST()
        with pytest.raises(IndexError, match="dslib.EMPTY"):
            t.min()

    def test_case_16b_error_max_after_clear(self) -> None:
        """case 16b：clear 后 max → IndexError（dslib.EMPTY）。"""
        t = BST()
        t.insert(5)
        t.max()
        t.clear()
        with pytest.raises(IndexError, match="dslib.EMPTY"):
            t.max()


class TestBSTContract:
    """契约附加用例。"""

    def test_spec_id(self) -> None:
        """SPEC_ID 对账（契约 §6）。"""
        assert BST.SPEC_ID == f"dslib.{ADT}@{SPEC_VERSION}"

    def test_canonical_order_example(self) -> None:
        """契约 §5 示例：insert 5,3,8,1,4 中序 [1,3,4,5,8]、先序 [5,3,1,4,8]；
        erase(3)（双孩子，直接前驱 1 填位）后中序 [1,4,5,8]、先序 [5,1,4,8]。
        """
        t = BST()
        for e in (5, 3, 8, 1, 4):
            t.insert(e)
        assert inorder(t) == [1, 3, 4, 5, 8]
        assert preorder(t) == [5, 3, 1, 4, 8]
        t.erase(3)
        assert inorder(t) == [1, 4, 5, 8]
        assert preorder(t) == [5, 1, 4, 8]

    def test_erase_single_child_shape(self) -> None:
        """删除三情形补全：单孩子——孩子顶替（王道 5.4.1 情形 2）。

        树 5(3(1,()),())→ erase(3)：3 只有左孩子 1 → 1 顶替。
        """
        t = BST()
        for e in (5, 3, 1):
            t.insert(e)  # 5(3(1,()),())
        t.erase(3)
        assert preorder(t) == [5, 1]
        assert inorder(t) == [1, 5]

    def test_erase_root_two_children(self) -> None:
        """双孩子删根：直接前驱填位到根。"""
        t = BST()
        for e in (5, 3, 8):
            t.insert(e)
        t.erase(5)  # 根双孩子：直接前驱 3 填根
        assert preorder(t) == [3, 8]
        assert inorder(t) == [3, 8]

    def test_insert_key_exists_keeps_state(self) -> None:
        """fail before mutate（不变量 5）：KEY_EXISTS 抛错后树结构不变。"""
        t = BST()
        for e in (5, 3, 8, 1):
            t.insert(e)
        with pytest.raises(ValueError, match="dslib.KEY_EXISTS"):
            t.insert(3)
        assert t.size() == 4
        assert inorder(t) == [1, 3, 5, 8]

    def test_inorder_strictly_increasing(self) -> None:
        """不变量 1 推论：乱序插入后中序严格递增。"""
        t = BST()
        for e in (7, 2, 9, 4, 1, 8, 6, 3):
            t.insert(e)
        seq = inorder(t)
        assert seq == sorted(seq)
        assert len(set(seq)) == len(seq)  # 严格递增（无重复）


class TestBSTReferenceSemantics:
    """引用语义（契约 §3 Python 条目）。"""

    def test_alias_is_reference(self) -> None:
        t = BST()
        b = t
        b.insert(1)
        assert t.size() == 1
        assert t is b

    def test_deepcopy_is_independent(self) -> None:
        t = BST()
        for e in (5, 3, 8):
            t.insert(e)
        b = copy.deepcopy(t)
        assert b is not t
        assert inorder(b) == [3, 5, 8]
        b.insert(9)
        assert t.size() == 3
        assert b.size() == 4
        t.erase(5)
        assert inorder(b) == [3, 5, 8, 9]  # 副本不受原树删除影响

    def test_initial_state(self) -> None:
        t = BST()
        assert t.size() == 0
        assert t.empty() is True
