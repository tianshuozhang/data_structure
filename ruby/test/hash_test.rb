# frozen_string_literal: true

# hash 测试：spec/tests/hash.json 矩阵逐 case 转写 + 契约附加用例。
#
# 覆盖（契约 §7）：
#   - 矩阵 case 1~7：空哈希表构造、乱序插入插入序快照、erase 后插入序保持、
#     find 返回值、contains 真假、clear 后可继续 insert；
#   - 矩阵 error case 8~13：KEY_EXISTS×2 + NOT_FOUND×4（FORMAT.md §4 门禁）；
#   - SPEC_ID 对账（开发文档 §3.4）；
#   - 引用语义（Marshal 深拷贝）；
#   - fail-before-mutate（契约 §2 不变量 6）；
#   - Enumerable 派生（include Enumerable + each：规范顺序 = 插入序）。
#
# 矩阵文件头对账（spec/tests/hash.json：{"adt":"hash","spec_version":1}）。

require "minitest/autorun"
require_relative "../lib/ds"

# 矩阵 case 1~7 转写。
class HashMatrixTest < Minitest::Test
  # case 1：空哈希表构造。
  def test_case_1_empty
    h = Ds::Hash.new
    assert_equal 0, h.size
    assert_empty h.to_a
    assert h.empty
  end

  # case 2：单元素 insert。
  def test_case_2_single_insert
    h = Ds::Hash.new
    h.insert(5)
    assert_equal 1, h.size
    assert_equal [5], h.to_a
    assert_equal 5, h.find(5)
    assert h.contains(5)
    refute h.contains(3)
    refute h.empty
  end

  # case 3：乱序插入插入序快照（5,3,8,1 → 插入序 [5,3,8,1]，非升序）。
  def test_case_3_insertion_order
    h = Ds::Hash.new
    [5, 3, 8, 1].each { |e| h.insert(e) }
    assert_equal 4, h.size
    assert_equal [5, 3, 8, 1], h.to_a
    assert_equal 3, h.find(3)
    assert_equal 1, h.find(1)
    assert_equal 8, h.find(8)
    assert h.contains(8)
    refute h.contains(9)
  end

  # case 4：erase 后插入序保持（不变量 5）。
  def test_case_4_erase_preserves_insertion_order
    h = Ds::Hash.new
    [5, 3, 8, 1].each { |e| h.insert(e) }
    h.erase(3)
    assert_equal 3, h.size
    assert_equal [5, 8, 1], h.to_a
    h.erase(8)
    assert_equal 2, h.size
    assert_equal [5, 1], h.to_a
    refute h.contains(3)
    assert h.contains(5)
    assert h.contains(1)
  end

  # case 5：find 返回值 + contains 真假。
  def test_case_5_find_and_contains
    h = Ds::Hash.new
    [10, 20, 30].each { |e| h.insert(e) }
    assert_equal 10, h.find(10)
    assert_equal 20, h.find(20)
    assert_equal 30, h.find(30)
    assert h.contains(10)
    refute h.contains(40)
  end

  # case 6：空哈希表 contains 恒假。
  def test_case_6_contains_on_empty
    h = Ds::Hash.new
    refute h.contains(7)
    assert h.empty
  end

  # case 7：clear 后可继续 insert。
  def test_case_7_clear_then_insert
    h = Ds::Hash.new
    h.insert(5)
    h.insert(3)
    h.clear
    assert_equal 0, h.size
    assert_empty h.to_a
    assert h.empty
    h.insert(7)
    assert_equal 1, h.size
    assert_equal [7], h.to_a
    assert_equal 7, h.find(7)
  end
end

# 矩阵 error case 8~13 转写。
class HashMatrixErrorTest < Minitest::Test
  # case 8：重复键 insert → RuntimeError（dslib.KEY_EXISTS）。
  def test_case_8_error_duplicate_insert
    h = Ds::Hash.new
    h.insert(5)
    err = assert_raises RuntimeError do
      h.insert(5)
    end
    assert_match(/dslib\.KEY_EXISTS/, err.message)
  end

  # case 9：多键后重复 insert → RuntimeError（dslib.KEY_EXISTS）。
  def test_case_9_error_duplicate_after_others
    h = Ds::Hash.new
    h.insert(5)
    h.insert(3)
    err = assert_raises RuntimeError do
      h.insert(5)
    end
    assert_match(/dslib\.KEY_EXISTS/, err.message)
  end

  # case 10：空哈希表 erase → KeyError（dslib.NOT_FOUND）。
  def test_case_10_error_erase_from_empty
    h = Ds::Hash.new
    err = assert_raises KeyError do
      h.erase(1)
    end
    assert_match(/dslib\.NOT_FOUND/, err.message)
  end

  # case 11：非空哈希表 erase 不存在键 → KeyError（dslib.NOT_FOUND）。
  def test_case_11_error_erase_missing
    h = Ds::Hash.new
    h.insert(5)
    err = assert_raises KeyError do
      h.erase(9)
    end
    assert_match(/dslib\.NOT_FOUND/, err.message)
  end

  # case 12：非空哈希表 find 不存在键 → KeyError（dslib.NOT_FOUND）。
  def test_case_12_error_find_missing
    h = Ds::Hash.new
    h.insert(5)
    h.insert(3)
    err = assert_raises KeyError do
      h.find(9)
    end
    assert_match(/dslib\.NOT_FOUND/, err.message)
  end

  # case 13：erase 后 find 已删键 → KeyError（dslib.NOT_FOUND）。
  def test_case_13_error_find_after_erase
    h = Ds::Hash.new
    h.insert(5)
    h.insert(3)
    h.erase(3)
    err = assert_raises KeyError do
      h.find(3)
    end
    assert_match(/dslib\.NOT_FOUND/, err.message)
  end
end

# SPEC_ID 对账（契约 §6）。
class HashSpecIdTest < Minitest::Test
  def test_spec_id
    assert_equal "dslib.hash@1", Ds::Hash::SPEC_ID
  end
end

# 契约附加用例：fail-before-mutate / 引用语义 / Enumerable 派生。
class HashAdditionalTest < Minitest::Test
  # fail-before-mutate：重复 insert 路径下 size 与插入序不变（契约 §2 不变量 6）。
  def test_fail_before_mutate_insert
    h = Ds::Hash.new
    h.insert(5)
    h.insert(3)
    assert_raises RuntimeError do
      h.insert(5)
    end
    assert_equal 2, h.size
    assert_equal [5, 3], h.to_a
  end

  # fail-before-mutate：erase 未命中路径下 size 与插入序不变。
  def test_fail_before_mutate_erase
    h = Ds::Hash.new
    h.insert(5)
    h.insert(3)
    assert_raises KeyError do
      h.erase(9)
    end
    assert_equal 2, h.size
    assert_equal [5, 3], h.to_a
  end

  # 引用语义：b = a 为别名；Marshal 深拷贝独立。
  def test_reference_semantics
    a = Ds::Hash.new
    b = a
    b.insert(1)
    assert_equal 1, a.size
    assert_same a, b

    c = Marshal.load(Marshal.dump(a))
    c.insert(2)
    assert_equal 1, a.size
    assert_equal 2, c.size
  end

  # Enumerable 派生：规范顺序 = 插入序（契约 §5）。
  def test_each_insertion_order
    h = Ds::Hash.new
    [5, 3, 8, 1].each { |e| h.insert(e) }
    assert_equal [5, 3, 8, 1], h.to_a
    assert_equal [10, 6, 16, 2], h.map { |e| e * 2 }
    assert h.include?(8)
    refute h.include?(99)
  end
end
