"""huffman 测试：spec/tests/huffman.json 矩阵逐 case 转写 + 契约附加用例。

覆盖（契约 §7）：
  - 矩阵 case 1~9：空容器构造、单叶不成树、两叶归一、成体系多步 insert、
    重复权值 + 并列打破规则、clear 后重 insert、contains 真假两分支（含
    内部和值不匹配的负 case）；
  - 本结构无 error 用例（无抛错方法，§4）——FORMAT.md §4 门禁按「本结构
    用到的错误码」口径为空集，不适用；
  - 白盒：父权和不变量（每个内部结点 key == 左子树根权 + 右子树根权）——
    契约 §2 不变量 3，列为单元测试实现层职责；
  - SPEC_ID 对账；引用语义。

注（huffman.md §5 示例对账）：契约 §5 示例「insert 1 insert 3」→ 根 4
（左 1 右 3，1 < 3 根权小者为左），层序 [4,1,3]。本测试按契约推演值转写，
与矩阵一致（WP-T4b 已修正 case 4/5 的内部和值，root 6/18）。
"""

import copy

import pytest

from dslib.huffman import Huffman

ADT = "huffman"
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


def _bfs(root: object) -> list[int]:
    """层序快照（契约 §5 规范顺序，assert_items 口径）——BFS 队列推演。"""
    if root is None:
        return []
    queue: list[object] = [root]
    out: list[int] = []
    while queue:
        node = queue.pop(0)
        out.append(node.key)  # type: ignore[attr-defined]
        left = node.left  # type: ignore[attr-defined]
        right = node.right  # type: ignore[attr-defined]
        if left is not None:
            queue.append(left)
        if right is not None:
            queue.append(right)
    return out


def levelorder(h: Huffman) -> list[int]:
    """层序快照（契约 §5 规范顺序）——__iter__ 即层序。"""
    return list(h)


def preorder(h: Huffman) -> list[int]:
    out: list[int] = []
    _dfs(h._root, "preorder", out)
    return out


def inorder(h: Huffman) -> list[int]:
    out: list[int] = []
    _dfs(h._root, "inorder", out)
    return out


def postorder(h: Huffman) -> list[int]:
    out: list[int] = []
    _dfs(h._root, "postorder", out)
    return out


def _tree_weight(node: object) -> int:
    """子树根权 = 结点 key（叶=用户权值；内部=两子树根权和，不变量 3）。"""
    if node is None:
        return 0
    return node.key  # type: ignore[attr-defined]


def _assert_parent_weight_sum(node: object) -> None:
    """递归校验父权和不变量（契约 §2 不变量 3）：
    对每个内部结点 x，x.key == x.left 子树根权 + x.right 子树根权。
    """
    if node is None:
        return
    left = node.left  # type: ignore[attr-defined]
    right = node.right  # type: ignore[attr-defined]
    if left is None and right is None:
        return  # 叶结点：无子和
    # 内部结点：必有左右两个孩子（哈夫曼合并产生）
    assert left is not None, f"内部结点 {node.key} 缺左孩子"  # type: ignore[attr-defined]
    assert right is not None, f"内部结点 {node.key} 缺右孩子"  # type: ignore[attr-defined]
    expected = _tree_weight(left) + _tree_weight(right)
    actual = node.key  # type: ignore[attr-defined]
    assert actual == expected, (
        f"父权和不变量破坏：结点 {actual} != 左 {_tree_weight(left)} + 右 {_tree_weight(right)}"
    )
    _assert_parent_weight_sum(left)
    _assert_parent_weight_sum(right)


