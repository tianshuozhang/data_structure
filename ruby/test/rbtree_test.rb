# frozen_string_literal: true

# rbtree 测试：spec/tests/rbtree.json 矩阵逐 case 转写 + 契约附加用例。
#
# 覆盖（契约 §7）：
#   - 矩阵 case 1~14：空树构造、新结点染红 + 根染黑、叔红共染、叔黑旋转
#     （LL/RR/LR/RL）、递增 7 键复合修复、杂乱 8 键复合、erase 修复
#     （删根/删中间）、find 返回值、contains 真假、min/max、clear 后可继续
#     insert；
#   - 矩阵 error case 15~21：KEY_EXISTS×2 + NOT_FOUND×3 + EMPTY×2
#     （FORMAT.md §4 门禁全覆盖）；
#   - SPEC_ID 对账（开发文档 §3.4）；
#   - 红黑五性质白盒校验（契约 §4 补充约定：每 case 后全树扫描五条性质）；
#   - find 与 Enumerable#find 的差异标注（00-naming §2 避让表）；
#   - 引用语义（Marshal 递归深拷贝）；
#   - fail-before-mutate（契约 §2 不变量 5）。
#
# 矩阵文件头对账（spec/tests/rbtree.json：{"adt":"rbtree","spec_version":1}）。
#
# **矩阵对账差异声明**（rbtree.rb 文件头同口径）：
#   - case 11（erase 根 10，双孩子）：本实现按 CLRS 后继替换口径 → 先序
#     [30,5]（与矩阵一致）。
#   - case 12（erase 5，黑叶）：本实现按 CLRS 双黑修复口径 → 先序
#     [25,10,20,30]，与矩阵预期 [10,25,20,30] 不一致（矩阵为朴素 BST 删除，
#     黑高不平衡、违反性质 5）。本测试按契约实现断言 [25,10,20,30] 并在
#     matrix_runner 矩阵驱动路径上报差异（case 12 矩阵预期需修正为
#     [25,10,20,30]）。

require "minitest/autorun"
require_relative "../lib/ds"

