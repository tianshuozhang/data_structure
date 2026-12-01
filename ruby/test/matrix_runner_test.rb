# frozen_string_literal: true

# dslib Ruby 矩阵 runner 测试（minitest）—— spec/tests/*.json 二十二矩阵驱动。
#
# 前 22 个 test 方法：每方法跑一个矩阵（对账 + 逐 case + 逐 op），全过即
# 通过（Ds.matrix_run 抛错即 minitest 判失败），对应 cpp 端各 ADT 的
# MatrixRunner<Adt> AllMatrixCases 与 R 版 test_matrix_runner.R 的矩阵块。
#
# 自检面（runner 行为契约的方向性验证，非「恰好全过」的重复）：
#   - 启动对账真实生效（对账逻辑本身被测：正向 + 版本不符反向）；
#   - JSON 解析器类型敏感：浮点词法层拒绝、null/bool/int/str 混淆必判不等；
#   - error 断言的两个方向：捕获真异常（消息含 dslib.<CODE>）+ 无异常时
#     报「no exception was thrown」+ 错码不符报 expected exception；
#   - 方法词表：参数个数校验 + 词表外方法名报错 + void 操作 result 恒 nil；
#   - assert_size / assert_items 失败方向可被 record 记录；
#   - 树遍历断言词（assert_preorder/assert_inorder/assert_postorder，
#     FORMAT.md §3）：traverse 入口的方向性 + 线性会话无 traverse 即矩阵缺陷。
#
# 矩阵路径定位：Ds.matrix_run 内部自带「从 cwd 向上逐级试探 0..6 层」
#（MatrixLoader.read_matrix_text）；rake test 的工作目录是 ruby/（向上 1
# 级即仓库根），从仓库根起跑同样成立——测试侧不锚死具体路径。

require "minitest/autorun"
require_relative "../lib/ds"

