"""unionfind 测试：spec/tests/unionfind.json 矩阵逐 case 转写 + 契约附加用例。

覆盖（契约 §7）：
  - 矩阵 case 1~6：空并查集构造、单元素 insert、成体系多元素 insert（size +
    assert_items 升序 + find 返回自身）、contains 真假两分支、clear 后可继续 insert；
  - 矩阵 error case 7~10：KEY_EXISTS×2 + NOT_FOUND×2（FORMAT.md §4 门禁）；
  - SPEC_ID 对账；引用语义；fail-before-mutate。

本版无 union（词表裁剪——§1）：insert(e) 初始化单元素等价类，find(e) 恒返回 e
自身（e 即根）。教学上呈现「每个元素初始自成一类」的静态观测形态。
"""

import copy

import pytest

from dslib.unionfind import UnionFind

ADT = "unionfind"
SPEC_VERSION = 1


def sorted_roots(uf: UnionFind) -> list[int]:
    """规范顺序快照（契约 §5）：元素值升序 × find 根代表元。

    本版无 union，每元素自身即根，find 恒返回自身 = 元素值升序列表。
    """
    return [uf.find(e) for e in sorted(uf._parent.keys())]


class TestUnionFindMatrix:
    """矩阵 case 逐个转写。"""

    def test_case_1_empty(self) -> None:
        """case 1：空并查集构造 + assert_size/assert_items([]) + empty。"""
        uf = UnionFind()
        assert uf.size() == 0
        assert sorted_roots(uf) == []
        assert uf.empty() is True

    def test_case_2_single_insert(self) -> None:
        """case 2：单元素 insert（size=1，assert_items [5]，find 返回 5，
        contains 真假两分支）。"""
        uf = UnionFind()
        uf.insert(5)
        assert uf.size() == 1
        assert sorted_roots(uf) == [5]
        assert uf.find(5) == 5
        assert uf.contains(5) is True
        assert uf.contains(3) is False
        assert uf.empty() is False

    def test_case_3_three_inserts(self) -> None:
        """case 3：乱序 insert 3,1,2（size=3，assert_items [1,2,3]，find 各返回自身，
        contains 真假两分支）。"""
        uf = UnionFind()
        uf.insert(3)
        uf.insert(1)
        uf.insert(2)
        assert uf.size() == 3
        assert sorted_roots(uf) == [1, 2, 3]
        assert uf.find(1) == 1
        assert uf.find(2) == 2
        assert uf.find(3) == 3
        assert uf.contains(1) is True
        assert uf.contains(9) is False

    def test_case_4_four_inserts(self) -> None:
        """case 4：乱序 insert 7,2,9,4（size=4，assert_items [2,4,7,9]，find 各返回自身）。"""
        uf = UnionFind()
        uf.insert(7)
        uf.insert(2)
        uf.insert(9)
        uf.insert(4)
        assert uf.size() == 4
        assert sorted_roots(uf) == [2, 4, 7, 9]
        assert uf.find(9) == 9
        assert uf.find(2) == 2
        assert uf.find(4) == 4
        assert uf.find(7) == 7

    def test_case_5_contains_empty(self) -> None:
        """case 5：空并查集 contains 恒假 + empty 真。"""
        uf = UnionFind()
        assert uf.contains(7) is False
        assert uf.empty() is True

    def test_case_6_clear_and_reinsert(self) -> None:
        """case 6：clear 后可继续 insert（回到空并查集重新初始化）。"""
        uf = UnionFind()
        uf.insert(5)
        uf.insert(3)
        uf.clear()
        assert uf.size() == 0
        assert sorted_roots(uf) == []
        assert uf.empty() is True
        uf.insert(7)
        assert uf.size() == 1
        assert sorted_roots(uf) == [7]
        assert uf.find(7) == 7

    def test_case_7_error_key_exists(self) -> None:
        """case 7：重复元素 insert → ValueError（dslib.KEY_EXISTS）。"""
        uf = UnionFind()
        uf.insert(5)
        with pytest.raises(ValueError, match="dslib.KEY_EXISTS"):
            uf.insert(5)
        assert uf.size() == 1  # fail before mutate

    def test_case_8_error_key_exists_after_other(self) -> None:
        """case 8：insert 5,3 后再 insert 5 → ValueError（dslib.KEY_EXISTS）。"""
        uf = UnionFind()
        uf.insert(5)
        uf.insert(3)
        with pytest.raises(ValueError, match="dslib.KEY_EXISTS"):
            uf.insert(5)
        assert uf.size() == 2  # fail before mutate

    def test_case_9_error_find_not_found_empty(self) -> None:
        """case 9：空并查集 find → KeyError（dslib.NOT_FOUND）。"""
        uf = UnionFind()
        with pytest.raises(KeyError, match="dslib.NOT_FOUND"):
            uf.find(1)

    def test_case_10_error_find_not_found_nonempty(self) -> None:
        """case 10：非空并查集 find 不存在元素 → KeyError（dslib.NOT_FOUND）。"""
        uf = UnionFind()
        uf.insert(5)
        uf.insert(3)
        with pytest.raises(KeyError, match="dslib.NOT_FOUND"):
            uf.find(9)
        assert uf.size() == 2  # fail before mutate（find 只读，状态不变）