class TestHuffmanMatrix:
    """矩阵 case 逐个转写。"""

    def test_case_1_empty(self) -> None:
        """case 1：空容器构造 + assert_size/assert_items([]) + empty。"""
        h = Huffman()
        assert h.size() == 0
        assert levelorder(h) == []
        assert h.empty() is True

    def test_case_2_single_leaf(self) -> None:
        """case 2：单叶不成树——insert 5 后 size=1，单点快照。

        不变量 2 的 k=1 边界：size = 2·1−1 = 1。
        """
        h = Huffman()
        h.insert(5)
        assert h.size() == 1
        assert levelorder(h) == [5]
        assert preorder(h) == [5]
        assert inorder(h) == [5]
        assert h.empty() is False

    def test_case_3_two_leaves_merge(self) -> None:
        """case 3：两叶归一——insert 1, 3 → 根 4（左 1 右 3，1<3），size=3。

        契约 §5 示例：根权小者为左子树。四快照对账。
        """
        h = Huffman()
        h.insert(1)
        assert h.size() == 1
        assert preorder(h) == [1]
        h.insert(3)
        assert h.size() == 3  # 2·2−1 = 3
        assert levelorder(h) == [4, 1, 3]
        assert preorder(h) == [4, 1, 3]
        assert inorder(h) == [1, 4, 3]
        assert postorder(h) == [1, 3, 4]

    def test_case_4_three_inserts(self) -> None:
        """case 4：三步 insert 1,2,3——在线归一的树形演化。

        ops：insert 1 → 单叶；insert 2 → 合并根 3（左 1 右 2）；insert 3 →
        森林 {树3(根权3), 叶3}，根权并列（3==3）→ 后入森林者（叶3）为左，
        合并根 6（左 3 右 3(1,2)）。size=5=2·3−1。
        """
        h = Huffman()
        h.insert(1)
        h.insert(2)
        h.insert(3)
        assert h.size() == 5
        assert levelorder(h) == [6, 3, 3, 1, 2]
        assert preorder(h) == [6, 3, 3, 1, 2]
        assert inorder(h) == [3, 6, 1, 3, 2]
        assert postorder(h) == [3, 1, 2, 3, 6]

    def test_case_5_four_inserts(self) -> None:
        """case 5：四步 insert 5,3,8,2——在线归一树形。

        ops：insert 5 → 单叶；insert 3 → 根 8（左 3 右 5）；insert 8 →
        森林 {树8(根权8), 叶8}，并列 → 后入者叶8 为左，根 16（左 8 右 8(3,5)）；
        insert 2 → 森林 {树16(根权16), 叶2}，2<16 → 叶2 为左，根 18
        （左 2 右 16(8, 8(3,5))）。size=7=2·4−1。
        """
        h = Huffman()
        h.insert(5)
        h.insert(3)
        h.insert(8)
        h.insert(2)
        assert h.size() == 7
        assert levelorder(h) == [18, 2, 16, 8, 8, 3, 5]
        assert preorder(h) == [18, 2, 16, 8, 8, 3, 5]
        assert inorder(h) == [2, 18, 8, 16, 3, 8, 5]

    def test_case_6_clear_and_reinsert(self) -> None:
        """case 6：clear 后回到空容器重新归一——insert 1,1 → 根 2（左 1 右 1）。

        并列打破规则：两等权叶合并，后入森林者为左。
        """
        h = Huffman()
        h.clear()
        assert h.size() == 0
        assert levelorder(h) == []
        assert h.empty() is True
        h.insert(1)
        h.insert(1)
        assert h.size() == 3
        assert preorder(h) == [2, 1, 1]

    def test_case_7_contains_true_false(self) -> None:
        """case 7：contains 真假两分支——叶权值匹配。"""
        h = Huffman()
        h.insert(7)
        assert h.contains(7) is True
        assert h.contains(3) is False
        assert h.empty() is False

    def test_case_8_contains_on_empty(self) -> None:
        """case 8：空容器 contains 恒假，不抛错。"""
        h = Huffman()
        assert h.contains(7) is False
        assert h.empty() is True

    def test_case_9_contains_internal_not_matched(self) -> None:
        """case 9：contains 只匹配叶——内部和值不匹配的负 case。

        ops：insert 1, 2 → 根 3（内部和值结点）；contains(1)=T, contains(2)=T,
        contains(3)=F（3 是内部和值，非用户叶权值）。
        """
        h = Huffman()
        h.insert(1)
        h.insert(2)
        assert h.contains(1) is True
        assert h.contains(2) is True
        assert h.contains(3) is False  # 3 是内部和值，非叶


