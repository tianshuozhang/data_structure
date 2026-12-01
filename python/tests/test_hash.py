"""hash 测试：spec/tests/hash.json 矩阵逐 case 转写 + 契约附加用例。

覆盖（契约 §7）：
  - 矩阵 case 1~6：空哈希表构造、乱序插入 → 插入序快照、erase 后插入序保持、
    find 返回值、contains 真假两分支、clear 后可继续 insert；
  - 矩阵 error case 7~12：KEY_EXISTS×2 + NOT_FOUND×4（FORMAT.md §4 门禁：
    本结构两码各至少 1 条，NOT_FOUND 覆盖 erase 空/erase 不存在/find 不存在/
    erase 后 find 四场景）；
  - SPEC_ID 对账；引用语义；fail-before-mutate。

哈希表是无序结构，assert_items 快照 = 插入序（按 insert 调用次序，erase 后
保持剩余键原始插入相对序——不变量 5）。
"""

import copy

import pytest

from dslib.hash import Hash

ADT = "hash"
SPEC_VERSION = 1


def insert_order(h: Hash) -> list[int]:
    """插入序快照（契约 §5 规范顺序，assert_items 口径）——__iter__ 即插入序。"""
    return list(h)


class TestHashMatrix:
    """矩阵 case 逐个转写。"""

    def test_case_1_empty(self) -> None:
        """case 1：空哈希表构造 + assert_size/assert_items([]) + empty。"""
        h = Hash()
        assert h.size() == 0
        assert insert_order(h) == []
        assert h.empty() is True

    def test_case_2_single_insert(self) -> None:
        """case 2：单键 insert 5（size=1，assert_items [5]，find 返回 5，
        contains 真假两分支）。"""
        h = Hash()
        h.insert(5)
        assert h.size() == 1
        assert insert_order(h) == [5]
        assert h.find(5) == 5
        assert h.contains(5) is True
        assert h.contains(3) is False
        assert h.empty() is False

    def test_case_3_four_inserts_insertion_order(self) -> None:
        """case 3：乱序 insert 5,3,8,1（size=4，assert_items [5,3,8,1] 插入序，
        find 各返回自身，contains 真假两分支）。"""
        h = Hash()
        h.insert(5)
        h.insert(3)
        h.insert(8)
        h.insert(1)
        assert h.size() == 4
        assert insert_order(h) == [5, 3, 8, 1]  # 插入序，非升序
        assert h.find(3) == 3
        assert h.find(1) == 1
        assert h.find(8) == 8
        assert h.contains(8) is True
        assert h.contains(9) is False

    def test_case_4_erase_keeps_insertion_order(self) -> None:
        """case 4：erase 中间键后插入序保持（不变量 5）。

        insert 5,3,8,1 → erase 3 → [5,8,1]（3 移除，剩余保持原始插入相对序）；
        erase 8 → [5,1]；contains 3 假、contains 5/1 真。
        """
        h = Hash()
        h.insert(5)
        h.insert(3)
        h.insert(8)
        h.insert(1)
        h.erase(3)
        assert h.size() == 3
        assert insert_order(h) == [5, 8, 1]  # 剩余键保持原始插入相对序
        h.erase(8)
        assert h.size() == 2
        assert insert_order(h) == [5, 1]
        assert h.contains(3) is False
        assert h.contains(5) is True
        assert h.contains(1) is True

    def test_case_5_find_and_contains(self) -> None:
        """case 5：insert 10,20,30（find 各返回自身，contains 真假两分支）。"""
        h = Hash()
        h.insert(10)
        h.insert(20)
        h.insert(30)
        assert h.find(10) == 10
        assert h.find(20) == 20
        assert h.find(30) == 30
        assert h.contains(10) is True
        assert h.contains(40) is False

    def test_case_6_contains_empty(self) -> None:
        """case 6：空哈希表 contains 恒假 + empty 真。"""
        h = Hash()
        assert h.contains(7) is False
        assert h.empty() is True

    def test_case_7_clear_and_reinsert(self) -> None:
        """case 7：clear 后可继续 insert（回到空哈希表重新插入）。"""
        h = Hash()
        h.insert(5)
        h.insert(3)
        h.clear()
        assert h.size() == 0
        assert insert_order(h) == []
        assert h.empty() is True
        h.insert(7)
        assert h.size() == 1
        assert insert_order(h) == [7]
        assert h.find(7) == 7

    def test_case_8_error_key_exists(self) -> None:
        """case 8：重复键 insert → ValueError（dslib.KEY_EXISTS）。"""
        h = Hash()
        h.insert(5)
        with pytest.raises(ValueError, match="dslib.KEY_EXISTS"):
            h.insert(5)
        assert h.size() == 1  # fail before mutate

    def test_case_9_error_key_exists_after_other(self) -> None:
        """case 9：insert 5,3 后再 insert 5 → ValueError（dslib.KEY_EXISTS）。"""
        h = Hash()
        h.insert(5)
        h.insert(3)
        with pytest.raises(ValueError, match="dslib.KEY_EXISTS"):
            h.insert(5)
        assert h.size() == 2  # fail before mutate

    def test_case_10_error_erase_empty(self) -> None:
        """case 10：空哈希表 erase → KeyError（dslib.NOT_FOUND）。"""
        h = Hash()
        with pytest.raises(KeyError, match="dslib.NOT_FOUND"):
            h.erase(1)
        assert h.size() == 0  # fail before mutate

    def test_case_11_error_erase_not_found(self) -> None:
        """case 11：非空哈希表 erase 不存在键 → KeyError（dslib.NOT_FOUND）。"""
        h = Hash()
        h.insert(5)
        with pytest.raises(KeyError, match="dslib.NOT_FOUND"):
            h.erase(9)
        assert h.size() == 1  # fail before mutate

    def test_case_12_error_find_not_found(self) -> None:
        """case 12：非空哈希表 find 不存在键 → KeyError（dslib.NOT_FOUND）。"""
        h = Hash()
        h.insert(5)
        h.insert(3)
        with pytest.raises(KeyError, match="dslib.NOT_FOUND"):
            h.find(9)

    def test_case_13_error_find_after_erase(self) -> None:
        """case 13：erase 3 后 find 3 → KeyError（dslib.NOT_FOUND）。"""
        h = Hash()
        h.insert(5)
        h.insert(3)
        h.erase(3)
        with pytest.raises(KeyError, match="dslib.NOT_FOUND"):
            h.find(3)


