"""seqlist 测试：spec/tests/seqlist.json 矩阵逐 case 转写 + 契约附加用例。

覆盖（契约 §7）：
  - 矩阵 case 1~8：get_at/set_at/insert_at/remove_at/append/contains 逐步教学；
  - 矩阵 error case 9~13：BOUNDS×3 + INVALID×2（errors.json 两码覆盖）；
  - 尾插等价性（insert_at(size, e) ≡ append(e)）；
  - SPEC_ID 对账（开发文档 §3.4）；
  - 引用语义（契约 §3 Python 条目：别名/深拷贝）；
  - fail-before-mutate（契约 §2 不变量 4）。
"""

import copy

import pytest

from dslib.seqlist import SeqList

# 矩阵文件头对账（spec/tests/seqlist.json：{"adt":"seqlist","spec_version":1}）。
ADT = "seqlist"
SPEC_VERSION = 1


class TestSeqListMatrix:
    """矩阵 case 逐个转写（ops/out 逐 op 对账；error case 断言异常类型与消息）。"""

    def test_case_1_get_set(self) -> None:
        """case 1：append×2 → get_at×2 → set_at → items。"""
        s: SeqList[int] = SeqList()
        s.append(1)
        s.append(2)
        assert s.size() == 2
        assert list(s) == [1, 2]
        assert s.get_at(0) == 1
        assert s.get_at(1) == 2
        s.set_at(1, 9)
        assert list(s) == [1, 9]

    def test_case_2_head_and_middle_insert(self) -> None:
        """case 2：头插/中插的右移对账（含 insert_at(size) 尾插）。"""
        s: SeqList[int] = SeqList()
        s.insert_at(0, 1)
        assert list(s) == [1]
        s.insert_at(0, 2)
        assert list(s) == [2, 1]
        s.insert_at(1, 3)
        assert list(s) == [2, 3, 1]
        assert s.size() == 3

    def test_case_3_tail_insert_equivalence(self) -> None:
        """case 3：insert_at(3, 4) 尾插（i == size 合法）。"""
        s: SeqList[int] = SeqList()
        s.append(1)
        s.append(2)
        s.append(3)
        s.insert_at(3, 4)
        assert list(s) == [1, 2, 3, 4]
        assert s.size() == 4

    def test_case_4_remove_to_empty(self) -> None:
        """case 4：插入/移除交替直至空表。"""
        s: SeqList[int] = SeqList()
        s.append(10)
        s.insert_at(1, 10)
        assert s.size() == 2
        assert list(s) == [10, 10]
        assert s.remove_at(0) == 10
        assert s.size() == 1
        assert s.remove_at(0) == 10
        assert s.size() == 0
        assert list(s) == []
        assert s.empty() is True

    def test_case_5_remove_last_of_two(self) -> None:
        """case 5：单元素表 remove_at(0)。"""
        s: SeqList[int] = SeqList()
        s.append(5)
        assert s.remove_at(0) == 5
        assert s.size() == 0
        assert s.empty() is True

    def test_case_6_contains_both_branches(self) -> None:
        """case 6：contains 真假两分支。"""
        s: SeqList[int] = SeqList()
        s.append(1)
        s.append(2)
        assert s.contains(2) is True
        assert s.contains(9) is False
        assert s.empty() is False

    def test_case_7_contains_on_empty(self) -> None:
        """case 7：空表 contains 恒假，不抛错（契约 §2 不变量 3）。"""
        s: SeqList[int] = SeqList()
        assert s.contains(7) is False

    def test_case_8_clear(self) -> None:
        """case 8：clear 后 size==0、items==[]、empty 为真。"""
        s: SeqList[int] = SeqList()
        s.append(1)
        s.append(2)
        s.clear()
        assert s.size() == 0
        assert list(s) == []
        assert s.empty() is True

    def test_case_9_error_get_at_out_of_range(self) -> None:
        """case 9：空表 get_at(0) → IndexError，消息含 "dslib.BOUNDS"。"""
        s: SeqList[int] = SeqList()
        with pytest.raises(IndexError, match="dslib.BOUNDS"):
            s.get_at(0)

    def test_case_10_error_remove_at_out_of_range(self) -> None:
        """case 10：remove_at(1) 越界（size==1）→ IndexError（dslib.BOUNDS）。"""
        s: SeqList[int] = SeqList()
        s.append(1)
        with pytest.raises(IndexError, match="dslib.BOUNDS"):
            s.remove_at(1)

    def test_case_11_error_insert_at_out_of_range(self) -> None:
        """case 11：空表 insert_at(2, 1) 越界（i > size）→ IndexError（dslib.BOUNDS）。"""
        s: SeqList[int] = SeqList()
        with pytest.raises(IndexError, match="dslib.BOUNDS"):
            s.insert_at(2, 1)

    def test_case_12_error_get_at_negative(self) -> None:
        """case 12：get_at(-1) → ValueError，消息含 "dslib.INVALID"。"""
        s: SeqList[int] = SeqList()
        with pytest.raises(ValueError, match="dslib.INVALID"):
            s.get_at(-1)

    def test_case_13_error_insert_at_negative(self) -> None:
        """case 13：insert_at(-1, 1) → ValueError，消息含 "dslib.INVALID"。"""
        s: SeqList[int] = SeqList()
        with pytest.raises(ValueError, match="dslib.INVALID"):
            s.insert_at(-1, 1)


class TestSeqListSpecId:
    """SPEC_ID 对账（契约 §6：与矩阵 spec_version 一致，不一致即 CI 失败）。"""

    def test_spec_id(self) -> None:
        assert SeqList.SPEC_ID == f"dslib.{ADT}@{SPEC_VERSION}"


class TestSeqListReferenceSemantics:
    """引用语义（契约 §3 Python 条目：默认引用；深拷贝须显式 copy.deepcopy）。"""

    def test_alias_is_reference(self) -> None:
        """b = a 为别名：对 b 的操作对 a 可见（非拷贝）。"""
        a: SeqList[int] = SeqList()
        b = a
        b.append(1)
        assert a.size() == 1
        assert a.get_at(0) == 1
        assert a is b

    def test_deepcopy_is_independent(self) -> None:
        """copy.deepcopy(a) 得独立副本：互不影响。"""
        a: SeqList[int] = SeqList()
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


class TestSeqListFailBeforeMutate:
    """fail-before-mutate（契约 §2 不变量 4：抛错路径下 size 与元素序列不变）。"""

    def test_set_at_out_of_range_keeps_state(self) -> None:
        s: SeqList[int] = SeqList()
        s.append(1)
        with pytest.raises(IndexError):
            s.set_at(5, 2)
        assert s.size() == 1
        assert list(s) == [1]

    def test_insert_at_out_of_range_keeps_state(self) -> None:
        s: SeqList[int] = SeqList()
        s.append(1)
        with pytest.raises(IndexError):
            s.insert_at(2, 9)
        assert s.size() == 1
        assert list(s) == [1]

    def test_insert_at_negative_keeps_state(self) -> None:
        s: SeqList[int] = SeqList()
        s.append(1)
        with pytest.raises(ValueError):
            s.insert_at(-1, 9)
        assert s.size() == 1
        assert list(s) == [1]

    def test_remove_at_out_of_range_keeps_state(self) -> None:
        s: SeqList[int] = SeqList()
        s.append(1)
        s.append(2)
        with pytest.raises(IndexError):
            s.remove_at(2)
        assert s.size() == 2
        assert list(s) == [1, 2]
