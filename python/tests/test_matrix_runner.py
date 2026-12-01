"""矩阵 runner 测试：六个 M1 结构各跑一份矩阵 + 对账/error 方向性自检。

覆盖（WP-T1 DOD）：
  - 六矩阵全跑通：stack / seqlist / linklist / doublylinklist / queue / deque
    （spec/tests/<adt>.json 逐 case：普通 case 的 out 逐位比对 + error case 的
    "dslib.<CODE>" 消息断言 + assert_size/assert_items 保留词）；
  - 对账自检：矩阵 spec_version ↔ 实现 SPEC_ID 一致（FORMAT.md §5，方向性——
    错位版本必须导致 False 而不是静默通过）；
  - error 方向性自检：error case 必须真的抛错（不抛 → False；消息不含
    "dslib.<CODE>" → False）——区分「真的抛了错」与「返回值碰巧等于预期」
    （FORMAT.md §4）；
  - JSON 解析器自检：白名单类型 + 浮点词法拒绝 + True==1 类型敏感比对陷阱。
"""

import pytest

from dslib import matrix_runner as mr
from dslib.matrix_runner import Json, JsonParser, MatrixRunnerError, run_matrix

# 六矩阵名（= spec/tests/<adt>.json 主名，与注册表键一致）。
M1_ADTS = ("stack", "seqlist", "linklist", "doublylinklist", "queue", "deque")


class TestMatrixRunnerAllMatrices:
    """六个 M1 矩阵全跑（run_matrix 返回 True = 全部 case 通过）。"""

    @pytest.mark.parametrize("adt", M1_ADTS)
    def test_matrix_passes(self, adt: str) -> None:
        """逐矩阵：对账 + 全部 case（普通 out 比对 + error 断言 + 保留词）通过。"""
        assert run_matrix(adt) is True

    def test_all_six_adts_registered(self) -> None:
        """注册表完备性：六 M1 结构全部注册（少注册 = 该矩阵测试静默缺失）。"""
        assert set(M1_ADTS) <= set(mr.REGISTRY)

    def test_unregistered_adt_fails(self) -> None:
        """未注册 adt → False（不抛出——失败走返回值通道）。"""
        assert run_matrix("no_such_adt") is False


class TestSpecVersionReconciliation:
    """对账自检（FORMAT.md §5）：错位版本必须导致 False（方向性）。"""

    def _root_of(self, adt: str) -> Json:
        return mr.load_matrix(adt)

    def test_matrix_spec_version_matches_impl(self) -> None:
        """六矩阵的 spec_version 与实现 SPEC_ID 逐一一致（正向）。"""
        for adt in M1_ADTS:
            session = mr.REGISTRY[adt]()
            # 不抛即对账通过（check_spec_version 全部通过时静默返回）。
            mr.check_spec_version(self._root_of(adt), session, adt)

    def test_version_mismatch_fails_closed(self) -> None:
        """spec_version 错位 → check_spec_version 抛错（对账失败即 CI 失败）。"""
        session = mr.REGISTRY["stack"]()
        root = self._root_of("stack")
        # 篡改 spec_version 为错位值（实现声明 @1）。
        for k, v in root.obj_v:
            if k == "spec_version":
                v.int_v = 2
        with pytest.raises(MatrixRunnerError, match="does not match implementation SPEC_ID"):
            mr.check_spec_version(root, session, "stack")


class TestErrorCaseDirectionality:
    """error 方向性自检（FORMAT.md §4）：error case 必须真的抛携带码的错。"""

    def test_error_case_passes_when_code_matches(self) -> None:
        """正向：真实 error case（EMPTY/BOUNDS/INVALID）全部通过（已由六矩阵
        test_matrix_passes 覆盖，这里直接对单 case 执行器做单元级验证）。"""
        # 构造单 error case：空栈 pop → IndexError 消息含 "dslib.EMPTY"。
        case = _make_case(ops=[_op("pop")], error=Json.string("EMPTY"))
        failures: list[str] = []
        mr.run_case(case, mr.REGISTRY["stack"], 0, failures)
        assert failures == []

    def test_no_exception_fails_directionality(self) -> None:
        """error case 不抛错 → 失败（「expected error ... but no exception」）。"""
        # pop 前先 push：不抛错，但 case 声明 error —— 必须判失败。
        case = _make_case(
            ops=[_op("push", Json.integer(1)), _op("pop")],
            error=Json.string("EMPTY"),
        )
        failures: list[str] = []
        mr.run_case(case, mr.REGISTRY["stack"], 0, failures)
        assert len(failures) == 1
        assert "but no exception was thrown" in failures[0]

    def test_wrong_code_fails_directionality(self) -> None:
        """抛错但消息不含 "dslib.<CODE>" → 失败（码必须精确匹配）。"""
        # 空栈 pop 抛 "dslib.EMPTY"，但 case 声明 BOUNDS —— 码不匹配。
        case = _make_case(ops=[_op("pop")], error=Json.string("BOUNDS"))
        failures: list[str] = []
        mr.run_case(case, mr.REGISTRY["stack"], 0, failures)
        assert len(failures) == 1
        assert 'expected exception carrying "dslib.BOUNDS"' in failures[0]


