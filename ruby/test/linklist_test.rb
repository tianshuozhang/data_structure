# frozen_string_literal: true

# linklist 测试：spec/tests/linklist.json 矩阵逐 case 转写 + 契约附加用例。
#
# 覆盖（契约 §7）：
#   - 矩阵 case 1~7：append/get_at/set_at/insert_at/remove_at/contains 逐步教学；
#   - 矩阵 error case 8~14：读/写/插/删越界与空表删（BOUNDS）+ 负下标×2（INVALID）；
#   - SPEC_ID 对账（开发文档 §3.4）；
#   - 引用语义（契约 §3 Ruby 条目：别名；深拷贝由使用方 Marshal/dup 自行处理）；
#   - fail-before-mutate（契约 §2 不变量 4）；
#   - Enumerable 派生（include Enumerable + each：规范顺序 = 下标正序）。
#
# 矩阵文件头对账（spec/tests/linklist.json：{"adt":"linklist","spec_version":1}）。

require "minitest/autorun"
require_relative "../lib/ds"

# 矩阵 case 1~7 转写（ops/out 逐 op 对账）。
class LinkListMatrixTest < Minitest::Test
  # case 1：empty→append×2→size→items→get_at×2→empty。
  def test_case_1_basic_lifecycle
    l = Ds::LinkList.new
    assert l.empty
    l.append(1)
    assert_equal 1, l.size
    l.append(2)
    assert_equal 2, l.size
    assert_equal [1, 2], l.to_a
    assert_equal 1, l.get_at(0)
    assert_equal 2, l.get_at(1)
    refute l.empty
  end

  # case 2：头插/中插/尾插的改链对账。
  def test_case_2_insert_positions
    l = Ds::LinkList.new
    l.append(10)
    l.append(20)
    l.append(30)
    assert_equal [10, 20, 30], l.to_a
    l.insert_at(0, 5)
    assert_equal [5, 10, 20, 30], l.to_a
    l.insert_at(2, 15)
    assert_equal [5, 10, 15, 20, 30], l.to_a
    l.insert_at(5, 40)
    assert_equal 6, l.size
    assert_equal [5, 10, 15, 20, 30, 40], l.to_a
  end

  # case 3：remove_at 中删/头删至空表。
  def test_case_3_remove_positions
    l = Ds::LinkList.new
    l.append(1)
    l.append(2)
    l.append(3)
    assert_equal 2, l.remove_at(1)
    assert_equal [1, 3], l.to_a
    assert_equal 2, l.size
    assert_equal 1, l.remove_at(0)
    assert_equal [3], l.to_a
    assert_equal 3, l.remove_at(0)
    assert l.empty
    assert_equal 0, l.size
  end

  # case 4：set_at 改写 + get_at 对账。
  def test_case_4_set_at
    l = Ds::LinkList.new
    l.append("a")
    l.append("b")
    l.set_at(1, "c")
    assert_equal ["a", "c"], l.to_a
    assert_equal "c", l.get_at(1)
    assert_equal 2, l.size
  end

  # case 5：clear 后可复用（append 仍正常）。
  def test_case_5_clear_reusable
    l = Ds::LinkList.new
    l.append(3)
    l.append(4)
    l.clear
    assert_equal 0, l.size
    assert l.empty
    l.append(7)
    assert_equal [7], l.to_a
  end

  # case 6：contains 真假分支。
  def test_case_6_contains_both_branches
    l = Ds::LinkList.new
    l.append(1)
    l.append(2)
    l.append(3)
    assert l.contains(2)
    refute l.contains(9)
    assert l.contains(1)
    assert l.contains(3)
  end

  # case 7：空表 contains 恒假，不抛错。
  def test_case_7_contains_on_empty
    l = Ds::LinkList.new
    refute l.contains(1)
  end
end