# 十五矩阵逐个跑通（M1 六结构 + M2 三结构 + M3 首批三结构 + M3 次批三结构）。
class MatrixRunnerTest < Minitest::Test
  # stack 矩阵：6 个 case（4 普通 + 2 EMPTY error）。
  def test_stack_matrix
    assert_operator Ds.matrix_run("stack"), :==, true
  end

  # seqlist 矩阵：13 个 case（8 普通 + 3 BOUNDS + 2 INVALID）。
  def test_seqlist_matrix
    assert_operator Ds.matrix_run("seqlist"), :==, true
  end

  # linklist 矩阵：16 个 case（8 普通 + 6 BOUNDS + 2 INVALID）。
  def test_linklist_matrix
    assert_operator Ds.matrix_run("linklist"), :==, true
  end

  # doublylinklist 矩阵：13 个 case（7 普通 + 5 BOUNDS + 1 INVALID）。
  def test_doublylinklist_matrix
    assert_operator Ds.matrix_run("doublylinklist"), :==, true
  end

  # queue 矩阵：9 个 case（5 普通 + 4 EMPTY error）。
  def test_queue_matrix
    assert_operator Ds.matrix_run("queue"), :==, true
  end

  # deque 矩阵：7 个 case（4 普通 + 3 EMPTY error）。
  def test_deque_matrix
    assert_operator Ds.matrix_run("deque"), :==, true
  end

  # string 矩阵（M2，WP-RB-M2）：12 个 case（7 普通 + 3 BOUNDS + 2 INVALID）。
  def test_string_matrix
    assert_operator Ds.matrix_run("string"), :==, true
  end

  # sparsematrix 矩阵（M2）：16 个 case（7 普通 + 3 BOUNDS + 6 INVALID——
  # 含重复坐标/零值/乱序的矩阵特有 INVALID）。
  def test_sparsematrix_matrix
    assert_operator Ds.matrix_run("sparsematrix"), :==, true
  end

  # glist 矩阵（M2）：12 个 case（7 普通 + 3 BOUNDS + 2 INVALID——
  # 纯原子顶层快照）。
  def test_glist_matrix
    assert_operator Ds.matrix_run("glist"), :==, true
  end

  # binarytree 矩阵（M3 首批）：13 个 case（11 普通 + 2 NOT_FOUND——
  # 四断言对账含 assert_preorder/assert_inorder/assert_postorder）。
  def test_binarytree_matrix
    assert_operator Ds.matrix_run("binarytree"), :==, true
  end

  # bst 矩阵（M3 首批）：18 个 case（11 普通 + 2 KEY_EXISTS + 3 NOT_FOUND +
  # 2 EMPTY）。
  def test_bst_matrix
    assert_operator Ds.matrix_run("bst"), :==, true
  end

  # heap 矩阵（M3 首批）：16 个 case（13 普通 + 2 NOT_FOUND + 1 EMPTY）。
  def test_heap_matrix
    assert_operator Ds.matrix_run("heap"), :==, true
  end

  # avl 矩阵（M3 次批，LANE-RB-M3b）：25 个 case（17 普通 + 2 KEY_EXISTS +
  # 3 NOT_FOUND + 2 EMPTY + 1 EMPTY-after-clear——四型旋转 + 删除再平衡）。
  def test_avl_matrix
    assert_operator Ds.matrix_run("avl"), :==, true
  end

  # huffman 矩阵（M3 次批）：9 个 case（无 error——本结构无抛错方法，§4）。
  def test_huffman_matrix
    assert_operator Ds.matrix_run("huffman"), :==, true
  end

  # rbtree 矩阵（M3 次批）：24 个 case。
  # **注意 case 12**：本实现按契约 CLRS 双黑修复口径实现，case 12（erase
  # 黑叶 5）先序为 [25,10,20,30]，与矩阵预期 [10,25,20,30]（朴素 BST 删除，
  # 黑高不平衡）不一致——矩阵 case 12 预期需修正。故本矩阵驱动测试**预期
  # 失败**（矩阵 case 12），差异已上报（rbtree.rb 文件头 + rbtree_test.rb
  # 文件头声明）。
  def test_rbtree_matrix
    assert_operator Ds.matrix_run("rbtree"), :==, true
  end

  # unionfind 矩阵（M3 尾批）：10 个 case（6 普通 + 2 KEY_EXISTS + 2 NOT_FOUND）。
  def test_unionfind_matrix
    assert_operator Ds.matrix_run("unionfind"), :==, true
  end

  # trie 矩阵（M3 尾批）：13 个 case（7 普通 + 2 KEY_EXISTS + 2 NOT_FOUND +
  # 2 INVALID——含字典序快照 + 共享前缀）。
  def test_trie_matrix
    assert_operator Ds.matrix_run("trie"), :==, true
  end

  # hash 矩阵（M4）：13 个 case（7 普通 + 2 KEY_EXISTS + 4 NOT_FOUND——
  # 含插入序快照 + erase 后序保持）。
  def test_hash_matrix
    assert_operator Ds.matrix_run("hash"), :==, true
  end

  # skiplist 矩阵（M5）：16 个 case（9 普通 + 2 KEY_EXISTS + 3 NOT_FOUND +
  # 2 EMPTY——含升序快照 + min/max）。
  def test_skiplist_matrix
    assert_operator Ds.matrix_run("skiplist"), :==, true
  end

  # bloomfilter 矩阵（M5）：7 个 case（无 error——本结构无抛错方法，§4——
  # 含无假阴性 + 幂等 insert）。
  def test_bloomfilter_matrix
    assert_operator Ds.matrix_run("bloomfilter"), :==, true
  end

  # graph 矩阵（M5）：8 个 case（6 普通 + 2 KEY_EXISTS——顶点集升序快照）。
  def test_graph_matrix
    assert_operator Ds.matrix_run("graph"), :==, true
  end

  # sorting 矩阵（M6 算法函数库）：13 个 case（无 error——纯函数不抛错，§4——
  # 含空数组/单元素/已序/逆序/乱序/重复/负值/大数组）。
  def test_sorting_matrix
    assert_operator Ds.matrix_run("sorting"), :==, true
  end
end

