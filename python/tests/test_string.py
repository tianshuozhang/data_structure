"""string 测试：spec/tests/string.json 矩阵逐 case 转写 + 契约附加用例。

覆盖（契约 §7）：
  - 矩阵 case 1~7：get_at/set_at/insert_at/remove_at/append/contains 逐步
    教学（含 insert_at(size) 尾插等价性、头插、contains 两分支、clear）；
  - 矩阵 error case 8~12：BOUNDS×3 + INVALID×2（errors.json 两码覆盖）；
  - 契约 §5 示例（append('a') insert_at(0,'b') set_at(1,'c') → ["b","c"]）；
  - SPEC_ID 对账（开发文档 §3.4）；
  - 引用语义（契约 §3 Python 条目：别名/深拷贝）；
  - fail-before-mutate（契约 §2 不变量 4）；
  - 一元一字符入口校验（契约 §4 补充约定的防御性落地）。

矩阵字符值用短字符串承载（"a" 等）——与本实现逐字符 str 载体一一对应。
"""

import copy

import pytest

from dslib.string import Str

# 矩阵文件头对账（spec/tests/string.json：{"adt":"string","spec_version":1}）。
ADT = "string"
SPEC_VERSION = 1


def snapshot(s: Str) -> list[str]:
    """取规范顺序快照（字符正序，契约 §5）：逐下标 get_at 收集。

    仅测试辅助（矩阵保留词 assert_items 由 runner 实现，不进入实现公开
    API，00-naming §1.6）。
    """
    return [s.get_at(i) for i in range(s.size())]


class TestStrMatrix:
    """矩阵 case 逐个转写（ops/out 逐 op 对账；error case 断言异常类型与消息）。"""

    def test_case_1_step_by_step(self) -> None:
        """case 1：append×2 → get_at×2 → set_at → items。"""
        s = Str()
        s.append("d")
        s.append("s")
        assert s.size() == 2
        assert snapshot(s) == ["d", "s"]
        assert s.get_at(0) == "d"
        assert s.get_at(1) == "s"
        s.set_at(1, "b")
        assert snapshot(s) == ["d", "b"]

    def test_case_2_insert_at(self) -> None:
        """case 2：头插/中插的右移对账。"""
        s = Str()
        s.insert_at(0, "b")
        assert snapshot(s) == ["b"]
        s.insert_at(0, "a")
        assert snapshot(s) == ["a", "b"]
        s.insert_at(1, "c")
        assert snapshot(s) == ["a", "c", "b"]
        assert s.size() == 3

    def test_case_3_tail_insert_equivalence(self) -> None:
        """case 3：insert_at(3, "d") 尾插（i == size 合法，与 append 等价）。"""
        s = Str()
        s.append("a")
        s.append("b")
        s.append("c")
        s.insert_at(3, "d")
        assert snapshot(s) == ["a", "b", "c", "d"]
        assert s.size() == 4

    def test_case_4_remove_to_empty(self) -> None:
        """case 4：remove_at 返回被移除字符，删至空。"""
        s = Str()
        s.append("a")
        s.append("b")
        assert s.remove_at(0) == "a"
        assert s.size() == 1
        assert snapshot(s) == ["b"]
        assert s.remove_at(0) == "b"
        assert s.size() == 0
        assert snapshot(s) == []
        assert s.empty() is True

    def test_case_5_contains(self) -> None:
        """case 5：contains 真假两分支。"""
        s = Str()
        s.append("a")
        s.append("b")
        assert s.contains("b") is True
        assert s.contains("z") is False
        assert s.empty() is False

    def test_case_6_contains_on_empty(self) -> None:
        """case 6：空串 contains 恒假，不抛错（契约 §2 不变量 3）。"""
        s = Str()
        assert s.contains("a") is False

    def test_case_7_clear(self) -> None:
        """case 7：clear 后 size==0、items==[]、empty 为真。"""
        s = Str()
        s.append("x")
        s.append("y")
        s.clear()
        assert s.size() == 0
        assert snapshot(s) == []
        assert s.empty() is True

    def test_case_8_error_get_at_out_of_range(self) -> None:
        """case 8：空串 get_at(0) → IndexError，消息含 "dslib.BOUNDS"。"""
        s = Str()
        with pytest.raises(IndexError, match="dslib.BOUNDS"):
            s.get_at(0)
        assert s.size() == 0  # fail before mutate

    def test_case_9_error_remove_at_out_of_range(self) -> None:
        """case 9：remove_at(1) 越界（size==1）→ IndexError（dslib.BOUNDS）。"""
        s = Str()
        s.append("a")
        with pytest.raises(IndexError, match="dslib.BOUNDS"):
            s.remove_at(1)
        assert s.size() == 1
        assert s.get_at(0) == "a"

    def test_case_10_error_insert_at_out_of_range(self) -> None:
        """case 10：空串 insert_at(2, "a") 越界（i > size）→ IndexError。"""
        s = Str()
        with pytest.raises(IndexError, match="dslib.BOUNDS"):
            s.insert_at(2, "a")
        assert s.size() == 0

    def test_case_11_error_get_at_negative(self) -> None:
        """case 11：get_at(-1) → ValueError，消息含 "dslib.INVALID"。"""
        s = Str()
        with pytest.raises(ValueError, match="dslib.INVALID"):
            s.get_at(-1)
        assert s.size() == 0

    def test_case_12_error_insert_at_negative(self) -> None:
        """case 12：insert_at(-1, "a") → ValueError（dslib.INVALID）。"""
        s = Str()
        with pytest.raises(ValueError, match="dslib.INVALID"):
            s.insert_at(-1, "a")
        assert s.size() == 0


