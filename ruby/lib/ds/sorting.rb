# frozen_string_literal: true

# Ds::Sorting —— 排序算法函数库（M6 算法函数库，非容器），dslib 实现之
# Ruby 版。
#
# 契约：spec/algorithms/sorting.md @ spec_version 1（SPEC_ID 见模块内常量）。
#
# 教材对应（契约 §1）：
#   - 严蔚敏《数据结构（C 语言版）》第 10 章内部排序（插入/交换/选择/归并/
#     基数排序）。
#   - 王道《数据结构考研复习指导》第 8 章排序。
#
# **定位（契约 §1）**：排序是算法函数库（开发文档 §9 M6），非容器——无
# 实例化对象，sort 为无状态纯函数（输入数组 → 输出有序数组，不修改输入）。
#
# **sort 语义设计决策（契约 §1）**：
#   - sort(arr) = 对输入整数数组 arr 升序排序，返回**新有序数组**（纯函数，
#     不修改输入数组——五语言一致）；
#   - 空数组 [] 返回 []；单元素 [e] 返回 [e]（恒有序）；
#   - 升序（非严格递增，重复元素保留——与 bst 的严格不等不同）；
#   - 稳定性不验证（矩阵只验证有序性 + 元素守恒，§1）。
#
# 矩阵格式适配（契约 §4）：sort 的 op 为 ["sort",[乱序数组]]，out 为
# [有序数组]（直接在 op 参数和 out 中记录数组，无 assert_items/assert_size）。
#
# 实现选择（契约 §4）：具体算法为实现自由选择，矩阵只验证输入→输出行为。
# 本实现选用**归并排序（merge sort）**——稳定排序，worst O(n log n)，
# space O(n)，教学上为严蔚敏 §10.5 / 王道 8.5 的 2-路归并排序对应物。
#
# 复杂度（契约 §4；归并排序）：
#   | 函数 | best      | avg        | worst      | space | 备注                    |
#   |------|-----------|------------|------------|-------|-------------------------|
#   | sort | O(n log n)| O(n log n) | O(n log n) | O(n)  | 2-路归并，稳定         |
#
# 函数行为不变量（契约 §2）：
#   1. 有序性：result 升序（r₀ ≤ r₁ ≤ ... ≤ rₙ₋₁）；
#   2. 元素守恒：result 是 arr 的排列（多重度集合相同）；
#   3. 纯函数：不修改输入数组 arr（返回新数组）；
#   4. 边界：sort([]) → []，sort([e]) → [e]。
#
# 方法级错误约定（契约 §4）：
#   - sort(arr)：无错误路径（纯函数，对任意同质整数数组恒返回有效有序数组）。
module Ds
  # 排序算法函数库（M6，非容器）。SPEC_ID 为函数库层声明（runner 对账用，
  # 非对象常量——sort 为模块方法，无实例化）。
  module Sorting
    # 与矩阵文件头 spec_version 对账的版本标识（契约 §6 / FORMAT.md §5）。
    SPEC_ID = "dslib.sorting@1"

    module_function

    # 排序（升序纯函数）：输入同质整数数组 arr，返回升序排列的**新数组**
    #（不修改输入——纯函数语义，五语言一致）。实现为 2-路归并排序。
    # 空数组返回 []，单元素返回 [e]。O(n log n)。无错误路径。
    #
    # 例：Ds.sort([3,1,2]) → [1,2,3]
    def sort(arr)
      return [] unless arr.is_a?(Array)

      merge_sort(arr.dup)
    end

    # 2-路归并排序（递归分治）：返回新有序数组，不修改输入。
    def merge_sort(arr)
      return arr.dup if arr.length <= 1

      mid = arr.length / 2
      left = merge_sort(arr[0...mid])
      right = merge_sort(arr[mid..])
      merge(left, right)
    end

    # 归并两个有序数组为一个新的有序数组。
    def merge(left, right)
      result = []
      i = 0
      j = 0
      while i < left.length && j < right.length
        if left[i] <= right[j]
          result << left[i]
          i += 1
        else
          result << right[j]
          j += 1
        end
      end
      result.concat(left[i..]) if i < left.length
      result.concat(right[j..]) if j < right.length
      result
    end
  end
end
