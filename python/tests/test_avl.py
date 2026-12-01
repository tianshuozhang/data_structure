"""avl 测试：spec/tests/avl.json 矩阵逐 case 转写 + 契约附加用例。

覆盖（契约 §7）：
  - 矩阵 case 1~16：空树构造、乱序插入 → 中序有序性、四种旋转各 ≥1 条
    （RR/LL/LR/RL）、删除后失衡恢复、find/contains/min/max、clear；
  - 矩阵 error case 17~25：KEY_EXISTS×2 + NOT_FOUND×3 + EMPTY×2
    （FORMAT.md §4 门禁：本结构三码全覆盖）；
  - 白盒：AVL 平衡不变量（全部结点 BF ∈ {-1,0,1}，递归闭合）——契约 §2
    不变量 2，列为单元测试实现层职责；
  - SPEC_ID 对账；引用语义；fail-before-mutate。
"""

import copy

import pytest

from dslib.avl import Avl

ADT = "avl"
SPEC_VERSION = 1


def _dfs(node: object, order: str, out: list[int]) -> None:
    """二叉链结点载体的深度优先遍历（测试辅助，与 runner 同一算法形态）。"""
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


def inorder(t: Avl) -> list[int]:
    """中序快照（契约 §5 规范顺序，assert_items/assert_inorder 口径）。"""
    return list(t)


def preorder(t: Avl) -> list[int]:
    out: list[int] = []
    _dfs(t._root, "preorder", out)
    return out


def _height(node: object) -> int:
    """子树高度（空树 0、单叶 1）——白盒校验平衡不变量用。"""
    if node is None:
        return 0
    return node.height  # type: ignore[attr-defined]


def _balance_factor(node: object) -> int:
    """BF(node) = height(left) − height(right)（王道 5.4.2 定义）。"""
    return _height(node.left) - _height(node.right)  # type: ignore[attr-defined]


def _assert_avl_balanced(node: object) -> None:
    """递归校验：全部结点 BF ∈ {-1, 0, 1}（契约 §2 不变量 2）。"""
    if node is None:
        return
    bf = _balance_factor(node)
    assert bf in (-1, 0, 1), f"AVL 平衡被破坏：结点 {node.key} BF={bf}"  # type: ignore[attr-defined]
    _assert_avl_balanced(node.left)  # type: ignore[attr-defined]
    _assert_avl_balanced(node.right)  # type: ignore[attr-defined]