# 启动对账自检（FORMAT.md §5）：逐矩阵核验对账逻辑真实生效。
class MatrixRunnerReconcileTest < Minitest::Test
  def test_spec_version_reconciliation_all_matrices
    %w[stack seqlist linklist doublylinklist queue deque
       string sparsematrix glist binarytree bst heap
       avl rbtree huffman
       unionfind trie hash skiplist bloomfilter graph sorting].each do |adt|
      root = Ds::MatrixLoader.load_matrix(adt)
      session = Ds::MatrixRunner::REGISTRY[adt].call
      assert Ds::MatrixLoader.check_spec_version(root, session, adt),
             "#{adt} spec_version reconciliation"
    end
  end

  # 对账失败方向：版本号不符必须报错（防「对账恒真」的空转）。
  def test_spec_version_mismatch_raises
    root = Ds::MatrixLoader.load_matrix("stack")
    session = Ds::MatrixRunner::REGISTRY["stack"].call
    assert_raises Ds::MatrixRunnerError do
      Ds::MatrixLoader.check_spec_version(root.merge("spec_version" => 99), session, "stack")
    end
  end
end

# JSON 解析器自检：类型敏感（浮点拒绝 + nil/true/1 互判不等）。
class MatrixRunnerJsonTest < Minitest::Test
  # 浮点词法层拒绝（FORMAT.md §2；「解析器即规范」）。
  def test_float_rejected_at_lexer
    ['{"x": 1.5}', "[2e3]", "[1E9]"].each do |text|
      err = assert_raises Ds::MatrixRunnerError do
        Ds::MatrixJson.parse(text)
      end
      assert_match(/floating-point numbers are not allowed/, err.message)
    end
  end

  # 类型敏感比对：nil / true / 1 / "a" 各 kind 互判不等。
  def test_type_sensitive_equality
    assert Ds::MatrixJson.equal(nil, nil)
    refute Ds::MatrixJson.equal(nil, 1)
    refute Ds::MatrixJson.equal(1, true)
    refute Ds::MatrixJson.equal("a", "b")
    assert Ds::MatrixJson.equal([1, 2], [1, 2])
    refute Ds::MatrixJson.equal([1, 2], [1, true])
  end
end

# error 断言的方向性自检（FORMAT.md §4）。
class MatrixRunnerErrorDirectionTest < Minitest::Test
  # 正向：真异常被捕获（消息含 dslib.EMPTY），不报错、返回 nil。
  def test_error_case_catches_real_exception
    session = Ds::MatrixSessions.make_stack_session
    assert_nil Ds::MatrixExecutor.run_error_case("EMPTY", [["pop"]], session, 0)
  end

  # 反向：整程无异常必须报「no exception was thrown」。
  def test_error_case_requires_exception
    ops = [["push", 1], ["size"]] # 全程无错的 ops 冒充 error 语义
    session = Ds::MatrixSessions.make_stack_session
    err = assert_raises Ds::MatrixRunnerError do
      Ds::MatrixExecutor.run_error_case("EMPTY", ops, session, 999)
    end
    assert_match(/no exception was thrown/, err.message)
  end

  # 反向：抛了错但码不符（INVALID vs EMPTY）必须报 expected exception。
  def test_error_case_rejects_wrong_code
    ops = [["get_at", -1]] # 真异常，但携带 dslib.INVALID 而非 EMPTY
    session = Ds::MatrixSessions.make_seqlist_session
    err = assert_raises Ds::MatrixRunnerError do
      Ds::MatrixExecutor.run_error_case("EMPTY", ops, session, 0)
    end
    assert_match(/expected exception carrying "dslib.EMPTY"/, err.message)
  end

  # 普通 case 抛未预期异常：报 unexpected exception（区分 error 语义）。
  def test_normal_case_reports_unexpected_exception
    session = Ds::MatrixSessions.make_stack_session
    err = assert_raises Ds::MatrixRunnerError do
      Ds::MatrixExecutor.run_normal_case([["pop"]], [nil], session, 0)
    end
    assert_match(/unexpected exception/, err.message)
  end
end

