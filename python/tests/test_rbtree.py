"""rbtree 测试：spec/tests/rbtree.json 矩阵逐 case 转写 + 契约附加用例。

覆盖（契约 §7）：
  - 矩阵 case 1~16：空树构造、单键染红+根染黑、叔红共染、叔黑旋转、
    递增 7 键成体系、杂乱 8 键、erase 修复（删根/删中间）、find/contains、
    min/max、clear；
  - 矩阵 error case 17~24：KEY_EXISTS×2 + NOT_FOUND×3 + EMPTY×2
    （FORMAT.md §4 门禁全覆盖）；
  - 白盒：红黑五性质（根黑、NIL 黑、不红红、黑路同、非红即黑）——契约 §2
    不变量 2，列为单元测试实现层职责；
  - SPEC_ID 对账；引用语义；fail-before-mutate。

注（矩阵缺陷记录——上报待编排者裁定）：
  case 12（erase 5 后 assert_preorder）矩阵预期 [10,25,20,30]，但按契约
  §4 方法 2 的 CLRS RB-DELETE-FIXUP（双黑修复）推演应为 [25,10,20,30]：
  删黑叶 5 触发双黑，兄弟 25 红旋转 + 兄弟黑全黑侄上溯，最终 25 上抬为根。
  WP-T4b 模拟器（.cac/wp-t4b-sim/sim11.ps1）的 RB-Delete-Fixup 以
  `while ($x -and ...)` 跳过 x=$null（NIL 双重黑）的修复——与契约不符。
  本实现按契约实现（CLRS 修复），case 12 矩阵值待编排者裁定后同步。
  下方 test_case_12 以 xfail 锁定该差异（契约值见 test_case_12_contract_value）。
"""

import copy

import pytest

from dslib.rbtree import RbTree

ADT = "rbtree"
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


def inorder(t: RbTree) -> list[int]:
    """中序快照（契约 §5 规范顺序）。"""
    return list(t)


def preorder(t: RbTree) -> list[int]:
    out: list[int] = []
    _dfs(t._root, "preorder", out)
    return out


# ---- 红黑性质白盒校验工具（契约 §2 不变量 2 五条性质）----


def _color_of(node: object) -> str:
    """结点颜色；None（NIL）视为黑（性质 3）。"""
    if node is None:
        return "BLACK"
    return node.color  # type: ignore[attr-defined]


def _assert_rb_properties(root: object) -> None:
    """红黑五性质白盒校验（契约 §2 不变量 2）。

    性质 1（非红即黑）、2（根黑）、3（NIL 黑）、4（不红红）、5（黑路同）。
    递归扫描全树，任一性质被破坏即断言失败。
    """
    # 性质 2：根黑
    if root is None:
        return  # 空树性质自动成立
    assert _color_of(root) == "BLACK", f"性质 2 破坏：根 {root.key} 非黑"  # type: ignore[attr-defined]

    def check(node: object) -> int:
        """递归校验性质 1/3/4/5，返回该结点的黑高（到 NIL 的黑结点数，
        含 NIL 自身——性质 5 的口径）。
        """
        if node is None:
            return 1  # NIL 黑（性质 3）：黑高 1
        # 性质 1：非红即黑
        c = _color_of(node)
        assert c in ("RED", "BLACK"), f"性质 1 破坏：结点 {node.key} 颜色 {c}"  # type: ignore[attr-defined]
        # 性质 4：红结点的两个孩子必为黑（不红红）
        if c == "RED":
            lc = _color_of(node.left)  # type: ignore[attr-defined]
            rc = _color_of(node.right)  # type: ignore[attr-defined]
            assert lc == "BLACK", f"性质 4 破坏：红结点 {node.key} 左孩子非黑"  # type: ignore[attr-defined]
            assert rc == "BLACK", f"性质 4 破坏：红结点 {node.key} 右孩子非黑"  # type: ignore[attr-defined]
        # 性质 5：左右黑高相同
        lh = check(node.left)  # type: ignore[attr-defined]
        rh = check(node.right)  # type: ignore[attr-defined]
        assert lh == rh, (
            f"性质 5 破坏：结点 {node.key} 左黑高 {lh} != 右黑高 {rh}"  # type: ignore[attr-defined]
        )
        # 黑高 = 子树黑高 +（本结点为黑则 +1）
        return lh + (1 if c == "BLACK" else 0)

    check(root)


