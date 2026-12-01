# frozen_string_literal: true

# avl 测试：spec/tests/avl.json 矩阵逐 case 转写 + 契约附加用例。
#
# 覆盖（契约 §7）：
#   - 矩阵 case 1~17：空树构造、乱序插入 → 中序有序性 + 先序树形对账
#     （平衡树形下先序与 BST 不同，旋转效果可观测）、四型旋转各 ≥1 case
#     （RR/LL/LR/RL——先序对账）、删除后失衡恢复 case（逐层再平衡）、
#     find 返回值、contains 真假、min/max、clear 后可继续 insert；
#   - 矩阵 error case 18~25：KEY_EXISTS×2 + NOT_FOUND×3 + EMPTY×2
#     （FORMAT.md §4 门禁：本结构三码全覆盖）；
#   - SPEC_ID 对账（开发文档 §3.4）；
#   - AVL 平衡不变量白盒校验（契约 §4 补充约定：全部结点 BF ∈ {-1,0,1}）；
#   - find 与 Enumerable#find 的差异标注（00-naming §2 避让表）；
#   - 引用语义（Marshal 递归深拷贝）；
#   - fail-before-mutate（契约 §2 不变量 5）。
#
# 矩阵文件头对账（spec/tests/avl.json：{"adt":"avl","spec_version":1}）。

require "minitest/autorun"
require_relative "../lib/ds"