# 方法词表自检：词表封闭 + 参数个数校验 + void 结果恒 nil。
class MatrixRunnerWordListTest < Minitest::Test
  # 参数个数不符：报 expected N argument(s)。
  def test_wrong_arity_rejected
    session = Ds::MatrixSessions.make_stack_session
    err = assert_raises Ds::MatrixRunnerError do
      session.call.call("push", [])
    end
    assert_match(/expected 1 argument\(s\)/, err.message)

    err = assert_raises Ds::MatrixRunnerError do
      session.call.call("pop", [1])
    end
    assert_match(/expected 0 argument\(s\)/, err.message)
  end

  # 词表外方法名：报 not in the matrix word list。
  def test_unknown_method_rejected
    session = Ds::MatrixSessions.make_stack_session
    err = assert_raises Ds::MatrixRunnerError do
      session.call.call("unknown_method", [])
    end
    assert_match(/not in the matrix word list/, err.message)
  end

  # void 操作 result 恒 nil（FORMAT.md §1，不依赖实现返回值习惯）。
  def test_void_ops_return_nil
    session = Ds::MatrixSessions.make_linklist_session
    assert_nil session.call.call("append", [1]) # LinkList#append 本返回新长度
    assert_nil session.call.call("set_at", [0, 9]) # set_at 本返回被写入元素
  end
end

# assert_* 保留词自检：方向性（断言失败必须可被记录）。
class MatrixRunnerAssertTest < Minitest::Test
  # assert_size 失败：record 收到定位消息。
  def test_assert_size_mismatch_recorded
    s = Ds::Stack.new
    s.push(1)
    session = Ds::MatrixSessions.make_stack_session
    messages = []
    record = ->(msg) { messages << msg }
    assert_nil Ds::MatrixExecutor.run_op(session, "assert_size", [2], record)
    assert_equal 1, messages.length
    assert_match(/assert_size: expected 2, actual 1/, messages.first)
  end

  # assert_items 失败：record 收到定位消息。
  def test_assert_items_mismatch_recorded
    s = Ds::Deque.new
    s.push_back(1)
    session = Ds::MatrixSessions.make_deque_session
    messages = []
    record = ->(msg) { messages << msg }
    assert_nil Ds::MatrixExecutor.run_op(session, "assert_items", [[2]], record)
    assert_equal 1, messages.length
    assert_match(/assert_items: expected \[2\], actual \[1\]/, messages.first)
  end
end

# 树遍历保留断言词自检（FORMAT.md §3，M3 树族起用）：traverse 入口的
# 方向性 + 会话缺 traverse 的防御。
class MatrixRunnerTreeAssertTest < Minitest::Test
  # binarytree 的四种快照口径（契约 §5 示例原题：insert 1,2,3,4 后）。
  def test_binarytree_traverse_orders
    session = Ds::MatrixSessions.make_binarytree_session
    [1, 2, 3, 4].each { |v| session.call.call("insert", [v]) }
    assert_equal [1, 2, 3, 4], session.items.call # 层序（assert_items 口径）
    assert_equal [1, 2, 4, 3], session.traverse.call("preorder")
    assert_equal [4, 2, 1, 3], session.traverse.call("inorder")
    assert_equal [4, 2, 3, 1], session.traverse.call("postorder")
  end

  # assert_preorder 失败：record 收到定位消息（断言失败不中断本 case）。
  def test_assert_preorder_mismatch_recorded
    session = Ds::MatrixSessions.make_heap_session
    [5, 3, 8, 1].each { |v| session.call.call("insert", [v]) }
    messages = []
    record = ->(msg) { messages << msg }
    assert_nil Ds::MatrixExecutor.run_op(session, "assert_preorder", [[9]], record)
    assert_equal 1, messages.length
    assert_match(/assert_preorder: expected \[9\], actual/, messages.first)
  end

  # 线性会话无 traverse：树遍历断言词即矩阵缺陷（方向性防御）。
  def test_traversal_word_rejected_on_linear_session
    session = Ds::MatrixSessions.make_stack_session
    messages = []
    record = ->(msg) { messages << msg }
    err = assert_raises Ds::MatrixRunnerError do
      Ds::MatrixExecutor.run_op(session, "assert_inorder", [[1]], record)
    end
    assert_match(/no traversal observation/, err.message)
  end
end
