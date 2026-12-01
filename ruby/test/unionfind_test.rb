# frozen_string_literal: true

# unionfind 测试：spec/tests/unionfind.json 矩阵逐 case 转写 + 契约附加用例。
#
# 覆盖（契约 §7）：
#   - 矩阵 case 1~6：空并查集构造、单元素 insert、成体系多元素 insert（升序
#     assert_items + find 返回自身）、contains 真假、clear 后可继续 insert；
#   - 矩阵 error case 7~10：KEY_EXISTS×2 + NOT_FOUND×2（FORMAT.md §4 门禁）；
#   - SPEC_ID 对账（开发文档 §3.4）；
#   - 引用语义（Marshal 深拷贝）；
#   - fail-before-mutate（契约 §2 不变量 6）；
#   - Enumerable 派生（include Enumerable + each：规范顺序 = 元素值升序）。
#
# 矩阵文件头对账（spec/tests/unionfind.json：{"adt":"unionfind","spec_version":1}）。

require "minitest/autorun"
require_relative "../lib/ds"

# 矩阵 case 1~6 转写。
class UnionFindMatrixTest < Minitest::Test
  # case 1：空并查集构造。
  def test_case_1_empty
    uf = Ds::UnionFind.new
    assert_equal 0, uf.size
    assert_empty uf.to_a
    assert uf.empty
  end

  # case 2：单元素 insert。
  def test_case_2_single_insert
    uf = Ds::UnionFind.new
    uf.insert(5)
    assert_equal 1, uf.size
    assert_equal [5], uf.to_a
    assert_equal 5, uf.find(5)
    assert uf.contains(5)
    refute uf.contains(3)
    refute uf.empty
  end

  # case 3：成体系多元素 insert（乱序 3,1,2 → assert_items 升序 [1,2,3]）。
  def test_case_3_multiple_inserts_sorted
    uf = Ds::UnionFind.new
    [3, 1, 2].each { |e| uf.insert(e) }
    assert_equal 3, uf.size
    assert_equal [1, 2, 3], uf.to_a
    assert_equal 1, uf.find(1)
    assert_equal 2, uf.find(2)
    assert_equal 3, uf.find(3)
    assert uf.contains(1)
    refute uf.contains(9)
  end

  # case 4：成体系多元素 insert（乱序 7,2,9,4 → assert_items 升序 [2,4,7,9]）。
  def test_case_4_multiple_inserts_sorted_2
    uf = Ds::UnionFind.new
    [7, 2, 9, 4].each { |e| uf.insert(e) }
    assert_equal 4, uf.size
    assert_equal [2, 4, 7, 9], uf.to_a
    assert_equal 9, uf.find(9)
    assert_equal 2, uf.find(2)
    assert_equal 4, uf.find(4)
    assert_equal 7, uf.find(7)
  end

  # case 5：空并查集 contains 恒假。
  def test_case_5_contains_on_empty
    uf = Ds::UnionFind.new
    refute uf.contains(7)
    assert uf.empty
  end

  # case 6：clear 后可继续 insert。
  def test_case_6_clear_then_insert
    uf = Ds::UnionFind.new
    uf.insert(5)
    uf.insert(3)
    uf.clear
    assert_equal 0, uf.size
    assert_empty uf.to_a
    assert uf.empty
    uf.insert(7)
    assert_equal 1, uf.size
    assert_equal [7], uf.to_a
    assert_equal 7, uf.find(7)
  end
end

# 矩阵 error case 7~10 转写。
class UnionFindMatrixErrorTest < Minitest::Test
  # case 7：重复元素 insert → RuntimeError（dslib.KEY_EXISTS）。
  def test_case_7_error_duplicate_insert
    uf = Ds::UnionFind.new
    uf.insert(5)
    err = assert_raises RuntimeError do
      uf.insert(5)
    end
    assert_match(/dslib\.KEY_EXISTS/, err.message)
  end

  # case 8：多元素后重复 insert → RuntimeError（dslib.KEY_EXISTS）。
  def test_case_8_error_duplicate_insert_after_others
    uf = Ds::UnionFind.new
    uf.insert(5)
    uf.insert(3)
    err = assert_raises RuntimeError do
      uf.insert(5)
    end
    assert_match(/dslib\.KEY_EXISTS/, err.message)
  end

  # case 9：空并查集 find → KeyError（dslib.NOT_FOUND）。
  def test_case_9_error_find_on_empty
    uf = Ds::UnionFind.new
    err = assert_raises KeyError do
      uf.find(1)
    end
    assert_match(/dslib\.NOT_FOUND/, err.message)
  end

  # case 10：非空并查集 find 不存在元素 → KeyError（dslib.NOT_FOUND）。
  def test_case_10_error_find_missing
    uf = Ds::UnionFind.new
    uf.insert(5)
    uf.insert(3)
    err = assert_raises KeyError do
      uf.find(9)
    end
    assert_match(/dslib\.NOT_FOUND/, err.message)
  end
end

# SPEC_ID 对账（契约 §6）。
class UnionFindSpecIdTest < Minitest::Test
  def test_spec_id
    assert_equal "dslib.unionfind@1", Ds::UnionFind::SPEC_ID
  end
end

# 契约附加用例：fail-before-mutate / 引用语义 / Enumerable 派生。
class UnionFindAdditionalTest < Minitest::Test
  # fail-before-mutate：重复 insert 路径下 size 与映射不变（契约 §2 不变量 6）。
  def test_fail_before_mutate
    uf = Ds::UnionFind.new
    uf.insert(5)
    uf.insert(3)
    assert_raises RuntimeError do
      uf.insert(5)
    end
    assert_equal 2, uf.size
    assert_equal [3, 5], uf.to_a
  end

  # 引用语义：b = a 为别名；Marshal 深拷贝独立。
  def test_reference_semantics
    a = Ds::UnionFind.new
    b = a
    b.insert(1)
    assert_equal 1, a.size
    assert_same a, b

    c = Marshal.load(Marshal.dump(a))
    c.insert(2)
    assert_equal 1, a.size
    assert_equal 2, c.size
  end

  # Enumerable 派生：规范顺序 = 元素值升序（契约 §5）。
  def test_each_ascending_order
    uf = Ds::UnionFind.new
    [7, 2, 9, 4].each { |e| uf.insert(e) }
    assert_equal [2, 4, 7, 9], uf.to_a
    assert_equal [4, 8, 18, 14], uf.map { |e| e * 2 }
    assert uf.include?(9)
    refute uf.include?(99)
  end

  # find 恒返回元素自身（本版无 union，根即自身，契约 §4 方法 2）。
  def test_find_returns_self
    uf = Ds::UnionFind.new
    [3, 1, 2].each { |e| uf.insert(e) }
    [3, 1, 2].each { |e| assert_equal e, uf.find(e) }
  end
end