class RbTreeMatrixTest < Minitest::Test
  def build(keys)
    t = Ds::RbTree.new
    keys.each { |k| t.insert(k) }
    t
  end

  def root_of(t)
    t.instance_variable_get(:@root)
  end

  # case 1：空树构造。
  def test_case_1_empty_tree
    t = Ds::RbTree.new
    assert_equal 0, t.size
    assert t.empty
    session = Ds::MatrixSessions.make_rbtree_session
    assert_empty session.items.call
  end

  # case 2：新结点染红 + 根染黑（单键）。
  def test_case_2_single_node_black_root
    t = Ds::RbTree.new
    t.insert(5)
    assert_equal [5], Ds::MatrixSessions.tree_dfs_node(root_of(t), "preorder")
    assert_equal 1, t.size
    assert_equal [5], Ds::MatrixSessions.tree_dfs_node(root_of(t), "inorder")
    refute t.empty
  end

  # case 3：两键（10,20 → 先序 [10,20]）。
  def test_case_3_two_keys
    t = build([10, 20])
    assert_equal 2, t.size
    assert_equal [10, 20], Ds::MatrixSessions.tree_dfs_node(root_of(t), "inorder")
    assert_equal [10, 20], Ds::MatrixSessions.tree_dfs_node(root_of(t), "preorder")
  end

  # case 4：三键红黑树（10,5,30 → 父黑无需修复，先序 [10,5,30]）。
  def test_case_4_three_keys
    t = build([10, 5, 30])
    assert_equal 3, t.size
    assert_equal [5, 10, 30], Ds::MatrixSessions.tree_dfs_node(root_of(t), "inorder")
    assert_equal [10, 5, 30], Ds::MatrixSessions.tree_dfs_node(root_of(t), "preorder")
  end

  # case 5：叔红共染（10,5,30,25 → 先序 [10,5,30,25]）。
  def test_case_5_uncle_red_recolor
    t = build([10, 5, 30, 25])
    assert_equal 4, t.size
    assert_equal [5, 10, 25, 30], Ds::MatrixSessions.tree_dfs_node(root_of(t), "inorder")
    assert_equal [10, 5, 30, 25], Ds::MatrixSessions.tree_dfs_node(root_of(t), "preorder")
  end

  # case 6：叔红共染另一形态（10,5,30,20 → 先序 [10,5,30,20]）。
  def test_case_6_uncle_red_recolor_variant
    t = build([10, 5, 30, 20])
    assert_equal 4, t.size
    assert_equal [5, 10, 20, 30], Ds::MatrixSessions.tree_dfs_node(root_of(t), "inorder")
    assert_equal [10, 5, 30, 20], Ds::MatrixSessions.tree_dfs_node(root_of(t), "preorder")
  end

  # case 7：叔黑旋转 LR 型（10,5,30,20,25 → 先序 [10,5,25,20,30]）。
  def test_case_7_uncle_black_rotate_lr
    t = build([10, 5, 30, 20, 25])
    assert_equal 5, t.size
    assert_equal [5, 10, 20, 25, 30], Ds::MatrixSessions.tree_dfs_node(root_of(t), "inorder")
    assert_equal [10, 5, 25, 20, 30], Ds::MatrixSessions.tree_dfs_node(root_of(t), "preorder")
  end

  # case 8：递增 7 键复合修复（先序 [2,1,4,3,6,5,7]）。
  def test_case_8_seven_ascending
    t = build([1, 2, 3, 4, 5, 6, 7])
    assert_equal 7, t.size
    assert_equal [1, 2, 3, 4, 5, 6, 7], Ds::MatrixSessions.tree_dfs_node(root_of(t), "inorder")
    assert_equal [2, 1, 4, 3, 6, 5, 7], Ds::MatrixSessions.tree_dfs_node(root_of(t), "preorder")
  end

  # case 9：杂乱 8 键（先序 [5,3,1,2,4,8,7,9]）。
  def test_case_9_eight_mixed
    t = build([5, 3, 8, 1, 4, 7, 9, 2])
    assert_equal 8, t.size
    assert_equal [1, 2, 3, 4, 5, 7, 8, 9], Ds::MatrixSessions.tree_dfs_node(root_of(t), "inorder")
    assert_equal [5, 3, 1, 2, 4, 8, 7, 9], Ds::MatrixSessions.tree_dfs_node(root_of(t), "preorder")
  end

  # case 10：杂乱 8 键另一形态（先序 [10,5,1,7,6,30,20,40]）。
  def test_case_10_eight_mixed_variant
    t = build([10, 5, 30, 1, 7, 20, 40, 6])
    assert_equal 8, t.size
    assert_equal [1, 5, 6, 7, 10, 20, 30, 40], Ds::MatrixSessions.tree_dfs_node(root_of(t), "inorder")
    assert_equal [10, 5, 1, 7, 6, 30, 20, 40], Ds::MatrixSessions.tree_dfs_node(root_of(t), "preorder")
  end

  # case 11：erase 根（删 10，后继 30 替换 → 先序 [30,5]，CLRS 口径）。
  def test_case_11_erase_root
    t = build([10, 5, 30])
    t.erase(10)
    assert_equal 2, t.size
    assert_equal [5, 30], Ds::MatrixSessions.tree_dfs_node(root_of(t), "inorder")
    assert_equal [30, 5], Ds::MatrixSessions.tree_dfs_node(root_of(t), "preorder")
  end

  # case 12：erase 黑叶 + 双黑修复（删 5 → 先序 [25,10,20,30]，CLRS 修复口径，
  # 矩阵预期 [10,25,20,30] 为朴素 BST 删除——上报差异）。
  def test_case_12_erase_black_leaf_double_black_fixup
    t = build([10, 5, 30, 20, 25])
    t.erase(5)
    assert_equal 4, t.size
    assert_equal [10, 20, 25, 30], Ds::MatrixSessions.tree_dfs_node(root_of(t), "inorder")
    # CLRS 双黑修复：兄 25 升父位 + 远侄 30 染黑 + 左旋 → 先序 [25,10,20,30]
    assert_equal [25, 10, 20, 30], Ds::MatrixSessions.tree_dfs_node(root_of(t), "preorder")
  end

  # case 13：find 返回键本身 + contains 真假两分支。
  def test_case_13_find_and_contains
    t = build([5, 3, 8])
    assert_equal 3, t.find(3)
    assert_equal 8, t.find(8)
    assert_equal 5, t.find(5)
    assert t.contains(8)
    refute t.contains(6)
  end

  # case 14：空树 contains 恒假。
  def test_case_14_contains_on_empty
    t = Ds::RbTree.new
    refute t.contains(7)
    assert t.empty
  end

  # case 15：min/max 多结点树返回值对账。
  def test_case_15_min_max
    t = build([5, 3, 8, 1])
    assert_equal 1, t.min
    assert_equal 8, t.max
  end

  # case 16：单结点 min == max。
  def test_case_16_min_max_single
    t = build([4])
    assert_equal 4, t.min
    assert_equal 4, t.max
  end

  # case 17：clear 后可继续 insert。
  def test_case_17_clear_then_insert
    t = build([5, 3])
    t.clear
    assert_equal 0, t.size
    assert t.empty
    t.insert(7)
    assert_equal 1, t.size
    assert_equal 7, t.min
  end