class TestRbTreeMatrix:
    """矩阵 case 逐个转写。"""

    def test_case_1_empty_tree(self) -> None:
        """case 1：空树构造 + assert_size/assert_items/assert_inorder([]) + empty。"""
        t = RbTree()
        assert t.size() == 0
        assert inorder(t) == []
        assert t.empty() is True

    def test_case_2_single_key(self) -> None:
        """case 2：单键插入——新结点染红后根染黑，先序 [5]、中序 [5]、empty 假。"""
        t = RbTree()
        t.insert(5)
        assert preorder(t) == [5]
        assert t.size() == 1
        assert inorder(t) == [5]
        assert t.empty() is False

    def test_case_3_two_keys(self) -> None:
        """case 3：两键插入——父黑无修复，先序 [10,20]。"""
        t = RbTree()
        t.insert(10)
        t.insert(20)
        assert t.size() == 2
        assert inorder(t) == [10, 20]
        assert preorder(t) == [10, 20]

    def test_case_4_three_keys_no_rotation(self) -> None:
        """case 4：三键 10,5,30——父黑无修复，先序 [10,5,30]。"""
        t = RbTree()
        t.insert(10)
        t.insert(5)
        t.insert(30)
        assert t.size() == 3
        assert inorder(t) == [5, 10, 30]
        assert preorder(t) == [10, 5, 30]

    def test_case_5_uncle_red_recolor(self) -> None:
        """case 5：叔红共染——insert 10,5,30,25，叔 5 红时无旋转变色。

        ops：insert 10,5,30,25——25 是 30 的左孩子，父 30 红，叔 5 红 → 叔红
        共染：30/5 变黑、10 变红，根染黑。树 10(B, 5(B), 30(B, 25(R)))。
        """
        t = RbTree()
        t.insert(10)
        t.insert(5)
        t.insert(30)
        t.insert(25)
        assert t.size() == 4
        assert inorder(t) == [5, 10, 25, 30]
        assert preorder(t) == [10, 5, 30, 25]

    def test_case_6_uncle_red_recolor_2(self) -> None:
        """case 6：叔红共染——insert 10,5,30,20，叔 5 红时变色。"""
        t = RbTree()
        t.insert(10)
        t.insert(5)
        t.insert(30)
        t.insert(20)
        assert t.size() == 4
        assert inorder(t) == [5, 10, 20, 30]
        assert preorder(t) == [10, 5, 30, 20]

    def test_case_7_rotate(self) -> None:
        """case 7：叔黑旋转——insert 10,5,30,20,25，叔黑 LR/RL 型旋转。

        ops：insert 10,5,30,20,25——20 叔红共染（5 红），25 时父 20 红、叔 NIL
        黑 → RL 型旋转：先右旋 20 后左旋 30 → 根 10(B, 5(B), 25(R, 20(B), 30(B)))。
        """
        t = RbTree()
        t.insert(10)
        t.insert(5)
        t.insert(30)
        t.insert(20)
        t.insert(25)
        assert t.size() == 5
        assert inorder(t) == [5, 10, 20, 25, 30]
        assert preorder(t) == [10, 5, 25, 20, 30]

    def test_case_8_ascending_seven(self) -> None:
        """case 8：递增 7 键成体系插入——多次叔红共染 + 旋转。

        ops：insert 1..7——CLRS 口径下先序 [2,1,4,3,6,5,7]、中序 [1..7]。
        """
        t = RbTree()
        for e in range(1, 8):
            t.insert(e)
        assert t.size() == 7
        assert inorder(t) == [1, 2, 3, 4, 5, 6, 7]
        assert preorder(t) == [2, 1, 4, 3, 6, 5, 7]

    def test_case_9_mixed_eight(self) -> None:
        """case 9：杂乱 8 键——先序 + 中序对账。"""
        t = RbTree()
        for e in (5, 3, 8, 1, 4, 7, 9, 2):
            t.insert(e)
        assert t.size() == 8
        assert inorder(t) == [1, 2, 3, 4, 5, 7, 8, 9]
        assert preorder(t) == [5, 3, 1, 2, 4, 8, 7, 9]

    def test_case_10_mixed_eight_2(self) -> None:
        """case 10：杂乱 8 键（另一序列）——先序 + 中序对账。"""
        t = RbTree()
        for e in (10, 5, 30, 1, 7, 20, 40, 6):
            t.insert(e)
        assert t.size() == 8
        assert inorder(t) == [1, 5, 6, 7, 10, 20, 30, 40]
        assert preorder(t) == [10, 5, 1, 7, 6, 30, 20, 40]

    def test_case_11_erase_root_two_children(self) -> None:
        """case 11：erase 根 10（双孩子，直接后继 30 顶替）——先序 [30,5]。

        后继 = 右子树最左 = 30（叶，红）→ y_original_color=RED，无需修复。
        树 30(B, L=5(R))。
        """
        t = RbTree()
        t.insert(10)
        t.insert(5)
        t.insert(30)
        t.erase(10)
        assert t.size() == 2
        assert inorder(t) == [5, 30]
        assert preorder(t) == [30, 5]

    @pytest.mark.xfail(
        reason=(
            "矩阵缺陷（上报待编排者裁定）：case 12 erase 5 后 assert_preorder "
            "矩阵值 [10,25,20,30] 与契约 CLRS RB-DELETE-FIXUP 推演 "
            "[25,10,20,30] 不符——删黑叶 5 触发双黑修复（兄弟 25 红 + 全黑"
            "侄上溯），25 上抬为根。WP-T4b 模拟器 sim11.ps1 的 fixup 跳过 "
            "NIL 双重黑修复，与契约 §4 方法 2 不符。本实现按契约实现。"
        ),
        strict=True,
    )
    def test_case_12_erase_leaf_rebalance(self) -> None:
        """case 12：erase 黑叶 5 → 双黑修复。矩阵值 [10,25,20,30]，契约值
        [25,10,20,30]——xfail 锁定差异（见文件头注）。
        """
        t = RbTree()
        for e in (10, 5, 30, 20, 25):
            t.insert(e)
        t.erase(5)
        assert t.size() == 4
        assert inorder(t) == [10, 20, 25, 30]
        # 矩阵预期值（与契约 CLRS 修复推演不符——xfail）
        assert preorder(t) == [10, 25, 20, 30]

    def test_case_12_contract_value(self) -> None:
        """case 12 的契约正确值（CLRS RB-DELETE-FIXUP 推演）：
        erase 5 后 preorder = [25,10,20,30]（25 上抬为根）。

        契约 §4 方法 2：删黑叶 5 触发双黑修复——兄弟 25 红 → 旋转 + 兄弟黑
        全黑侄上溯 → 25 上抬为根、10 变黑、20 变红。此为契约正确形态。
        """
        t = RbTree()
        for e in (10, 5, 30, 20, 25):
            t.insert(e)
        t.erase(5)
        assert t.size() == 4
        assert inorder(t) == [10, 20, 25, 30]
        assert preorder(t) == [25, 10, 20, 30]  # 契约值

    def test_case_13_find_and_contains(self) -> None:
        """case 13：find 返回键本身 + contains 两分支。"""
        t = RbTree()
        for e in (5, 3, 8):
            t.insert(e)
        assert t.find(3) == 3
        assert t.find(8) == 8
        assert t.find(5) == 5
        assert t.contains(8) is True
        assert t.contains(6) is False

    def test_case_14_contains_on_empty(self) -> None:
        """case 14：空树 contains 恒假，不抛错。"""
        t = RbTree()
        assert t.contains(7) is False
        assert t.empty() is True

    def test_case_15_min_max(self) -> None:
        """case 15：多结点树的 min/max 返回值。"""
        t = RbTree()
        for e in (5, 3, 8, 1):
            t.insert(e)
        assert t.min() == 1
        assert t.max() == 8

    def test_case_15b_min_max_single(self) -> None:
        """case 16：单结点树 min == max。"""
        t = RbTree()
        t.insert(4)
        assert t.min() == 4
        assert t.max() == 4

    def test_case_17_clear_and_reinsert(self) -> None:
        """case 17：clear 后可继续 insert。"""
        t = RbTree()
        t.insert(5)
        t.insert(3)
        t.clear()
        assert t.size() == 0
        assert inorder(t) == []
        assert t.empty() is True
        t.insert(7)
        assert inorder(t) == [7]
        assert t.size() == 1

    def test_case_18_error_insert_duplicate(self) -> None:
        """case 18：重复键 insert → ValueError（dslib.KEY_EXISTS）。"""
        t = RbTree()
        t.insert(5)
        with pytest.raises(ValueError, match="dslib.KEY_EXISTS"):
            t.insert(5)
        assert t.size() == 1

    def test_case_19_error_insert_duplicate_midpath(self) -> None:
        """case 19：下降路径中途撞重键 → ValueError（dslib.KEY_EXISTS）。"""
        t = RbTree()
        t.insert(5)
        t.insert(3)
        with pytest.raises(ValueError, match="dslib.KEY_EXISTS"):
            t.insert(5)
        assert t.size() == 2

    def test_case_20_error_erase_empty(self) -> None:
        """case 20：空树 erase → KeyError（dslib.NOT_FOUND）。"""
        t = RbTree()
        with pytest.raises(KeyError, match="dslib.NOT_FOUND"):
            t.erase(1)
        assert t.size() == 0

    def test_case_21_error_erase_not_found(self) -> None:
        """case 21：非空树 erase 不存在键 → KeyError（dslib.NOT_FOUND）。"""
        t = RbTree()
        t.insert(5)
        with pytest.raises(KeyError, match="dslib.NOT_FOUND"):
            t.erase(9)
        assert t.size() == 1

    def test_case_22_error_find_not_found(self) -> None:
        """case 22：find 不存在键 → KeyError（dslib.NOT_FOUND）。"""
        t = RbTree()
        t.insert(5)
        t.insert(3)
        with pytest.raises(KeyError, match="dslib.NOT_FOUND"):
            t.find(9)
        assert t.size() == 2

    def test_case_23_error_min_empty(self) -> None:
        """case 23：空树 min → IndexError（dslib.EMPTY）。"""
        t = RbTree()
        with pytest.raises(IndexError, match="dslib.EMPTY"):
            t.min()

    def test_case_23b_error_max_after_clear(self) -> None:
        """case 24：clear 后 max → IndexError（dslib.EMPTY）。"""
        t = RbTree()
        t.insert(5)
        t.max()
        t.clear()
        with pytest.raises(IndexError, match="dslib.EMPTY"):
            t.max()


