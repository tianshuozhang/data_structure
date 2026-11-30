# frozen_string_literal: true

# doublylinklist 测试：spec/tests/doublylinklist.json 矩阵逐 case 转写 + 契约附加用例。
#
# 覆盖（契约 §7）：
#   - 矩阵 case 1~6：append/insert_at/get_at/set_at/remove_at 逐步教学；
#   - 矩阵 error case 7~13：读/写/删越界与插负参（BOUNDS×5 + INVALID×1）；
#   - SPEC_ID 对账（开发文档 §3.4）；
#   - 引用语义（契约 §3 Ruby 条目：别名；深拷贝由使用方 Marshal/dup 自行处理）；
#   - fail-before-mutate（契约 §2 不变量 4）；
#   - Enumerable 派生（include Enumerable + each：规范顺序 = 头→尾）。
#
# 矩阵文件头对账（{"adt":"doublylinklist","spec_version":1}）。

require "minitest/autorun"
require_relative "../lib/ds"

# 矩阵 case 1~6 转写（ops/out 逐 op 对账）。
class DoublyLinkListMatrixTest < Minitest::Test
  # case 1：append×2 → 头插 → get_at×2 → 尾删。
  def test_case_1_basic_lifecycle
    l = Ds::DoublyLinkList.new
    assert l.empty
    l.append(1)
    l.append(2)
    l.insert_at(0, 0)
    assert_equal 3, l.size
    assert_equal [0, 1, 2], l.to_a
    assert_equal 0, l.get_at(0)
    assert_equal 2, l.get_at(2)
    assert_equal 2, l.remove_at(2)
    assert_equal 2, l.size
    assert_equal [0, 1], l.to_a
  end

  # case 2：中插/改写/中删/contains 对账。
  def test_case_2_middle_operations
    l = Ds::DoublyLinkList.new
    l.append(10)
    l.append(20)
    l.append(30)
    l.insert_at(1, 15)
    assert_equal [10, 15, 20, 30], l.to_a
    l.set_at(2, 25)
    assert_equal 25, l.get_at(2)
    assert_equal 15, l.remove_at(1)
    assert_equal [10, 25, 30], l.to_a
    assert_equal 3, l.size
    assert l.contains(25)
    refute l.contains(99)
  end

  # case 3：空表头插后头删（哨兵接线正确性）。
  def test_case_3_insert_remove_single
    l = Ds::DoublyLinkList.new
    l.insert_at(0, 5)
    assert_equal 1, l.size
    assert_equal 5, l.remove_at(0)
    assert l.empty
  end

  # case 4：字符串元素 + 尾端下标（两端就近行走路径）。
  def test_case_4_string_elements
    l = Ds::DoublyLinkList.new
    l.append("a")
    l.append("b")
    assert_equal ["a", "b"], l.to_a
    assert_equal "b", l.get_at(1)
    assert_equal "b", l.remove_at(1)
    assert_equal 1, l.size
  end

  # case 5：clear 后 size==0 且 empty 为真。
  def test_case_5_clear
    l = Ds::DoublyLinkList.new
    l.append(3)
    l.append(4)
    l.clear
    assert_equal 0, l.size
    assert l.empty
  end

  # case 6：删至空表后 contains 恒假。
  def test_case_6_contains_after_remove
    l = Ds::DoublyLinkList.new
    l.append(7)
    assert_equal 7, l.remove_at(0)
    assert_equal 0, l.size
    refute l.contains(7)
  end
end