class TestJsonParser:
    """教学解析器自检：白名单类型 + 浮点拒绝（解析器即规范）。"""

    def test_whitelist_types_roundtrip(self) -> None:
        """白名单 6 类（null/bool/int/str/arr/obj）全部可解析，载荷无损。"""
        text = '{"a":1,"b":[true,false,null,"x",[-2,3]]}'
        root = JsonParser(text).parse()
        assert root.kind == "obj"
        a = mr.json_find(root, "a")
        b = mr.json_find(root, "b")
        assert a is not None and a.kind == "int" and a.int_v == 1
        assert b is not None and b.kind == "arr"
        assert [e.kind for e in b.arr_v] == ["bool", "bool", "null", "str", "arr"]
        assert b.arr_v[4].arr_v[0].int_v == -2  # 负整数

    def test_float_rejected_at_lexer(self) -> None:
        """浮点在词法层直接拒绝（FORMAT.md §2 禁止项）。"""
        with pytest.raises(MatrixRunnerError, match="floating-point"):
            JsonParser("[1.5]").parse()
        with pytest.raises(MatrixRunnerError, match="floating-point"):
            JsonParser("[1e3]").parse()
        with pytest.raises(MatrixRunnerError, match="floating-point"):
            JsonParser("[1E3]").parse()

    def test_trailing_characters_rejected(self) -> None:
        """值尾部多余字符拒绝。"""
        with pytest.raises(MatrixRunnerError, match="trailing characters"):
            JsonParser("{} {}").parse()

    def test_unsupported_escape_rejected(self) -> None:
        """\\u 转义按白名单思维直接拒绝。"""
        with pytest.raises(MatrixRunnerError, match="unsupported escape"):
            JsonParser('["\\u0041"]').parse()


class TestTypeSensitiveEquality:
    """类型敏感比对自检（True == 1 的坑——DOD #1）。"""

    def test_bool_int_never_equal(self) -> None:
        """bool 与 int 恒不等（kind 门）：True != 1、False != 0。"""
        assert mr.json_equal(Json.boolean(True), Json.integer(1)) is False
        assert mr.json_equal(Json.boolean(False), Json.integer(0)) is False
        assert mr.json_equal(Json.boolean(True), Json.boolean(True)) is True
        assert mr.json_equal(Json.integer(1), Json.integer(1)) is True

    def test_eq_operator_forwards_json_equal(self) -> None:
        """Json.__eq__（contains 的 in 比较依据）转发 json_equal——同样类型敏感。"""
        assert (Json.boolean(True) == Json.integer(1)) is False
        assert (Json.boolean(True) == Json.boolean(True)) is True
        assert (Json.boolean(True) == 1) is False  # 非 Json 恒不等

    def test_null_vs_int_never_equal(self) -> None:
        """null 与 0 恒不等（void 观测 None 的矩阵 null 形态互不误判）。"""
        assert mr.json_equal(Json.null_value(), Json.integer(0)) is False

    def test_nested_array_type_sensitivity(self) -> None:
        """嵌套数组的类型敏感递归：[true] != [1]。"""
        a = Json.array([Json.boolean(True)])
        b = Json.array([Json.integer(1)])
        assert mr.json_equal(a, b) is False


# ---- 测试辅助（构造 case 的 Json 形态，避免逐字段拼 dataclass）----

def _op(method: str, *args: Json) -> Json:
    """一条 op 的 Json 形态：[方法名, 参数...]。"""
    return Json.array([Json.string(method), *args])


def _make_case(
    ops: list[Json] | None = None,
    out: list[Json] | None = None,
    error: Json | None = None,
) -> Json:
    """单个 case 的 Json 对象形态（ops 必填；error 与 out 互斥，FORMAT.md §3）。"""
    members: list[tuple[str, Json]] = [("ops", Json.array(ops or []))]
    if error is not None:
        members.append(("error", error))
    elif out is not None:
        members.append(("out", Json.array(out)))
    return Json.object_value(members)