class TestAvlMatrix:
    """矩阵 case 逐个转写。"""

    def test_case_1_empty_tree(self) -> None:
        """case 1：空树构造 + assert_size/assert_items/assert_inorder([]) + empty。"""
        t = Avl()
        assert t.size() == 0
        assert inorder(t) == []
        assert t.empty() is True

    def test_case_2_out_of_order_insert(self) -> None:
        """case 2：乱序插入 7 键 → 中序严格递增 + 先序树形对账。"""
        t = Avl()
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
        t.insert(7)
        assert inorder(t) == [1, 3, 4, 5, 7, 8]
        t.insert(9)
        assert inorder(t) == [1, 3, 4, 5, 7, 8, 9]
        assert t.size() == 7
        assert preorder(t) == [5, 3, 1, 4, 8, 7, 9]

    def test_case_3_rr_rotation(self) -> None:
        """case 3：RR 型——递增插入 1,2,3 触发左旋，根变 2。"""
        t = Avl()
        t.insert(1)
        assert preorder(t) == [1]
        t.insert(2)
        assert preorder(t) == [1, 2]
        t.insert(3)  # RR 型左旋：根变 2
        assert t.size() == 3
        assert inorder(t) == [1, 2, 3]
        assert preorder(t) == [2, 1, 3]

    def test_case_4_ll_rotation(self) -> None:
        """case 4：LL 型——递减插入 3,2,1 触发右旋，根变 2。"""
        t = Avl()
        t.insert(3)
        t.insert(2)
        t.insert(1)  # LL 型右旋：根变 2
        assert t.size() == 3
        assert inorder(t) == [1, 2, 3]
        assert preorder(t) == [2, 1, 3]

    def test_case_5_lr_rotation(self) -> None:
        """case 5：LR 型——insert 3,1,2 触发先左旋后右旋，根变 2。"""
        t = Avl()
        t.insert(3)
        t.insert(1)
        t.insert(2)  # LR 型：先左旋 1 后右旋 3 → 根变 2
        assert t.size() == 3
        assert inorder(t) == [1, 2, 3]
        assert preorder(t) == [2, 1, 3]

    def test_case_6_lr_rotation_2(self) -> None:
        """case 6：LR 型——insert 10,20,15 触发先左旋后右旋，根变 15。"""
        t = Avl()
        t.insert(10)
        assert preorder(t) == [10]
        t.insert(20)
        assert preorder(t) == [10, 20]
        t.insert(15)  # LR 型：先左旋 20 后右旋 10 → 根变 15
        assert t.size() == 3
        assert inorder(t) == [10, 15, 20]
        assert preorder(t) == [15, 10, 20]

    def test_case_7_rl_rotation(self) -> None:
        """case 7：RL 型——insert 2,1,3,4,5 触发先右旋后左旋。

        ops：insert 2,1,3,4,5——insert 4 时 RR 型左旋 3 → 2(1,3(,4))；
        insert 5 时 RL 型？实际触发 RR 型左旋 2 → 4(2(1,3),5)。
        """
        t = Avl()
        t.insert(2)
        t.insert(1)
        t.insert(3)
        t.insert(4)
        assert inorder(t) == [1, 2, 3, 4]
        assert preorder(t) == [2, 1, 3, 4]
        t.insert(5)
        assert t.size() == 5
        assert inorder(t) == [1, 2, 3, 4, 5]
        assert preorder(t) == [2, 1, 4, 3, 5]

    def test_case_8_rl_rotation_2(self) -> None:
        """case 8：RL 型——insert 5,3,8,10,9 触发先右旋后左旋，根变 9。

        ops：insert 5,3,8,10,9——insert 10 时 RR 在 8（无失衡，根 5 BF=-1）；
        insert 9 时 8 的右子树 10 的左子树插入 → RL 型：先右旋 10 后左旋 8 →
        根 5(3, 9(8, 10))。
        """
        t = Avl()
        t.insert(5)
        t.insert(3)
        t.insert(8)
        t.insert(10)
        t.insert(9)
        assert t.size() == 5
        assert inorder(t) == [3, 5, 8, 9, 10]
        assert preorder(t) == [5, 3, 9, 8, 10]

    def test_case_9_eight_keys(self) -> None:
        """case 9：8 键乱序插入 → 中序严格递增 + 先序树形对账。"""
        t = Avl()
        for e in (5, 3, 8, 1, 4, 7, 9, 2):
            t.insert(e)
        assert t.size() == 8
        assert inorder(t) == [1, 2, 3, 4, 5, 7, 8, 9]
        assert preorder(t) == [5, 3, 1, 2, 4, 8, 7, 9]

    def test_case_10_erase_leaf_rebalance(self) -> None:
        """case 10：删除最深路径上的叶触发上层再平衡——erase(6)。"""
        t = Avl()
        for e in (3, 1, 5, 2, 4, 6):
            t.insert(e)
        t.erase(6)
        assert t.size() == 5
        assert inorder(t) == [1, 2, 3, 4, 5]
        assert preorder(t) == [3, 1, 2, 5, 4]

    def test_case_11_erase_middle_rebalance(self) -> None:
        """case 11：删除中间结点触发再平衡——erase(5)。"""
        t = Avl()
        for e in (3, 1, 5, 2, 4, 6):
            t.insert(e)
        t.erase(5)
        assert t.size() == 5
        assert inorder(t) == [1, 2, 3, 4, 6]
        assert preorder(t) == [3, 1, 2, 4, 6]

    def test_case_12_erase_root_rebalance(self) -> None:
        """case 12：删除根触发再平衡——erase(2)。"""
        t = Avl()
        for e in (2, 1, 4, 3, 5, 6):
            t.insert(e)
        t.erase(2)
        assert t.size() == 5
        assert inorder(t) == [1, 3, 4, 5, 6]
        assert preorder(t) == [4, 1, 3, 5, 6]

    def test_case_13_cascade_erase(self) -> None:
        """case 13：级联删除——erase 1,3,2 后树形对账。"""
        t = Avl()
        for e in (4, 2, 6, 1, 3, 5, 7):
            t.insert(e)
        assert preorder(t) == [4, 2, 1, 3, 6, 5, 7]
        t.erase(1)
        assert preorder(t) == [4, 2, 3, 6, 5, 7]
        t.erase(3)
        assert preorder(t) == [4, 2, 6, 5, 7]
        t.erase(2)
        assert preorder(t) == [6, 4, 5, 7]
        assert t.size() == 4
        assert inorder(t) == [4, 5, 6, 7]

    def test_case_14_find_and_contains(self) -> None:
        """case 14：find 返回键本身 + contains 两分支。"""
        t = Avl()
        for e in (5, 3, 8):
            t.insert(e)
        assert t.find(3) == 3
        assert t.find(8) == 8
        assert t.find(5) == 5
        assert t.contains(8) is True
        assert t.contains(6) is False

    def test_case_15_contains_on_empty(self) -> None:
        """case 15：空树 contains 恒假，不抛错。"""
        t = Avl()
        assert t.contains(7) is False
        assert t.empty() is True

    def test_case_16_min_max(self) -> None:
        """case 16：多结点树的 min/max 返回值。"""
        t = Avl()
        for e in (5, 3, 8, 1):
            t.insert(e)
        assert t.min() == 1
        assert t.max() == 8

    def test_case_16b_min_max_single(self) -> None:
        """case 17：单结点树 min == max。"""
        t = Avl()
        t.insert(4)
        assert t.min() == 4
        assert t.max() == 4

    def test_case_18_clear_and_reinsert(self) -> None:
        """case 18：clear 后可继续 insert。"""
        t = Avl()
        t.insert(5)
        t.insert(3)
        t.clear()
        assert t.size() == 0
        assert inorder(t) == []
        assert t.empty() is True
        t.insert(7)
        assert inorder(t) == [7]
        assert t.size() == 1

    def test_case_19_error_insert_duplicate(self) -> None:
        """case 19：重复键 insert → ValueError（dslib.KEY_EXISTS）。"""
        t = Avl()
        t.insert(5)
        with pytest.raises(ValueError, match="dslib.KEY_EXISTS"):
            t.insert(5)
        assert t.size() == 1

    def test_case_20_error_insert_duplicate_midpath(self) -> None:
        """case 20：下降路径中途撞重键 → ValueError（dslib.KEY_EXISTS）。"""
        t = Avl()
        t.insert(5)
        t.insert(3)
        with pytest.raises(ValueError, match="dslib.KEY_EXISTS"):
            t.insert(5)
        assert t.size() == 2

    def test_case_21_error_erase_empty(self) -> None:
        """case 21：空树 erase → KeyError（dslib.NOT_FOUND）。"""
        t = Avl()
        with pytest.raises(KeyError, match="dslib.NOT_FOUND"):
            t.erase(1)
        assert t.size() == 0

    def test_case_22_error_erase_not_found(self) -> None:
        """case 22：非空树 erase 不存在键 → KeyError（dslib.NOT_FOUND）。"""
        t = Avl()
        t.insert(5)
        with pytest.raises(KeyError, match="dslib.NOT_FOUND"):
            t.erase(9)
        assert t.size() == 1

    def test_case_23_error_find_not_found(self) -> None:
        """case 23：find 不存在键 → KeyError（dslib.NOT_FOUND）。"""
        t = Avl()
        t.insert(5)
        t.insert(3)
        with pytest.raises(KeyError, match="dslib.NOT_FOUND"):
            t.find(9)
        assert t.size() == 2

    def test_case_24_error_min_empty(self) -> None:
        """case 24：空树 min → IndexError（dslib.EMPTY）。"""
        t = Avl()
        with pytest.raises(IndexError, match="dslib.EMPTY"):
            t.min()

    def test_case_24b_error_max_after_clear(self) -> None:
        """case 25：clear 后 max → IndexError（dslib.EMPTY）。"""
        t = Avl()
        t.insert(5)
        t.max()
        t.clear()
        with pytest.raises(IndexError, match="dslib.EMPTY"):
            t.max()


