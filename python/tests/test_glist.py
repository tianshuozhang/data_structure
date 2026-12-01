"""glist 测试：spec/tests/glist.json 矩阵逐 case 转写 + 契约附加用例。

覆盖（契约 §7）：
  - 矩阵 case 1~7：原子元素的 get_at/set_at/insert_at/remove_at/append 正序
    逐步教学（含尾插等价性、头插、contains 两分支、clear）；
  - 矩阵 error case 8~12：BOUNDS×3 + INVALID×2（errors.json 两码覆盖）；
  - 契约 §2 递归定义不变量与 §3 引用语义的嵌套补充场景（矩阵外教学项——
    子表构造与嵌套观测属 runner 深度观测扩展后的矩阵增强项，契约 §7）；
  - SPEC_ID 对账；fail-before-mutate；非法元素（第三种形态）入口校验。

矩阵 ops 的元素参数仅允许整数原子（契约 §4 补充约定）——嵌套场景走本文件
的单元级验证。
"""

import copy

import pytest

from dslib.glist import GList

ADT = "glist"
SPEC_VERSION = 1


def atom_snapshot(g: GList) -> list[int]:
    """取顶层快照（顶层下标正序，契约 §5）：原子记整数值、子表记哨兵 None。

    仅测试辅助（assert_items 由 runner 实现，不进入实现公开 API）。
    """
    out: list[int] = []
    for i in range(g.size()):
        e = g.get_at(i)
        assert not isinstance(e, GList)  # 纯原子顶层快照（本测试辅助的口径）
        out.append(e)
    return out


class TestGListMatrix:
    """矩阵 case 逐个转写（纯原子顶层）。"""

    def test_case_1_step_by_step(self) -> None:
        """case 1：append×2 → get_at×2 → set_at → items。"""
        g = GList()
        g.append(1)
        g.append(2)
        assert g.size() == 2
        assert atom_snapshot(g) == [1, 2]
        assert g.get_at(0) == 1
        assert g.get_at(1) == 2
        g.set_at(1, 9)
        assert atom_snapshot(g) == [1, 9]

    def test_case_2_insert_at(self) -> None:
        """case 2：头插/中插的右移对账。"""
        g = GList()
        g.insert_at(0, 1)
        assert atom_snapshot(g) == [1]
        g.insert_at(0, 2)
        assert atom_snapshot(g) == [2, 1]
        g.insert_at(1, 3)
        assert atom_snapshot(g) == [2, 3, 1]
        assert g.size() == 3

    def test_case_3_tail_insert_equivalence(self) -> None:
        """case 3：insert_at(3, 4) 尾插（i == size 合法，与 append 等价）。"""
        g = GList()
        g.append(1)
        g.append(2)
        g.append(3)
        g.insert_at(3, 4)
        assert atom_snapshot(g) == [1, 2, 3, 4]
        assert g.size() == 4

    def test_case_4_remove_to_empty(self) -> None:
        """case 4：remove_at 返回被移除元素，删至空。"""
        g = GList()
        g.append(1)
        g.append(2)
        assert g.remove_at(0) == 1
        assert g.size() == 1
        assert atom_snapshot(g) == [2]
        assert g.remove_at(0) == 2
        assert g.size() == 0
        assert atom_snapshot(g) == []
        assert g.empty() is True

    def test_case_5_contains(self) -> None:
        """case 5：contains 真假两分支。"""
        g = GList()
        g.append(1)
        g.append(2)
        assert g.contains(2) is True
        assert g.contains(9) is False
        assert g.empty() is False

    def test_case_6_contains_on_empty(self) -> None:
        """case 6：空表 contains 恒假，不抛错（契约 §2 #4）。"""
        g = GList()
        assert g.contains(7) is False

    def test_case_7_clear(self) -> None:
        """case 7：clear 后 size==0 且 empty。"""
        g = GList()
        g.append(1)
        g.append(2)
        g.clear()
        assert g.size() == 0
        assert atom_snapshot(g) == []
        assert g.empty() is True

    def test_case_8_error_get_at_out_of_range(self) -> None:
        """case 8：空表 get_at(0) → IndexError（dslib.BOUNDS）。"""
        g = GList()
        with pytest.raises(IndexError, match="dslib.BOUNDS"):
            g.get_at(0)
        assert g.size() == 0

    def test_case_9_error_remove_at_out_of_range(self) -> None:
        """case 9：remove_at(1) 越界（size==1）→ IndexError（dslib.BOUNDS）。"""
        g = GList()
        g.append(1)
        with pytest.raises(IndexError, match="dslib.BOUNDS"):
            g.remove_at(1)
        assert g.size() == 1

    def test_case_10_error_insert_at_out_of_range(self) -> None:
        """case 10：insert_at(2, 1) 越界（i > size）→ IndexError。"""
        g = GList()
        with pytest.raises(IndexError, match="dslib.BOUNDS"):
            g.insert_at(2, 1)
        assert g.size() == 0

    def test_case_11_error_get_at_negative(self) -> None:
        """case 11：get_at(-1) → ValueError（dslib.INVALID）。"""
        g = GList()
        with pytest.raises(ValueError, match="dslib.INVALID"):
            g.get_at(-1)

    def test_case_12_error_insert_at_negative(self) -> None:
        """case 12：insert_at(-1, 1) → ValueError（dslib.INVALID）。"""
        g = GList()
        with pytest.raises(ValueError, match="dslib.INVALID"):
            g.insert_at(-1, 1)
        assert g.size() == 0


