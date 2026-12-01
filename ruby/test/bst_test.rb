# frozen_string_literal: true

# bst 测试：spec/tests/bst.json 矩阵逐 case 转写 + 契约附加用例。
#
# 覆盖（契约 §7）：
#   - 矩阵 case 1~11：空树构造、乱序插入 → 中序有序性、insert 逐步有序性、
#     erase 三情形（叶/单孩子/双孩子——双孩子以先序验证直接前驱填位）、
#     find 返回值对账、contains 真假、min/max、clear 后可继续 insert；
#   - 矩阵 error case 12~18：KEY_EXISTS×2 + NOT_FOUND×3 + EMPTY×2
#     （FORMAT.md §4 门禁：本结构三码全覆盖）；
#   - SPEC_ID 对账（开发文档 §3.4）；
#   - find 与 Enumerable#find 的差异标注（00-naming §2 避让表要求）；
#   - 引用语义（Marshal 递归深拷贝）；
#   - fail-before-mutate（契约 §2 不变量 5）。
#
# 矩阵文件头对账（spec/tests/bst.json：{"adt":"bst","spec_version":1}）。
#
# 中序/先序观测：bst 公开面无遍历方法（FORMAT.md §3：遍历观测走 runner
# 保留断言词，不入公开 API）——单元测试经 Ds::MatrixSessions 的白盒只读
# 通道做树形对账（make_bst_session 的 items/traverse 入口）。

require "minitest/autorun"
require_relative "../lib/ds"

# 树形观测辅助：经 runner 会话工厂的白盒只读入口取中序/先序快照。
class BstMatrixTest < Minitest::Test
  def build(keys)
    t = Ds::BST.new
    keys.each { |k| t.insert(k) }
    t
  end

  # case 1：空树构造（中序 []）。
  def test_case_1_empty_tree
    t = Ds::BST.new
    assert_equal 0, t.size
    assert t.empty
    session = Ds::MatrixSessions.make_bst_session
    assert_empty session.items.call # 白盒中序快照：空树为 []
  end

  # case 2：乱序插入 → 中序严格递增 + 先序树形对账（逐步）。
  def test_case_2_insert_inorder_property
    t = Ds::BST.new
    [5, 3, 8, 1, 4, 7, 9].each { |k| t.insert(k) }
    assert_equal 7, t.size
    # 白盒只读快照（中序 = 有序键序列 / 先序 = 树形）。
    root = t.instance_variable_get(:@root)
    assert_equal [1, 3, 4, 5, 7, 8, 9], Ds::MatrixSessions.tree_dfs_node(root, "inorder")
    assert_equal [5, 3, 1, 4, 8, 7, 9], Ds::MatrixSessions.tree_dfs_node(root, "preorder")
  end

  # case 3：erase 叶结点（1）。
  def test_case_3_erase_leaf
    t = build([5, 3, 8, 1, 4])
    t.erase(1)
    assert_equal 4, t.size
    root = t.instance_variable_get(:@root)
    assert_equal [3, 4, 5, 8], Ds::MatrixSessions.tree_dfs_node(root, "inorder")
    assert_equal [5, 3, 4, 8], Ds::MatrixSessions.tree_dfs_node(root, "preorder")
  end

  # case 4：erase 单孩子结点（8：右孩子 9 顶替）。
  def test_case_4_erase_single_child
    t = build([5, 8, 3, 9, 7])
    t.erase(8)
    assert_equal 4, t.size
    root = t.instance_variable_get(:@root)
    assert_equal [3, 5, 7, 9], Ds::MatrixSessions.tree_dfs_node(root, "inorder")
    assert_equal [5, 3, 9, 7], Ds::MatrixSessions.tree_dfs_node(root, "preorder")
  end

  # case 5：erase 双孩子结点（3：直接前驱 1 填位——王道 5.4.1 情形 3）。
  def test_case_5_erase_two_children
    t = build([5, 3, 8, 1, 4, 7, 9])
    t.erase(3)
    assert_equal 6, t.size
    root = t.instance_variable_get(:@root)
    assert_equal [1, 4, 5, 7, 8, 9], Ds::MatrixSessions.tree_dfs_node(root, "inorder")
    assert_equal [5, 1, 4, 8, 7, 9], Ds::MatrixSessions.tree_dfs_node(root, "preorder")
  end

  # case 6：find 返回键本身 + contains 真假两分支。
  def test_case_6_find_and_contains
    t = build([5, 3, 8])
    assert_equal 3, t.find(3)
    assert_equal 8, t.find(8)
    assert_equal 5, t.find(5)
    assert t.contains(8)
    refute t.contains(6)
  end

  # case 7：空树 contains 恒假。
  def test_case_7_contains_on_empty
    t = Ds::BST.new
    refute t.contains(7)
    assert t.empty
  end

  # case 8：min/max 多结点树返回值对账。
  def test_case_8_min_max
    t = build([5, 3, 8, 1])
    assert_equal 1, t.min
    assert_equal 8, t.max
  end

  # case 9：单结点树 min == max。
  def test_case_9_min_max_single
    t = build([4])
    assert_equal 4, t.min
    assert_equal 4, t.max
  end

  # case 10：clear 后可继续 insert。
  def test_case_10_clear_then_insert
    t = build([5, 3])
    t.clear
    assert_equal 0, t.size
    assert t.empty
    t.insert(7)
    assert_equal 1, t.size
    assert_equal 7, t.min
  end