class TestHashContract:
    """契约附加用例。"""

    def test_spec_id(self) -> None:
        """SPEC_ID 对账（契约 §6）。"""
        assert Hash.SPEC_ID == f"dslib.{ADT}@{SPEC_VERSION}"

    def test_negative_keys(self) -> None:
        """负整数键正常工作（哈希函数 abs(e) % m 处理负数）。"""
        h = Hash()
        h.insert(-3)
        h.insert(-1)
        h.insert(0)
        assert h.size() == 3
        assert h.contains(-3) is True
        assert h.find(-3) == -3
        assert insert_order(h) == [-3, -1, 0]

    def test_fail_before_mutate_erase_not_found(self) -> None:
        """契约 §2 不变量 6：NOT_FOUND 抛错后桶数组不变。"""
        h = Hash()
        h.insert(5)
        h.insert(3)
        before = insert_order(h)
        with pytest.raises(KeyError, match="dslib.NOT_FOUND"):
            h.erase(7)
        assert h.size() == 2
        assert insert_order(h) == before

    def test_erase_does_not_reorder(self) -> None:
        """契约 §2 不变量 5：erase 后剩余键保持原始插入相对序（不重排）。"""
        h = Hash()
        for e in (5, 3, 8, 1, 9):
            h.insert(e)
        h.erase(8)  # 删中间键
        assert insert_order(h) == [5, 3, 1, 9]  # 剩余键相对序不变
        h.erase(5)  # 删首键
        assert insert_order(h) == [3, 1, 9]
        h.erase(9)  # 删尾键
        assert insert_order(h) == [3, 1]


class TestHashReferenceSemantics:
    """引用语义（契约 §3 Python 条目）。"""

    def test_alias_is_reference(self) -> None:
        h = Hash()
        b = h
        b.insert(1)
        assert h.size() == 1
        assert h is b

    def test_deepcopy_is_independent(self) -> None:
        h = Hash()
        h.insert(5)
        h.insert(3)
        b = copy.deepcopy(h)
        assert b is not h
        assert b.size() == 2
        b.insert(8)
        assert h.size() == 2  # 原对象不受影响
        assert b.size() == 3

    def test_initial_state(self) -> None:
        h = Hash()
        assert h.size() == 0
        assert h.empty() is True
