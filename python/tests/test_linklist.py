"""linklist 测试：spec/tests/linklist.json 矩阵逐 case 转写 + 契约附加用例。

覆盖（契约 §7）：
  - 矩阵 case 1~7：get_at/set_at/insert_at/remove_at/append/contains 逐步教学；
  - 矩阵 error case 8~14：BOUNDS×6（读/写/插/删越界 + 空表删）+ INVALID×2；
  - SPEC_ID 对账（开发文档 §3.4）；
  - 引用语义（契约 §3 Python 条目：别名/深拷贝）；
  - fail-before-mutate（契约 §2 不变量 4）；
  - 与 seqlist 行为契约逐条同义的交叉验证锚点（契约 §7：同批行为用例）。
"""

import copy

import pytest

from dslib.linklist import LinkList

# 矩阵文件头对账（spec/tests/linklist.json：{"adt":"linklist","spec_version":1}）。
ADT = "linklist"
SPEC_VERSION = 1


class TestLinkListMatrix:
    """矩阵 case 逐个转写（ops/out 逐 op 对账；error case 断言异常类型与消息）。"""

    def test_case_1_basic_lifecycle(self) -> None:
        """case 1：empty→append→size→append→size/items→get_at×2→empty。"""
        l: LinkList[int] = LinkList()
        assert l.empty() is True
        l.append(1)
        assert l.size() == 1
        l.append(2)
        assert l.size() == 2
        assert list(l) == [1, 2]  # assert_items：规范顺序 = 下标正序
        assert l.get_at(0) == 1
        assert l.get_at(1) == 2
        assert l.empty() is False

    def test_case_2_insert_positions(self) -> None:
        """case 2：头插/中插/尾插（i == size）的逐步对账。"""
        l: LinkList[int] = LinkList()
        l.append(10)
        l.append(20)
        l.append(30)
        assert list(l) == [10, 20, 30]
        l.insert_at(0, 5)
        assert list(l) == [5, 10, 20, 30]
        l.insert_at(2, 15)
        assert list(l) == [5, 10, 15, 20, 30]
        l.insert_at(5, 40)  # i == size 即尾插
        assert l.size() == 6
        assert list(l) == [5, 10, 15, 20, 30, 40]

    def test_case_3_remove_positions(self) -> None:
        """case 3：中删/头删直至空表（remove_at 返回被移除元素）。"""
        l: LinkList[int] = LinkList()
        l.append(1)
        l.append(2)
        l.append(3)
        assert l.remove_at(1) == 2
        assert list(l) == [1, 3]
        assert l.size() == 2
        assert l.remove_at(0) == 1
        assert list(l) == [3]
        assert l.remove_at(0) == 3
        assert l.empty() is True
        assert l.size() == 0

    def test_case_4_set_at(self) -> None:
        """case 4：set_at 原位改写（字符串元素）。"""
        l: LinkList[str] = LinkList()
        l.append("a")
        l.append("b")
        l.set_at(1, "c")
        assert list(l) == ["a", "c"]
        assert l.get_at(1) == "c"
        assert l.size() == 2

    def test_case_5_clear_then_reuse(self) -> None:
        """case 5：clear 后 size==0 且可继续使用。"""
        l: LinkList[int] = LinkList()
        l.append(3)
        l.append(4)
        l.clear()
        assert l.size() == 0
        assert l.empty() is True
        l.append(7)
        assert list(l) == [7]

    def test_case_6_contains_both_branches(self) -> None:
        """case 6：contains 真假分支（首/中/尾元素各覆盖）。"""
        l: LinkList[int] = LinkList()
        l.append(1)
        l.append(2)
        l.append(3)
        assert l.contains(2) is True
        assert l.contains(9) is False
        assert l.contains(1) is True
        assert l.contains(3) is True

    def test_case_7_contains_on_empty(self) -> None:
        """case 7：空表 contains 恒假，不抛错（契约 §2 不变量 3）。"""
        l: LinkList[int] = LinkList()
        assert l.contains(1) is False

    def test_case_8_error_get_at_on_empty(self) -> None:
        """case 8：空表 get_at(0) → IndexError，消息含 "dslib.BOUNDS"。"""
        l: LinkList[int] = LinkList()
        with pytest.raises(IndexError, match="dslib.BOUNDS"):
            l.get_at(0)

    def test_case_9_error_get_at_out_of_range(self) -> None:
        """case 9：get_at(1)（size==1）→ IndexError（dslib.BOUNDS）。"""
        l: LinkList[int] = LinkList()
        l.append(1)
        with pytest.raises(IndexError, match="dslib.BOUNDS"):
            l.get_at(1)

    def test_case_10_error_set_at_out_of_range(self) -> None:
        """case 10：set_at(5, 2)（size==1）→ IndexError（dslib.BOUNDS）。"""
        l: LinkList[int] = LinkList()
        l.append(1)
        with pytest.raises(IndexError, match="dslib.BOUNDS"):
            l.set_at(5, 2)

    def test_case_11_error_insert_at_out_of_range_empty(self) -> None:
        """case 11：空表 insert_at(2, 1) → IndexError（dslib.BOUNDS）。"""
        l: LinkList[int] = LinkList()
        with pytest.raises(IndexError, match="dslib.BOUNDS"):
            l.insert_at(2, 1)

    def test_case_12_error_insert_at_out_of_range(self) -> None:
        """case 12：insert_at(2, 2)（size==1，i > size）→ IndexError（dslib.BOUNDS）。"""
        l: LinkList[int] = LinkList()
        l.append(1)
        with pytest.raises(IndexError, match="dslib.BOUNDS"):
            l.insert_at(2, 2)

    def test_case_13_error_remove_at_on_empty(self) -> None:
        """case 13：空表 remove_at(0) → IndexError（dslib.BOUNDS；空表非独立错误码场景）。"""
        l: LinkList[int] = LinkList()
        with pytest.raises(IndexError, match="dslib.BOUNDS"):
            l.remove_at(0)

    def test_case_14_error_remove_at_out_of_range(self) -> None:
        """case 14：remove_at(1)（size==1）→ IndexError（dslib.BOUNDS）。"""
        l: LinkList[int] = LinkList()
        l.append(1)
        with pytest.raises(IndexError, match="dslib.BOUNDS"):
            l.remove_at(1)

    def test_case_15_error_get_at_negative(self) -> None:
        """case 15：get_at(-1) → ValueError，消息含 "dslib.INVALID"。"""
        l: LinkList[int] = LinkList()
        l.append(1)
        l.append(2)
        with pytest.raises(ValueError, match="dslib.INVALID"):
            l.get_at(-1)

    def test_case_16_error_insert_at_negative(self) -> None:
        """case 16：insert_at(-1, 9) → ValueError，消息含 "dslib.INVALID"。"""
        l: LinkList[int] = LinkList()
        l.append(1)
        with pytest.raises(ValueError, match="dslib.INVALID"):
            l.insert_at(-1, 9)


