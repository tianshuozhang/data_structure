# frozen_string_literal: true

# binarytree 测试：spec/tests/binarytree.json 矩阵逐 case 转写 + 契约附加用例。
#
# 覆盖（契约 §7）：
#   - 矩阵 case 1~11：空树构造、insert 逐个补位的四断言对账（层序 assert_items
#     + 先序/中序/后序 assert_preorder/assert_inorder/assert_postorder——
#     遍历观测走 runner 保留断言词，FORMAT.md §3）、erase 三情形（删中间/
#     删最末/删根）、contains 真假、clear 后可继续 insert；
#   - 矩阵 error case 12~13：NOT_FOUND×2（空树 erase、非空树 erase 不存在值）；
#   - SPEC_ID 对账（开发文档 §3.4）；
#   - 引用语义（M3 契约为三语言分立口径，随 Ruby 惯例）；
#   - fail-before-mutate（契约 §2 不变量 5）；
#   - Enumerable 派生（include Enumerable + each：规范顺序 = 层序）。
#
# 矩阵文件头对账（spec/tests/binarytree.json：
# {"adt":"binarytree","spec_version":1}）。

require "minitest/autorun"
require_relative "../lib/ds"

# 深度优先遍历的测试侧独立实现（对账 runner 的 tree_dfs_array——同一完全
# 二叉树位序语义的两次独立编码，天然防抄写错误）。
class BinaryTreeMatrixTest < Minitest::Test
  def dfs(items, i, order)
    return [] if i >= items.length

    left = dfs(items, (2 * i) + 1, order)
    right = dfs(items, (2 * i) + 2, order)
    root = [items[i]]
    case order
    when "preorder" then root + left + right
    when "inorder" then left + root + right
    else left + right + root
    end
  end

  # case 1：空树构造。
  def test_case_1_empty_tree
    t = Ds::BinaryTree.new
    assert_equal 0, t.size
    assert_empty t.to_a
    assert t.empty
  end

  # case 2：单结点树的四断言对账。
  def test_case_2_single_node
    t = Ds::BinaryTree.new
    t.insert(1)
    assert_equal 1, t.size
    assert_equal [1], t.to_a
    assert_equal [1], dfs(t.to_a, 0, "preorder")
    assert_equal [1], dfs(t.to_a, 0, "inorder")
    assert_equal [1], dfs(t.to_a, 0, "postorder")
    refute t.empty
  end

  # case 3：五结点跨层树的四断言对账（层序 [1,2,3,4,5]）。
  def test_case_3_five_nodes_four_assertions
    t = Ds::BinaryTree.new
    [1, 2, 3, 4, 5].each { |v| t.insert(v) }
    assert_equal 5, t.size
    assert_equal [1, 2, 3, 4, 5], t.to_a
    assert_equal [1, 2, 4, 5, 3], dfs(t.to_a, 0, "preorder")
    assert_equal [4, 2, 5, 1, 3], dfs(t.to_a, 0, "inorder")
    assert_equal [4, 5, 2, 3, 1], dfs(t.to_a, 0, "postorder")
    refute t.empty
  end

  # case 4：三结点树（根+两叶）的四断言对账。
  def test_case_4_three_nodes
    t = Ds::BinaryTree.new
    [1, 2, 3].each { |v| t.insert(v) }
    assert_equal [1, 2, 3], t.to_a
    assert_equal [1, 2, 3], dfs(t.to_a, 0, "preorder")
    assert_equal [2, 1, 3], dfs(t.to_a, 0, "inorder")
    assert_equal [2, 3, 1], dfs(t.to_a, 0, "postorder")
  end

  # case 5：四结点树（跨层）的四断言对账（契约 §5 示例原题）。
  def test_case_5_four_nodes
    t = Ds::BinaryTree.new
    [1, 2, 3, 4].each { |v| t.insert(v) }
    assert_equal 4, t.size
    assert_equal [1, 2, 3, 4], t.to_a
    assert_equal [1, 2, 4, 3], dfs(t.to_a, 0, "preorder")
    assert_equal [4, 2, 1, 3], dfs(t.to_a, 0, "inorder")
    assert_equal [4, 2, 3, 1], dfs(t.to_a, 0, "postorder")
  end

  # case 6：erase 删中间结点（末结点 4 填补位 3 的坑）。
  def test_case_6_erase_middle_node
    t = Ds::BinaryTree.new
    [1, 2, 3, 4].each { |v| t.insert(v) }
    t.erase(3)
    assert_equal 3, t.size
    assert_equal [1, 2, 4], t.to_a
    assert_equal [1, 2, 4], dfs(t.to_a, 0, "preorder")
    assert_equal [2, 1, 4], dfs(t.to_a, 0, "inorder")
    assert_equal [2, 4, 1], dfs(t.to_a, 0, "postorder")
  end

  # case 7：erase 删层序最末结点（直接摘下）。
  def test_case_7_erase_last_node
    t = Ds::BinaryTree.new
    [1, 2, 3].each { |v| t.insert(v) }
    t.erase(3)
    assert_equal 2, t.size
    assert_equal [1, 2], t.to_a
    assert_equal [1, 2], dfs(t.to_a, 0, "preorder")
    assert_equal [2, 1], dfs(t.to_a, 0, "inorder")
    assert_equal [2, 1], dfs(t.to_a, 0, "postorder")
  end

  # case 8：erase 删根（末结点 4 填补根，契约 §5 示例原题）。
  def test_case_8_erase_root
    t = Ds::BinaryTree.new
    [1, 2, 3, 4].each { |v| t.insert(v) }
    t.erase(1)
    assert_equal 3, t.size
    assert_equal [4, 2, 3], t.to_a
    assert_equal [4, 2, 3], dfs(t.to_a, 0, "preorder")
    assert_equal [2, 4, 3], dfs(t.to_a, 0, "inorder")
    assert_equal [2, 3, 4], dfs(t.to_a, 0, "postorder")
  end

  # case 9：同值结点并存（insert 不查重，不变量 6）+ contains 谓词。
  def test_case_9_duplicate_values
    t = Ds::BinaryTree.new
    [1, 2, 2].each { |v| t.insert(v) }
    assert t.contains(2)
    refute t.contains(3)
    assert t.contains(1)
  end

  # case 10：空树 contains 恒假。
  def test_case_10_contains_on_empty
    t = Ds::BinaryTree.new
    refute t.contains(7)
    assert t.empty
  end

  # case 11：clear 后可继续 insert（回到空树补位）。
  def test_case_11_clear_then_insert
    t = Ds::BinaryTree.new
    t.insert(5)
    t.insert(6)
    t.clear
    assert_equal 0, t.size
    assert_empty t.to_a
    assert t.empty
    t.insert(7)
    assert_equal 1, t.size
    assert_equal [7], t.to_a
  end