class TestGListContract:
    """契约附加用例（矩阵外教学项）。"""

    def test_spec_id(self) -> None:
        """SPEC_ID 对账（契约 §6）。"""
        assert GList.SPEC_ID == f"dslib.{ADT}@{SPEC_VERSION}"

    def test_contains_sublist_always_false(self) -> None:
        """契约 §4 #6：contains 子表形态入参恒 False（子表不参与相等比较）。"""
        g = GList()
        g.append(1)
        sub = GList()
        sub.append(1)  # 子表内含同值原子——仍不参与顶层比较
        assert g.contains(sub) is False

    def test_nested_sublist_top_level_counting(self) -> None:
        """契约 §2 不变量 2 / §3 嵌套场景：子表整体计 1，(()) 的 size()==1。"""
        g = GList()
        g.append(1)
        sub = GList()  # 空子表
        g.append(sub)  # (())：顶层有 1 个空子表
        g.append(2)
        assert g.size() == 3  # 顶层长度：原子 1、子表（整体）、原子 2
        assert g.empty() is False  # (()) 不空（契约 §4 #8）

        # 子表元素的观测路径：get_at 取回子表对象 → 直接调用 glist 方法
        # （引用语义下 get_at 返回表内那个实例本身，契约 §4 #1）。
        e = g.get_at(1)
        assert isinstance(e, GList)
        assert e.size() == 0
        assert e.empty() is True
        e.append(7)  # 返回的子表对象可继续调用 glist 方法
        assert e.size() == 1
        assert g.size() == 3  # 原表顶层长度不变（子表内部变化不影响顶层计数）

    def test_deeply_nested_sublists(self) -> None:
        """契约 §2 递归闭合：嵌套子表内再嵌子表，观测递归可达。"""
        inner = GList()
        inner.append(5)
        middle = GList()
        middle.append(inner)  # middle = ((5))
        middle.append(6)  # middle = ((5), 6)
        outer = GList()
        outer.append(1)
        outer.append(middle)  # outer = (1, ((5), 6))
        assert outer.size() == 2  # 顶层长度：原子 + 子表各计 1

        middle_view = outer.get_at(1)
        assert isinstance(middle_view, GList)
        assert middle_view.size() == 2  # ((5), 6) 的顶层长度
        inner_view = middle_view.get_at(0)
        assert isinstance(inner_view, GList)
        assert inner_view.size() == 1  # ((5)) 内层：原子 5
        assert inner_view.contains(5) is True

    def test_sublist_inserted_by_reference(self) -> None:
        """契约 §3 Python 条目：子表作为元素插入为**引用**（插入后外部修改
        子表对象，表内可见——引用语义与 C++ 值拷贝的差异点）。
        """
        g = GList()
        sub = GList()
        sub.append(1)
        g.append(sub)  # 引用入表
        sub.append(2)  # 原对象后续变更——表内可见
        assert sub.size() == 2
        view = g.get_at(0)
        assert isinstance(view, GList)
        assert view.size() == 2  # 引用语义：表内子表随外部修改而变（契约 §2 #6）

    def test_deepcopy_is_recursive(self) -> None:
        """契约 §3 Python 条目：copy.deepcopy 递归深拷贝（含全部子表），
        副本互不影响。
        """
        inner = GList()
        inner.append(5)
        a = GList()
        a.append(1)
        a.append(inner)  # a = (1, (5))
        b = copy.deepcopy(a)
        assert b is not a
        b_inner = b.get_at(1)
        assert isinstance(b_inner, GList)
        b_inner.append(6)  # 修改副本的子表
        assert b_inner.size() == 2
        a_inner = a.get_at(1)
        assert isinstance(a_inner, GList)
        assert a_inner.size() == 1  # 原表的内层子表不受副本影响（无共享）

    def test_clear_does_not_touch_external_sublist(self) -> None:
        """契约 §4 #9：clear 不递归清空子表内部（外部持有的子表独立存活）。"""
        g = GList()
        sub = GList()
        sub.append(5)
        g.append(sub)
        g.clear()
        assert g.size() == 0
        assert g.empty() is True
        assert sub.size() == 1  # 外部持有的子表按引用语义独立存活
        assert sub.contains(5) is True

    def test_illegal_element_rejected(self) -> None:
        """契约 §2 #1「不存在第三种形态」的防御性落地：字符串/浮点/bool/裸
        list 等非法元素抛 INVALID，fail before mutate。
        """
        g = GList()
        with pytest.raises(ValueError, match="dslib.INVALID"):
            g.append("a")  # type: ignore[arg-type]  # 字符串
        with pytest.raises(ValueError, match="dslib.INVALID"):
            g.append(1.5)  # type: ignore[arg-type]  # 浮点
        with pytest.raises(ValueError, match="dslib.INVALID"):
            g.append(True)  # type: ignore[arg-type]  # bool（True == 1 的坑防御）
        with pytest.raises(ValueError, match="dslib.INVALID"):
            g.append([1, 2])  # type: ignore[arg-type]  # 裸 list
        assert g.size() == 0  # fail before mutate

    def test_alias_is_reference(self) -> None:
        """引用语义（契约 §3 Python 条目：赋值为别名）。"""
        a = GList()
        b = a
        b.append(1)
        assert a.size() == 1
        assert a is b

    def test_initial_state(self) -> None:
        """契约 §3：新构造的广义表 size()==0 且 empty()。"""
        g = GList()
        assert g.size() == 0
        assert g.empty() is True
