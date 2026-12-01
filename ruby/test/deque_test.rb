# frozen_string_literal: true

# deque 测试：spec/tests/deque.json 矩阵逐 case 转写 + 契约附加用例。
#
# 覆盖（契约 §7）：
#   - 矩阵 case 1~4：双端交替操作（push_front/push_back 混合、pop_front/
#     pop_back 混合）的正序逐步教学；
#   - 矩阵 error case 5~7："error":"EMPTY" ≥2 条（front 端与 back 端各一）；
#   - SPEC_ID 对账（开发文档 §3.4）；
#   - 引用语义（契约 §3 Ruby 条目：别名；深拷贝由使用方 Marshal/dup 自行处理）；
#   - fail-before-mutate（契约 §2 不变量 4）；
#   - Enumerable 派生（include Enumerable + each：规范顺序 = 头→尾）；
#   - 两端观测用「push 后立即 pop」观测法（契约 §4：无 front/back 只读观测）。
#
# 矩阵文件头对账（spec/tests/deque.json：{"adt":"deque","spec_version":1}）。

require "minitest/autorun"
require_relative "../lib/ds"

# 矩阵 case 1~4 转写（ops/out 逐 op 对账）。
class DequeMatrixTest < Minitest::Test
  # case 1：push_back×2 → push_front → pop_front/pop_back（规范顺序头→尾）。
  def test_case_1_basic_both_ends
    d = Ds::Deque.new
    d.push_back(1)
    d.push_back(2)
    d.push_front(0)
    assert_equal 3, d.size
    assert_equal [0, 1, 2], d.to_a # assert_items：规范顺序 = 头→尾
    assert_equal 0, d.pop_front
    assert_equal 2, d.size
    assert_equal 2, d.pop_back
    assert_equal [1], d.to_a
  end

  # case 2：双端混合长序列（push/pop 交替、clear、empty、size 对账）。
  def test_case_2_mixed_operations
    d = Ds::Deque.new
    d.push_front(2)
    d.push_back(3)
    d.push_front(1)
    d.push_back(4)
    assert_equal [1, 2, 3, 4], d.to_a
    assert_equal 4, d.pop_back
    assert_equal 1, d.pop_front
    assert_equal [2, 3], d.to_a
    d.push_back(5)
    assert_equal 2, d.pop_front
    assert_equal 5, d.pop_back
    assert_equal [3], d.to_a
    d.clear
    assert d.empty
    assert_equal 0, d.size
  end

  # case 3：两端各一元素的进出（push 后立即 pop 观测法，契约 §4 裁定）。
  def test_case_3_push_then_pop_each_end
    d = Ds::Deque.new
    d.push_back(7)
    assert_equal 7, d.pop_back
    d.push_front(8)
    assert_equal 8, d.pop_front
    assert d.empty
    assert_equal 0, d.size
  end

  # case 4：双端消耗至空（pop 顺序 0→2→1，规范顺序两端正序弹出）。
  def test_case_4_drain_both_ends
    d = Ds::Deque.new
    d.push_front(1)
    d.push_back(2)
    d.push_front(0)
    assert_equal 3, d.size
    refute d.empty
    assert_equal 0, d.pop_front
    assert_equal 2, d.pop_back
    assert_equal 1, d.pop_front
    assert_equal 0, d.size
  end
end

# 矩阵 error case 5~7 转写（断言异常类型 + 消息含 "dslib.<CODE>"）。
class DequeMatrixErrorTest < Minitest::Test
  # case 5：空队列 pop_front → RuntimeError，消息含 "dslib.EMPTY"（front 端）。
  def test_case_5_error_pop_front_on_empty
    d = Ds::Deque.new
    err = assert_raises RuntimeError do
      d.pop_front
    end
    assert_match(%r{dslib.EMPTY}, err.message)
  end

  # case 6：push_back 后连续 pop_back×2：第二次空队列 → RuntimeError（back 端）。
  def test_case_6_error_second_pop_back_on_empty
    d = Ds::Deque.new
    d.push_back(1)
    assert_equal 1, d.pop_back
    err = assert_raises RuntimeError do
      d.pop_back
    end
    assert_match(%r{dslib.EMPTY}, err.message)
  end

  # case 7：push_front 后连续 pop_front×2：第二次空队列 → RuntimeError。
  def test_case_7_error_second_pop_front_on_empty
    d = Ds::Deque.new
    d.push_front(1)
    assert_equal 1, d.pop_front
    err = assert_raises RuntimeError do
      d.pop_front
    end
    assert_match(%r{dslib.EMPTY}, err.message)
  end
end

# SPEC_ID 对账（契约 §6：与矩阵 spec_version 一致，不一致即 CI 失败）。
class DequeSpecIdTest < Minitest::Test
  def test_spec_id
    assert_equal "dslib.deque@1", Ds::Deque::SPEC_ID
  end
end

# 引用语义（契约 §3 Ruby 条目：赋值为别名；深拷贝由使用方自行 Marshal/dup，
# 本版不提供专用 clone 方法——测试同时演示 Marshal 深拷贝的独立性）。
class DequeReferenceSemanticsTest < Minitest::Test
  # b = a 为别名：对 b 的操作对 a 可见（非拷贝）。
  def test_alias_is_reference
    a = Ds::Deque.new
    b = a
    b.push_back(1)
    assert_equal 1, a.size
    assert_equal 1, a.pop_front
    assert_same a, b
  end

  # Marshal 深拷贝得独立副本：互不影响（契约说明的使用方深拷贝途径）。
  def test_marshal_deep_copy_is_independent
    a = Ds::Deque.new
    a.push_back(1)
    a.push_front(2)
    b = Marshal.load(Marshal.dump(a))
    b.push_back(3)
    assert_equal 2, a.size
    a.pop_front
    assert_equal 3, b.size
    assert_equal [2, 1, 3], b.to_a
  end
end

# fail-before-mutate（契约 §2 不变量 4：抛错路径下 size 与元素序列不变）。
class DequeFailBeforeMutateTest < Minitest::Test
  def test_pop_front_on_empty_keeps_state
    d = Ds::Deque.new
    assert_raises RuntimeError do
      d.pop_front
    end
    assert_equal 0, d.size
    assert_empty d.to_a
  end

  def test_pop_back_on_empty_keeps_state
    d = Ds::Deque.new
    assert_raises RuntimeError do
      d.pop_back
    end
    assert_equal 0, d.size
    assert_empty d.to_a
  end
end

# Enumerable 派生（include Enumerable + each：规范顺序 = 头→尾，契约 §5）。
class DequeEnumerableTest < Minitest::Test
  def test_each_head_to_tail
    d = Ds::Deque.new
    d.push_back(1)
    d.push_back(2)
    d.push_front(0)
    assert_equal [0, 1, 2], d.to_a
    assert_equal [0, 2, 4], d.map { |e| e * 2 }
    assert d.include?(1)
    refute d.include?(99)
  end
end