end

# 矩阵 error case 12~13 转写（断言异常类型 + 消息含 "dslib.<CODE>"）。
class BinaryTreeMatrixErrorTest < Minitest::Test
  # case 12：空树 erase(1) → KeyError（dslib.NOT_FOUND）。
  def test_case_12_error_erase_from_empty
    t = Ds::BinaryTree.new
    err = assert_raises KeyError do
      t.erase(1)
    end
    assert_match(/dslib\.NOT_FOUND/, err.message)
  end

  # case 13：非空树 erase 不存在值 → KeyError（dslib.NOT_FOUND）。
  def test_case_13_error_erase_missing_value
    t = Ds::BinaryTree.new
    t.insert(1)
    t.insert(2)
    err = assert_raises KeyError do
      t.erase(9)
    end
    assert_match(/dslib\.NOT_FOUND/, err.message)
  end
end

# SPEC_ID 对账（契约 §6：与矩阵 spec_version 一致，不一致即 CI 失败）。
class BinaryTreeSpecIdTest < Minitest::Test
  def test_spec_id
    assert_equal "dslib.binarytree@1", Ds::BinaryTree::SPEC_ID
  end
end

# 契约附加用例：同值删除的层序首命中口径 / 引用语义 / fail-before-mutate /
# Enumerable 派生。
class BinaryTreeAdditionalTest < Minitest::Test
  # erase 对同值结点删层序第一个（不变量 4 的位序最小，契约 §2 不变量 6）：
  # [1,2,1] erase(1) → 层序 [1,2]（末结点 1 填补根，删的是根这位序最小的 1）。
  def test_erase_duplicates_first_in_level_order
    t = Ds::BinaryTree.new
    [1, 2, 1].each { |v| t.insert(v) }
    t.erase(1)
    assert_equal 2, t.size
    assert_equal [1, 2], t.to_a
  end

  # 引用语义：b = a 为别名；Marshal 深拷贝独立。
  def test_reference_semantics
    a = Ds::BinaryTree.new
    b = a
    b.insert(1)
    assert_equal 1, a.size
    assert_same a, b

    c = Marshal.load(Marshal.dump(a))
    c.insert(9)
    assert_equal 1, a.size
    assert_equal 2, c.size
  end

  # fail-before-mutate：erase 未命中路径下 size 与层序不变（契约 §2 不变量 5）。
  def test_fail_before_mutate
    t = Ds::BinaryTree.new
    [1, 2, 3].each { |v| t.insert(v) }
    assert_raises KeyError do
      t.erase(9)
    end
    assert_equal 3, t.size
    assert_equal [1, 2, 3], t.to_a
  end

  # Enumerable 派生：规范顺序 = 层序（契约 §5）。
  def test_each_level_order
    t = Ds::BinaryTree.new
    [1, 2, 3, 4].each { |v| t.insert(v) }
    assert_equal [1, 2, 3, 4], t.to_a
    assert_equal [2, 4, 6, 8], t.map { |e| e * 2 }
    assert t.include?(3)
    refute t.include?(9)
  end
end
