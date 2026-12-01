"""heap 测试：spec/tests/heap.json 矩阵逐 case 转写 + 契约附加用例。

覆盖（契约 §7）：
  - 矩阵 case 1~10：空堆构造、insert 上浮的层序快照对账（含三 DFS 断言联合
    对账）、重复值 insert 不抛错、删堆顶（extract_min 替代场景）、删非堆顶
    元素、min 返回值、contains 两分支、clear；
  - 矩阵 error case 11~13：NOT_FOUND×2 + EMPTY×1（FORMAT.md §4 门禁）；
  - 契约 §2 不变量 1：堆序保持（任意操作序列后 parent <= child）；
  - SPEC_ID 对账；引用语义；fail-before-mutate。

注（矩阵缺陷记录——已闭环）：车道会话早期读到的疑点经编排者对账定性：
heap.json case 2/3 的矩阵值本身**一直是正确的**（case 3 曾在 551af05 修正
过一次），车道报告的 [3,5,1,8] 等值来自 551af05 修复前的旧版矩阵；真笔误
在 heap.md §5 示例的中序/后序（已修正）。本测试自始按契约推演值转写，
现与矩阵完全一致。
"""

import copy

import pytest

from dslib.heap import Heap

ADT = "heap"
SPEC_VERSION = 1


def _dfs(items: list[int], i: int, order: str, out: list[int]) -> None:
    """完全二叉树数组载体的深度优先遍历（测试辅助，与 runner 同一算法形态）。"""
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


def levelorder(h: Heap) -> list[int]:
    """层序快照（契约 §5 规范顺序，assert_items 口径）——__iter__ 即层序。"""
    return list(h)


def preorder(h: Heap) -> list[int]:
    out: list[int] = []
    _dfs(h._items, 0, "preorder", out)
    return out


def inorder(h: Heap) -> list[int]:
    out: list[int] = []
    _dfs(h._items, 0, "inorder", out)
    return out


def postorder(h: Heap) -> list[int]:
    out: list[int] = []
    _dfs(h._items, 0, "postorder", out)
    return out