# 树形观测辅助：经 runner 会话工厂的白盒只读入口取中序/先序快照。
class AvlMatrixTest < Minitest::Test
  def build(keys)
    t = Ds::Avl.new
    keys.each { |k| t.insert(k) }
    t
  end

  def root_of(t)
    t.instance_variable_get(:@root)
  end

  # case 1：空树构造（中序 []）。
  def test_case_1_empty_tree
    t = Ds::Avl.new
    assert_equal 0, t.size
    assert t.empty
    session = Ds::MatrixSessions.make_avl_session
    assert_empty session.items.call
  end

  # case 2：乱序插入 → 中序严格递增 + 先序树形对账（逐步）。
  def test_case_2_insert_inorder_property
    t = Ds::Avl.new
    [5, 3, 8, 1, 4, 7, 9].each { |k| t.insert(k) }
    assert_equal 7, t.size
    root = root_of(t)
    assert_equal [1, 3, 4, 5, 7, 8, 9], Ds::MatrixSessions.tree_dfs_node(root, "inorder")
    assert_equal [5, 3, 1, 4, 8, 7, 9], Ds::MatrixSessions.tree_dfs_node(root, "preorder")
  end

  # case 3：RR 型（递增 1,2,3 → 左旋失衡恢复，先序 [2,1,3]）。
  def test_case_3_rr_rotation
    t = Ds::Avl.new
    t.insert(1)
    assert_equal [1], Ds::MatrixSessions.tree_dfs_node(root_of(t), "preorder")
    t.insert(2)
    assert_equal [1, 2], Ds::MatrixSessions.tree_dfs_node(root_of(t), "preorder")
    t.insert(3)
    assert_equal 3, t.size
    assert_equal [2, 1, 3], Ds::MatrixSessions.tree_dfs_node(root_of(t), "preorder")
  end

  # case 4：LL 型（递减 3,2,1 → 右旋失衡恢复，先序 [2,1,3]）。
  def test_case_4_ll_rotation
    t = build([3, 2, 1])
    assert_equal 3, t.size
    assert_equal [1, 2, 3], Ds::MatrixSessions.tree_dfs_node(root_of(t), "inorder")
    assert_equal [2, 1, 3], Ds::MatrixSessions.tree_dfs_node(root_of(t), "preorder")
  end

  # case 5：LR 型（3,1,2 → 左孩子的右子树插入，先左旋后右旋，先序 [2,1,3]）。
  def test_case_5_lr_rotation
    t = build([3, 1, 2])
    assert_equal 3, t.size
    assert_equal [1, 2, 3], Ds::MatrixSessions.tree_dfs_node(root_of(t), "inorder")
    assert_equal [2, 1, 3], Ds::MatrixSessions.tree_dfs_node(root_of(t), "preorder")
  end

  # case 6：RL 型（10,20,15 → 右孩子的左子树插入，先右旋后左旋，先序 [15,10,20]）。
  def test_case_6_rl_rotation_variant
    t = Ds::Avl.new
    t.insert(10)
    assert_equal [10], Ds::MatrixSessions.tree_dfs_node(root_of(t), "preorder")
    t.insert(20)
    assert_equal [10, 20], Ds::MatrixSessions.tree_dfs_node(root_of(t), "preorder")
    t.insert(15)
    assert_equal 3, t.size
    assert_equal [10, 15, 20], Ds::MatrixSessions.tree_dfs_node(root_of(t), "inorder")
    assert_equal [15, 10, 20], Ds::MatrixSessions.tree_dfs_node(root_of(t), "preorder")
  end

  # case 7：RR + 再插入触发先序演化（2,1,3,4,5 → 先序 [2,1,4,3,5]）。
  def test_case_7_rr_chain
    t = build([2, 1, 3, 4])
    assert_equal [1, 2, 3, 4], Ds::MatrixSessions.tree_dfs_node(root_of(t), "inorder")
    assert_equal [2, 1, 3, 4], Ds::MatrixSessions.tree_dfs_node(root_of(t), "preorder")
    t.insert(5)
    assert_equal 5, t.size
    assert_equal [1, 2, 3, 4, 5], Ds::MatrixSessions.tree_dfs_node(root_of(t), "inorder")
    assert_equal [2, 1, 4, 3, 5], Ds::MatrixSessions.tree_dfs_node(root_of(t), "preorder")
  end

  # case 8：RL 型（5,3,8,10,9 → 先序 [5,3,9,8,10]）。
  def test_case_8_rl_rotation
    t = build([5, 3, 8, 10, 9])
    assert_equal 5, t.size
    assert_equal [3, 5, 8, 9, 10], Ds::MatrixSessions.tree_dfs_node(root_of(t), "inorder")
    assert_equal [5, 3, 9, 8, 10], Ds::MatrixSessions.tree_dfs_node(root_of(t), "preorder")
  end

  # case 9：杂乱 8 键 → 中序严格递增 + 先序树形对账。
  def test_case_9_eight_keys
    t = build([5, 3, 8, 1, 4, 7, 9, 2])
    assert_equal 8, t.size
    assert_equal [1, 2, 3, 4, 5, 7, 8, 9], Ds::MatrixSessions.tree_dfs_node(root_of(t), "inorder")
    assert_equal [5, 3, 1, 2, 4, 8, 7, 9], Ds::MatrixSessions.tree_dfs_node(root_of(t), "preorder")
  end

  # case 10：删除叶（erase 6）→ 逐层再平衡先序对账。
  def test_case_10_erase_leaf_rebalance
    t = build([3, 1, 5, 2, 4, 6])
    t.erase(6)
    assert_equal 5, t.size
    assert_equal [1, 2, 3, 4, 5], Ds::MatrixSessions.tree_dfs_node(root_of(t), "inorder")
    assert_equal [3, 1, 2, 5, 4], Ds::MatrixSessions.tree_dfs_node(root_of(t), "preorder")
  end

  # case 11：删除双孩子（erase 5，前驱替换 + 再平衡）。
  def test_case_11_erase_two_children
    t = build([3, 1, 5, 2, 4, 6])
    t.erase(5)
    assert_equal 5, t.size
    assert_equal [1, 2, 3, 4, 6], Ds::MatrixSessions.tree_dfs_node(root_of(t), "inorder")
    assert_equal [3, 1, 2, 4, 6], Ds::MatrixSessions.tree_dfs_node(root_of(t), "preorder")
  end

  # case 12：删根（erase 2，前驱替换 + 再平衡触发 RR 左旋）。
  def test_case_12_erase_root_rebalance
    t = build([2, 1, 4, 3, 5, 6])
    t.erase(2)
    assert_equal 5, t.size
    assert_equal [1, 3, 4, 5, 6], Ds::MatrixSessions.tree_dfs_node(root_of(t), "inorder")
    assert_equal [4, 1, 3, 5, 6], Ds::MatrixSessions.tree_dfs_node(root_of(t), "preorder")
  end

  # case 13：连续删除三结点 → 逐层再平衡先序对账。
  def test_case_13_chained_erase
    t = build([4, 2, 6, 1, 3, 5, 7])
    assert_equal [4, 2, 1, 3, 6, 5, 7], Ds::MatrixSessions.tree_dfs_node(root_of(t), "preorder")
    t.erase(1)
    assert_equal [4, 2, 3, 6, 5, 7], Ds::MatrixSessions.tree_dfs_node(root_of(t), "preorder")
    t.erase(3)
    assert_equal [4, 2, 6, 5, 7], Ds::MatrixSessions.tree_dfs_node(root_of(t), "preorder")
    t.erase(2)
    assert_equal [6, 4, 5, 7], Ds::MatrixSessions.tree_dfs_node(root_of(t), "preorder")
    assert_equal 4, t.size
    assert_equal [4, 5, 6, 7], Ds::MatrixSessions.tree_dfs_node(root_of(t), "inorder")
  end

  # case 14：find 返回键本身 + contains 真假两分支。
  def test_case_14_find_and_contains
    t = build([5, 3, 8])
    assert_equal 3, t.find(3)
    assert_equal 8, t.find(8)
    assert_equal 5, t.find(5)
    assert t.contains(8)
    refute t.contains(6)
  end

  # case 15：空树 contains 恒假。
  def test_case_15_contains_on_empty
    t = Ds::Avl.new
    refute t.contains(7)
    assert t.empty
  end

  # case 16：min/max 多结点树返回值对账。
  def test_case_16_min_max
    t = build([5, 3, 8, 1])
    assert_equal 1, t.min
    assert_equal 8, t.max
  end

  # case 17：单结点树 min == max。
  def test_case_17_min_max_single
    t = build([4])
    assert_equal 4, t.min
    assert_equal 4, t.max
  end

  # case 18：clear 后可继续 insert。
  def test_case_18_clear_then_insert
    t = build([5, 3])
    t.clear
    assert_equal 0, t.size
    assert t.empty
    t.insert(7)
    assert_equal 1, t.size
    assert_equal 7, t.min
  end
