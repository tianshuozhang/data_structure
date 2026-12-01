"""矩阵 runner 测试：二十二结构（M1 六 + M2 三 + M3 首批树族三 + M3 次批三 +
M3 尾批/M4/M5/M6 七）各跑一份矩阵 + 对账/error 方向性自检。

覆盖（WP-T1 DOD + M2/M3/M3b/M3c-M6 追加）：
  - 矩阵全跑通：M1 六结构（stack / seqlist / linklist / doublylinklist /
    queue / deque）+ M2 三结构（string / sparsematrix / glist）+ M3 首批树族
    （binarytree / bst / heap）+ M3 次批三结构（avl / rbtree / huffman）+
    M3 尾批/M4/M5/M6 七结构（unionfind / trie / hash / skiplist / bloomfilter /
    graph / sorting）；
    注：M3 次批 rbtree 矩阵 case 12 存在与契约 CLRS 修复推演不符的期望值
    （见 test_rbtree.py 文件头注），下方 TestMatrixRunnerM3bMatrices 以
    xfail 锁定 rbtree 全量跑通，avl/huffman 全量跑通；
  - 对账自检：矩阵 spec_version ↔ 实现 SPEC_ID 一致（FORMAT.md §5，方向性——
    错位版本必须导致 False 而不是静默通过）；
  - error 方向性自检：error case 必须真的抛错（不抛 → False；消息不含
    "dslib.<CODE>" → False）——区分「真的抛了错」与「返回值碰巧等于预期」
    （FORMAT.md §4）；
  - 树遍历断言词自检：assert_preorder/assert_inorder/assert_postorder 走
    traverse 观测入口；线性结构无 traverse → 矩阵缺陷（fail fast）；
  - JSON 解析器自检：白名单类型 + 浮点词法拒绝 + True==1 类型敏感比对陷阱。
"""

import pytest

from dslib import matrix_runner as mr
from dslib.matrix_runner import Json, JsonParser, MatrixRunnerError, run_matrix

# 矩阵名（= spec/tests/<adt>.json 主名，与注册表键一致）。
M1_ADTS = ("stack", "seqlist", "linklist", "doublylinklist", "queue", "deque")
M2_ADTS = ("string", "sparsematrix", "glist")
M3_ADTS = ("binarytree", "bst", "heap")
M3B_ADTS = ("avl", "rbtree", "huffman")
# M3 尾批 / M4 / M5 / M6 七结构
M3C_M6_ADTS = ("unionfind", "trie", "hash", "skiplist", "bloomfilter", "graph", "sorting")
# 矩阵期望值与契约推演一致的结构（可全量跑通）。
PASSING_ADTS = M1_ADTS + M2_ADTS + M3_ADTS


class TestMatrixRunnerAllMatrices:
    """M1+M2+M3 首批十二结构矩阵全跑（run_matrix 返回 True = 全部 case 通过）。"""

    @pytest.mark.parametrize("adt", PASSING_ADTS)
    def test_matrix_passes(self, adt: str) -> None:
        """逐矩阵：对账 + 全部 case（普通 out 比对 + error 断言 + 保留词）通过。"""
        assert run_matrix(adt) is True

    def test_all_fifteen_adts_registered(self) -> None:
        """注册表完备性：十五结构全部注册（少注册 = 该矩阵测试静默缺失）。

        注：M3 尾批/M4/M5/M6 七结构的注册完备性由
        TestMatrixRunnerM3cM6Matrices.test_all_twenty_two_adts_registered 覆盖。
        """
        assert set(M1_ADTS + M2_ADTS + M3_ADTS + M3B_ADTS) <= set(mr.REGISTRY)

    def test_unregistered_adt_fails(self) -> None:
        """未注册 adt → False（不抛出——失败走返回值通道）。"""
        assert run_matrix("no_such_adt") is False


