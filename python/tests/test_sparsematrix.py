"""sparsematrix 测试：spec/tests/sparsematrix.json 矩阵逐 case 转写 + 契约附加用例。

覆盖（契约 §7）：
  - 矩阵 case 1~7：append 逐三元组构建 + 快照对账（行序为主序）、get_at/
    set_at/insert_at/remove_at 一维下标操作（含 remove_at 返回值）、
    insert_at(size) 表尾等价性、contains 两分支、clear 后可继续 append；
  - 矩阵 error case 8~15：BOUNDS×3 + INVALID×6（含矩阵特有类型：重复坐标、
    零值、乱序——FORMAT.md §4 门禁全覆盖）；
  - 契约 §2 不变量 2：任意操作序列后字典序严格递增保持；
  - SPEC_ID 对账；引用语义；fail-before-mutate。

三元组载体：tuple (row, col, value)——get_at/remove_at 返回 tuple，
矩阵比对形态 [[r,c,v],...]（runner 承担互转）。
"""

import copy

import pytest

from dslib.sparsematrix import SparseMatrix

ADT = "sparsematrix"
SPEC_VERSION = 1


def snapshot(m: SparseMatrix) -> list[tuple[int, int, int]]:
    """取规范顺序快照（(row, col) 字典序，契约 §5）：逐下标 get_at 收集。

    仅测试辅助（assert_items 由 runner 实现，不进入实现公开 API）。
    """
    return [m.get_at(i) for i in range(m.size())]