end

# 矩阵 error case 19~25 转写（断言异常类型 + 消息含 "dslib.<CODE>"）。
class AvlMatrixErrorTest < Minitest::Test
  # case 19：重复键 insert → RuntimeError（dslib.KEY_EXISTS）。
  def test_case_19_error_duplicate_insert
    t = Ds::Avl.new
    t.insert(5)
    err = assert_raises RuntimeError do
      t.insert(5)
    end
    assert_match(/dslib\.KEY_EXISTS/, err.message)
  end

  # case 20：重复键 insert（第三步命中）→ RuntimeError（dslib.KEY_EXISTS）。
  def test_case_20_error_duplicate_insert_later
    t = Ds::Avl.new
    t.insert(5)
    t.insert(3)
    err = assert_raises RuntimeError do
      t.insert(5)
    end
    assert_match(/dslib\.KEY_EXISTS/, err.message)
  end

  # case 21：空树 erase → KeyError（dslib.NOT_FOUND）。
  def test_case_21_error_erase_from_empty
    t = Ds::Avl.new
    err = assert_raises KeyError do
      t.erase(1)
    end
    assert_match(/dslib\.NOT_FOUND/, err.message)
  end

  # case 22：非空树 erase 不存在键 → KeyError（dslib.NOT_FOUND）。
  def test_case_22_error_erase_missing
    t = Ds::Avl.new
    t.insert(5)
    err = assert_raises KeyError do
      t.erase(9)
    end
    assert_match(/dslib\.NOT_FOUND/, err.message)
  end

  # case 23：find 不存在键 → KeyError（dslib.NOT_FOUND）。
  def test_case_23_error_find_missing
    t = Ds::Avl.new
    t.insert(5)
    t.insert(3)
    err = assert_raises KeyError do
      t.find(9)
    end
    assert_match(/dslib\.NOT_FOUND/, err.message)
  end

  # case 24：空树 min → RuntimeError（dslib.EMPTY）。
  def test_case_24_error_min_empty
    t = Ds::Avl.new
    err = assert_raises RuntimeError do
      t.min
    end
    assert_match(/dslib\.EMPTY/, err.message)
  end

  # case 25：clear 后 max → RuntimeError（dslib.EMPTY）。
  def test_case_25_error_max_after_clear
    t = Ds::Avl.new
    t.insert(5)
    t.max
    t.clear
    err = assert_raises RuntimeError do
      t.max
    end
    assert_match(/dslib\.EMPTY/, err.message)
  end
