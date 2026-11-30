# frozen_string_literal: true

# seqlist 测试：spec/tests/seqlist.json 矩阵逐 case 转写 + 契约附加用例。
#
# 覆盖（契约 §7）：
#   - 矩阵 case 1~8：get_at/set_at/insert_at/remove_at/append/contains 逐步教学；
#   - 矩阵 error case 9~13：BOUNDS×3 + INVALID×2（errors.json 两码覆盖）；
#   - 尾插等价性（insert_at(size, e) ≡ append(e)，case 3 专测）；
#   - SPEC_ID 对账（开发文档 §3.4）；
#   - 引用语义（契约 §3 Ruby 条目：别名；深拷贝由使用方 Marshal/dup 自行处理）；
#   - fail-before-mutate（契约 §2 不变量 4）；
#   - Enumerable 派生（include Enumerable + each：规范顺序 = 下标正序）。
#
# 矩阵文件头对账（spec/tests/seqlist.json：{"adt":"seqlist","spec_version":1}）。

require "minitest/autorun"
require_relative "../lib/ds"

# 矩阵 case 1~8 转写（ops/out 逐 op 对账）。
class SeqListMatrixTest < Minitest::Test
  # case 1：append×2 → get_at×2 → set_at → items。
  def test_case_1_get_set
    s = Ds::SeqList.new
    s.append(1)
    s.append(2)
    assert_equal 2, s.size
    assert_equal [1, 2], s.to_a
    assert_equal 1, s.get_at(0)
    assert_equal 2, s.get_at(1)
    s.set_at(1, 9)
    assert_equal [1, 9], s.to_a
  end

  # case 2：头插/中插的右移对账。
  def test_case_2_head_and_middle_insert
    s = Ds::SeqList.new
    s.insert_at(0, 1)
    assert_equal [1], s.to_a
    s.insert_at(0, 2)
    assert_equal [2, 1], s.to_a
    s.insert_at(1, 3)
    assert_equal [2, 3, 1], s.to_a
    assert_equal 3, s.size
  end

  # case 3：insert_at(3, 4) 尾插（i == size 合法，与 append 等价）。
  def test_case_3_tail_insert_equivalence
    s = Ds::SeqList.new
    s.append(1)
    s.append(2)
    s.append(3)
    s.insert_at(3, 4)
    assert_equal [1, 2, 3, 4], s.to_a
    assert_equal 4, s.size
  end

  # case 4：插入/移除交替直至空表。
  def test_case_4_remove_to_empty
    s = Ds::SeqList.new
    s.append(10)
    s.insert_at(1, 10)
    assert_equal 2, s.size
    assert_equal [10, 10], s.to_a
    assert_equal 10, s.remove_at(0)
    assert_equal 1, s.size
    assert_equal 10, s.remove_at(0)
    assert_equal 0, s.size
    assert_empty s.to_a
    assert s.empty
  end

  # case 5：单元素表 remove_at(0)。
  def test_case_5_remove_last_of_two
    s = Ds::SeqList.new
    s.append(5)
    assert_equal 5, s.remove_at(0)
    assert_equal 0, s.size
    assert s.empty
  end

  # case 6：contains 真假两分支。
  def test_case_6_contains_both_branches
    s = Ds::SeqList.new
    s.append(1)
    s.append(2)
    assert s.contains(2)
    refute s.contains(9)
    refute s.empty
  end

  # case 7：空表 contains 恒假，不抛错（契约 §2 不变量 3）。
  def test_case_7_contains_on_empty
    s = Ds::SeqList.new
    refute s.contains(7)
  end

  # case 8：clear 后 size==0、items==[]、empty 为真。
  def test_case_8_clear
    s = Ds::SeqList.new
    s.append(1)
    s.append(2)
    s.clear
    assert_equal 0, s.size
    assert_empty s.to_a
    assert s.empty
  end
end

