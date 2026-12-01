"""skiplist 测试：spec/tests/skiplist.json 矩阵逐 case 转写 + 契约附加用例。

覆盖（契约 §7）：
  - 矩阵 case 1~8：空跳表构造、乱序插入 → 升序有序性、erase 后有序性保持、
    find 返回值、contains 真假两分支、min/max、单元素 min/max、clear 后可继续 insert；
  - 矩阵 error case 9~14：KEY_EXISTS×2 + NOT_FOUND×4 + EMPTY×2
    （FORMAT.md §4 门禁：本结构三码全覆盖）；
  - SPEC_ID 对账；引用语义；fail-before-mutate；有序性不变量。

跳表是有序结构，assert_items 快照 = 升序（底层有序链表顺序）。概率索引层跨语言/
跨运行不一致，但底层链表有序序列唯一确定（不依赖随机数——契约 §5）。
"""

import copy

import pytest

from dslib.skiplist import SkipList

ADT = "skiplist"
SPEC_VERSION = 1


def ascending(sl: SkipList) -> list[int]:
    """升序快照（契约 §5 规范顺序，assert_items 口径）——__iter__ 即升序。"""
    return list(sl)


class TestSkipListMatrix:
    """矩阵 case 逐个转写。"""

    def test_case_1_empty(self) -> None:
        """case 1：空跳表构造 + assert_size/assert_items([]) + empty。"""
        sl = SkipList()
        assert sl.size() == 0
        assert ascending(sl) == []
        assert sl.empty() is True

    def test_case_2_single_insert(self) -> None:
        """case 2：单键 insert 5（size=1，assert_items [5]，find 返回 5，
        contains 真假两分支）。"""
        sl = SkipList()
        sl.insert(5)
        assert sl.size() == 1
        assert ascending(sl) == [5]
        assert sl.find(5) == 5
        assert sl.contains(5) is True
        assert sl.contains(3) is False
        assert sl.empty() is False

    def test_case_3_seven_inserts_ascending(self) -> None:
        """case 3：乱序 insert 5,3,8,1,4,7,9（size=7，assert_items [1,3,4,5,7,8,9] 升序，
        find 各返回自身，contains 真假两分支）。"""
        sl = SkipList()
        for e in (5, 3, 8, 1, 4, 7, 9):
            sl.insert(e)
        assert sl.size() == 7
        assert ascending(sl) == [1, 3, 4, 5, 7, 8, 9]
        assert sl.find(3) == 3
        assert sl.find(4) == 4
        assert sl.find(8) == 8
        assert sl.contains(9) is True
        assert sl.contains(6) is False

    def test_case_4_erase_keeps_ascending(self) -> None:
        """case 4：erase 中间键后升序保持。

        insert 5,3,8,1,4 → erase 3 → [1,4,5,8]；erase 1 → [4,5,8]；
        contains 3 假、contains 4 真。
        """
        sl = SkipList()
        for e in (5, 3, 8, 1, 4):
            sl.insert(e)
        sl.erase(3)
        assert sl.size() == 4
        assert ascending(sl) == [1, 4, 5, 8]
        sl.erase(1)
        assert sl.size() == 3
        assert ascending(sl) == [4, 5, 8]
        assert sl.contains(3) is False
        assert sl.contains(4) is True

    def test_case_5_find_and_contains(self) -> None:
        """case 5：insert 5,3,8（find 各返回自身，contains 真假两分支）。"""
        sl = SkipList()
        sl.insert(5)
        sl.insert(3)
        sl.insert(8)
        assert sl.find(3) == 3
        assert sl.find(8) == 8
        assert sl.find(5) == 5
        assert sl.contains(8) is True
        assert sl.contains(6) is False

    def test_case_6_contains_empty(self) -> None:
        """case 6：空跳表 contains 恒假 + empty 真。"""
        sl = SkipList()
        assert sl.contains(7) is False
        assert sl.empty() is True

    def test_case_7_min_max(self) -> None:
        """case 7：insert 5,3,8,1（min=1，max=8）。"""
        sl = SkipList()
        for e in (5, 3, 8, 1):
            sl.insert(e)
        assert sl.min() == 1
        assert sl.max() == 8

    def test_case_8_single_element_min_max(self) -> None:
        """case 8：单元素 insert 4（min=4，max=4）。"""
        sl = SkipList()
        sl.insert(4)
        assert sl.min() == 4
        assert sl.max() == 4

    def test_case_9_clear_and_reinsert(self) -> None:
        """case 9：clear 后可继续 insert（回到空跳表重新插入）。"""
        sl = SkipList()
        sl.insert(5)
        sl.insert(3)
        sl.insert(8)
        sl.insert(1)
        sl.clear()
        assert sl.size() == 0
        assert ascending(sl) == []
        assert sl.empty() is True
        sl.insert(7)
        assert sl.size() == 1
        assert ascending(sl) == [7]
        assert sl.find(7) == 7

    def test_case_10_error_key_exists(self) -> None:
        """case 10：重复键 insert → ValueError（dslib.KEY_EXISTS）。"""
        sl = SkipList()
        sl.insert(5)
        with pytest.raises(ValueError, match="dslib.KEY_EXISTS"):
            sl.insert(5)
        assert sl.size() == 1  # fail before mutate

    def test_case_11_error_key_exists_after_other(self) -> None:
        """case 11：insert 5,3 后再 insert 5 → ValueError（dslib.KEY_EXISTS）。"""
        sl = SkipList()
        sl.insert(5)
        sl.insert(3)
        with pytest.raises(ValueError, match="dslib.KEY_EXISTS"):
            sl.insert(5)
        assert sl.size() == 2  # fail before mutate

    def test_case_12_error_erase_empty(self) -> None:
        """case 12：空跳表 erase → KeyError（dslib.NOT_FOUND）。"""
        sl = SkipList()
        with pytest.raises(KeyError, match="dslib.NOT_FOUND"):
            sl.erase(1)
        assert sl.size() == 0  # fail before mutate

    def test_case_13_error_erase_not_found(self) -> None:
        """case 13：非空跳表 erase 不存在键 → KeyError（dslib.NOT_FOUND）。"""
        sl = SkipList()
        sl.insert(5)
        with pytest.raises(KeyError, match="dslib.NOT_FOUND"):
            sl.erase(9)
        assert sl.size() == 1  # fail before mutate

    def test_case_14_error_find_not_found(self) -> None:
        """case 14：非空跳表 find 不存在键 → KeyError（dslib.NOT_FOUND）。"""
        sl = SkipList()
        sl.insert(5)
        sl.insert(3)
        with pytest.raises(KeyError, match="dslib.NOT_FOUND"):
            sl.find(9)

    def test_case_15_error_min_empty(self) -> None:
        """case 15：空跳表 min → IndexError（dslib.EMPTY）。"""
        sl = SkipList()
        with pytest.raises(IndexError, match="dslib.EMPTY"):
            sl.min()

    def test_case_16_error_max_after_clear(self) -> None:
        """case 16：insert 5 → max → clear → max → IndexError（dslib.EMPTY）。"""
        sl = SkipList()
        sl.insert(5)
        assert sl.max() == 5
        sl.clear()
        with pytest.raises(IndexError, match="dslib.EMPTY"):
            sl.max()


