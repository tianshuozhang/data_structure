"""graph 测试：spec/tests/graph.json 矩阵逐 case 转写 + 契约附加用例。

覆盖（契约 §7）：
  - 矩阵 case 1~6：空图构造、单顶点 insert、成体系多顶点 insert（size +
    assert_items 升序 + contains 真假两分支）、5 顶点含 0 编号、contains 空图恒假、
    clear 后可继续 insert；
  - 矩阵 error case 7~8：KEY_EXISTS×2（FORMAT.md §4 门禁：本结构一码全覆盖）；
  - SPEC_ID 对账；引用语义；fail-before-mutate。

本版图退化为「顶点集管理器」（§1 诚实注记）：无边操作、无遍历、无算法。
顶点编号为非负整数（≥ 0，§1 值域）。assert_items 快照 = 顶点编号升序。
"""

import copy

import pytest

from dslib.graph import Graph

ADT = "graph"
SPEC_VERSION = 1


def vertex_ascending(g: Graph) -> list[int]:
    """顶点编号升序快照（契约 §5 规范顺序，assert_items 口径）——__iter__ 即升序。"""
    return list(g)


class TestGraphMatrix:
    """矩阵 case 逐个转写。"""

    def test_case_1_empty(self) -> None:
        """case 1：空图构造 + assert_size/assert_items([]) + empty。"""
        g = Graph()
        assert g.size() == 0
        assert vertex_ascending(g) == []
        assert g.empty() is True

    def test_case_2_single_insert(self) -> None:
        """case 2：单顶点 insert 5（size=1，assert_items [5]，contains 真假两分支）。"""
        g = Graph()
        g.insert(5)
        assert g.size() == 1
        assert vertex_ascending(g) == [5]
        assert g.contains(5) is True
        assert g.contains(3) is False
        assert g.empty() is False

    def test_case_3_three_inserts_ascending(self) -> None:
        """case 3：乱序 insert 3,1,2（size=3，assert_items [1,2,3] 升序，
        contains 真假两分支）。"""
        g = Graph()
        g.insert(3)
        g.insert(1)
        g.insert(2)
        assert g.size() == 3
        assert vertex_ascending(g) == [1, 2, 3]
        assert g.contains(1) is True
        assert g.contains(2) is True
        assert g.contains(3) is True
        assert g.contains(9) is False

    def test_case_4_five_inserts_with_zero(self) -> None:
        """case 4：乱序 insert 7,2,9,4,0（size=5，assert_items [0,2,4,7,9] 升序，
        contains 真假两分支，含 0 编号顶点）。"""
        g = Graph()
        g.insert(7)
        g.insert(2)
        g.insert(9)
        g.insert(4)
        g.insert(0)
        assert g.size() == 5
        assert vertex_ascending(g) == [0, 2, 4, 7, 9]
        assert g.contains(0) is True
        assert g.contains(9) is True
        assert g.contains(5) is False

    def test_case_5_contains_empty(self) -> None:
        """case 5：空图 contains 恒假 + empty 真。"""
        g = Graph()
        assert g.contains(7) is False
        assert g.empty() is True

    def test_case_6_clear_and_reinsert(self) -> None:
        """case 6：clear 后可继续 insert（回到空图重新添加顶点）。"""
        g = Graph()
        g.insert(5)
        g.insert(3)
        g.clear()
        assert g.size() == 0
        assert vertex_ascending(g) == []
        assert g.empty() is True
        g.insert(7)
        assert g.size() == 1
        assert vertex_ascending(g) == [7]
        assert g.contains(7) is True

    def test_case_7_error_key_exists(self) -> None:
        """case 7：重复顶点 insert → ValueError（dslib.KEY_EXISTS）。"""
        g = Graph()
        g.insert(5)
        with pytest.raises(ValueError, match="dslib.KEY_EXISTS"):
            g.insert(5)
        assert g.size() == 1  # fail before mutate

    def test_case_8_error_key_exists_after_other(self) -> None:
        """case 8：insert 5,3 后再 insert 5 → ValueError（dslib.KEY_EXISTS）。"""
        g = Graph()
        g.insert(5)
        g.insert(3)
        with pytest.raises(ValueError, match="dslib.KEY_EXISTS"):
            g.insert(5)
        assert g.size() == 2  # fail before mutate


class TestGraphContract:
    """契约附加用例。"""

    def test_spec_id(self) -> None:
        """SPEC_ID 对账（契约 §6）。"""
        assert Graph.SPEC_ID == f"dslib.{ADT}@{SPEC_VERSION}"

    def test_vertex_uniqueness(self) -> None:
        """契约 §2 不变量 1：顶点集中不存在重复顶点编号。"""
        g = Graph()
        for e in (5, 3, 8, 1, 9):
            g.insert(e)
        vertices = vertex_ascending(g)
        assert len(vertices) == len(set(vertices))  # 无重复

    def test_vertex_non_negative(self) -> None:
        """契约 §2 不变量 2：顶点编号 ≥ 0（非负整数）。

        注：本版不校验负数 insert（errors.json 无对应错误码）——负数顶点在
        矩阵中不出现（§7 覆盖），此测试验证非负正常工作。
        """
        g = Graph()
        g.insert(0)
        g.insert(100)
        assert vertex_ascending(g) == [0, 100]

    def test_fail_before_mutate_key_exists(self) -> None:
        """契约 §2 不变量 5：KEY_EXISTS 抛错后 size 与顶点集不变。"""
        g = Graph()
        g.insert(5)
        g.insert(3)
        before = vertex_ascending(g)
        with pytest.raises(ValueError, match="dslib.KEY_EXISTS"):
            g.insert(5)
        assert g.size() == 2
        assert vertex_ascending(g) == before

    def test_contains_readonly(self) -> None:
        """contains 只读观测：不改变图状态。"""
        g = Graph()
        g.insert(5)
        g.insert(3)
        assert g.contains(5) is True
        assert g.contains(9) is False
        assert g.size() == 2
        assert vertex_ascending(g) == [3, 5]


class TestGraphReferenceSemantics:
    """引用语义（契约 §3 Python 条目）。"""

    def test_alias_is_reference(self) -> None:
        g = Graph()
        b = g
        b.insert(1)
        assert g.size() == 1
        assert g is b

    def test_deepcopy_is_independent(self) -> None:
        g = Graph()
        g.insert(5)
        g.insert(3)
        b = copy.deepcopy(g)
        assert b is not g
        assert b.size() == 2
        b.insert(8)
        assert g.size() == 2  # 原对象不受影响
        assert b.size() == 3

    def test_initial_state(self) -> None:
        g = Graph()
        assert g.size() == 0
        assert g.empty() is True