class TestSparseMatrixMatrix:
    """矩阵 case 逐个转写。"""

    def test_case_1_step_by_step(self) -> None:
        """case 1：空表观测 + append 逐三元组构建，快照对账（行序为主序）。"""
        m = SparseMatrix()
        assert m.size() == 0
        assert snapshot(m) == []
        assert m.empty() is True
        m.append((0, 1, 5))
        assert m.size() == 1
        assert snapshot(m) == [(0, 1, 5)]
        m.append((2, 0, 3))
        assert m.size() == 2
        assert snapshot(m) == [(0, 1, 5), (2, 0, 3)]  # 字典序

    def test_case_2_get_at_set_at(self) -> None:
        """case 2：get_at 返回三元组、set_at 替换后仍字典序。"""
        m = SparseMatrix()
        m.append((0, 1, 5))
        m.append((2, 0, 3))
        assert m.get_at(0) == (0, 1, 5)
        assert m.get_at(1) == (2, 0, 3)
        m.set_at(1, (2, 2, 7))
        assert snapshot(m) == [(0, 1, 5), (2, 2, 7)]

    def test_case_3_insert_remove(self) -> None:
        """case 3：insert_at 中间插入、remove_at 返回被移除三元组。"""
        m = SparseMatrix()
        m.append((0, 1, 5))
        m.append((2, 2, 7))
        m.insert_at(1, (1, 0, 2))
        assert snapshot(m) == [(0, 1, 5), (1, 0, 2), (2, 2, 7)]
        assert m.remove_at(1) == (1, 0, 2)
        assert snapshot(m) == [(0, 1, 5), (2, 2, 7)]
        assert m.size() == 2

    def test_case_4_tail_insert_equivalence(self) -> None:
        """case 4：insert_at(size, e) 表尾追加（与 append 等价）。"""
        m = SparseMatrix()
        m.append((0, 0, 1))
        m.insert_at(1, (1, 1, 2))  # i == size：表尾
        assert m.size() == 2
        assert snapshot(m) == [(0, 0, 1), (1, 1, 2)]

    def test_case_5_contains(self) -> None:
        """case 5：contains 三元组全等比较真假两分支。"""
        m = SparseMatrix()
        m.append((0, 0, 1))
        m.append((0, 2, 3))
        assert m.contains((0, 2, 3)) is True
        assert m.contains((0, 2, 9)) is False  # 值不同
        assert m.contains((1, 0, 1)) is False  # 坐标不同
        assert m.empty() is False

    def test_case_6_contains_on_empty(self) -> None:
        """case 6：全零矩阵（空表）contains 恒假，不抛错。"""
        m = SparseMatrix()
        assert m.contains((0, 0, 1)) is False

    def test_case_7_clear(self) -> None:
        """case 7：clear 后可继续 append（形状由内容隐含，无形状可清）。"""
        m = SparseMatrix()
        m.append((0, 0, 1))
        m.append((1, 1, 2))
        m.clear()
        assert m.size() == 0
        assert snapshot(m) == []
        assert m.empty() is True
        m.append((0, 0, 9))
        assert m.size() == 1
        assert snapshot(m) == [(0, 0, 9)]

    def test_case_8_error_get_at_out_of_range(self) -> None:
        """case 8：空表 get_at(0) → IndexError（dslib.BOUNDS）。"""
        m = SparseMatrix()
        with pytest.raises(IndexError, match="dslib.BOUNDS"):
            m.get_at(0)
        assert m.size() == 0

    def test_case_9_error_remove_at_out_of_range(self) -> None:
        """case 9：remove_at(1) 越界（size==1）→ IndexError（dslib.BOUNDS）。"""
        m = SparseMatrix()
        m.append((0, 0, 1))
        with pytest.raises(IndexError, match="dslib.BOUNDS"):
            m.remove_at(1)
        assert m.size() == 1
        assert m.get_at(0) == (0, 0, 1)

    def test_case_10_error_insert_at_out_of_range(self) -> None:
        """case 10：insert_at(2, e) 越界（i > size）→ IndexError。"""
        m = SparseMatrix()
        with pytest.raises(IndexError, match="dslib.BOUNDS"):
            m.insert_at(2, (0, 0, 1))
        assert m.size() == 0

    def test_case_11_error_get_at_negative(self) -> None:
        """case 11：get_at(-1) → ValueError（dslib.INVALID）。"""
        m = SparseMatrix()
        with pytest.raises(ValueError, match="dslib.INVALID"):
            m.get_at(-1)

    def test_case_12_error_insert_at_negative(self) -> None:
        """case 12：insert_at(-1, e) → ValueError（dslib.INVALID）。"""
        m = SparseMatrix()
        with pytest.raises(ValueError, match="dslib.INVALID"):
            m.insert_at(-1, (0, 0, 1))

    def test_case_13_error_append_duplicate(self) -> None:
        """case 13：append 重复坐标 → INVALID（不大于表尾 = 重复/乱序）。"""
        m = SparseMatrix()
        m.append((0, 0, 1))
        with pytest.raises(ValueError, match="dslib.INVALID"):
            m.append((0, 0, 2))  # (0,0) 不严格大于表尾 (0,0)
        assert m.size() == 1
        assert m.get_at(0) == (0, 0, 1)

    def test_case_14_error_append_zero_value(self) -> None:
        """case 14：append 零值三元组 → INVALID（零元隐含不存）。"""
        m = SparseMatrix()
        m.append((0, 0, 1))
        with pytest.raises(ValueError, match="dslib.INVALID"):
            m.append((0, 0, 0))
        assert m.size() == 1

    def test_case_15_error_append_out_of_order(self) -> None:
        """case 15：append 乱序（不大于表尾）→ INVALID。"""
        m = SparseMatrix()
        m.append((1, 1, 5))
        with pytest.raises(ValueError, match="dslib.INVALID"):
            m.append((0, 2, 3))  # (0,2) < 表尾 (1,1)
        assert m.size() == 1

    def test_case_16_error_set_at_zero_value(self) -> None:
        """case 16：set_at 零值替换 → INVALID（替换后违反不变量）。"""
        m = SparseMatrix()
        m.append((0, 0, 1))
        with pytest.raises(ValueError, match="dslib.INVALID"):
            m.set_at(0, (0, 0, 0))
        assert m.size() == 1
        assert m.get_at(0) == (0, 0, 1)