class TestMatrixRunnerTreeMatrices:
    """M3 树族三矩阵（全量跑通）。

    缺陷记录已闭环（供对账追溯）：车道会话早期读到 551af05 修复前的旧矩阵
    （bst case 4 后继填位形态、heap case 3 未 sift-up 数组）与 heap.md §5
    示例的中序/后序笔误，曾以 xfail 锁定。编排者对账定性：前两处为过时
    情报（矩阵已在 551af05 修正），heap case 2 的矩阵值本身一直正确、笔误
    在 heap.md §5 示例（已同批修正）。矩阵与契约现已全一致，xfail 解锁。
    """

    def test_bst_matrix_passes(self) -> None:
        """bst 矩阵全量跑通（erase 双孩子按契约前驱填位）。"""
        assert run_matrix("bst") is True

    def test_heap_matrix_passes(self) -> None:
        """heap 矩阵全量跑通（sift-up 层序 + 三种 DFS 快照）。"""
        assert run_matrix("heap") is True

    def test_binarytree_matrix_passes(self) -> None:
        """binarytree 矩阵全量跑通（逐 case 推演核对无期望值缺陷）。"""
        assert run_matrix("binarytree") is True


class TestMatrixRunnerM3bMatrices:
    """M3 次批三结构矩阵（avl / rbtree / huffman）——全量跑通。

    rbtree case 11 差异已修复（24dac14：矩阵 preorder [10,25,20,30] 修正为
    [25,10,20,30]——CLRS delete-fixup 情形 4 旋转上升；契约 §4 #2 改后继口径）。
    xfail 锁解锁。
    """

    def test_avl_matrix_passes(self) -> None:
        """avl 矩阵全量跑通（四型旋转 + BF 维护 + 中序/先序对账）。"""
        assert run_matrix("avl") is True

    def test_huffman_matrix_passes(self) -> None:
        """huffman 矩阵全量跑通（在线归一 + 层序/先序/中序/后序对账）。"""
        assert run_matrix("huffman") is True

    def test_rbtree_matrix_passes(self) -> None:
        """rbtree 矩阵全量跑通（CLRS 后继 + 双黑修复，case 11 已修正）。"""
        assert run_matrix("rbtree") is True


class TestMatrixRunnerM3cM6Matrices:
    """M3 尾批 / M4 / M5 / M6 七结构矩阵（unionfind / trie / hash / skiplist /
    bloomfilter / graph / sorting）——全量跑通。

    七结构覆盖词表契合度从高到低的全谱：
      - hash/skiplist（高契合，与 bst 同构方法集）；
      - trie/bloomfilter（中等契合，类型/语义特化）；
      - unionfind/graph（最低契合，核心操作裁剪，最小集）；
      - sorting（算法函数库，非容器，sort 纯函数）。
    """

    @pytest.mark.parametrize("adt", M3C_M6_ADTS)
    def test_matrix_passes(self, adt: str) -> None:
        """逐矩阵：对账 + 全部 case（普通 out 比对 + error 断言 + 保留词）通过。"""
        assert run_matrix(adt) is True

    def test_all_twenty_two_adts_registered(self) -> None:
        """注册表完备性：二十二结构全部注册（少注册 = 该矩阵测试静默缺失）。"""
        assert set(M1_ADTS + M2_ADTS + M3_ADTS + M3B_ADTS + M3C_M6_ADTS) <= set(mr.REGISTRY)


class TestSpecVersionReconciliation:
    """对账自检（FORMAT.md §5）：错位版本必须导致 False（方向性）。"""

    def _root_of(self, adt: str) -> Json:
        return mr.load_matrix(adt)

    def test_matrix_spec_version_matches_impl(self) -> None:
        """二十二矩阵的 spec_version 与实现 SPEC_ID 逐一一致（正向）。"""
        for adt in M1_ADTS + M2_ADTS + M3_ADTS + M3B_ADTS + M3C_M6_ADTS:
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