class TestSkipListContract:
    """契约附加用例。"""

    def test_spec_id(self) -> None:
        """SPEC_ID 对账（契约 §6）。"""
        assert SkipList.SPEC_ID == f"dslib.{ADT}@{SPEC_VERSION}"

    def test_ascending_invariant(self) -> None:
        """契约 §2 不变量 1：任意操作序列后底层链表严格递增。"""
        sl = SkipList()
        for e in (7, 2, 9, 4, 1, 8, 3):
            sl.insert(e)
        sl.erase(2)
        items = ascending(sl)
        for i in range(len(items) - 1):
            assert items[i] < items[i + 1]  # 严格递增（无重复）

    def test_fail_before_mutate_erase_not_found(self) -> None:
        """契约 §2 不变量 6：NOT_FOUND 抛错后底层链表不变。"""
        sl = SkipList()
        for e in (5, 3):
            sl.insert(e)
        before = ascending(sl)
        with pytest.raises(KeyError, match="dslib.NOT_FOUND"):
            sl.erase(7)
        assert sl.size() == 2
        assert ascending(sl) == before

    def test_min_max_readonly(self) -> None:
        """min/max 只读观测：不改变跳表。"""
        sl = SkipList()
        for e in (5, 3, 8):
            sl.insert(e)
        assert sl.min() == 3
        assert sl.max() == 8
        assert ascending(sl) == [3, 5, 8]
        assert sl.size() == 3

    def test_negative_keys(self) -> None:
        """负整数键正常工作（有序性保持）。"""
        sl = SkipList()
        sl.insert(-3)
        sl.insert(0)
        sl.insert(-1)
        assert ascending(sl) == [-3, -1, 0]
        assert sl.min() == -3
        assert sl.max() == 0


class TestSkipListReferenceSemantics:
    """引用语义（契约 §3 Python 条目）。"""

    def test_alias_is_reference(self) -> None:
        sl = SkipList()
        b = sl
        b.insert(1)
        assert sl.size() == 1
        assert sl is b

    def test_deepcopy_is_independent(self) -> None:
        sl = SkipList()
        for e in (5, 3, 8, 1):
            sl.insert(e)
        b = copy.deepcopy(sl)
        assert b is not sl
        assert b.size() == 4
        b.insert(0)
        assert sl.size() == 4  # 原对象不受影响
        assert b.min() == 0

    def test_initial_state(self) -> None:
        sl = SkipList()
        assert sl.size() == 0
        assert sl.empty() is True