class TestLinkListSpecId:
    """SPEC_ID 对账（契约 §6：与矩阵 spec_version 一致，不一致即 CI 失败）。"""

    def test_spec_id(self) -> None:
        assert LinkList.SPEC_ID == f"dslib.{ADT}@{SPEC_VERSION}"


class TestLinkListReferenceSemantics:
    """引用语义（契约 §3 Python 条目：默认引用；深拷贝须显式 copy.deepcopy）。"""

    def test_alias_is_reference(self) -> None:
        """b = a 为别名：对 b 的操作对 a 可见（非拷贝）。"""
        a: LinkList[int] = LinkList()
        b = a
        b.append(1)
        assert a.size() == 1
        assert a.get_at(0) == 1
        assert a is b

    def test_deepcopy_is_independent(self) -> None:
        """copy.deepcopy(a) 得独立副本：结点逐个复制，互不影响。"""
        a: LinkList[int] = LinkList()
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


class TestLinkListFailBeforeMutate:
    """fail-before-mutate（契约 §2 不变量 4：抛错路径下 size 与元素序列不变）。"""

    def test_set_at_out_of_range_keeps_state(self) -> None:
        l: LinkList[int] = LinkList()
        l.append(1)
        with pytest.raises(IndexError):
            l.set_at(5, 2)
        assert l.size() == 1
        assert list(l) == [1]

    def test_remove_at_out_of_range_keeps_state(self) -> None:
        l: LinkList[int] = LinkList()
        l.append(1)
        with pytest.raises(IndexError):
            l.remove_at(1)
        assert l.size() == 1
        assert list(l) == [1]

    def test_insert_at_out_of_range_keeps_state(self) -> None:
        l: LinkList[int] = LinkList()
        l.append(1)
        with pytest.raises(IndexError):
            l.insert_at(2, 2)
        assert l.size() == 1
        assert list(l) == [1]


class TestLinkListIdiomaticAliases:
    """惯用别名（§3.1：允许但不进矩阵等价测试核心断言——此处为加分用例）。"""

    def test_len_alias(self) -> None:
        l: LinkList[int] = LinkList()
        assert len(l) == 0
        l.append(1)
        assert len(l) == l.size() == 1

    def test_iter_readonly_in_order(self) -> None:
        """__iter__ 按规范顺序（下标正序）只读产出，不外泄结点/next 指针。"""
        l: LinkList[int] = LinkList()
        l.append(1)
        l.append(2)
        l.append(3)
        assert [e for e in l] == [1, 2, 3]
        l.append(4)
        assert l.size() == 4  # 迭代未改变状态