# 矩阵 error case 7~13 转写（断言异常类型 + 消息含 "dslib.<CODE>"）。
class DoublyLinkListMatrixErrorTest < Minitest::Test
  # case 7：空表 get_at(0) → RuntimeError，消息含 "dslib.BOUNDS"。
  def test_case_7_error_get_at_on_empty
    l = Ds::DoublyLinkList.new
    err = assert_raises RuntimeError do
      l.get_at(0)
    end
    assert_match(%r{dslib.BOUNDS}, err.message)
  end

  # case 8：get_at(1) 读越界（size==1）→ RuntimeError（dslib.BOUNDS）。
  def test_case_8_error_get_at_out_of_range
    l = Ds::DoublyLinkList.new
    l.append(1)
    err = assert_raises RuntimeError do
      l.get_at(1)
    end
    assert_match(%r{dslib.BOUNDS}, err.message)
  end

  # case 9：set_at(1, 2) 写越界（size==1）→ RuntimeError（dslib.BOUNDS）。
  def test_case_9_error_set_at_out_of_range
    l = Ds::DoublyLinkList.new
    l.append(1)
    err = assert_raises RuntimeError do
      l.set_at(1, 2)
    end
    assert_match(%r{dslib.BOUNDS}, err.message)
  end

  # case 10：remove_at(1) 删越界（size==1）→ RuntimeError（dslib.BOUNDS）。
  def test_case_10_error_remove_at_out_of_range
    l = Ds::DoublyLinkList.new
    l.append(1)
    err = assert_raises RuntimeError do
      l.remove_at(1)
    end
    assert_match(%r{dslib.BOUNDS}, err.message)
  end

  # case 11：insert_at(-1, 5) → ArgumentError，消息含 "dslib.INVALID"。
  def test_case_11_error_insert_at_negative
    l = Ds::DoublyLinkList.new
    err = assert_raises ArgumentError do
      l.insert_at(-1, 5)
    end
    assert_match(%r{dslib.INVALID}, err.message)
  end

  # case 12：insert_at(3, 5) 插越界（i > size）→ RuntimeError（dslib.BOUNDS）。
  def test_case_12_error_insert_at_out_of_range
    l = Ds::DoublyLinkList.new
    l.append(1)
    err = assert_raises RuntimeError do
      l.insert_at(3, 5)
    end
    assert_match(%r{dslib.BOUNDS}, err.message)
  end

  # case 13：clear 后 get_at(0) → RuntimeError（dslib.BOUNDS）。
  def test_case_13_error_get_at_after_clear
    l = Ds::DoublyLinkList.new
    l.append(8)
    l.clear
    err = assert_raises RuntimeError do
      l.get_at(0)
    end
    assert_match(%r{dslib.BOUNDS}, err.message)
  end
end

# SPEC_ID 对账（契约 §6：与矩阵 spec_version 一致，不一致即 CI 失败）。
class DoublyLinkListSpecIdTest < Minitest::Test
  def test_spec_id
    assert_equal "dslib.doublylinklist@1", Ds::DoublyLinkList::SPEC_ID
  end
end

# 引用语义（契约 §3 Ruby 条目：赋值为别名；深拷贝由使用方自行 Marshal/dup，
# 本版不提供专用 clone 方法——测试同时演示 Marshal 深拷贝的独立性）。
class DoublyLinkListReferenceSemanticsTest < Minitest::Test
  # b = a 为别名：对 b 的操作对 a 可见（非拷贝）。
  def test_alias_is_reference
    a = Ds::DoublyLinkList.new
    b = a
    b.append(1)
    assert_equal 1, a.size
    assert_equal 1, a.get_at(0)
    assert_same a, b
  end

  # Marshal 深拷贝得独立副本：互不影响（契约说明的使用方深拷贝途径）。
  def test_marshal_deep_copy_is_independent
    a = Ds::DoublyLinkList.new
    a.append(1)
    a.append(2)
    b = Marshal.load(Marshal.dump(a))
    b.append(3)
    assert_equal 2, a.size
    a.remove_at(0)
    assert_equal 3, b.size
    assert_equal [1, 2, 3], b.to_a
  end
end

# fail-before-mutate（契约 §2 不变量 4：抛错路径下 size 与元素序列不变）。
class DoublyLinkListFailBeforeMutateTest < Minitest::Test
  def test_set_at_out_of_range_keeps_state
    l = Ds::DoublyLinkList.new
    l.append(1)
    assert_raises RuntimeError do
      l.set_at(1, 2)
    end
    assert_equal 1, l.size
    assert_equal [1], l.to_a
  end

  def test_insert_at_out_of_range_keeps_state
    l = Ds::DoublyLinkList.new
    l.append(1)
    assert_raises RuntimeError do
      l.insert_at(3, 5)
    end
    assert_equal 1, l.size
    assert_equal [1], l.to_a
  end

  def test_insert_at_negative_keeps_state
    l = Ds::DoublyLinkList.new
    l.append(1)
    assert_raises ArgumentError do
      l.insert_at(-1, 5)
    end
    assert_equal 1, l.size
    assert_equal [1], l.to_a
  end

  def test_remove_at_out_of_range_keeps_state
    l = Ds::DoublyLinkList.new
    l.append(1)
    assert_raises RuntimeError do
      l.remove_at(1)
    end
    assert_equal 1, l.size
    assert_equal [1], l.to_a
  end
end

# Enumerable 派生（include Enumerable + each：规范顺序 = 头→尾，契约 §5）。
class DoublyLinkListEnumerableTest < Minitest::Test
  def test_each_head_to_tail
    l = Ds::DoublyLinkList.new
    l.append(1)
    l.append(2)
    l.append(3)
    assert_equal [1, 2, 3], l.to_a
    assert_equal [2, 4, 6], l.map { |e| e * 2 }
    assert l.include?(2)
    refute l.include?(99)
  end
end