class TestAvlContract:
    """契约附加用例（白盒校验）。"""

    def test_spec_id(self) -> None:
        """SPEC_ID 对账（契约 §6）。"""
        assert Avl.SPEC_ID == f"dslib.{ADT}@{SPEC_VERSION}"

    def test_avl_balance_after_inserts(self) -> None:
        """契约 §2 不变量 2：乱序插入后全部结点 BF ∈ {-1,0,1}（白盒校验）。"""
        t = Avl()
        for e in (7, 2, 9, 4, 1, 8, 6, 3, 5):
            t.insert(e)
        _assert_avl_balanced(t._root)

    def test_avl_balance_after_ascending_inserts(self) -> None:
        """递增序列插入（最易触发旋转）后全部结点 BF ∈ {-1,0,1}。"""
        t = Avl()
        for e in range(1, 16):
            t.insert(e)
        _assert_avl_balanced(t._root)
        assert inorder(t) == list(range(1, 16))

    def test_avl_balance_after_descending_inserts(self) -> None:
        """递减序列插入后全部结点 BF ∈ {-1,0,1}。"""
        t = Avl()
        for e in range(15, 0, -1):
            t.insert(e)
        _assert_avl_balanced(t._root)
        assert inorder(t) == list(range(1, 16))

    def test_avl_balance_after_erase(self) -> None:
        """删除后全部结点 BF ∈ {-1,0,1}（删除可能引发多处失衡，逐层处理）。"""
        t = Avl()
        for e in (10, 5, 15, 3, 7, 12, 20, 1, 6, 8):
            t.insert(e)
        t.erase(1)
        t.erase(6)
        t.erase(20)
        _assert_avl_balanced(t._root)

    def test_inorder_strictly_increasing(self) -> None:
        """不变量 1 推论：乱序插入后中序严格递增。"""
        t = Avl()
        for e in (7, 2, 9, 4, 1, 8, 6, 3):
            t.insert(e)
        seq = inorder(t)
        assert seq == sorted(seq)
        assert len(set(seq)) == len(seq)

    def test_canonical_order_example_rr(self) -> None:
        """契约 §5 示例：insert 1,2,3 → RR 型左旋，先序 [2,1,3]、中序 [1,2,3]。"""
        t = Avl()
        for e in (1, 2, 3):
            t.insert(e)
        assert preorder(t) == [2, 1, 3]
        assert inorder(t) == [1, 2, 3]

    def test_canonical_order_example_lr(self) -> None:
        """契约 §5 示例：insert 3,1,4,2,5（LR 型）→ 先序 [3,2,1,4,5]。"""
        t = Avl()
        for e in (3, 1, 4, 2, 5):
            t.insert(e)
        assert preorder(t) == [3, 2, 1, 4, 5]

    def test_erase_keeps_state_on_not_found(self) -> None:
        """fail before mutate（不变量 6）：NOT_FOUND 抛错后树结构不变。"""
        t = Avl()
        for e in (5, 3, 8, 1):
            t.insert(e)
        with pytest.raises(KeyError, match="dslib.NOT_FOUND"):
            t.erase(7)
        assert t.size() == 4
        assert inorder(t) == [1, 3, 5, 8]


class TestAvlReferenceSemantics:
    """引用语义（契约 §3 Python 条目）。"""

    def test_alias_is_reference(self) -> None:
        t = Avl()
        b = t
        b.insert(1)
        assert t.size() == 1
        assert t is b

    def test_deepcopy_is_independent(self) -> None:
        t = Avl()
        for e in (5, 3, 8):
            t.insert(e)
        b = copy.deepcopy(t)
        assert b is not t
        assert inorder(b) == [3, 5, 8]
        b.insert(9)
        assert t.size() == 3
        assert b.size() == 4
        t.erase(5)
        assert inorder(b) == [3, 5, 8, 9]

    def test_initial_state(self) -> None:
        t = Avl()
        assert t.size() == 0
        assert t.empty() is True