class TestHeapMatrix:
    """矩阵 case 逐个转写。"""

    def test_case_1_empty_heap(self) -> None:
        """case 1：空堆构造 + assert_size/assert_items([]) + empty。"""
        h = Heap()
        assert h.size() == 0
        assert levelorder(h) == []
        assert h.empty() is True

    def test_case_2_insert_sift_up_snapshots(self) -> None:
        """case 2：insert 上浮的层序快照对账 + 三 DFS 联合对账。

        ops：insert 5, 3 → [3,5]；insert 8 → [3,5,8]；insert 1 → 上滤至顶
        [1,3,8,5]（1 尾插后与 3 交换、再与 5 无需——层序 [1,3,8,5]）。
        对 [1,3,8,5] 的树形（5 是 3 的左孩子）：
        先序 [1,3,5,8]、中序 [5,3,1,8]、后序 [5,3,8,1]（与矩阵一致——
        曾误报的 [3,5,1,8] 等值来自旧版矩阵记忆，见文件头「已闭环」注）。
        """
        h = Heap()
        h.insert(5)
        h.insert(3)
        assert h.size() == 2
        assert levelorder(h) == [3, 5]
        h.insert(8)
        assert levelorder(h) == [3, 5, 8]
        h.insert(1)
        assert h.size() == 4
        assert levelorder(h) == [1, 3, 8, 5]
        assert preorder(h) == [1, 3, 5, 8]
        assert inorder(h) == [5, 3, 1, 8]
        assert postorder(h) == [5, 3, 8, 1]
        assert h.empty() is False

    def test_case_3_six_inserts(self) -> None:
        """case 3：乱序插入 6 值的层序 + 先序对账。

        ops：insert 2,4,6,8,1,3——逐次上滤：
        [2]→[2,4]→[2,4,6]→[2,4,6,8]→1: [2,4,6,8]→尾插 1 位 4（parent (4-1)//2=1
        值 4>1 交换）→[2,1,6,8,4]→再与位 0（2>1）交换→[1,2,6,8,4]→尾插 3 位 5
        （parent 2 值 6>3 交换）→[1,2,3,8,4,6]。
        """
        h = Heap()
        for e in (2, 4, 6, 8, 1, 3):
            h.insert(e)
        assert h.size() == 6
        assert levelorder(h) == [1, 2, 3, 8, 4, 6]
        assert preorder(h) == [1, 2, 8, 4, 3, 6]

    def test_case_4_duplicate_values(self) -> None:
        """case 4：重复值 insert 不抛错（多重集）+ min 堆顶观测。"""
        h = Heap()
        h.insert(4)
        h.insert(4)
        h.insert(4)
        assert h.size() == 3
        assert levelorder(h) == [4, 4, 4]
        assert h.min() == 4

    def test_case_5_erase_top(self) -> None:
        """case 5：删堆顶（extract_min 替代场景）——erase(1)。"""
        h = Heap()
        for e in (5, 3, 8, 1):
            h.insert(e)  # [1,3,8,5]
        h.erase(1)  # 删堆顶：末位 5 补位 → [5,3,8] → 下滤 → [3,5,8]
        assert h.size() == 3
        assert levelorder(h) == [3, 5, 8]

    def test_case_6_erase_middle(self) -> None:
        """case 6：删非堆顶元素——erase(3)（层序首命中）。"""
        h = Heap()
        for e in (5, 3, 8, 1):
            h.insert(e)  # [1,3,8,5]
        h.erase(3)  # 位 1 命中；末位 5 补位 → [1,5,8] → 5 与 8 比较：5<8 不动
        assert h.size() == 3
        assert levelorder(h) == [1, 5, 8]

    def test_case_7_erase_leaf(self) -> None:
        """case 7：删叶元素——erase(8)（层序 [1,3,8,5] 位 2）。"""
        h = Heap()
        for e in (5, 3, 8, 1):
            h.insert(e)  # [1,3,8,5]
        h.erase(8)  # 位 2 命中；末位 5 补位 → [1,3,5]（5 无孩子，无调整）
        assert h.size() == 3
        assert levelorder(h) == [1, 3, 5]

    def test_case_8_erase_needs_sift_up(self) -> None:
        """case 8：末位补位后需上滤的退化情形（王道 8.4.2 删除调整）。

        ops：insert 9,6,3 → [3,6,9]；erase(3)（删堆顶）——末位 9 补位到 0
        后下滤 → [6,9]。
        """
        h = Heap()
        for e in (9, 6, 3):
            h.insert(e)  # [3,6,9]
        h.erase(3)
        assert h.size() == 2
        assert levelorder(h) == [6, 9]

    def test_case_9_min_observation(self) -> None:
        """case 9：min 只读观测不改变堆。

        ops：insert 9,6,3——逐次上滤：[9]→[6,9]→[3,9,6]（3 与根 6 交换）。
        """
        h = Heap()
        for e in (9, 6, 3):
            h.insert(e)  # sift-up：[9]→[6,9]→[3,9,6]
        assert h.min() == 3
        assert h.size() == 3
        assert levelorder(h) == [3, 9, 6]

    def test_case_10_contains(self) -> None:
        """case 10：contains 真假两分支。"""
        h = Heap()
        h.insert(4)
        h.insert(4)
        h.insert(6)
        assert h.contains(4) is True
        assert h.contains(6) is True
        assert h.contains(9) is False

    def test_case_10b_contains_on_empty(self) -> None:
        """空堆 contains 恒假，不抛错。"""
        h = Heap()
        assert h.contains(7) is False
        assert h.empty() is True

    def test_case_10c_clear_and_reinsert(self) -> None:
        """clear 后可继续 insert。"""
        h = Heap()
        h.insert(5)
        h.insert(3)
        h.clear()
        assert h.size() == 0
        assert levelorder(h) == []
        assert h.empty() is True
        h.insert(7)
        assert h.size() == 1
        assert levelorder(h) == [7]

    def test_case_11_error_erase_empty(self) -> None:
        """case 11：空堆 erase → KeyError（dslib.NOT_FOUND）。"""
        h = Heap()
        with pytest.raises(KeyError, match="dslib.NOT_FOUND"):
            h.erase(1)
        assert h.size() == 0  # fail before mutate

    def test_case_12_error_erase_not_found(self) -> None:
        """case 12：非空堆 erase 不存在值 → KeyError（dslib.NOT_FOUND）。"""
        h = Heap()
        h.insert(5)
        h.insert(3)
        with pytest.raises(KeyError, match="dslib.NOT_FOUND"):
            h.erase(9)
        assert h.size() == 2

    def test_case_13_error_min_empty(self) -> None:
        """case 13：空堆 min → IndexError（dslib.EMPTY）。"""
        h = Heap()
        with pytest.raises(IndexError, match="dslib.EMPTY"):
            h.min()


