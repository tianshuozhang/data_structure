# frozen_string_literal: true

# queue 测试：spec/tests/queue.json 矩阵逐 case 转写 + 契约附加用例。
#
# 覆盖（契约 §7）：
#   - 矩阵 case 1~5：enqueue/dequeue/front 逐步教学（体现 FIFO 次序）；
#   - 矩阵 error case 6~9："error":"EMPTY"（dequeue on empty 与 front on empty）；
#   - SPEC_ID 对账（开发文档 §3.4）；
#   - 引用语义（契约 §3 Ruby 条目：别名；深拷贝由使用方 Marshal/dup 自行处理）；
#   - fail-before-mutate（契约 §2 不变量 4）；
#   - Enumerable 派生（include Enumerable + each：规范顺序 = 队头→队尾）。
#
# 矩阵文件头对账（spec/tests/queue.json：{"adt":"queue","spec_version":1}）。

require "minitest/autorun"
require_relative "../lib/ds"

# 矩阵 case 1~5 转写（ops/out 逐 op 对账）。
class QueueMatrixTest < Minitest::Test
  # case 1：FIFO 次序对账（front 恒指队头）。
  def test_case_1_basic_lifecycle
    q = Ds::Queue.new
    assert q.empty
    q.enqueue(1)
    assert_equal 1, q.size
    q.enqueue(2)
    assert_equal [1, 2], q.to_a # assert_items：规范顺序 = 队头→队尾
    assert_equal 1, q.front
    assert_equal 1, q.dequeue
    assert_equal 1, q.size
    assert_equal [2], q.to_a
    assert_equal 2, q.dequeue
    assert q.empty
  end

  # case 2：三次入队后 FIFO 出队（10→20→30）。
  def test_case_2_three_enqueues_fifo
    q = Ds::Queue.new
    q.enqueue(10)
    q.enqueue(20)
    q.enqueue(30)
    assert_equal 3, q.size
    assert_equal [10, 20, 30], q.to_a
    assert_equal 10, q.front
    assert_equal 10, q.dequeue
    assert_equal 20, q.dequeue
    assert_equal 30, q.dequeue
    assert_equal 0, q.size
  end

  # case 3：入出交替后队头推进（载体头端行为不外泄，逻辑次序仍 FIFO）。
  def test_case_3_interleaved
    q = Ds::Queue.new
    q.enqueue(1)
    assert_equal 1, q.dequeue
    q.enqueue(2)
    q.enqueue(3)
    assert_equal 2, q.dequeue
    assert_equal 3, q.front
    assert_equal [3], q.to_a
    assert_equal 1, q.size
  end

  # case 4：字符串元素。
  def test_case_4_string_elements
    q = Ds::Queue.new
    q.enqueue("a")
    q.enqueue("b")
    assert_equal ["a", "b"], q.to_a
    assert_equal "a", q.front
    assert_equal "a", q.dequeue
    assert_equal 1, q.size
  end

  # case 5：clear 后 size==0 且 empty 为真。
  def test_case_5_clear
    q = Ds::Queue.new
    q.enqueue(3)
    q.enqueue(4)
    q.clear
    assert_equal 0, q.size
    assert q.empty
  end
end

# 矩阵 error case 6~9 转写（断言异常类型 + 消息含 "dslib.<CODE>"）。
class QueueMatrixErrorTest < Minitest::Test
  # case 6：空队列 dequeue → RuntimeError，消息含 "dslib.EMPTY"。
  def test_case_6_error_dequeue_on_empty
    q = Ds::Queue.new
    err = assert_raises RuntimeError do
      q.dequeue
    end
    assert_match(%r{dslib.EMPTY}, err.message)
  end

  # case 7：空队列 front → RuntimeError，消息含 "dslib.EMPTY"。
  def test_case_7_error_front_on_empty
    q = Ds::Queue.new
    err = assert_raises RuntimeError do
      q.front
    end
    assert_match(%r{dslib.EMPTY}, err.message)
  end

  # case 8：enqueue 后 clear 再 front → RuntimeError（dslib.EMPTY）。
  def test_case_8_error_front_after_clear
    q = Ds::Queue.new
    q.enqueue(7)
    q.clear
    err = assert_raises RuntimeError do
      q.front
    end
    assert_match(%r{dslib.EMPTY}, err.message)
  end

  # case 9：enqueue×1 → dequeue×2：第二次 dequeue 空队列 → RuntimeError。
  def test_case_9_error_second_dequeue_on_empty
    q = Ds::Queue.new
    q.enqueue(5)
    assert_equal 5, q.dequeue
    err = assert_raises RuntimeError do
      q.dequeue
    end
    assert_match(%r{dslib.EMPTY}, err.message)
  end
end

# SPEC_ID 对账（契约 §6：与矩阵 spec_version 一致，不一致即 CI 失败）。
class QueueSpecIdTest < Minitest::Test
  def test_spec_id
    assert_equal "dslib.queue@1", Ds::Queue::SPEC_ID
  end
end

# 引用语义（契约 §3 Ruby 条目：赋值为别名；深拷贝由使用方自行 Marshal/dup，
# 本版不提供专用 clone 方法——测试同时演示 Marshal 深拷贝的独立性）。
class QueueReferenceSemanticsTest < Minitest::Test
  # b = a 为别名：对 b 的操作对 a 可见（非拷贝）。
  def test_alias_is_reference
    a = Ds::Queue.new
    b = a
    b.enqueue(1)
    assert_equal 1, a.size
    assert_equal 1, a.front
    assert_same a, b
  end

  # Marshal 深拷贝得独立副本：互不影响（契约说明的使用方深拷贝途径）。
  def test_marshal_deep_copy_is_independent
    a = Ds::Queue.new
    a.enqueue(1)
    a.enqueue(2)
    b = Marshal.load(Marshal.dump(a))
    b.enqueue(3)
    assert_equal 2, a.size
    assert_equal 1, a.front
    a.dequeue
    assert_equal 3, b.size
    assert_equal [1, 2, 3], b.to_a
  end
end

# fail-before-mutate（契约 §2 不变量 4：抛错路径下 size 与元素序列不变）。
class QueueFailBeforeMutateTest < Minitest::Test
  def test_dequeue_on_empty_keeps_state
    q = Ds::Queue.new
    assert_raises RuntimeError do
      q.dequeue
    end
    assert_equal 0, q.size
    assert_empty q.to_a
  end

  def test_front_on_empty_keeps_state
    q = Ds::Queue.new
    assert_raises RuntimeError do
      q.front
    end
    assert_equal 0, q.size
    assert_empty q.to_a
  end
end

# Enumerable 派生（include Enumerable + each：规范顺序 = 队头→队尾，契约 §5）。
# 载体头端行为（Array#shift）不得影响逻辑顺序（契约 §5 末条精神）。
class QueueEnumerableTest < Minitest::Test
  def test_each_head_to_tail_after_interleaved
    q = Ds::Queue.new
    q.enqueue(1)
    q.dequeue
    q.enqueue(2)
    q.enqueue(3)
    q.enqueue(4)
    assert_equal [2, 3, 4], q.to_a
    assert_equal [4, 6, 8], q.map { |e| e * 2 }
    assert q.include?(3)
    refute q.include?(99)
  end
end
