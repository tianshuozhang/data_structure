"""deque 测试：spec/tests/deque.json 矩阵逐 case 转写 + 契约附加用例。

覆盖（契约 §7）：
  - 矩阵 case 1~4：双端交替操作（push_front/push_back 混合、pop_front/pop_back
    混合）的逐步教学；
  - 矩阵 error case 5~7："error":"EMPTY"×3（front 端与 back 端覆盖，契约 §7
    要求 ≥2 条）；
  - SPEC_ID 对账（开发文档 §3.4）；
  - 引用语义（契约 §3 Python 条目：别名/深拷贝）；
  - fail-before-mutate（契约 §2 不变量 4）；
  - 两端观测用「push 后立即 pop」观测法（契约 §4 边界裁定：本版不提供
    front/back 只读观测方法）。
"""

import copy

import pytest

from dslib.deque import Deque

# 矩阵文件头对账（spec/tests/deque.json：{"adt":"deque","spec_version":1}）。
ADT = "deque"
SPEC_VERSION = 1


class TestDequeMatrix:
    """矩阵 case 逐个转写（ops/out 逐 op 对账；error case 断言异常类型与消息）。"""

    def test_case_1_basic_both_ends(self) -> None:
        """case 1：push_back×2→push_front→size/items→pop_front→size→pop_back→items。"""
        d: Deque[int] = Deque()
        d.push_back(1)
        d.push_back(2)
        d.push_front(0)
        assert d.size() == 3
        assert list(d) == [0, 1, 2]  # assert_items：规范顺序 = 头→尾
        assert d.pop_front() == 0
        assert d.size() == 2
        assert d.pop_back() == 2
        assert list(d) == [1]

    def test_case_2_interleaved_both_ends(self) -> None:
        """case 2：双端混合压入/弹出直至清空。"""
        d: Deque[int] = Deque()
        d.push_front(2)
        d.push_back(3)
        d.push_front(1)
        d.push_back(4)
        assert list(d) == [1, 2, 3, 4]
        assert d.pop_back() == 4
        assert d.pop_front() == 1
        assert list(d) == [2, 3]
        d.push_back(5)
        assert d.pop_front() == 2
        assert d.pop_back() == 5
        assert list(d) == [3]
        d.clear()
        assert d.empty() is True
        assert d.size() == 0

    def test_case_3_alternating_single(self) -> None:
        """case 3：单元素双端交替（push 后立即 pop 观测法）。"""
        d: Deque[int] = Deque()
        d.push_back(7)
        assert d.pop_back() == 7
        d.push_front(8)
        assert d.pop_front() == 8
        assert d.empty() is True
        assert d.size() == 0

    def test_case_4_drain_both_ends(self) -> None:
        """case 4：三元素双端排空（pop_front/pop_back 交替）。"""
        d: Deque[int] = Deque()
        d.push_front(1)
        d.push_back(2)
        d.push_front(0)
        assert d.size() == 3
        assert d.empty() is False
        assert d.pop_front() == 0
        assert d.pop_back() == 2
        assert d.pop_front() == 1
        assert d.size() == 0

    def test_case_5_error_pop_front_on_empty(self) -> None:
        """case 5：空队列 pop_front → IndexError，消息含 "dslib.EMPTY"。"""
        d: Deque[int] = Deque()
        with pytest.raises(IndexError, match="dslib.EMPTY"):
            d.pop_front()

    def test_case_6_error_pop_back_on_empty(self) -> None:
        """case 6：pop_back 取空后再 pop_back → IndexError（dslib.EMPTY）。"""
        d: Deque[int] = Deque()
        d.push_back(1)
        assert d.pop_back() == 1
        with pytest.raises(IndexError, match="dslib.EMPTY"):
            d.pop_back()

    def test_case_7_error_pop_front_on_empty_after_drain(self) -> None:
        """case 7：pop_front 取空后再 pop_front → IndexError（dslib.EMPTY）。"""
        d: Deque[int] = Deque()
        d.push_front(1)
        assert d.pop_front() == 1
        with pytest.raises(IndexError, match="dslib.EMPTY"):
            d.pop_front()


class TestDequeSpecId:
    """SPEC_ID 对账（契约 §6：与矩阵 spec_version 一致，不一致即 CI 失败）。"""

    def test_spec_id(self) -> None:
        assert Deque.SPEC_ID == f"dslib.{ADT}@{SPEC_VERSION}"


class TestDequeReferenceSemantics:
    """引用语义（契约 §3 Python 条目：默认引用；深拷贝须显式 copy.deepcopy）。"""

    def test_alias_is_reference(self) -> None:
        """b = a 为别名：对 b 的操作对 a 可见（非拷贝）。"""
        a: Deque[int] = Deque()
        b = a
        b.push_back(1)
        assert a.size() == 1
        assert a.pop_front() == 1
        assert a is b

    def test_deepcopy_is_independent(self) -> None:
        """copy.deepcopy(a) 得独立副本：互不影响。"""
        a: Deque[int] = Deque()
        a.push_back(1)
        a.push_back(2)
        b = copy.deepcopy(a)
        assert b is not a
        assert list(b) == [1, 2]
        b.push_front(0)
        assert a.size() == 2
        a.pop_back()
        assert b.size() == 3
        assert list(b) == [0, 1, 2]


class TestDequeFailBeforeMutate:
    """fail-before-mutate（契约 §2 不变量 4：抛错路径下 size 与元素序列不变）。"""

    def test_pop_front_on_empty_keeps_state(self) -> None:
        d: Deque[int] = Deque()
        with pytest.raises(IndexError):
            d.pop_front()
        assert d.size() == 0
        assert list(d) == []

    def test_pop_back_on_empty_keeps_state(self) -> None:
        d: Deque[int] = Deque()
        d.push_back(1)
        d.clear()
        with pytest.raises(IndexError):
            d.pop_back()
        assert d.size() == 0
        assert list(d) == []


class TestDequeIdiomaticAliases:
    """惯用别名（§3.1：允许但不进矩阵等价测试核心断言——此处为加分用例）。"""

    def test_len_alias(self) -> None:
        d: Deque[int] = Deque()
        assert len(d) == 0
        d.push_back(1)
        assert len(d) == d.size() == 1

    def test_iter_readonly_front_to_back(self) -> None:
        """__iter__ 按规范顺序（头→尾）只读产出，不暴露可变内部状态。"""
        d: Deque[int] = Deque()
        d.push_back(1)
        d.push_back(2)
        d.push_front(0)
        assert [e for e in d] == [0, 1, 2]
        d.push_back(3)
        assert d.size() == 4  # 迭代未改变状态