class TestHeapContract:
    """契约附加用例。"""

    def test_spec_id(self) -> None:
        """SPEC_ID 对账（契约 §6）。"""
        assert Heap.SPEC_ID == f"dslib.{ADT}@{SPEC_VERSION}"

    def test_heap_order_invariant(self) -> None:
        """契约 §2 不变量 1：任意操作序列后 parent <= child 恒成立。"""
        h = Heap()
        for e in (7, 2, 9, 4, 1, 8, 3):
            h.insert(e)
        h.erase(2)
        items = h._items
        for i in range(len(items)):
            for child in (2 * i + 1, 2 * i + 2):
                if child < len(items):
                    assert items[i] <= items[child]

    def test_erase_duplicate_takes_first_in_level_order(self) -> None:
        """不变量 4：erase 对重复值删层序中第一个 e。"""
        h = Heap()
        for e in (1, 3, 1):
            h.insert(e)  # [1,3,1]（尾插 1 位 2，parent 0 值 1<=1 不交换）
        h.erase(1)  # 删位 0（层序第一个 1）：末位 1 补位 → [1,3]
        assert levelorder(h) == [1, 3]

    def test_canonical_order_example(self) -> None:
        """契约 §5 示例（按契约 sift-up 语义推演）：insert 5,3,8,1 →
        层序 [1,3,8,5]，min() 返回 1。
        """
        h = Heap()
        for e in (5, 3, 8, 1):
            h.insert(e)
        assert levelorder(h) == [1, 3, 8, 5]
        assert h.min() == 1

    def test_erase_keeps_state_on_not_found(self) -> None:
        """fail before mutate（不变量 6）：NOT_FOUND 抛错后数组内容不变。"""
        h = Heap()
        for e in (5, 3):
            h.insert(e)  # [3,5]
        before = levelorder(h)
        with pytest.raises(KeyError, match="dslib.NOT_FOUND"):
            h.erase(7)
        assert h.size() == 2
        assert levelorder(h) == before

    def test_min_is_readonly(self) -> None:
        """min 只读观测：不改变堆。"""
        h = Heap()
        for e in (5, 3, 8):
            h.insert(e)  # [3,5,8]
        assert h.min() == 3
        assert levelorder(h) == [3, 5, 8]
        assert h.size() == 3


class TestHeapReferenceSemantics:
    """引用语义（契约 §3 Python 条目）。"""

    def test_alias_is_reference(self) -> None:
        h = Heap()
        b = h
        b.insert(1)
        assert h.size() == 1
        assert h is b

    def test_deepcopy_is_independent(self) -> None:
        h = Heap()
        for e in (5, 3, 8, 1):
            h.insert(e)  # [1,3,8,5]
        b = copy.deepcopy(h)
        assert b is not h
        assert levelorder(b) == [1, 3, 8, 5]
        b.insert(0)  # 上滤至顶
        assert h.min() == 1  # 原堆堆顶不变
        assert b.min() == 0
        h.erase(1)
        assert b.size() == 5  # 副本不受原堆删除影响

    def test_initial_state(self) -> None:
        h = Heap()
        assert h.size() == 0
        assert h.empty() is True