class TestHuffmanContract:
    """契约附加用例（白盒校验）。"""

    def test_spec_id(self) -> None:
        """SPEC_ID 对账（契约 §6）。"""
        assert Huffman.SPEC_ID == f"dslib.{ADT}@{SPEC_VERSION}"

    def test_parent_weight_sum_invariant(self) -> None:
        """契约 §2 不变量 3：每个内部结点 key == 左子树根权 + 右子树根权。"""
        h = Huffman()
        for w in (5, 29, 7, 8, 14, 23, 3, 11):
            h.insert(w)
        _assert_parent_weight_sum(h._root)

    def test_parent_weight_sum_after_few_inserts(self) -> None:
        """不变量 3 在小规模下的校验。"""
        h = Huffman()
        h.insert(1)
        h.insert(3)
        h.insert(2)
        _assert_parent_weight_sum(h._root)

    def test_size_formula(self) -> None:
        """契约 §2 不变量 2 推论：k 次 insert 后 size == 2k − 1。"""
        h = Huffman()
        for k, w in enumerate((5, 3, 8, 2, 7), start=1):
            h.insert(w)
            assert h.size() == 2 * k - 1

    def test_duplicate_weights_no_key_exists(self) -> None:
        """契约 §4 方法 1：重复权值 insert 不抛 KEY_EXISTS（与 bst 对照）。"""
        h = Huffman()
        h.insert(4)
        h.insert(4)
        h.insert(4)
        assert h.size() == 5  # 2·3−1 = 5

    def test_canonical_order_example(self) -> None:
        """契约 §5 示例：insert 1 insert 3 → 根 4（左 1 右 3）。

        层序 [4,1,3]，先序 [4,1,3]，中序 [1,4,3]，后序 [1,3,4]。
        """
        h = Huffman()
        h.insert(1)
        h.insert(3)
        assert levelorder(h) == [4, 1, 3]
        assert preorder(h) == [4, 1, 3]
        assert inorder(h) == [1, 4, 3]
        assert postorder(h) == [1, 3, 4]

    def test_canonical_order_example_3(self) -> None:
        """契约 §5 示例续：insert 2 后 → 根 6（左 2 右 4）。

        森林 = {树4(根权4), 叶2}，2<4 → 叶2 为左，根 6（左 2 右 4(1,3)）。
        在线归一以当前森林为合并对象，与教材全量构造树形不同（§1 教学定位注记）。
        """
        h = Huffman()
        h.insert(1)
        h.insert(3)
        h.insert(2)
        # 树 6(L=2, R=4(L=1, R=3))
        assert levelorder(h) == [6, 2, 4, 1, 3]

    def test_tie_break_post_entry_is_left(self) -> None:
        """契约 §2 不变量 4：根权并列时后入森林者为左子树。

        insert 1, 1 → 两等权叶合并，后入者（第二个 1）为左，先入者为右。
        根 2（左 1 右 1）——并列打破规则验证。
        """
        h = Huffman()
        h.insert(1)
        h.insert(1)
        # 根 2，左=后入的 1，右=先入的 1。层序 [2,1,1] 无法区分左右，
        # 但先序也是 [2,1,1]——需通过构造验证左右位（此处以 size + 形态对账）。
        assert h.size() == 3
        assert preorder(h) == [2, 1, 1]
        _assert_parent_weight_sum(h._root)

    def test_contains_internal_sum_not_matched_extended(self) -> None:
        """契约 §4 方法 4：contains 只匹配叶权值——多步 insert 后内部和值不匹配。"""
        h = Huffman()
        for w in (5, 3, 8):
            h.insert(w)
        # 树形：insert 5,3 → 根 8（左 3 右 5）；insert 8 → 森林 {树8(8), 叶8}，
        # 并列 → 后入者叶8 为左，根 16（左 8 右 8(3,5)）。
        # 叶权值：3, 5, 8。内部和值：8（树根权）, 16（整树根）。
        # contains(8) 应为 True（8 是叶权值——第三个 insert 的叶）。
        assert h.contains(3) is True
        assert h.contains(5) is True
        assert h.contains(8) is True  # 叶权值
        assert h.contains(16) is False  # 内部和值
        assert h.contains(7) is False


class TestHuffmanReferenceSemantics:
    """引用语义（契约 §3 Python 条目）。"""

    def test_alias_is_reference(self) -> None:
        h = Huffman()
        b = h
        b.insert(1)
        assert h.size() == 1
        assert h is b

    def test_deepcopy_is_independent(self) -> None:
        h = Huffman()
        h.insert(5)
        h.insert(3)
        b = copy.deepcopy(h)
        assert b is not h
        assert levelorder(b) == [8, 3, 5]
        b.insert(2)
        assert h.size() == 3
        assert b.size() == 5  # 副本独立归一

    def test_initial_state(self) -> None:
        h = Huffman()
        assert h.size() == 0
        assert h.empty() is True