end

# 矩阵 error case 12~18 转写（断言异常类型 + 消息含 "dslib.<CODE>"）。
class BstMatrixErrorTest < Minitest::Test
  # case 12：重复键 insert → RuntimeError（dslib.KEY_EXISTS）。
  def test_case_12_error_duplicate_insert
    t = Ds::BST.new
    t.insert(5)
    err = assert_raises RuntimeError do
      t.insert(5)
    end
    assert_match(/dslib\.KEY_EXISTS/, err.message)
  end

  # case 13：重复键 insert（第三步命中）→ RuntimeError（dslib.KEY_EXISTS）。
  def test_case_13_error_duplicate_insert_later
    t = Ds::BST.new
    t.insert(5)
    t.insert(3)
    err = assert_raises RuntimeError do
      t.insert(5)
    end
    assert_match(/dslib\.KEY_EXISTS/, err.message)
  end

  # case 14：空树 erase → KeyError（dslib.NOT_FOUND）。
  def test_case_14_error_erase_from_empty
    t = Ds::BST.new
    err = assert_raises KeyError do
      t.erase(1)
    end
    assert_match(/dslib\.NOT_FOUND/, err.message)
  end

  # case 15：非空树 erase 不存在键 → KeyError（dslib.NOT_FOUND）。
  def test_case_15_error_erase_missing
    t = Ds::BST.new
    t.insert(5)
    err = assert_raises KeyError do
      t.erase(9)
    end
    assert_match(/dslib\.NOT_FOUND/, err.message)
  end

  # case 16：find 不存在键 → KeyError（dslib.NOT_FOUND）。
  def test_case_16_error_find_missing
    t = Ds::BST.new
    t.insert(5)
    t.insert(3)
    err = assert_raises KeyError do
      t.find(9)
    end
    assert_match(/dslib\.NOT_FOUND/, err.message)
  end

  # case 17：空树 min → RuntimeError（dslib.EMPTY）。
  def test_case_17_error_min_empty
    t = Ds::BST.new
    err = assert_raises RuntimeError do
      t.min
    end
    assert_match(/dslib\.EMPTY/, err.message)
  end

  # case 18：clear 后 max → RuntimeError（dslib.EMPTY）。
  def test_case_18_error_max_after_clear
    t = Ds::BST.new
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
class BstSpecIdTest < Minitest::Test
  def test_spec_id
    assert_equal "dslib.bst@1", Ds::BST::SPEC_ID
  end
end

# 契约附加用例：find 与 Enumerable#find 的差异 / 引用语义 / fail-before-mutate。
class BstAdditionalTest < Minitest::Test
  # find 语义与 Ruby Enumerable#find 完全不同（00-naming §2 避让表的差异
  # 标注，bst.rb 类注释）：签名无块、按参数键查找、未找到抛 KeyError。
  # 本类不 include Enumerable，find 无遮蔽——下面对账两语义的隔离。
  def test_find_contract_semantics_not_enumerable
    t = Ds::BST.new
    [5, 3, 8].each { |k| t.insert(k) }
    refute_respond_to t, :map # 不 include Enumerable：派生面不进入本类
    assert_equal 8, t.find(8) # 契约语义：参数键查找
    assert_raises KeyError do
      t.find(999) # 未找到：抛错而非返回 nil（Enumerable#find 返回 nil）
    end
  end

  # 引用语义：Marshal 递归深拷贝（含全部子树）独立。
  def test_marshal_deep_copy_is_recursive
    a = Ds::BST.new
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
    t = Ds::BST.new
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
end