class TestUnionFindContract:
    """契约附加用例。"""

    def test_spec_id(self) -> None:
        """SPEC_ID 对账（契约 §6）。"""
        assert UnionFind.SPEC_ID == f"dslib.{ADT}@{SPEC_VERSION}"

    def test_insert_creates_self_root(self) -> None:
        """契约 §2 不变量 3：insert(e) 后 parent[e] == e（根自指）。"""
        uf = UnionFind()
        uf.insert(42)
        assert uf._parent[42] == 42
        assert uf.find(42) == 42

    def test_forest_invariant_no_cycle(self) -> None:
        """契约 §2 不变量 1：从任意元素沿 parent 链有限步到达根（无环）。"""
        uf = UnionFind()
        for e in (5, 3, 8, 1, 9):
            uf.insert(e)
        for e in uf._parent:
            seen: set[int] = set()
            cur = e
            while True:
                assert cur not in seen, f"cycle detected at {cur}"
                seen.add(cur)
                nxt = uf._parent[cur]
                if nxt == cur:
                    break  # 到达根
                cur = nxt

    def test_fail_before_mutate_key_exists(self) -> None:
        """契约 §2 不变量 6：KEY_EXISTS 抛错后 size 与 parent 映射不变。"""
        uf = UnionFind()
        uf.insert(5)
        uf.insert(3)
        before = dict(uf._parent)
        with pytest.raises(ValueError, match="dslib.KEY_EXISTS"):
            uf.insert(5)
        assert uf.size() == 2
        assert uf._parent == before

    def test_find_readonly(self) -> None:
        """find 只读观测：不改变 size 与 parent 映射。"""
        uf = UnionFind()
        uf.insert(5)
        uf.insert(3)
        before = dict(uf._parent)
        assert uf.find(5) == 5
        assert uf.size() == 2
        # 路径压缩不改根返回语义（本版单元素集合无优化效果）
        assert uf._parent[5] == 5
        assert uf._parent[3] == 3


class TestUnionFindReferenceSemantics:
    """引用语义（契约 §3 Python 条目）。"""

    def test_alias_is_reference(self) -> None:
        uf = UnionFind()
        b = uf
        b.insert(1)
        assert uf.size() == 1
        assert uf is b

    def test_deepcopy_is_independent(self) -> None:
        uf = UnionFind()
        uf.insert(5)
        uf.insert(3)
        b = copy.deepcopy(uf)
        assert b is not uf
        assert b.size() == 2
        b.insert(8)
        assert uf.size() == 2  # 原对象不受影响
        assert b.size() == 3

    def test_initial_state(self) -> None:
        uf = UnionFind()
        assert uf.size() == 0
        assert uf.empty() is True