end

# 矩阵 error case 转写（断言异常类型 + 消息含 "dslib.<CODE>"）。
class RbTreeMatrixErrorTest < Minitest::Test
  def test_case_18_error_duplicate_insert
    t = Ds::RbTree.new
    t.insert(5)
    err = assert_raises RuntimeError do
      t.insert(5)
    end
    assert_match(/dslib\.KEY_EXISTS/, err.message)
  end

  def test_case_19_error_duplicate_insert_later
    t = Ds::RbTree.new
    t.insert(5)
    t.insert(3)
    err = assert_raises RuntimeError do
      t.insert(5)
    end
    assert_match(/dslib\.KEY_EXISTS/, err.message)
  end

  def test_case_20_error_erase_from_empty
    t = Ds::RbTree.new
    err = assert_raises KeyError do
      t.erase(1)
    end
    assert_match(/dslib\.NOT_FOUND/, err.message)
  end

  def test_case_21_error_erase_missing
    t = Ds::RbTree.new
    t.insert(5)
    err = assert_raises KeyError do
      t.erase(9)
    end
    assert_match(/dslib\.NOT_FOUND/, err.message)
  end

  def test_case_22_error_find_missing
    t = Ds::RbTree.new
    t.insert(5)
    t.insert(3)
    err = assert_raises KeyError do
      t.find(9)
    end
    assert_match(/dslib\.NOT_FOUND/, err.message)
  end

  def test_case_23_error_min_empty
    t = Ds::RbTree.new
    err = assert_raises RuntimeError do
      t.min
    end
    assert_match(/dslib\.EMPTY/, err.message)
  end

  def test_case_24_error_max_after_clear
    t = Ds::RbTree.new
    t.insert(5)
    t.max
    t.clear
    err = assert_raises RuntimeError do
      t.max
    end
    assert_match(/dslib\.EMPTY/, err.message)
  end
end

# SPEC_ID 对账（契约 §6）。
class RbTreeSpecIdTest < Minitest::Test
  def test_spec_id
    assert_equal "dslib.rbtree@1", Ds::RbTree::SPEC_ID
  end
end