# 矩阵 error case 8~16 转写（断言异常类型 + 消息含 "dslib.<CODE>"）。
class LinkListMatrixErrorTest < Minitest::Test
  # case 8：空表 get_at(0) → RuntimeError，消息含 "dslib.BOUNDS"。
  def test_case_8_error_get_at_on_empty
    l = Ds::LinkList.new
    err = assert_raises RuntimeError do
      l.get_at(0)
    end
    assert_match(%r{dslib.BOUNDS}, err.message)
  end

  # case 9：get_at(1) 越界（size==1）→ RuntimeError（dslib.BOUNDS）。
  def test_case_9_error_get_at_out_of_range
    l = Ds::LinkList.new
    l.append(1)
    err = assert_raises RuntimeError do
      l.get_at(1)
    end
    assert_match(%r{dslib.BOUNDS}, err.message)
  end

  # case 10：set_at(5, 2) 写越界 → RuntimeError（dslib.BOUNDS）。
  def test_case_10_error_set_at_out_of_range
    l = Ds::LinkList.new
    l.append(1)
    err = assert_raises RuntimeError do
      l.set_at(5, 2)
    end
    assert_match(%r{dslib.BOUNDS}, err.message)
  end

  # case 11：insert_at(2, 1) 插越界（空表）→ RuntimeError（dslib.BOUNDS）。
  def test_case_11_error_insert_at_out_of_range_empty
    l = Ds::LinkList.new
    err = assert_raises RuntimeError do
      l.insert_at(2, 1)
    end
    assert_match(%r{dslib.BOUNDS}, err.message)
  end

  # case 12：insert_at(2, 2) 插越界（i > size）→ RuntimeError（dslib.BOUNDS）。
  def test_case_12_error_insert_at_out_of_range
    l = Ds::LinkList.new
    l.append(1)
    err = assert_raises RuntimeError do
      l.insert_at(2, 2)
    end
    assert_match(%r{dslib.BOUNDS}, err.message)
  end

  # case 13：空表 remove_at(0) → RuntimeError（dslib.BOUNDS，空表删同码）。
  def test_case_13_error_remove_at_on_empty
    l = Ds::LinkList.new
    err = assert_raises RuntimeError do
      l.remove_at(0)
    end
    assert_match(%r{dslib.BOUNDS}, err.message)
  end

  # case 14：remove_at(1) 删越界（size==1）→ RuntimeError（dslib.BOUNDS）。
  def test_case_14_error_remove_at_out_of_range
    l = Ds::LinkList.new
    l.append(1)
    err = assert_raises RuntimeError do
      l.remove_at(1)
    end
    assert_match(%r{dslib.BOUNDS}, err.message)
  end

  # case 15：get_at(-1) → ArgumentError，消息含 "dslib.INVALID"。
  def test_case_15_error_get_at_negative
    l = Ds::LinkList.new
    l.append(1)
    l.append(2)
    err = assert_raises ArgumentError do
      l.get_at(-1)
    end
    assert_match(%r{dslib.INVALID}, err.message)
  end

  # case 16：insert_at(-1, 9) → ArgumentError，消息含 "dslib.INVALID"。
  def test_case_16_error_insert_at_negative
    l = Ds::LinkList.new
    l.append(1)
    err = assert_raises ArgumentError do
      l.insert_at(-1, 9)
    end
    assert_match(%r{dslib.INVALID}, err.message)
  end
end

# SPEC_ID 对账（契约 §6：与矩阵 spec_version 一致，不一致即 CI 失败）。
class LinkListSpecIdTest < Minitest::Test
  def test_spec_id
    assert_equal "dslib.linklist@1", Ds::LinkList::SPEC_ID
  end
end

# 引用语义（契约 §3 Ruby 条目：赋值为别名；深拷贝由使用方自行 Marshal/dup，
# 本版不提供专用 clone 方法——测试同时演示 Marshal 深拷贝的独立性）。
class LinkListReferenceSemanticsTest < Minitest::Test
  # b = a 为别名：对 b 的操作对 a 可见（非拷贝）。
  def test_alias_is_reference
    a = Ds::LinkList.new
    b = a
    b.append(1)
    assert_equal 1, a.size
    assert_equal 1, a.get_at(0)
    assert_same a, b
  end

  # Marshal 深拷贝得独立副本：互不影响（契约说明的使用方深拷贝途径）。
  # Marshal 逐结点复制（data 与 succ 均递归拷贝），副本与原链互不影响。
  def test_marshal_deep_copy_is_independent
    a = Ds::LinkList.new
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
class LinkListFailBeforeMutateTest < Minitest::Test
  def test_set_at_out_of_range_keeps_state
    l = Ds::LinkList.new
    l.append(1)
    assert_raises RuntimeError do
      l.set_at(5, 2)
    end
    assert_equal 1, l.size
    assert_equal [1], l.to_a
  end

  def test_insert_at_out_of_range_keeps_state
    l = Ds::LinkList.new
    l.append(1)
    assert_raises RuntimeError do
      l.insert_at(2, 2)
    end
    assert_equal 1, l.size
    assert_equal [1], l.to_a
  end

  def test_insert_at_negative_keeps_state
    l = Ds::LinkList.new
    l.append(1)
    assert_raises ArgumentError do
      l.insert_at(-1, 9)
    end
    assert_equal 1, l.size
    assert_equal [1], l.to_a
  end

  def test_remove_at_out_of_range_keeps_state
    l = Ds::LinkList.new
    l.append(1)
    l.append(2)
    assert_raises RuntimeError do
      l.remove_at(2)
    end
    assert_equal 2, l.size
    assert_equal [1, 2], l.to_a
  end
end

# Enumerable 派生（include Enumerable + each：规范顺序 = 下标正序，契约 §5）。
class LinkListEnumerableTest < Minitest::Test
  def test_each_succ_chain_order
    l = Ds::LinkList.new
    l.append(1)
    l.append(2)
    l.append(3)
    assert_equal [1, 2, 3], l.to_a
    assert_equal [2, 4, 6], l.map { |e| e * 2 }
    assert l.include?(2)
    refute l.include?(99)
  end
end
