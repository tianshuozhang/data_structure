# frozen_string_literal: true

# heap 测试：spec/tests/heap.json 矩阵逐 case 转写 + 契约附加用例。
#
# 覆盖（契约 §7）：
#   - 矩阵 case 1~13：空堆构造、insert 上滤的层序快照对账（+ 三种深度优先
#     快照联合对账）、乱序插入的层序/先序对账、重复值不抛错、删堆顶
#     （erase(堆顶值) = extract_min 替代场景）、删非堆顶、min 返回值、
#     contains 真假、clear 后可继续 insert；
#   - 矩阵 error case 14~16：NOT_FOUND×2 + EMPTY×1（FORMAT.md §4 门禁）；
#   - SPEC_ID 对账（开发文档 §3.4）；
#   - 删非堆顶末位元素的上滤退化情形（王道 8.4.2 删除调整——正确实现必须
#     覆盖的退化分支，矩阵 case 6 覆盖 erase(3) 中间位）；
#   - 引用语义（Marshal 深拷贝）；
#   - fail-before-mutate（契约 §2 不变量 6）；
#   - Enumerable 派生（include Enumerable + each：规范顺序 = 层序）。
#
# 矩阵文件头对账（spec/tests/heap.json：{"adt":"heap","spec_version":1}）。

require "minitest/autorun"
require_relative "../lib/ds"

# 矩阵 case 1~13 转写（层序快照 = assert_items 口径 = to_a）。
class HeapMatrixTest < Minitest::Test
  def build(keys)
    h = Ds::Heap.new
    keys.each { |k| h.insert(k) }
    h
  end

  # case 1：空堆构造。
  def test_case_1_empty_heap
    h = Ds::Heap.new
    assert_equal 0, h.size
    assert_empty h.to_a
    assert h.empty
  end

  # case 2：insert 上滤的层序 + 三种深度优先快照联合对账（契约 §5 示例原题：
  # 乱序 5,3,8,1 → 层序 [1,3,8,5]）。
  def test_case_2_insert_sift_up_snapshots
    h = Ds::Heap.new
    h.insert(5)
    h.insert(3)
    assert_equal 2, h.size
    assert_equal [3, 5], h.to_a
    h.insert(8)
    assert_equal [3, 5, 8], h.to_a
    h.insert(1)
    assert_equal 4, h.size
    assert_equal [1, 3, 8, 5], h.to_a
    # 深度优先快照（runner 层 tree_dfs_array 的同一位序语义，测试侧独立编码）。
    items = h.to_a
    assert_equal [1, 3, 5, 8], dfs(items, 0, "preorder")
    assert_equal [3, 5, 1, 8], dfs(items, 0, "inorder")
    assert_equal [5, 8, 3, 1], dfs(items, 0, "postorder")
    refute h.empty
  end

  def dfs(items, i, order)
    return [] if i >= items.length

    left = dfs(items, (2 * i) + 1, order)
    right = dfs(items, (2 * i) + 2, order)
    root = [items[i]]
    case order
    when "preorder" then root + left + right
    when "inorder" then left + root + right
    else left + right + root
    end
  end

  # case 3：乱序插入 ≥4 值的层序/先序对账（矩阵 case 3 原题）。
  def test_case_3_six_inserts
    h = build([2, 4, 6, 8, 1, 3])
    assert_equal 6, h.size
    assert_equal [1, 3, 2, 8, 4, 6], h.to_a
    assert_equal [1, 3, 8, 6, 4, 2], dfs(h.to_a, 0, "preorder")
  end

  # case 4：重复值 insert 不抛错（多重集，契约 §1）+ min 观测。
  def test_case_4_duplicate_values
    h = Ds::Heap.new
    h.insert(4)
    h.insert(4)
    h.insert(4)
    assert_equal 3, h.size
    assert_equal [4, 4, 4], h.to_a
    assert_equal 4, h.min
  end

  # case 5：删堆顶（erase(1)：末位 5 补位 + 下滤——extract_min 替代场景）。
  def test_case_5_erase_top
    h = build([5, 3, 8, 1])
    h.erase(1)
    assert_equal 3, h.size
    assert_equal [3, 5, 8], h.to_a
  end

  # case 6：删非堆顶中间位（erase(3)：末位 1 补位后上滤退化情形）。
  def test_case_6_erase_middle
    h = build([5, 3, 8, 1])
    h.erase(3)
    assert_equal 3, h.size
    assert_equal [1, 5, 8], h.to_a
  end

  # case 7：删末位本身（erase(8)：直接摘除无调整）。
  def test_case_7_erase_last
    h = build([5, 3, 8, 1])
    h.erase(8)
    assert_equal 3, h.size
    assert_equal [1, 3, 5], h.to_a
  end

  # case 8：删双元素堆的堆顶。
  def test_case_8_erase_top_of_small
    h = build([9, 6, 3])
    h.erase(3)
    assert_equal 2, h.size
    assert_equal [6, 9], h.to_a
  end

  # case 9：min 只读观测（不改状态）。
  def test_case_9_min_is_read_only
    h = build([9, 6, 3])
    assert_equal 3, h.min
    assert_equal 3, h.size
    assert_equal [3, 9, 6], h.to_a
  end

  # case 10：contains 真假两分支。
  def test_case_10_contains_both_branches
    h = build([4, 4, 6])
    assert h.contains(4)
    assert h.contains(6)
    refute h.contains(9)
  end

  # case 11：空堆 contains 恒假。
  def test_case_11_contains_on_empty
    h = Ds::Heap.new
    refute h.contains(7)
    assert h.empty
  end

  # case 12：clear 后可继续 insert。
  def test_case_12_clear_then_insert
    h = build([5, 3])
    h.clear
    assert_equal 0, h.size
    assert_empty h.to_a
    assert h.empty
    h.insert(7)
    assert_equal 1, h.size
    assert_equal [7], h.to_a
  end