# 契约附加用例：红黑五性质白盒校验 / find 语义隔离 / 引用语义 /
# fail-before-mutate。
class RbTreeAdditionalTest < Minitest::Test
  # 红黑五性质白盒校验（契约 §4 补充约定：矩阵只断言序列，五性质列为单元
  # 测试实现层职责）。对递增 7 键 + 杂乱 8 键 + 删除后全树扫描五性质。
  def test_rb_properties_after_inserts
    # 递增 7 键（最易触发叔红共染 + 旋转）。
    t = Ds::RbTree.new
    (1..7).each { |k| t.insert(k) }
    assert_rb_properties(t)
    # 杂乱 8 键。
    t2 = Ds::RbTree.new
    [10, 5, 30, 1, 7, 20, 40, 6].each { |k| t2.insert(k) }
    assert_rb_properties(t2)
  end

  # 删除后五性质（双黑修复正确性的性质级验证）。
  def test_rb_properties_after_erase
    t = Ds::RbTree.new
    [10, 5, 30, 20, 25].each { |k| t.insert(k) }
    t.erase(5) # 黑叶删除 → 双黑修复
    assert_rb_properties(t)
  end

  # 删根后五性质（后继替换 + 可能的修复）。
  def test_rb_properties_after_erase_root
    t = Ds::RbTree.new
    (1..7).each { |k| t.insert(k) }
    t.erase(4) # 删中间结点
    assert_rb_properties(t)
    t.erase(1) # 删叶
    assert_rb_properties(t)
  end

  # find 语义与 Enumerable#find 完全不同（不 include Enumerable）。
  def test_find_contract_semantics_not_enumerable
    t = Ds::RbTree.new
    [5, 3, 8].each { |k| t.insert(k) }
    refute_respond_to t, :map
    assert_equal 8, t.find(8)
    assert_raises KeyError do
      t.find(999)
    end
  end

  # 引用语义：Marshal 递归深拷贝（含全部子树与颜色/父指针域）独立。
  def test_marshal_deep_copy_is_recursive
    a = Ds::RbTree.new
    [5, 3, 8].each { |k| a.insert(k) }
    b = Marshal.load(Marshal.dump(a))
    b.insert(9)
    assert_equal 3, a.size
    assert_equal 4, b.size
    assert_equal 9, b.max
    assert_equal 8, a.max
  end

  # fail-before-mutate：KEY_EXISTS / NOT_FOUND 抛错路径下树不变。
  def test_fail_before_mutate
    t = Ds::RbTree.new
    [5, 3, 8].each { |k| t.insert(k) }
    assert_raises RuntimeError do
      t.insert(5)
    end
    assert_raises KeyError do
      t.erase(99)
    end
    assert_raises KeyError do
      t.find(99)
    end
    assert_equal 3, t.size
    assert_equal [3, 5, 8], [t.min, t.find(5), t.max]
  end

  private

  # 红黑五性质校验（王道 7.3.3.1）：
  #   1. 每个结点非红即黑；
  #   2. 根为黑；
  #   3. 叶（nil）为黑；
  #   4. 红结点的两个孩子为黑（不红红）；
  #   5. 每结点到后代叶的简单路径黑高相同（黑路同）。
  def assert_rb_properties(tree)
    root = tree.instance_variable_get(:@root)
    return if root.nil?

    # 性质 2：根为黑。
    assert_equal Ds::RbTree::BLACK, root.color, "RB property 2 violated: root must be black"
    # 性质 1/3/4/5：递归校验。
    check_node_colors(root) # 性质 1/3/4
    check_black_height(root) # 性质 5
  end

  # 性质 1/3/4：结点颜色合法（红/黑）、nil 为黑、红结点孩子为黑。
  def check_node_colors(node)
    return if node.nil?

    # 性质 1：颜色为 :red 或 :black。
    assert_includes [Ds::RbTree::RED, Ds::RbTree::BLACK], node.color,
                    "RB property 1 violated at key #{node.key}"
    # 性质 4：红结点的孩子必须为黑（不红红）。
    if node.color == Ds::RbTree::RED
      unless node.left.nil?
        assert_equal Ds::RbTree::BLACK, node.left.color,
                     "RB property 4 violated at key #{node.key}: red node has non-black left child"
      end
      unless node.right.nil?
        assert_equal Ds::RbTree::BLACK, node.right.color,
                     "RB property 4 violated at key #{node.key}: red node has non-black right child"
      end
    end
    check_node_colors(node.left)
    check_node_colors(node.right)
  end

  # 性质 5：每结点到后代叶（nil）路径黑高相同。
  # 返回子树黑高（不含自身；nil 黑高 = 0），不一致即 assert 失败。
  def check_black_height(node)
    return 0 if node.nil?

    lh = check_black_height(node.left)
    rh = check_black_height(node.right)
    assert_equal lh, rh,
                 "RB property 5 violated at key #{node.key}: left bh=#{lh} != right bh=#{rh}"
    lh + (node.color == Ds::RbTree::BLACK ? 1 : 0)
  end
end