class TestSparseMatrixContract:
    """契约附加用例（矩阵门禁外补全）。"""

    def test_spec_id(self) -> None:
        """SPEC_ID 对账（契约 §6）。"""
        assert SparseMatrix.SPEC_ID == f"dslib.{ADT}@{SPEC_VERSION}"

    def test_append_negative_coordinates_rejected(self) -> None:
        """§2 不变量 3：负坐标 append → INVALID。"""
        m = SparseMatrix()
        with pytest.raises(ValueError, match="dslib.INVALID"):
            m.append((-1, 0, 1))  # row < 0
        with pytest.raises(ValueError, match="dslib.INVALID"):
            m.append((0, -2, 1))  # col < 0
        assert m.size() == 0

    def test_set_at_order_violation_rejected(self) -> None:
        """set_at 替换后违反字典序邻域 → INVALID（fail before mutate）。"""
        m = SparseMatrix()
        m.append((0, 0, 1))
        m.append((1, 1, 2))
        with pytest.raises(ValueError, match="dslib.INVALID"):
            m.set_at(0, (2, 2, 9))  # 不小于后继 (1,1)：乱序
        assert m.get_at(0) == (0, 0, 1)
        with pytest.raises(IndexError, match="dslib.BOUNDS"):
            m.set_at(2, (0, 0, 9))  # i == size 越界
        # 合法替换：与前后邻居字典序严格递增（同行升列）。
        m.set_at(1, (1, 3, 7))
        assert snapshot(m) == [(0, 0, 1), (1, 3, 7)]

    def test_insert_at_order_violation_rejected(self) -> None:
        """insert_at 不处于字典序邻域（重复/乱序）→ INVALID。"""
        m = SparseMatrix()
        m.append((0, 1, 5))
        m.append((2, 2, 7))
        with pytest.raises(ValueError, match="dslib.INVALID"):
            m.insert_at(1, (2, 2, 9))  # 与后继 (2,2) 重复坐标
        with pytest.raises(ValueError, match="dslib.INVALID"):
            m.insert_at(1, (0, 0, 9))  # 不大于前驱 (0,1)：乱序
        assert m.size() == 2
        assert snapshot(m) == [(0, 1, 5), (2, 2, 7)]

    def test_invariant_strict_lexicographic_order(self) -> None:
        """契约 §2 不变量 2：任意操作序列后字典序严格递增保持。"""
        m = SparseMatrix()
        m.append((0, 0, 1))
        m.append((0, 2, 2))
        m.append((1, 0, 3))
        m.insert_at(0, (0, 1, 9))  # 头插：严格小于原表头 (0,2) 的坐标
        m.insert_at(4, (3, 3, 4))  # 表尾追加：严格大于表尾 (1,0)
        assert snapshot(m) == [(0, 0, 1), (0, 1, 9), (0, 2, 2), (1, 0, 3), (3, 3, 4)]
        m.remove_at(1)  # 删中间项不破坏其余项的严格递增
        assert snapshot(m) == [(0, 0, 1), (0, 2, 2), (1, 0, 3), (3, 3, 4)]

    def test_canonical_order_example(self) -> None:
        """契约 §5 示例：3×3 矩阵含 (0,1)=5、(2,0)=3 → [[0,1,5],[2,0,3]]。"""
        m = SparseMatrix()
        m.append((0, 1, 5))
        m.append((2, 0, 3))
        assert snapshot(m) == [(0, 1, 5), (2, 0, 3)]

    def test_contains_non_triple_always_false(self) -> None:
        """contains 是谓词不是校验器：非三元组形态恒 False 不抛错。"""
        m = SparseMatrix()
        m.append((0, 0, 1))
        assert m.contains((0, 0)) is False  # 长度非 3
        assert m.contains((0, 0, 1, 1)) is False
        assert m.contains("not a triple") is False  # type: ignore[arg-type]


class TestSparseMatrixReferenceSemantics:
    """引用语义（契约 §3 Python 条目）。"""

    def test_alias_is_reference(self) -> None:
        m = SparseMatrix()
        b = m
        b.append((0, 0, 1))
        assert m.size() == 1
        assert m is b

    def test_deepcopy_is_independent(self) -> None:
        m = SparseMatrix()
        m.append((0, 0, 1))
        m.append((1, 1, 2))
        b = copy.deepcopy(m)
        assert b is not m
        assert snapshot(b) == [(0, 0, 1), (1, 1, 2)]
        b.append((2, 2, 3))
        assert m.size() == 2
        assert b.size() == 3

    def test_initial_state(self) -> None:
        m = SparseMatrix()
        assert m.size() == 0
        assert m.empty() is True