class TestRbTreeContract:
    """契约附加用例（红黑五性质白盒校验）。"""

    def test_spec_id(self) -> None:
        """SPEC_ID 对账（契约 §6）。"""
        assert RbTree.SPEC_ID == f"dslib.{ADT}@{SPEC_VERSION}"

    def test_rb_properties_after_ascending_inserts(self) -> None:
        """契约 §2 不变量 2：递增 7 键插入后红黑五性质成立（白盒校验）。"""
        t = RbTree()
        for e in range(1, 8):
            t.insert(e)
        _assert_rb_properties(t._root)

    def test_rb_properties_after_mixed_inserts(self) -> None:
        """杂乱 8 键插入后红黑五性质成立。"""
        t = RbTree()
        for e in (5, 3, 8, 1, 4, 7, 9, 2):
            t.insert(e)
        _assert_rb_properties(t._root)

    def test_rb_properties_after_descending_inserts(self) -> None:
        """递减 7 键插入后红黑五性质成立。"""
        t = RbTree()
        for e in range(7, 0, -1):
            t.insert(e)
        _assert_rb_properties(t._root)

    def test_rb_properties_after_erase(self) -> None:
        """删除后红黑五性质成立（双黑修复验证）。"""
        t = RbTree()
        for e in (10, 5, 15, 3, 7, 12, 20, 1, 6, 8):
            t.insert(e)
        t.erase(1)
        t.erase(6)
        t.erase(20)
        _assert_rb_properties(t._root)

    def test_rb_properties_after_erase_root(self) -> None:
        """删根（双孩子，后继顶替）后红黑五性质成立。"""
        t = RbTree()
        for e in (10, 5, 30, 20, 25):
            t.insert(e)
        t.erase(10)
        _assert_rb_properties(t._root)

    def test_rb_properties_after_erase_black_leaf(self) -> None:
        """删黑叶（触发双黑修复）后红黑五性质成立——case 12 的契约正确形态。"""
        t = RbTree()
        for e in (10, 5, 30, 20, 25):
            t.insert(e)
        t.erase(5)
        _assert_rb_properties(t._root)

    def test_root_always_black(self) -> None:
        """性质 2：任意操作序列后根恒黑。"""
        t = RbTree()
        for e in (5, 3, 8, 1, 4, 7, 9, 2, 6):
            t.insert(e)
        assert t._root is not None
        assert t._root.color == "BLACK"

    def test_inorder_strictly_increasing(self) -> None:
        """不变量 1 推论：乱序插入后中序严格递增。"""
        t = RbTree()
        for e in (7, 2, 9, 4, 1, 8, 6, 3):
            t.insert(e)
        seq = inorder(t)
        assert seq == sorted(seq)
        assert len(set(seq)) == len(seq)

    def test_canonical_order_example(self) -> None:
        """契约 §5 示例：insert 1..7 → 先序 [2,1,4,3,6,5,7]、中序 [1..7]。"""
        t = RbTree()
        for e in range(1, 8):
            t.insert(e)
        assert preorder(t) == [2, 1, 4, 3, 6, 5, 7]
        assert inorder(t) == [1, 2, 3, 4, 5, 6, 7]

    def test_erase_keeps_state_on_not_found(self) -> None:
        """fail before mutate（不变量 6）：NOT_FOUND 抛错后树结构不变。"""
        t = RbTree()
        for e in (5, 3, 8, 1):
            t.insert(e)
        with pytest.raises(KeyError, match="dslib.NOT_FOUND"):
            t.erase(7)
        assert t.size() == 4
        assert inorder(t) == [1, 3, 5, 8]


class TestRbTreeReferenceSemantics:
    """引用语义（契约 §3 Python 条目）。"""

    def test_alias_is_reference(self) -> None:
        t = RbTree()
        b = t
        b.insert(1)
        assert t.size() == 1
        assert t is b

    def test_deepcopy_is_independent(self) -> None:
        t = RbTree()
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
        t = RbTree()
        assert t.size() == 0
        assert t.empty() is True
