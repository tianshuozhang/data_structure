"""stack 测试：spec/tests/stack.json 矩阵逐 case 转写 + 契约附加用例。

覆盖（契约 §7）：
  - 矩阵 case 1~4：push/pop/top 正序逐步教学 + assert_size/assert_items 对账；
  - 矩阵 error case 5~6："error":"EMPTY"（errors.json EMPTY 码全覆盖）；
  - SPEC_ID 对账（开发文档 §3.4）；
  - 引用语义（契约 §3 Python 条目：别名/深拷贝）；
  - fail-before-mutate（契约 §2 不变量 4）；
  - 惯用别名（§3.1：非矩阵核心断言的加分用例）。
"""

import copy

import pytest

from dslib.stack import Stack

# 矩阵文件头对账（spec/tests/stack.json：{"adt":"stack","spec_version":1}）。
ADT = "stack"
SPEC_VERSION = 1


class TestStackMatrix:
    """矩阵 case 逐个转写（ops/out 逐 op 对账；error case 断言异常类型与消息）。"""

    def test_case_1_basic_lifecycle(self) -> None:
        """case 1：empty→push→size→push→items→top→pop→size/items→pop→empty。"""
        s: Stack[int] = Stack()
        assert s.empty() is True
        s.push(1)
        assert s.size() == 1
        s.push(2)
        assert list(s) == [1, 2]  # assert_items：规范顺序 = 栈底→栈顶
        assert s.top() == 2
        assert s.pop() == 2
        assert s.size() == 1
        assert list(s) == [1]
        assert s.pop() == 1
        assert s.empty() is True

    def test_case_2_three_pushes_lifo(self) -> None:
        """case 2：三次压栈后 LIFO 弹出（30→20→10）。"""
        s: Stack[int] = Stack()
        s.push(10)
        s.push(20)
        s.push(30)
        assert s.size() == 3
        assert list(s) == [10, 20, 30]
        assert s.top() == 30
        assert s.pop() == 30
        assert s.pop() == 20
        assert s.pop() == 10
        assert s.size() == 0

    def test_case_3_string_elements(self) -> None:
        """case 3：字符串元素（元素类型泛化）。"""
        s: Stack[str] = Stack()
        s.push("a")
        s.push("b")
        assert list(s) == ["a", "b"]
        assert s.top() == "b"
        assert s.pop() == "b"
        assert s.size() == 1

    def test_case_4_clear(self) -> None:
        """case 4：clear 后 size==0 且 empty 为真。"""
        s: Stack[int] = Stack()
        s.push(3)
        s.push(4)
        s.clear()
        assert s.size() == 0
        assert s.empty() is True

    def test_case_5_error_pop_on_empty(self) -> None:
        """case 5：空栈 pop → IndexError，消息含 "dslib.EMPTY"。"""
        s: Stack[int] = Stack()
        with pytest.raises(IndexError, match="dslib.EMPTY"):
            s.pop()

    def test_case_6_error_top_after_clear(self) -> None:
        """case 6：push 后 clear 再 top → IndexError，消息含 "dslib.EMPTY"。"""
        s: Stack[int] = Stack()
        s.push(7)
        s.clear()
        with pytest.raises(IndexError, match="dslib.EMPTY"):
            s.top()


class TestStackSpecId:
    """SPEC_ID 对账（契约 §6：与矩阵 spec_version 一致，不一致即 CI 失败）。"""

    def test_spec_id(self) -> None:
        assert Stack.SPEC_ID == f"dslib.{ADT}@{SPEC_VERSION}"


class TestStackReferenceSemantics:
    """引用语义（契约 §3 Python 条目：默认引用；深拷贝须显式 copy.deepcopy）。"""

    def test_alias_is_reference(self) -> None:
        """b = a 为别名：对 b 的操作对 a 可见（非拷贝）。"""
        a: Stack[int] = Stack()
        b = a
        b.push(1)
        assert a.size() == 1
        assert a.top() == 1
        assert a is b

    def test_deepcopy_is_independent(self) -> None:
        """copy.deepcopy(a) 得独立副本：互不影响。"""
        a: Stack[int] = Stack()
        a.push(1)
        a.push(2)
        b = copy.deepcopy(a)
        assert b is not a
        assert b.size() == 2
        assert list(b) == [1, 2]
        b.push(3)
        assert a.size() == 2
        assert a.top() == 2
        a.pop()
        assert b.size() == 3


class TestStackFailBeforeMutate:
    """fail-before-mutate（契约 §2 不变量 4：抛错路径下 size 与元素序列不变）。"""

    def test_pop_on_empty_keeps_state(self) -> None:
        s: Stack[int] = Stack()
        with pytest.raises(IndexError):
            s.pop()
        assert s.size() == 0
        assert list(s) == []

    def test_top_on_empty_keeps_state(self) -> None:
        s: Stack[int] = Stack()
        with pytest.raises(IndexError):
            s.top()
        assert s.size() == 0
        assert list(s) == []


class TestStackIdiomaticAliases:
    """惯用别名（§3.1：允许但不进矩阵等价测试核心断言——此处为加分用例）。"""

    def test_len_alias(self) -> None:
        s: Stack[int] = Stack()
        assert len(s) == 0
        s.push(1)
        assert len(s) == s.size() == 1

    def test_iter_readonly_bottom_to_top(self) -> None:
        """__iter__ 按规范顺序（栈底→栈顶）只读产出，不暴露可变内部状态。"""
        s: Stack[int] = Stack()
        s.push(1)
        s.push(2)
        s.push(3)
        assert [e for e in s] == [1, 2, 3]
        s.push(4)
        assert s.size() == 4  # 迭代未改变状态
