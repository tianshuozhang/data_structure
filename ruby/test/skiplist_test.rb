# frozen_string_literal: true

# skiplist 测试：spec/tests/skiplist.json 矩阵逐 case 转写 + 契约附加用例。
#
# 覆盖（契约 §7）：
#   - 矩阵 case 1~9：空跳表构造、乱序插入升序有序性、erase 后有序性保持、
#     find 返回值、contains 真假、min/max 返回值、clear 后可继续 insert；
#   - 矩阵 error case 10~15：KEY_EXISTS×2 + NOT_FOUND×3 + EMPTY×2
#     （FORMAT.md §4 门禁）；
#   - SPEC_ID 对账（开发文档 §3.4）；
#   - 引用语义（Marshal 深拷贝）；
#   - fail-before-mutate（契约 §2 不变量 6）；
#   - Enumerable 派生（include Enumerable + each：规范顺序 = 升序）。
#
# 矩阵文件头对账（spec/tests/skiplist.json：{"adt":"skiplist","spec_version":1}）。

require "minitest/autorun"
require_relative "../lib/ds"

# 矩阵 case 1~9 转写。
class SkipListMatrixTest < Minitest::Test
  # case 1：空跳表构造。
  def test_case_1_empty
    sl = Ds::SkipList.new
    assert_equal 0, sl.size
    assert_empty sl.to_a
    assert sl.empty
  end

  # case 2：单元素 insert。
  def test_case_2_single_insert
    sl = Ds::SkipList.new
    sl.insert(5)
    assert_equal 1, sl.size
    assert_equal [5], sl.to_a
    assert_equal 5, sl.find(5)
    assert sl.contains(5)
    refute sl.contains(3)
    refute sl.empty
  end

  # case 3：乱序插入升序有序性（7 个乱序键 → assert_items 升序）。
  def test_case_3_insert_ascending_order
    sl = Ds::SkipList.new
    [5, 3, 8, 1, 4, 7, 9].each { |e| sl.insert(e) }
    assert_equal 7, sl.size
    assert_equal [1, 3, 4, 5, 7, 8, 9], sl.to_a
    assert_equal 3, sl.find(3)
    assert_equal 4, sl.find(4)
    assert_equal 8, sl.find(8)
    assert sl.contains(9)
    refute sl.contains(6)
  end

  # case 4：erase 后有序性保持。
  def test_case_4_erase_preserves_order
    sl = Ds::SkipList.new
    [5, 3, 8, 1, 4].each { |e| sl.insert(e) }
    sl.erase(3)
    assert_equal 4, sl.size
    assert_equal [1, 4, 5, 8], sl.to_a
    sl.erase(1)
    assert_equal 3, sl.size
    assert_equal [4, 5, 8], sl.to_a
    refute sl.contains(3)
    assert sl.contains(4)
  end

  # case 5：find 返回值 + contains 真假。
  def test_case_5_find_and_contains
    sl = Ds::SkipList.new
    [5, 3, 8].each { |e| sl.insert(e) }
    assert_equal 3, sl.find(3)
    assert_equal 8, sl.find(8)
    assert_equal 5, sl.find(5)
    assert sl.contains(8)
    refute sl.contains(6)
  end

  # case 6：空跳表 contains 恒假。
  def test_case_6_contains_on_empty
    sl = Ds::SkipList.new
    refute sl.contains(7)
    assert sl.empty
  end

  # case 7：min/max 返回值。
  def test_case_7_min_max
    sl = Ds::SkipList.new
    [5, 3, 8, 1].each { |e| sl.insert(e) }
    assert_equal 1, sl.min
    assert_equal 8, sl.max
  end

  # case 8：单元素 min/max。
  def test_case_8_single_min_max
    sl = Ds::SkipList.new
    sl.insert(4)
    assert_equal 4, sl.min
    assert_equal 4, sl.max
  end

  # case 9：clear 后可继续 insert。
  def test_case_9_clear_then_insert
    sl = Ds::SkipList.new
    sl.insert(5)
    sl.insert(3)
    sl.clear
    assert_equal 0, sl.size
    assert_empty sl.to_a
    assert sl.empty
    sl.insert(7)
    assert_equal 1, sl.size
    assert_equal [7], sl.to_a
    assert_equal 7, sl.find(7)
  end
end

