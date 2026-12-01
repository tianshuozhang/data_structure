# frozen_string_literal: true

# huffman 测试：spec/tests/huffman.json 矩阵逐 case 转写 + 契约附加用例。
#
# 覆盖（契约 §7）：
#   - 矩阵 case 1~8：空容器构造、单叶不成树（k=1 边界 size=1）、两叶归一
#     （size=3=2·2−1）、成体系多步 insert（在线归一树形演化 + 四快照对账：
#     层序 assert_items + 先序/中序/后序 assert_preorder/inorder/postorder）、
#     重复权值（等权 insert 不抛 KEY_EXISTS）+ 并列打破规则、clear 后可继续
#     insert、contains 真假两分支（含空容器恒假 + 内部和值不匹配的负 case）；
#   - 本结构无 error 用例（无抛错方法，§4）；
#   - SPEC_ID 对账（开发文档 §3.4）；
#   - 父权和不变量白盒校验（契约 §2 不变量 3 / §4 补充约定：每内部结点
#     key = 左子树根权 + 右子树根权）；
#   - size = 2k−1 不变量（契约 §2 不变量 2）；
#   - 引用语义（Marshal 递归深拷贝）。
#
# 矩阵文件头对账（spec/tests/huffman.json：{"adt":"huffman","spec_version":1}）。

require "minitest/autorun"
require_relative "../lib/ds"

class HuffmanMatrixTest < Minitest::Test
  def build(weights)
    h = Ds::Huffman.new
    weights.each { |w| h.insert(w) }
    h
  end

  def root_of(h)
    h._root
  end

  # case 1：空容器构造。
  def test_case_1_empty
    h = Ds::Huffman.new
    assert_equal 0, h.size
    assert h.empty
    session = Ds::MatrixSessions.make_huffman_session
    assert_empty session.items.call
  end

  # case 2：单叶不成树（k=1 边界，size = 2·1−1 = 1）。
  def test_case_2_single_leaf
    h = Ds::Huffman.new
    h.insert(5)
    assert_equal 1, h.size
    assert_equal [5], Ds::MatrixSessions.linked_level_order(root_of(h))
    assert_equal [5], Ds::MatrixSessions.tree_dfs_node(root_of(h), "preorder")
    assert_equal [5], Ds::MatrixSessions.tree_dfs_node(root_of(h), "inorder")
    refute h.empty
  end

  # case 3：两叶归一（insert 1,3 → 根 4，左 1 右 3，size = 3 = 2·2−1）。
  def test_case_3_two_leaves_merge
    h = Ds::Huffman.new
    h.insert(1)
    assert_equal 1, h.size
    assert_equal [1], Ds::MatrixSessions.tree_dfs_node(root_of(h), "preorder")
    h.insert(3)
    assert_equal 3, h.size
    assert_equal [4, 1, 3], Ds::MatrixSessions.linked_level_order(root_of(h))
    assert_equal [4, 1, 3], Ds::MatrixSessions.tree_dfs_node(root_of(h), "preorder")
    assert_equal [1, 4, 3], Ds::MatrixSessions.tree_dfs_node(root_of(h), "inorder")
    assert_equal [1, 3, 4], Ds::MatrixSessions.tree_dfs_node(root_of(h), "postorder")
  end

  # case 4：三步 insert（1,2,3 → 在线归一树形，size = 5 = 2·3−1）。
  # 森林演化：{1} → {3(1,2)} → 合并 3+3=6（后入森林者 3 为左）。
  def test_case_4_three_inserts
    h = build([1, 2, 3])
    assert_equal 5, h.size
    assert_equal [6, 3, 3, 1, 2], Ds::MatrixSessions.linked_level_order(root_of(h))
    assert_equal [6, 3, 3, 1, 2], Ds::MatrixSessions.tree_dfs_node(root_of(h), "preorder")
    assert_equal [3, 6, 1, 3, 2], Ds::MatrixSessions.tree_dfs_node(root_of(h), "inorder")
    assert_equal [3, 1, 2, 3, 6], Ds::MatrixSessions.tree_dfs_node(root_of(h), "postorder")
  end

  # case 5：四步 insert（5,3,8,2 → 根 18，size = 7 = 2·4−1）。
  def test_case_5_four_inserts
    h = build([5, 3, 8, 2])
    assert_equal 7, h.size
    assert_equal [18, 2, 16, 8, 8, 3, 5], Ds::MatrixSessions.linked_level_order(root_of(h))
    assert_equal [18, 2, 16, 8, 8, 3, 5], Ds::MatrixSessions.tree_dfs_node(root_of(h), "preorder")
    assert_equal [2, 18, 8, 16, 3, 8, 5], Ds::MatrixSessions.tree_dfs_node(root_of(h), "inorder")
  end

  # case 6：clear 后可继续 insert + 重复权值并列打破（等权 1,1 → 后入者为左）。
  def test_case_6_clear_and_duplicate_weights
    h = Ds::Huffman.new
    h.clear
    assert_equal 0, h.size
    assert h.empty
    h.insert(1)
    h.insert(1)
    assert_equal 3, h.size
    # 并列打破：两叶权 1 相等 → 后入森林者（第二片 1）为左子树。
    assert_equal [2, 1, 1], Ds::MatrixSessions.tree_dfs_node(root_of(h), "preorder")
  end

  # case 7：contains 真假两分支（单叶 7 → contains(7) 真、contains(3) 假）。
  def test_case_7_contains_both_branches
    h = Ds::Huffman.new
    h.insert(7)
    assert h.contains(7)
    refute h.contains(3)
    refute h.empty
  end

  # case 8：空容器 contains 恒假。
  def test_case_8_contains_on_empty
    h = Ds::Huffman.new
    refute h.contains(7)
    assert h.empty
  end

  # case 9：contains 真假 + 内部和值不匹配的负 case（契约 §4 方法 2）。
  # insert 1,2 → 根 3（内部和值）。contains(3) 为假（3 非用户叶权值）。
  def test_case_9_contains_internal_not_matched
    h = build([1, 2])
    assert h.contains(1)
    assert h.contains(2)
    refute h.contains(3) # 内部和值 3 不是用户叶权值 → 不匹配
  end