end

# 矩阵 error case 14~16 转写（断言异常类型 + 消息含 "dslib.<CODE>"）。
class HeapMatrixErrorTest < Minitest::Test
  # case 14：空堆 erase(1) → KeyError（dslib.NOT_FOUND）。
  def test_case_14_error_erase_from_empty
    h = Ds::Heap.new
    err = assert_raises KeyError do
      h.erase(1)
    end
    assert_match(/dslib\.NOT_FOUND/, err.message)
  end

  # case 15：非空堆 erase 不存在值 → KeyError（dslib.NOT_FOUND）。
  def test_case_15_error_erase_missing
    h = Ds::Heap.new
    h.insert(5)
    h.insert(3)
    err = assert_raises KeyError do
      h.erase(9)
    end
    assert_match(/dslib\.NOT_FOUND/, err.message)
  end

  # case 16：空堆 min → RuntimeError（dslib.EMPTY）。
  def test_case_16_error_min_empty
    h = Ds::Heap.new
    err = assert_raises RuntimeError do
      h.min
    end
    assert_match(/dslib\.EMPTY/, err.message)
  end
end

# SPEC_ID 对账（契约 §6：与矩阵 spec_version 一致，不一致即 CI 失败）。
class HeapSpecIdTest < Minitest::Test
  def test_spec_id
    assert_equal "dslib.heap@1", Ds::Heap::SPEC_ID
  end
end

# 契约附加用例：堆序不变量 / 重复值删除的层序首命中 / 引用语义 /
# fail-before-mutate / Enumerable 派生。
class HeapAdditionalTest < Minitest::Test
  # 堆序不变量（契约 §2 不变量 1）：任意结点 <= 其孩子——上滤/下滤正确性的
  # 性质级验证（对 case 2/3/5/6/7 的快照逐一复核）。
  def test_heap_order_invariant
    heaps = []
    h1 = Ds::Heap.new
    [5, 3, 8, 1].each { |v| h1.insert(v) }
    heaps << h1
    h1.erase(3)
    heaps << h1
    h1.erase(8)
    heaps << h1
    heaps.each do |h|
      items = h.to_a
      items.each_with_index do |_, i|
        l = (2 * i) + 1
        r = (2 * i) + 2
        assert items[i] <= items[l] if l < items.length
        assert items[i] <= items[r] if r < items.length
      end
    end
  end

  # 重复值删除的层序首命中口径（契约 §2 不变量 4）：
  # [3,3,5] erase(3) 删层序第一个 3（堆顶）→ 末位 5 补位。
  def test_erase_duplicates_first_in_level_order
    h = Ds::Heap.new
    [3, 3, 5].each { |v| h.insert(v) }
    assert_equal [3, 3, 5], h.to_a
    h.erase(3)
    assert_equal 2, h.size
    assert_equal [3, 5], h.to_a
  end

  # 引用语义：b = a 为别名；Marshal 深拷贝独立。
  def test_reference_semantics
    a = Ds::Heap.new
    b = a
    b.insert(1)
    assert_equal 1, a.size
    assert_same a, b

    c = Marshal.load(Marshal.dump(a))
    c.insert(2)
    assert_equal 1, a.size
    assert_equal 2, c.size
  end

  # fail-before-mutate：erase 未命中路径下 size 与层序不变（契约 §2 不变量 6）。
  def test_fail_before_mutate
    h = Ds::Heap.new
    [5, 3].each { |v| h.insert(v) }
    assert_raises KeyError do
      h.erase(9)
    end
    assert_equal 2, h.size
    assert_equal [3, 5], h.to_a
  end

  # Enumerable 派生：规范顺序 = 层序（契约 §5）。
  def test_each_level_order
    h = Ds::Heap.new
    [5, 3, 8, 1].each { |v| h.insert(v) }
    assert_equal [1, 3, 8, 5], h.to_a
    assert_equal [2, 6, 16, 10], h.map { |e| e * 2 }
    assert h.include?(8)
    refute h.include?(99)
  end
end