end

# SPEC_ID 对账（契约 §6：与矩阵 spec_version 一致，不一致即 CI 失败）。
class AvlSpecIdTest < Minitest::Test
  def test_spec_id
    assert_equal "dslib.avl@1", Ds::Avl::SPEC_ID
  end
end

# 契约附加用例：AVL 平衡不变量（BF ∈ {-1,0,1}）白盒校验 / find 语义隔离 /
# 引用语义 / fail-before-mutate。
class AvlAdditionalTest < Minitest::Test
  # AVL 平衡不变量白盒校验（契约 §4 补充约定：矩阵只能断言序列，BF 校验
  # 列为单元测试实现层职责）：递增序列 + 乱序序列 + 删除后，全树扫描每个
  # 结点 BF ∈ {-1,0,1}（王道 5.4.2 定义）。
  def test_balance_factor_invariant_after_inserts
    # 递增 15 键（最易触发旋转的形态）。
    t = Ds::Avl.new
    (1..15).each { |k| t.insert(k) }
    assert_all_bf_in_range(t)
    # 乱序序列。
    t2 = Ds::Avl.new
    [8, 4, 12, 2, 6, 10, 14, 1, 3, 5, 7, 9, 11, 13, 15].each { |k| t2.insert(k) }
    assert_all_bf_in_range(t2)
  end

  # 删除后平衡不变量（逐层再平衡正确性的性质级验证）。
  def test_balance_factor_invariant_after_erase
    t = Ds::Avl.new
    (1..15).each { |k| t.insert(k) }
    [15, 1, 8, 4, 12].each { |k| t.erase(k) }
    assert_all_bf_in_range(t)
  end

  # 高度 = O(log n) 的验证（n=15 → 高度应 ≤ 4，对照 BST 退化的 15）。
  def test_height_is_logarithmic
    t = Ds::Avl.new
    (1..15).each { |k| t.insert(k) }
    root = t.instance_variable_get(:@root)
    assert_operator height(root), :<=, 4 # AVL 15 结点高度 ≤ ⌈log2(16)⌉ = 4
  end

  # find 语义与 Ruby Enumerable#find 完全不同（00-naming §2 避让表，同 bst）：
  # 不 include Enumerable，find 无遮蔽。
  def test_find_contract_semantics_not_enumerable
    t = Ds::Avl.new
    [5, 3, 8].each { |k| t.insert(k) }
    refute_respond_to t, :map
    assert_equal 8, t.find(8)
    assert_raises KeyError do
      t.find(999)
    end
  end

  # 引用语义：Marshal 递归深拷贝（含全部子树与高度域）独立。
  def test_marshal_deep_copy_is_recursive
    a = Ds::Avl.new
    [5, 3, 8].each { |k| a.insert(k) }
    b = Marshal.load(Marshal.dump(a))
    b.insert(9)
    assert_equal 3, a.size
    assert_equal 4, b.size
    assert_equal 9, b.max
    assert_equal 8, a.max
  end

  # fail-before-mutate：KEY_EXISTS / NOT_FOUND 抛错路径下树不变
  # （契约 §2 不变量 5）。
  def test_fail_before_mutate
    t = Ds::Avl.new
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

  # 全树 BF ∈ {-1,0,1} 校验（递归扫描，nil 返回 [0, 0]——高度 0、BF 0）。
  def assert_all_bf_in_range(tree)
    root = tree.instance_variable_get(:@root)
    check_bf(root)
  end

  def check_bf(node)
    return [0, true] if node.nil?

    lh, l_ok = check_bf(node.left)
    rh, r_ok = check_bf(node.right)
    bf = lh - rh
    assert_includes [-1, 0, 1], bf, "AVL BF invariant violated at key #{node.key}: BF=#{bf}"
    [1 + [lh, rh].max, l_ok && r_ok]
  end

  # 子树高度（nil = 0）。
  def height(node)
    return 0 if node.nil?

    1 + [height(node.left), height(node.right)].max
  end
end