end

# SPEC_ID 对账（契约 §6）。
class HuffmanSpecIdTest < Minitest::Test
  def test_spec_id
    assert_equal "dslib.huffman@1", Ds::Huffman::SPEC_ID
  end
end

# 契约附加用例：父权和不变量白盒校验 / size = 2k−1 不变量 / 引用语义。
class HuffmanAdditionalTest < Minitest::Test
  # 父权和不变量（契约 §2 不变量 3）：对每个内部结点 x，
  # x.key == 左子树根权 + 右子树根权（和值结点生成正确性）。
  # 白盒校验职责（§4 补充约定：矩阵只能断言序列，和值正确性列为本测试职责）。
  def test_parent_weight_sum_invariant
    # 多组权值序列（含并列、递增、杂乱）。
    sequences = [
      [1, 3],          # 两叶归一
      [1, 2, 3],       # 三步在线归一
      [5, 3, 8, 2],    # 四步
      [1, 1, 1, 1],    # 全并列
      [10, 20, 30, 40, 50] # 递增
    ]
    sequences.each do |weights|
      h = Ds::Huffman.new
      weights.each { |w| h.insert(w) }
      check_parent_weight_sum(h._root)
    end
  end

  # size = 2k−1 不变量（契约 §2 不变量 2 推论）：k 次 insert 后 size = 2k−1。
  def test_size_is_2k_minus_1
    (1..8).each do |k|
      h = Ds::Huffman.new
      (1..k).each { |i| h.insert(i * 3) }
      assert_equal 2 * k - 1, h.size, "k=#{k}: size should be 2k-1=#{2 * k - 1}"
    end
  end

  # 归一合并不变量（契约 §2 不变量 1）：size > 0 时森林恰 1 棵树。
  def test_forest_unified_after_insert
    h = Ds::Huffman.new
    [5, 3, 8, 2, 7].each { |w| h.insert(w) }
    refute h.empty
    # 归一后森林恰 1 棵——根存在且非 nil。
    refute_nil h._root
  end

  # 重复权值不抛 KEY_EXISTS（与 bst 行为对照，契约 §4 方法 1）。
  def test_duplicate_weights_no_error
    h = Ds::Huffman.new
    [5, 5, 5, 5].each { |w| h.insert(w) }
    assert_equal 7, h.size # 4 次 insert → 2·4−1 = 7
    assert h.contains(5)
  end

  # 引用语义：Marshal 递归深拷贝（含全部子树）独立。
  def test_marshal_deep_copy_is_recursive
    a = Ds::Huffman.new
    [5, 3, 8].each { |w| a.insert(w) }
    b = Marshal.load(Marshal.dump(a))
    b.insert(2)
    assert_equal 5, a.size
    assert_equal 7, b.size
  end

  private

  # 递归校验父权和不变量：内部结点 key = 左子树根权 + 右子树根权。
  # 返回子树根权（叶 = 自身 key；内部 = key）。
  def check_parent_weight_sum(node)
    return 0 if node.nil?

    if node.left.nil? && node.right.nil?
      # 叶：权值 = key。
      return node.key
    end
    # 内部结点：至少有一个孩子（归一合并产生恰好两孩子，但防御性校验）。
    lw = check_parent_weight_sum(node.left)
    rw = check_parent_weight_sum(node.right)
    assert_equal lw + rw, node.key,
                 "parent weight sum invariant violated: key=#{node.key} != #{lw}+#{rw}"
    node.key
  end
end