class TestStrContract:
    """契约附加用例（矩阵外的补充场景）。"""

    def test_spec_id(self) -> None:
        """SPEC_ID 对账（契约 §6：与矩阵 spec_version 一致）。"""
        assert Str.SPEC_ID == f"dslib.{ADT}@{SPEC_VERSION}"

    def test_canonical_order_example(self) -> None:
        """契约 §5 示例：append('a') insert_at(0,'b') set_at(1,'c') → ["b","c"]。"""
        s = Str()
        s.append("a")
        s.insert_at(0, "b")
        s.set_at(1, "c")
        assert snapshot(s) == ["b", "c"]

    def test_whitespace_chars_are_ordinary(self) -> None:
        """契约 §2 #3：空白字符与普通字符同等对待（无字符集白名单）。"""
        s = Str()
        s.append(" ")
        s.append("\t")
        assert s.size() == 2
        assert s.contains(" ") is True
        assert s.remove_at(0) == " "
        assert snapshot(s) == ["\t"]

    def test_multi_char_element_rejected(self) -> None:
        """「一元一字符」入口校验（契约 §4 补充约定）：多字符/空串/非 str 抛
        INVALID（dslib.INVALID），fail before mutate。
        """
        s = Str()
        with pytest.raises(ValueError, match="dslib.INVALID"):
            s.append("ab")  # 多字符
        with pytest.raises(ValueError, match="dslib.INVALID"):
            s.append("")  # 空字符串
        with pytest.raises(ValueError, match="dslib.INVALID"):
            s.append(65)  # type: ignore[arg-type]  # 非 str（int 字符码）
        assert s.size() == 0  # fail before mutate：串状态不变

    def test_set_at_multi_char_rejected_keeps_state(self) -> None:
        """set_at 非法元素 fail before mutate（契约 §2 不变量 4）。"""
        s = Str()
        s.append("a")
        with pytest.raises(ValueError, match="dslib.INVALID"):
            s.set_at(0, "xy")
        assert snapshot(s) == ["a"]


class TestStrReferenceSemantics:
    """引用语义（契约 §3 Python 条目：默认引用；深拷贝须显式 copy.deepcopy）。"""

    def test_alias_is_reference(self) -> None:
        """b = a 为别名：对 b 的操作对 a 可见（非拷贝）。"""
        a = Str()
        b = a
        b.append("a")
        assert a.size() == 1
        assert a.get_at(0) == "a"
        assert a is b

    def test_deepcopy_is_independent(self) -> None:
        """copy.deepcopy(a) 得独立副本：互不影响。"""
        a = Str()
        a.append("a")
        a.append("b")
        b = copy.deepcopy(a)
        assert b is not a
        assert snapshot(b) == ["a", "b"]
        b.append("c")
        assert a.size() == 2
        a.remove_at(0)
        assert b.size() == 3
        assert snapshot(b) == ["a", "b", "c"]

    def test_initial_state(self) -> None:
        """契约 §3：新构造的串 size()==0 且 empty()。"""
        s = Str()
        assert s.size() == 0
        assert s.empty() is True
