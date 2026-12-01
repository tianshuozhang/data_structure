# frozen_string_literal: true

# graph 测试：spec/tests/graph.json 矩阵逐 case 转写 + 契约附加用例。
#
# 覆盖（契约 §7）：
#   - 矩阵 case 1~6：空图构造、单顶点 insert、成体系多顶点 insert（升序
#     assert_items）、contains 真假、clear 后可继续 insert；
#   - 矩阵 error case 7~8：KEY_EXISTS×2（FORMAT.md §4 门禁）；
#   - SPEC_ID 对账（开发文档 §3.4）；
#   - 引用语义（Marshal 深拷贝）；
#   - fail-before-mutate（契约 §2 不变量 5）；
#   - Enumerable 派生（include Enumerable + each：规范顺序 = 顶点编号升序）。
#
# 矩阵文件头对账（spec/tests/graph.json：{"adt":"graph","spec_version":1}）。

require "minitest/autorun"
require_relative "../lib/ds"

# 矩阵 case 1~6 转写。
class GraphMatrixTest < Minitest::Test
  # case 1：空图构造。
  def test_case_1_empty
    g = Ds::Graph.new
    assert_equal 0, g.size
    assert_empty g.to_a
    assert g.empty
  end

  # case 2：单顶点 insert。
  def test_case_2_single_insert
    g = Ds::Graph.new
    g.insert(5)
    assert_equal 1, g.size
    assert_equal [5], g.to_a
    assert g.contains(5)
    refute g.contains(3)
    refute g.empty
  end

  # case 3：成体系多顶点 insert（乱序 3,1,2 → assert_items 升序 [1,2,3]）。
  def test_case_3_multiple_inserts_sorted
    g = Ds::Graph.new
    [3, 1, 2].each { |e| g.insert(e) }
    assert_equal 3, g.size
    assert_equal [1, 2, 3], g.to_a
    assert g.contains(1)
    assert g.contains(2)
    assert g.contains(3)
    refute g.contains(9)
  end

  # case 4：成体系多顶点 insert（含顶点 0，乱序 7,2,9,4,0 → 升序 [0,2,4,7,9]）。
  def test_case_4_multiple_inserts_with_zero
    g = Ds::Graph.new
    [7, 2, 9, 4, 0].each { |e| g.insert(e) }
    assert_equal 5, g.size
    assert_equal [0, 2, 4, 7, 9], g.to_a
    assert g.contains(0)
    assert g.contains(9)
    refute g.contains(5)
  end

  # case 5：空图 contains 恒假。
  def test_case_5_contains_on_empty
    g = Ds::Graph.new
    refute g.contains(7)
    assert g.empty
  end

  # case 6：clear 后可继续 insert。
  def test_case_6_clear_then_insert
    g = Ds::Graph.new
    g.insert(5)
    g.insert(3)
    g.clear
    assert_equal 0, g.size
    assert_empty g.to_a
    assert g.empty
    g.insert(7)
    assert_equal 1, g.size
    assert_equal [7], g.to_a
    assert g.contains(7)
  end
end

# 矩阵 error case 7~8 转写。
class GraphMatrixErrorTest < Minitest::Test
  # case 7：重复顶点 insert → RuntimeError（dslib.KEY_EXISTS）。
  def test_case_7_error_duplicate_insert
    g = Ds::Graph.new
    g.insert(5)
    err = assert_raises RuntimeError do
      g.insert(5)
    end
    assert_match(/dslib\.KEY_EXISTS/, err.message)
  end

  # case 8：多顶点后重复 insert → RuntimeError（dslib.KEY_EXISTS）。
  def test_case_8_error_duplicate_after_others
    g = Ds::Graph.new
    g.insert(5)
    g.insert(3)
    err = assert_raises RuntimeError do
      g.insert(5)
    end
    assert_match(/dslib\.KEY_EXISTS/, err.message)
  end
end

# SPEC_ID 对账（契约 §6）。
class GraphSpecIdTest < Minitest::Test
  def test_spec_id
    assert_equal "dslib.graph@1", Ds::Graph::SPEC_ID
  end
end

# 契约附加用例：fail-before-mutate / 引用语义 / Enumerable 派生。
class GraphAdditionalTest < Minitest::Test
  # fail-before-mutate：重复 insert 路径下 size 与顶点集不变（契约 §2 不变量 5）。
  def test_fail_before_mutate
    g = Ds::Graph.new
    g.insert(5)
    g.insert(3)
    assert_raises RuntimeError do
      g.insert(5)
    end
    assert_equal 2, g.size
    assert_equal [3, 5], g.to_a
  end

  # 引用语义：b = a 为别名；Marshal 深拷贝独立。
  def test_reference_semantics
    a = Ds::Graph.new
    b = a
    b.insert(1)
    assert_equal 1, a.size
    assert_same a, b

    c = Marshal.load(Marshal.dump(a))
    c.insert(2)
    assert_equal 1, a.size
    assert_equal 2, c.size
  end

  # Enumerable 派生：规范顺序 = 顶点编号升序（契约 §5）。
  def test_each_ascending_order
    g = Ds::Graph.new
    [7, 2, 9, 4].each { |e| g.insert(e) }
    assert_equal [2, 4, 7, 9], g.to_a
    assert_equal [4, 8, 14, 18], g.map { |e| e * 2 }
    assert g.include?(9)
    refute g.include?(99)
  end

  # 顶点编号非负不变量（契约 §2 不变量 2）：顶点编号 >= 0。
  def test_non_negative_vertices
    g = Ds::Graph.new
    [0, 1, 2, 3].each { |e| g.insert(e) }
    g.to_a.each { |v| assert v >= 0 }
  end
end
