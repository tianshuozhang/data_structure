# frozen_string_literal: true

# stack 测试：spec/tests/stack.json 矩阵逐 case 转写 + 契约附加用例。
#
# 覆盖（契约 §7）：
#   - 矩阵 case 1~4：push/pop/top 正序逐步教学 + assert_size/assert_items 对账；
#   - 矩阵 error case 5~6："error":"EMPTY"（errors.json EMPTY 码全覆盖）；
#   - SPEC_ID 对账（开发文档 §3.4）；
#   - 引用语义（契约 §3 Ruby 条目：别名；深拷贝由使用方 Marshal/dup 自行处理，
#     本版不提供专用 clone 方法）；
#   - fail-before-mutate（契约 §2 不变量 4）；
#   - Enumerable 派生（include Enumerable + each：规范顺序 = 栈底→栈顶）。
#
# 矩阵文件头对账（spec/tests/stack.json：{"adt":"stack","spec_version":1}）。

require "minitest/autorun"
require_relative "../lib/ds"

# 矩阵 case 1~4 转写（ops/out 逐 op 对账）。
class StackMatrixTest < Minitest::Test
  # case 1：empty→push→size→push→items→top→pop→size/items→pop→empty。
  def test_case_1_basic_lifecycle
    s = Ds::Stack.new
    assert s.empty
    s.push(1)
    assert_equal 1, s.size
    s.push(2)
    assert_equal [1, 2], s.to_a # assert_items：规范顺序 = 栈底→栈顶
    assert_equal 2, s.top
    assert_equal 2, s.pop
    assert_equal 1, s.size
    assert_equal [1], s.to_a
    assert_equal 1, s.pop
    assert s.empty
  end

  # case 2：三次压栈后 LIFO 弹出（30→20→10）。
  def test_case_2_three_pushes_lifo
    s = Ds::Stack.new
    s.push(10)
    s.push(20)
    s.push(30)
    assert_equal 3, s.size
    assert_equal [10, 20, 30], s.to_a
    assert_equal 30, s.top
    assert_equal 30, s.pop
    assert_equal 20, s.pop
    assert_equal 10, s.pop
    assert_equal 0, s.size
  end

  # case 3：字符串元素（元素类型泛化）。
  def test_case_3_string_elements
    s = Ds::Stack.new
    s.push("a")
    s.push("b")
    assert_equal ["a", "b"], s.to_a
    assert_equal "b", s.top
    assert_equal "b", s.pop
    assert_equal 1, s.size
  end

  # case 4：clear 后 size==0 且 empty 为真。
  def test_case_4_clear
    s = Ds::Stack.new
    s.push(3)
    s.push(4)
    s.clear
    assert_equal 0, s.size
    assert s.empty
  end
end

# 矩阵 error case 5~6 转写（断言异常类型 + 消息含 "dslib.<CODE>"）。
class StackMatrixErrorTest < Minitest::Test
  # case 5：空栈 pop → RuntimeError，消息含 "dslib.EMPTY"。
  def test_case_5_error_pop_on_empty
    s = Ds::Stack.new
    err = assert_raises RuntimeError do
      s.pop
    end
    assert_match(%r{dslib.EMPTY}, err.message)
  end

  # case 6：push 后 clear 再 top → RuntimeError，消息含 "dslib.EMPTY"。
  def test_case_6_error_top_after_clear
    s = Ds::Stack.new
    s.push(7)
    s.clear
    err = assert_raises RuntimeError do
      s.top
    end
    assert_match(%r{dslib.EMPTY}, err.message)
  end
end

# SPEC_ID 对账（契约 §6：与矩阵 spec_version 一致，不一致即 CI 失败）。
class StackSpecIdTest < Minitest::Test
  def test_spec_id
    assert_equal "dslib.stack@1", Ds::Stack::SPEC_ID
  end
end

# 引用语义（契约 §3 Ruby 条目：赋值为别名；深拷贝由使用方自行 Marshal/dup，
# 本版不提供专用 clone 方法——测试同时演示 Marshal 深拷贝的独立性）。
class StackReferenceSemanticsTest < Minitest::Test
  # b = a 为别名：对 b 的操作对 a 可见（非拷贝）。
  def test_alias_is_reference
    a = Ds::Stack.new
    b = a
    b.push(1)
    assert_equal 1, a.size
    assert_equal 1, a.top
    assert_same a, b
  end

  # Marshal 深拷贝得独立副本：互不影响（契约说明的使用方深拷贝途径）。
  def test_marshal_deep_copy_is_independent
    a = Ds::Stack.new
    a.push(1)
    a.push(2)
    b = Marshal.load(Marshal.dump(a))
    b.push(3)
    assert_equal 2, a.size
    assert_equal 2, a.top
    a.pop
    assert_equal 3, b.size
    assert_equal [1, 2, 3], b.to_a
  end
end

# fail-before-mutate（契约 §2 不变量 4：抛错路径下 size 与元素序列不变）。
class StackFailBeforeMutateTest < Minitest::Test
  def test_pop_on_empty_keeps_state
    s = Ds::Stack.new
    assert_raises RuntimeError do
      s.pop
    end
    assert_equal 0, s.size
    assert_empty s.to_a
  end

  def test_top_on_empty_keeps_state
    s = Ds::Stack.new
    assert_raises RuntimeError do
      s.top
    end
    assert_equal 0, s.size
    assert_empty s.to_a
  end
end

# Enumerable 派生（include Enumerable + each：规范顺序 = 栈底→栈顶，契约 §5）。
class StackEnumerableTest < Minitest::Test
  # each 按规范顺序（栈底→栈顶）只读产出，不暴露可变内部状态。
  def test_each_bottom_to_top
    s = Ds::Stack.new
    s.push(1)
    s.push(2)
    s.push(3)
    assert_equal [1, 2, 3], s.to_a
    s.push(4)
    assert_equal 4, s.size # 迭代未改变状态
  end

  # Enumerable 派生方法共享同一顺序承诺（map/include? 等）。
  def test_enumerable_derived_methods
    s = Ds::Stack.new
    s.push(10)
    s.push(20)
    s.push(30)
    assert_equal [10, 20, 30], s.map { |e| e }
    assert s.include?(20)
    refute s.include?(99)
  end
end