# 矩阵 error case 10~15 转写。
class SkipListMatrixErrorTest < Minitest::Test
  # case 10：重复键 insert → RuntimeError（dslib.KEY_EXISTS）。
  def test_case_10_error_duplicate_insert
    sl = Ds::SkipList.new
    sl.insert(5)
    err = assert_raises RuntimeError do
      sl.insert(5)
    end
    assert_match(/dslib\.KEY_EXISTS/, err.message)
  end

  # case 11：多键后重复 insert → RuntimeError（dslib.KEY_EXISTS）。
  def test_case_11_error_duplicate_after_others
    sl = Ds::SkipList.new
    sl.insert(5)
    sl.insert(3)
    err = assert_raises RuntimeError do
      sl.insert(5)
    end
    assert_match(/dslib\.KEY_EXISTS/, err.message)
  end

  # case 12：空跳表 erase → KeyError（dslib.NOT_FOUND）。
  def test_case_12_error_erase_from_empty
    sl = Ds::SkipList.new
    err = assert_raises KeyError do
      sl.erase(1)
    end
    assert_match(/dslib\.NOT_FOUND/, err.message)
  end

  # case 13：非空跳表 erase 不存在键 → KeyError（dslib.NOT_FOUND）。
  def test_case_13_error_erase_missing
    sl = Ds::SkipList.new
    sl.insert(5)
    err = assert_raises KeyError do
      sl.erase(9)
    end
    assert_match(/dslib\.NOT_FOUND/, err.message)
  end

  # case 14：非空跳表 find 不存在键 → KeyError（dslib.NOT_FOUND）。
  def test_case_14_error_find_missing
    sl = Ds::SkipList.new
    sl.insert(5)
    sl.insert(3)
    err = assert_raises KeyError do
      sl.find(9)
    end
    assert_match(/dslib\.NOT_FOUND/, err.message)
  end

  # case 15：空跳表 min → RuntimeError（dslib.EMPTY）。
  def test_case_15_error_min_empty
    sl = Ds::SkipList.new
    err = assert_raises RuntimeError do
      sl.min
    end
    assert_match(/dslib\.EMPTY/, err.message)
  end

  # case 16：clear 后 max → RuntimeError（dslib.EMPTY）。
  def test_case_16_error_max_after_clear
    sl = Ds::SkipList.new
    sl.insert(5)
    assert_equal 5, sl.max
    sl.clear
    err = assert_raises RuntimeError do
      sl.max
    end
    assert_match(/dslib\.EMPTY/, err.message)
  end
end

# SPEC_ID 对账（契约 §6）。
class SkipListSpecIdTest < Minitest::Test
  def test_spec_id
    assert_equal "dslib.skiplist@1", Ds::SkipList::SPEC_ID
  end
end

# 契约附加用例：fail-before-mutate / 引用语义 / Enumerable 派生。
class SkipListAdditionalTest < Minitest::Test
  # fail-before-mutate：重复 insert 路径下 size 与升序不变（契约 §2 不变量 6）。
  def test_fail_before_mutate_insert
    sl = Ds::SkipList.new
    sl.insert(5)
    sl.insert(3)
    assert_raises RuntimeError do
      sl.insert(5)
    end
    assert_equal 2, sl.size
    assert_equal [3, 5], sl.to_a
  end

  # fail-before-mutate：erase 未命中路径下 size 与升序不变。
  def test_fail_before_mutate_erase
    sl = Ds::SkipList.new
    sl.insert(5)
    sl.insert(3)
    assert_raises KeyError do
      sl.erase(9)
    end
    assert_equal 2, sl.size
    assert_equal [3, 5], sl.to_a
  end

  # 引用语义：Marshal 深拷贝独立。
  def test_reference_semantics
    a = Ds::SkipList.new
    [5, 3, 8].each { |e| a.insert(e) }
    b = a
    b.insert(1)
    assert_equal 4, a.size
    assert_same a, b

    c = Marshal.load(Marshal.dump(a))
    c.insert(2)
    assert_equal 4, a.size
    assert_equal 5, c.size
  end

  # Enumerable 派生：规范顺序 = 升序（契约 §5）。
  def test_each_ascending_order
    sl = Ds::SkipList.new
    [5, 3, 8, 1].each { |e| sl.insert(e) }
    assert_equal [1, 3, 5, 8], sl.to_a
    assert_equal [2, 6, 10, 16], sl.map { |e| e * 2 }
    assert sl.include?(8)
    refute sl.include?(99)
  end
end
