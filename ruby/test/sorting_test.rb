# frozen_string_literal: true

# sorting 测试：spec/tests/sorting.json 矩阵逐 case 转写 + 契约附加用例。
#
# 覆盖（契约 §7）：
#   - 矩阵 case 1~13：空数组、单元素、已序数组、逆序数组、乱序数组（含重复
#     值）、重复值数组、负值数组、大数组（≥10 元素）；
#   - 本结构无 error 用例（纯函数不抛错，§4）；
#   - SPEC_ID 对账（开发文档 §3.4）；
#   - 纯函数不变量（不修改输入数组，契约 §2 不变量 3）；
#   - 元素守恒不变量（契约 §2 不变量 2）；
#   - 有序性不变量（契约 §2 不变量 1）。
#
# 矩阵文件头对账（spec/tests/sorting.json：{"adt":"sorting","spec_version":1}）。

require "minitest/autorun"
require_relative "../lib/ds"

# 矩阵 case 1~13 转写。
class SortingMatrixTest < Minitest::Test
  # case 1：空数组。
  def test_case_1_empty
    assert_equal [], Ds::Sorting.sort([])
  end

  # case 2：单元素。
  def test_case_2_single_element
    assert_equal [42], Ds::Sorting.sort([42])
  end

  # case 3：已序数组。
  def test_case_3_already_sorted
    assert_equal [1, 2, 3, 4, 5], Ds::Sorting.sort([1, 2, 3, 4, 5])
  end

  # case 4：逆序数组。
  def test_case_4_reverse_order
    assert_equal [1, 2, 3, 4, 5], Ds::Sorting.sort([5, 4, 3, 2, 1])
  end

  # case 5：乱序数组（含重复值）。
  def test_case_5_random_with_duplicates
    assert_equal [1, 1, 2, 3, 4, 5, 6, 9], Ds::Sorting.sort([3, 1, 4, 1, 5, 9, 2, 6])
  end

  # case 6：重复值数组。
  def test_case_6_all_duplicates
    assert_equal [1, 1, 2, 2, 3, 3], Ds::Sorting.sort([3, 3, 1, 1, 2, 2])
  end

  # case 7：负值数组。
  def test_case_7_negative_values
    assert_equal [-3, -1, 0, 1, 2], Ds::Sorting.sort([-3, 1, -1, 0, 2])
  end

  # case 8：大数组（≥10 元素）。
  def test_case_8_large_array
    assert_equal [0, 1, 2, 3, 4, 5, 6, 7, 8, 9],
                 Ds::Sorting.sort([7, 2, 9, 4, 3, 8, 1, 6, 5, 0])
  end

  # case 9：正负混合。
  def test_case_9_mixed_positive_negative
    assert_equal [-10, -5, 0, 5, 10], Ds::Sorting.sort([10, -10, 5, -5, 0])
  end

  # case 10：单元素（另一值）。
  def test_case_10_single_one
    assert_equal [1], Ds::Sorting.sort([1])
  end

  # case 11：全相同值。
  def test_case_11_all_same
    assert_equal [8, 8, 8, 8], Ds::Sorting.sort([8, 8, 8, 8])
  end

  # case 12：两元素逆序。
  def test_case_12_two_elements
    assert_equal [1, 2], Ds::Sorting.sort([2, 1])
  end

  # case 13：大范围正负混合。
  def test_case_13_large_range
    assert_equal [-25, 0, 25, 50, 75, 100],
                 Ds::Sorting.sort([100, 50, 25, 75, 0, -25])
  end
end

# SPEC_ID 对账（契约 §6）。
class SortingSpecIdTest < Minitest::Test
  def test_spec_id
    assert_equal "dslib.sorting@1", Ds::Sorting::SPEC_ID
  end
end

# 契约附加用例：纯函数不变量 / 元素守恒 / 有序性 / 引用语义。
class SortingAdditionalTest < Minitest::Test
  # 纯函数不变量（契约 §2 不变量 3）：sort 不修改输入数组。
  def test_pure_function_does_not_mutate_input
    original = [3, 1, 4, 1, 5, 9, 2, 6]
    snapshot = original.dup
    Ds::Sorting.sort(original)
    assert_equal snapshot, original
  end

  # 元素守恒不变量（契约 §2 不变量 2）：result 是 arr 的排列（多重度相同）。
  def test_element_conservation
    arrays = [
      [3, 1, 4, 1, 5, 9, 2, 6],
      [5, 4, 3, 2, 1],
      [-3, 1, -1, 0, 2],
      [8, 8, 8, 8],
      []
    ]
    arrays.each do |arr|
      result = Ds::Sorting.sort(arr)
      assert_equal arr.sort, result.sort # 多重度集合相同
      assert_equal arr.length, result.length # 长度守恒
    end
  end

  # 有序性不变量（契约 §2 不变量 1）：result 升序（r₀ ≤ r₁ ≤ ...）。
  def test_ascending_order
    arrays = [
      [3, 1, 4, 1, 5, 9, 2, 6],
      [5, 4, 3, 2, 1],
      [-3, 1, -1, 0, 2],
      [100, 50, 25, 75, 0, -25]
    ]
    arrays.each do |arr|
      result = Ds::Sorting.sort(arr)
      result.each_cons(2) { |a, b| assert a <= b, "not ascending: #{result}" }
    end
  end

  # 边界不变量（契约 §2 不变量 4）：空数组与单元素。
  def test_boundary_cases
    assert_equal [], Ds::Sorting.sort([])
    assert_equal [42], Ds::Sorting.sort([42])
  end

  # Ds.sort 模块函数入口（matrix_run 调用路径）。
  def test_ds_sort_entry
    assert_equal [1, 2, 3], Ds.sort([3, 1, 2])
  end
end