# 矩阵 error case 9~13 转写（断言异常类型 + 消息含 "dslib.<CODE>"）。
class SeqListMatrixErrorTest < Minitest::Test
  # case 9：空表 get_at(0) → RuntimeError，消息含 "dslib.BOUNDS"。
  def test_case_9_error_get_at_out_of_range
    s = Ds::SeqList.new
    err = assert_raises RuntimeError do
      s.get_at(0)
    end
    assert_match(%r{dslib.BOUNDS}, err.message)
  end

  # case 10：remove_at(1) 越界（size==1）→ RuntimeError（dslib.BOUNDS）。
  def test_case_10_error_remove_at_out_of_range
    s = Ds::SeqList.new
    s.append(1)
    err = assert_raises RuntimeError do
      s.remove_at(1)
    end
    assert_match(%r{dslib.BOUNDS}, err.message)
  end

  # case 11：空表 insert_at(2, 1) 越界（i > size）→ RuntimeError（dslib.BOUNDS）。
  def test_case_11_error_insert_at_out_of_range
    s = Ds::SeqList.new
    err = assert_raises RuntimeError do
      s.insert_at(2, 1)
    end
    assert_match(%r{dslib.BOUNDS}, err.message)
  end

  # case 12：get_at(-1) → ArgumentError，消息含 "dslib.INVALID"。
  def test_case_12_error_get_at_negative
    s = Ds::SeqList.new
    err = assert_raises ArgumentError do
      s.get_at(-1)
    end
    assert_match(%r{dslib.INVALID}, err.message)
  end

  # case 13：insert_at(-1, 1) → ArgumentError，消息含 "dslib.INVALID"。
  def test_case_13_error_insert_at_negative
    s = Ds::SeqList.new
    err = assert_raises ArgumentError do
      s.insert_at(-1, 1)
    end
    assert_match(%r{dslib.INVALID}, err.message)
  end
end

# SPEC_ID 对账（契约 §6：与矩阵 spec_version 一致，不一致即 CI 失败）。
class SeqListSpecIdTest < Minitest::Test
  def test_spec_id
    assert_equal "dslib.seqlist@1", Ds::SeqList::SPEC_ID
  end
end

# 引用语义（契约 §3 Ruby 条目：赋值为别名；深拷贝由使用方自行 Marshal/dup，
# 本版不提供专用 clone 方法——测试同时演示 Marshal 深拷贝的独立性）。
class SeqListReferenceSemanticsTest < Minitest::Test
  # b = a 为别名：对 b 的操作对 a 可见（非拷贝）。
  def test_alias_is_reference
    a = Ds::SeqList.new
    b = a
    b.append(1)
    assert_equal 1, a.size
    assert_equal 1, a.get_at(0)
    assert_same a, b
  end

  # Marshal 深拷贝得独立副本：互不影响（契约说明的使用方深拷贝途径）。
  def test_marshal_deep_copy_is_independent
    a = Ds::SeqList.new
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
class SeqListFailBeforeMutateTest < Minitest::Test
  def test_set_at_out_of_range_keeps_state
    s = Ds::SeqList.new
    s.append(1)
    assert_raises RuntimeError do
      s.set_at(5, 2)
    end
    assert_equal 1, s.size
    assert_equal [1], s.to_a
  end

  def test_insert_at_out_of_range_keeps_state
    s = Ds::SeqList.new
    s.append(1)
    assert_raises RuntimeError do
      s.insert_at(2, 9)
    end
    assert_equal 1, s.size
    assert_equal [1], s.to_a
  end

  def test_insert_at_negative_keeps_state
    s = Ds::SeqList.new
    s.append(1)
    assert_raises ArgumentError do
      s.insert_at(-1, 9)
    end
    assert_equal 1, s.size
    assert_equal [1], s.to_a
  end

  def test_remove_at_out_of_range_keeps_state
    s = Ds::SeqList.new
    s.append(1)
    s.append(2)
    assert_raises RuntimeError do
      s.remove_at(2)
    end
    assert_equal 2, s.size
    assert_equal [1, 2], s.to_a
  end
end

# Enumerable 派生（include Enumerable + each：规范顺序 = 下标正序，契约 §5）。
class SeqListEnumerableTest < Minitest::Test
  def test_each_index_order
    s = Ds::SeqList.new
    s.append(1)
    s.append(2)
    s.append(3)
    assert_equal [1, 2, 3], s.to_a
    assert_equal [2, 4, 6], s.map { |e| e * 2 }
    assert s.include?(2)
    refute s.include?(99)
  end
end
