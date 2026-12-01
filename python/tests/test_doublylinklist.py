"""doublylinklist 测试：spec/tests/doublylinklist.json 矩阵逐 case 转写 + 契约附加用例。

覆盖（契约 §7；与 linklist 矩阵行为用例同构）：
  - 矩阵 case 1~6：append/insert_at/get_at/set_at/remove_at/contains 逐步教学；
  - 矩阵 error case 7~12：BOUNDS×5 + INVALID×1（本结构用到的两码全覆盖）；
  - SPEC_ID 对账（开发文档 §3.4）；
  - 引用语义（契约 §3 Python 条目：别名/深拷贝）；
  - fail-before-mutate（契约 §2 不变量 4）；
  - 双向对称性（契约 §2 不变量 2）。
"""

import copy

import pytest

from dslib.doublylinklist import DoublyLinkList

# 矩阵文件头对账（spec/tests/doublylinklist.json：
# {"adt":"doublylinklist","spec_version":1}）。
ADT = "doublylinklist"
SPEC_VERSION = 1


class TestDoublyLinkListMatrix:
    """矩阵 case 逐个转写（ops/out 逐 op 对账；error case 断言异常类型与消息）。"""

    def test_case_1_basic_lifecycle(self) -> None:
        """case 1：empty→append×2→头插→size/items→get_at×2→尾删→size/items。"""
        d: DoublyLinkList[int] = DoublyLinkList()
        assert d.empty() is True
        d.append(1)
        d.append(2)
        d.insert_at(0, 0)
        assert d.size() == 3
        assert list(d) == [0, 1, 2]  # assert_items：规范顺序 = 头→尾
        assert d.get_at(0) == 0
        assert d.get_at(2) == 2
        assert d.remove_at(2) == 2
        assert d.size() == 2
        assert list(d) == [0, 1]

    def test_case_2_full_operation_mix(self) -> None:
        """case 2：append/insert_at/set_at/get_at/remove_at/contains 混合。"""
        d: DoublyLinkList[int] = DoublyLinkList()
        d.append(10)
        d.append(20)
        d.append(30)
        d.insert_at(1, 15)
        assert list(d) == [10, 15, 20, 30]
        d.set_at(2, 25)
        assert d.get_at(2) == 25
        assert d.remove_at(1) == 15
        assert list(d) == [10, 25, 30]
        assert d.size() == 3
        assert d.contains(25) is True
        assert d.contains(99) is False

    def test_case_3_insert_then_remove_single(self) -> None:
        """case 3：单元素建/删。"""
        d: DoublyLinkList[int] = DoublyLinkList()
        d.insert_at(0, 5)
        assert d.size() == 1
        assert d.remove_at(0) == 5
        assert d.empty() is True

    def test_case_4_string_elements(self) -> None:
        """case 4：字符串元素（元素类型泛化）。"""
        d: DoublyLinkList[str] = DoublyLinkList()
        d.append("a")
        d.append("b")
        assert list(d) == ["a", "b"]
        assert d.get_at(1) == "b"
        assert d.remove_at(1) == "b"
        assert d.size() == 1

    def test_case_5_clear(self) -> None:
        """case 5：clear 后 size==0 且 empty 为真。"""
        d: DoublyLinkList[int] = DoublyLinkList()
        d.append(3)
        d.append(4)
        d.clear()
        assert d.size() == 0
        assert d.empty() is True

    def test_case_6_remove_then_contains(self) -> None:
        """case 6：删尽后 contains 恒假。"""
        d: DoublyLinkList[int] = DoublyLinkList()
        d.append(7)
        assert d.remove_at(0) == 7
        assert d.size() == 0
        assert d.contains(7) is False

    def test_case_7_error_get_at_on_empty(self) -> None:
        """case 7：空表 get_at(0) → IndexError，消息含 "dslib.BOUNDS"。"""
        d: DoublyLinkList[int] = DoublyLinkList()
        with pytest.raises(IndexError, match="dslib.BOUNDS"):
            d.get_at(0)

    def test_case_8_error_get_at_out_of_range(self) -> None:
        """case 8：get_at(1)（size==1）→ IndexError（dslib.BOUNDS）。"""
        d: DoublyLinkList[int] = DoublyLinkList()
        d.append(1)
        with pytest.raises(IndexError, match="dslib.BOUNDS"):
            d.get_at(1)

    def test_case_9_error_set_at_out_of_range(self) -> None:
        """case 9：set_at(1, 2)（size==1）→ IndexError（dslib.BOUNDS）。"""
        d: DoublyLinkList[int] = DoublyLinkList()
        d.append(1)
        with pytest.raises(IndexError, match="dslib.BOUNDS"):
            d.set_at(1, 2)

    def test_case_10_error_remove_at_out_of_range(self) -> None:
        """case 10：remove_at(1)（size==1）→ IndexError（dslib.BOUNDS）。"""
        d: DoublyLinkList[int] = DoublyLinkList()
        d.append(1)
        with pytest.raises(IndexError, match="dslib.BOUNDS"):
            d.remove_at(1)

    def test_case_11_error_insert_at_negative(self) -> None:
        """case 11：insert_at(-1, 5) → ValueError，消息含 "dslib.INVALID"。"""
        d: DoublyLinkList[int] = DoublyLinkList()
        with pytest.raises(ValueError, match="dslib.INVALID"):
            d.insert_at(-1, 5)

    def test_case_12_error_insert_at_out_of_range(self) -> None:
        """case 12：insert_at(3, 5)（size==1，i > size）→ IndexError（dslib.BOUNDS）。"""
        d: DoublyLinkList[int] = DoublyLinkList()
        d.append(1)
        with pytest.raises(IndexError, match="dslib.BOUNDS"):
            d.insert_at(3, 5)

    def test_case_13_error_get_at_after_clear(self) -> None:
        """case 13：append 后 clear 再 get_at(0) → IndexError（dslib.BOUNDS）。"""
        d: DoublyLinkList[int] = DoublyLinkList()
        d.append(8)
        d.clear()
        with pytest.raises(IndexError, match="dslib.BOUNDS"):
            d.get_at(0)