class TestTreeTraversalAssertions:
    """树遍历保留断言词自检（FORMAT.md §3，M3 树族起用）。"""

    def test_traverse_entry_on_trees(self) -> None:
        """树族会话提供 traverse 入口（assert_items 口径因结构而异：bst/avl/rbtree
        中序、binarytree/heap/huffman 层序——契约 §5 各结构规范顺序）。"""
        for adt in M3_ADTS + M3B_ADTS:
            session = mr.REGISTRY[adt]()
            assert session.traverse is not None
            # 空/单元素树上三种 DFS 与层序同为该序列（结构无关的退化情形）。
            session.call("insert", [Json.integer(1)])
            assert session.traverse("preorder") == [Json.integer(1)]
            assert session.traverse("inorder") == [Json.integer(1)]
            assert session.traverse("postorder") == [Json.integer(1)]
            assert session.items() == [Json.integer(1)]

    def test_bst_items_is_inorder(self) -> None:
        """bst 的 assert_items 口径 = 中序（契约 bst.md §5：二者语义一致）。"""
        session = mr.REGISTRY["bst"]()
        for e in (5, 3, 8):
            session.call("insert", [Json.integer(e)])
        # 中序 [3,5,8] == items()（bst 的规范顺序）；层序非 bst 承诺口径。
        assert session.traverse("inorder") == session.items() == [
            Json.integer(3), Json.integer(5), Json.integer(8),
        ]

    def test_linear_adts_have_no_traverse(self) -> None:
        """线性/矩阵结构不提供 traverse（None）——对其使用遍历断言词即矩阵缺陷。"""
        for adt in M1_ADTS + M2_ADTS:
            session = mr.REGISTRY[adt]()
            assert session.traverse is None

    def test_assert_preorder_dispatches_to_traverse(self) -> None:
        """assert_preorder 走 traverse("preorder")：binarytree insert 1..4 →
        先序 [1,2,4,3]（契约 binarytree.md §5 示例）。
        """
        case = _make_case(
            ops=[
                _op("insert", Json.integer(1)),
                _op("insert", Json.integer(2)),
                _op("insert", Json.integer(3)),
                _op("insert", Json.integer(4)),
                _op("assert_preorder", Json.array([Json.integer(1), Json.integer(2),
                                                    Json.integer(4), Json.integer(3)])),
            ],
            out=[Json.null_value()] * 5,
        )
        failures: list[str] = []
        mr.run_case(case, mr.REGISTRY["binarytree"], 0, failures)
        assert failures == []

    def test_assert_inorder_mismatch_records_failure(self) -> None:
        """assert_inorder 值不匹配 → 记录失败（不中断，fail 累积语义）。"""
        case = _make_case(
            ops=[
                _op("insert", Json.integer(5)),
                _op("insert", Json.integer(3)),
                _op("assert_inorder",
                    Json.array([Json.integer(9)])),  # 错误期望值：bst 中序 [3,5]
            ],
            out=[Json.null_value()] * 3,
        )
        failures: list[str] = []
        mr.run_case(case, mr.REGISTRY["bst"], 0, failures)
        assert len(failures) == 1
        assert "assert_inorder" in failures[0]

    def test_traverse_on_linear_adt_is_matrix_defect(self) -> None:
        """线性结构上用 assert_postorder → MatrixRunnerError（fail fast）。"""
        case = _make_case(ops=[_op("assert_postorder", Json.array([]))],
                          out=[Json.null_value()])
        failures: list[str] = []
        mr.run_case(case, mr.REGISTRY["stack"], 0, failures)
        assert len(failures) == 1
        assert "no traversal observation" in failures[0]

    def test_traversal_bad_argument_rejected(self) -> None:
        """遍历断言词实参非数组 → MatrixRunnerError（词表封闭）。"""
        case = _make_case(
            ops=[_op("assert_inorder", Json.integer(1))],
            out=[Json.null_value()],
        )
        failures: list[str] = []
        mr.run_case(case, mr.REGISTRY["bst"], 0, failures)
        assert len(failures) == 1
        assert "expects exactly one array argument" in failures[0]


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
