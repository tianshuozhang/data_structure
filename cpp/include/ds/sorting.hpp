// ds::sort(arr) — 排序算法函数库（无状态纯函数），dslib 五语言参考实现之
// C++ 版。
//
// 教材对应（契约 spec/algorithms/sorting.md §1）：
//   - 严蔚敏《数据结构（C 语言版）》第 10 章 内部排序：§10.1 概述（分类
//     与稳定性定义）、§10.2 插入排序（直接插入/折半插入/希尔）、§10.3
//     交换排序（冒泡/快速）、§10.4 选择排序（简单选择/堆排序）、§10.5
//     归并排序（2-路归并）、§10.6 基数排序、§10.7 各种内部排序方法比较。
//   - 王道《数据结构考研复习指导》（2026 版）第 8 章 排序：8.1 基本概念、
//     8.2 插入排序、8.3 交换排序、8.4 选择排序、8.5 归并排序、8.6 基数排序。
//
// 0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
//   教材伪码为 1-based 数组下标 1..n，本库内部一律 0-based——数组下标
//   [0, n-1]。使用教材例题时下标须整体减一。
//
// 与教材实现的差异（教学论证）：
//   - 排序是算法函数库（M6），非容器——无 SPEC_ID 对象常量（无实例化对象），
//     sort 为无状态纯函数（输入数组 → 输出有序数组）。
//   - sort 语义（契约 §1）：sort(arr) = 对输入整数数组 arr 进行升序排序，
//     返回新的有序数组（纯函数，不修改输入数组——五语言一致）。空数组
//     返回 []；单元素返回 [e]（恒有序）。
//   - 升序全局决策（契约 §1）：本库排序统一定为升序（非严格递增，重复
//     元素保留——与 bst 的严格不等不同，排序保留重复元素但按升序排列）。
//   - 稳定性不验证（契约 §1）：矩阵只验证有序性（输出数组升序），不验证
//     稳定性（重复元素的相对序保持）。稳定性属实现层文档职责。
//   - 具体算法选择（契约 §1）：实现内部选择具体算法（本实现选归并排序
//     merge sort——稳定排序，worst O(n log n)，教学对应严蔚敏 §10.5 /
//     王道 8.5），但公开面只有 sort（不暴露具体算法名）。矩阵不约束
//     复杂度——实现自由选择。
//   - 纯函数不变量（契约 §2 不变量 3）：sort(arr) 不修改输入数组 arr
//     （const 引用接收输入，返回新 vector）。
//   - 元素守恒不变量（契约 §2 不变量 2）：result 是 arr 的排列（重排，
//     非筛选——多重度集合相同，仅顺序改变）。len(result) == len(arr)。
//
// 复杂度表（与契约 §4 一致；归并排序实现）：
//   | 函数 | best    | avg     | worst   | space | 备注                         |
//   |------|---------|---------|---------|-------|------------------------------|
//   | sort | O(n)    | O(nlogn)| O(nlogn)| O(n)  | 彬并排序：稳定，worst O(nlogn)|
//
// 契约：spec/algorithms/sorting.md @ spec_version 1
// （SPEC_ID = "dslib.sorting@1"，函数库层声明——runner 对账用，非对象常量）。

#pragma once

#include <vector>   // std::vector（输入/输出数组载体）

namespace ds {

// 排序算法函数库层声明（与矩阵 spec/tests/sorting.json 文件头 spec_version
// 对账，开发文档 §3.4；非对象常量——排序为无状态纯函数，无实例化对象）。
inline const char* const kSortingSpecId = "dslib.sorting@1";

// ---- 归并排序内部实现（不进入公开 API，契约 §1：公开面只有 sort）----
// 前置声明（sort 调用 merge_sort，模板需在调用点前声明）。
template <typename T>
void merge_sort(std::vector<T>& result, std::size_t lo, std::size_t hi);
template <typename T>
void merge(std::vector<T>& result, std::size_t lo, std::size_t mid, std::size_t hi);

// 升序排序纯函数：输入同质整数数组 arr，返回升序排列的新数组。
// 不修改输入数组（const 引用接收，返回新 vector——纯函数语义，五语言一致）。
// 空数组返回 []；单元素返回 [e]（恒有序）。元素守恒（result 是 arr 的排列）。
//
// 实现选择：归并排序（merge sort）——稳定排序，worst O(n log n)，教学对应
// 严蔚敏 §10.5 / 王道 8.5。具体算法为实现内部选择，公开面只有 sort（契约 §1）。
//
// 无前置条件、不抛错（纯函数，对任意同质整数数组恒返回有效有序数组——
// 契约 §4 #1）。空数组/单元素为边界 case 非错误。
template <typename T> std::vector<T> sort(const std::vector<T>& arr) {
  std::vector<T> result = arr;  // 拷贝输入（纯函数不修改输入，契约 §2 不变量 3）
  merge_sort(result, 0, result.size());
  return result;
}

// 归并排序：对 result[lo, hi) 范围升序排序（左闭右开 [lo, hi)，全库统一
// 区间约定，00-naming §6）。递归分治 + 归并。
template <typename T>
void merge_sort(std::vector<T>& result, std::size_t lo, std::size_t hi) {
  if (hi - lo <= 1) {
    return;  // 0 或 1 个元素：恒有序（边界不变量，契约 §2 不变量 4）
  }
  std::size_t mid = lo + (hi - lo) / 2;
  merge_sort(result, lo, mid);   // 排左半 [lo, mid)
  merge_sort(result, mid, hi);   // 排右半 [mid, hi)
  merge(result, lo, mid, hi);    // 归并两半
}

// 归并：将已排好序的 [lo, mid) 和 [mid, hi) 归并为一个有序段 [lo, hi)。
// 用辅助数组暂存左半，再回写 result（原地归并的辅助空间 O(n)）。
template <typename T>
void merge(std::vector<T>& result, std::size_t lo, std::size_t mid, std::size_t hi) {
  std::vector<T> left(result.begin() + lo, result.begin() + mid);  // 暂存左半
  std::size_t i = 0;          // left 的指针
  std::size_t j = mid;        // 右半在 result 中的指针
  std::size_t k = lo;         // 回写位置
  while (i < left.size() && j < hi) {
    // 稳定性：相等时左半优先（!(result[j] < left[i]) 等价于 left[i] <= result[j]，
    // 但 Value 仅有 operator<（json 命名空间 ADL），故用 !(result[j] < left[i])）。
    if (!(result[j] < left[i])) {
      result[k++] = left[i++];
    } else {
      result[k++] = result[j++];
    }
  }
  while (i < left.size()) {
    result[k++] = left[i++];
  }
  // 右半剩余已在 result 原位，无需移动
}

}  // namespace ds