class TestDoublyLinkListSpecId:
    """SPEC_ID 对账（契约 §6：与矩阵 spec_version 一致，不一致即 CI 失败）。"""

    def test_spec_id(self) -> None:
        assert DoublyLinkList.SPEC_ID == f"dslib.{ADT}@{SPEC_VERSION}"


class TestDoublyLinkListReferenceSemantics:
    """引用语义（契约 §3 Python 条目：默认引用；深拷贝须显式 copy.deepcopy）。"""

    def test_alias_is_reference(self) -> None:
        """b = a 为别名：对 b 的操作对 a 可见（非拷贝）。"""
        a: DoublyLinkList[int] = DoublyLinkList()
        b = a
        b.append(1)
        assert a.size() == 1
        assert a.get_at(0) == 1
        assert a is b

    def test_deepcopy_is_independent(self) -> None:
        """copy.deepcopy(a) 得独立副本：结点逐个复制，互不影响。"""
        a: DoublyLinkList[int] = DoublyLinkList()
        a.append(1)
        a.append(2)
        b = copy.deepcopy(a)
        assert b is not a
        assert list(b) == [1, 2]
        b.append(3)
        assert a.size() == 2
        a.remove_at(0)
        assert b.size() == 3
        assert list(b) == [1, 2, 3]


class TestDoublyLinkListFailBeforeMutate:
    """fail-before-mutate（契约 §2 不变量 4：抛错路径下 size 与元素序列不变）。"""

    def test_set_at_out_of_range_keeps_state(self) -> None:
        d: DoublyLinkList[int] = DoublyLinkList()
        d.append(1)
        with pytest.raises(IndexError):
            d.set_at(1, 2)
        assert d.size() == 1
        assert list(d) == [1]

    def test_remove_at_out_of_range_keeps_state(self) -> None:
        d: DoublyLinkList[int] = DoublyLinkList()
        d.append(1)
        with pytest.raises(IndexError):
            d.remove_at(1)
        assert d.size() == 1
        assert list(d) == [1]

    def test_insert_at_out_of_range_keeps_state(self) -> None:
        d: DoublyLinkList[int] = DoublyLinkList()
        d.append(1)
        with pytest.raises(IndexError):
            d.insert_at(3, 5)
        assert d.size() == 1
        assert list(d) == [1]


class TestDoublyLinkListSymmetry:
    """双向对称性（契约 §2 不变量 2：正/逆序遍历互为反序；node.next.prev is node）。

    对称性是存储层不变量，公开观测只能通过元素序列表达：此处用「下标正序的
    元素序列」与「尾端下标操作实际 O(1)」的行为正确性间接对账。
    """

    def test_tail_index_operations(self) -> None:
        """尾端下标操作（get_at/remove_at/set_at 的 size-1 位）行为正确。"""
        d: DoublyLinkList[int] = DoublyLinkList()
        for e in (1, 2, 3, 4, 5):
            d.append(e)
        assert d.get_at(4) == 5
        d.set_at(4, 50)
        assert d.remove_at(4) == 50
        assert list(d) == [1, 2, 3, 4]

    def test_forward_and_backward_consistency(self) -> None:
        """正序构造后，从头端与尾端交替操作仍保持规范顺序一致。"""
        d: DoublyLinkList[int] = DoublyLinkList()
        for e in range(6):
            d.append(e)
        # 头/尾交替删除：0, 5, 1, 4 …
        assert d.remove_at(0) == 0
        assert d.remove_at(4) == 5
        assert d.remove_at(0) == 1
        assert d.remove_at(2) == 4
        assert list(d) == [2, 3]


class TestDoublyLinkListIdiomaticAliases:
    """惯用别名（§3.1：允许但不进矩阵等价测试核心断言——此处为加分用例）。"""

    def test_len_alias(self) -> None:
        d: DoublyLinkList[int] = DoublyLinkList()
        assert len(d) == 0
        d.append(1)
        assert len(d) == d.size() == 1

    def test_iter_readonly_in_order(self) -> None:
        """__iter__ 按规范顺序（头→尾）只读产出，不外泄结点/prev/next 指针。"""
        d: DoublyLinkList[int] = DoublyLinkList()
        d.append(1)
        d.append(2)
        d.append(3)
        assert [e for e in d] == [1, 2, 3]
        d.append(4)
        assert d.size() == 4  # 迭代未改变状态
