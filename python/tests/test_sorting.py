"""sorting 测试：spec/tests/sorting.json 矩阵逐 case 转写 + 契约附加用例。

覆盖（契约 §7）：
  - 矩阵 case 1~13：空数组、单元素、已序数组、逆序数组、乱序数组（含重复值）、
    重复值数组、负值数组、大数组（≥10 元素）、对称负正、单元素、全等值、
    二元素、大范围正负；
  - 本结构无 error 用例（纯函数不抛错，§4）——FORMAT.md §4 门禁为空集；
  - SPEC_ID 对账；纯函数不修改输入；元素守恒不变量。

排序是算法函数库（非容器）：sort 为无状态纯函数（输入数组 → 输出有序数组）。
本实现选择归并排序（稳定，O(n log n) avg/worst，space O(n)）。
"""

import copy

import pytest

from dslib.sorting import SPEC_ID, sort

ADT = "sorting"
SPEC_VERSION = 1


class TestSortingMatrix:
    """矩阵 case 逐个转写。"""

    def test_case_1_empty(self) -> None:
        """case 1：sort([]) → []（边界不变量 4）。"""
        assert sort([]) == []

    def test_case_2_single_element(self) -> None:
        """case 2：sort([42]) → [42]（边界不变量 4）。"""
        assert sort([42]) == [42]

    def test_case_3_already_sorted(self) -> None:
        """case 3：sort([1,2,3,4,5]) → [1,2,3,4,5]（已升序输入保持不变）。"""
        assert sort([1, 2, 3, 4, 5]) == [1, 2, 3, 4, 5]

    def test_case_4_reverse(self) -> None:
        """case 4：sort([5,4,3,2,1]) → [1,2,3,4,5]（完全逆序翻转）。"""
        assert sort([5, 4, 3, 2, 1]) == [1, 2, 3, 4, 5]

    def test_case_5_random_with_duplicates(self) -> None:
        """case 5：sort([3,1,4,1,5,9,2,6]) → [1,1,2,3,4,5,6,9]（含重复值乱序）。"""
        assert sort([3, 1, 4, 1, 5, 9, 2, 6]) == [1, 1, 2, 3, 4, 5, 6, 9]

    def test_case_6_all_duplicates(self) -> None:
        """case 6：sort([3,3,1,1,2,2]) → [1,1,2,2,3,3]（重复元素保留——元素守恒）。"""
        assert sort([3, 3, 1, 1, 2, 2]) == [1, 1, 2, 2, 3, 3]

    def test_case_7_negative_values(self) -> None:
        """case 7：sort([-3,1,-1,0,2]) → [-3,-1,0,1,2]（含负整数的升序）。"""
        assert sort([-3, 1, -1, 0, 2]) == [-3, -1, 0, 1, 2]

    def test_case_8_large_array(self) -> None:
        """case 8：sort([7,2,9,4,3,8,1,6,5,0]) → [0,1,2,3,4,5,6,7,8,9]（≥10 元素）。"""
        assert sort([7, 2, 9, 4, 3, 8, 1, 6, 5, 0]) == [0, 1, 2, 3, 4, 5, 6, 7, 8, 9]

    def test_case_9_symmetric_neg_pos(self) -> None:
        """case 9：sort([10,-10,5,-5,0]) → [-10,-5,0,5,10]（对称正负）。"""
        assert sort([10, -10, 5, -5, 0]) == [-10, -5, 0, 5, 10]

    def test_case_10_single_one(self) -> None:
        """case 10：sort([1]) → [1]（单元素）。"""
        assert sort([1]) == [1]

    def test_case_11_all_same(self) -> None:
        """case 11：sort([8,8,8,8]) → [8,8,8,8]（全等值）。"""
        assert sort([8, 8, 8, 8]) == [8, 8, 8, 8]

    def test_case_12_two_elements(self) -> None:
        """case 12：sort([2,1]) → [1,2]（二元素）。"""
        assert sort([2, 1]) == [1, 2]

    def test_case_13_large_range(self) -> None:
        """case 13：sort([100,50,25,75,0,-25]) → [-25,0,25,50,75,100]（大范围正负）。"""
        assert sort([100, 50, 25, 75, 0, -25]) == [-25, 0, 25, 50, 75, 100]


class TestSortingContract:
    """契约附加用例。"""

    def test_spec_id(self) -> None:
        """SPEC_ID 对账（契约 §6）。"""
        assert SPEC_ID == f"dslib.{ADT}@{SPEC_VERSION}"

    def test_pure_function_does_not_modify_input(self) -> None:
        """契约 §2 不变量 3：sort(arr) 不修改输入数组 arr（纯函数语义）。"""
        original = [5, 3, 8, 1, 9, 2]
        snapshot = copy.deepcopy(original)
        result = sort(original)
        assert original == snapshot  # 输入未被修改
        assert result == [1, 2, 3, 5, 8, 9]

    def test_element_conservation(self) -> None:
        """契约 §2 不变量 2：result 是 arr 的排列（多重度集合相同）。"""
        from collections import Counter
        test_cases = [
            [3, 1, 4, 1, 5, 9, 2, 6],
            [3, 3, 1, 1, 2, 2],
            [-3, 1, -1, 0, 2],
            [8, 8, 8, 8],
            [],
            [42],
        ]
        for arr in test_cases:
            result = sort(arr)
            assert len(result) == len(arr)  # 长度守恒
            assert Counter(result) == Counter(arr)  # 多重度守恒

    def test_ascending_invariant(self) -> None:
        """契约 §2 不变量 1：result[i] <= result[i+1]（升序，允许等值）。"""
        test_cases = [
            [3, 1, 4, 1, 5, 9, 2, 6],
            [5, 4, 3, 2, 1],
            [1, 2, 3, 4, 5],
            [-3, 1, -1, 0, 2],
            [8, 8, 8, 8],
            [],
            [42],
            [100, 50, 25, 75, 0, -25],
        ]
        for arr in test_cases:
            result = sort(arr)
            for i in range(len(result) - 1):
                assert result[i] <= result[i + 1], f"not ascending at {i}: {result}"

    def test_boundary_invariants(self) -> None:
        """契约 §2 不变量 4：sort([]) 返回 []；sort([e]) 返回 [e]。"""
        assert sort([]) == []
        assert sort([0]) == [0]
        assert sort([-1]) == [-1]
        assert sort([999]) == [999]

    def test_no_exceptions(self) -> None:
        """契约 §4：纯函数不抛错（对任意同质整数数组恒返回有效有序数组）。"""
        # 各种边界 case 都不应抛错
        sort([])
        sort([1])
        sort([1, 2])
        sort([2, 1])
        sort([-1, -2, -3])
        sort([0, 0, 0])
        sort(list(range(100, 0, -1)))  # 100..1 逆序
