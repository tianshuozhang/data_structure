# dslib::sort —— 排序算法函数库（sorting），dslib 五语言实现之 R 版。
#
# 契约：spec/algorithms/sorting.md @ spec_version 1（SPEC_ID 为函数库层声明，
# 非对象常量——runner 对账用）。
#
# 教材对应（契约 §1）：
#   - 严蔚敏《数据结构（C 语言版）》第 10 章 内部排序：§10.1 概述（稳定性
#     定义）、§10.2 插入排序（直接插入、折半插入、希尔）、§10.3 交换排序
#     （冒泡、快速）、§10.4 选择排序（简单选择、堆排序）、§10.5 归并排序
#     （2-路归并）、§10.6 基数排序、§10.7 排序方法比较。
#   - 王道《数据结构考研复习指导》（2026 版）第 8 章 排序：8.1 基本概念、
#     8.2 插入排序、8.3 交换排序、8.4 选择排序、8.5 归并排序、8.6 基数排序。
#
# 定位（契约 §1）：排序是算法函数库（开发文档 §9 M6），非容器——sort 是
# 无状态纯函数（输入数组 → 输出有序数组），不维护内部状态、不可实例化为
# 对象。
#
# sort 语义设计决策（契约 §1 核心决策记录）：
#   - sort(arr) = 对输入整数数组 arr 进行升序排序，返回新的有序数组（纯函数，
#     不修改输入数组——R 默认值语义，函数不修改参数）。
#   - 空数组 [] 返回 []；单元素数组 [e] 返回 [e]（恒有序）。
#   - 升序全局决策（非严格递增，重复元素保留——与 bst 的严格不等不同）。
#   - 稳定性不验证（矩阵只验证有序性，不验证稳定性——实现自由选择）。
#
# 函数行为不变量（契约 §2）：
#   1. 有序性不变量：sort(arr) 返回数组 result 满足 r0 <= r1 <= ... <= r(n-1)。
#   2. 元素守恒不变量：result 是 arr 的排列（多重度集合相同）。
#      推论：len(result) == len(arr)。
#   3. 纯函数不变量：sort(arr) 不修改输入数组 arr（R 值语义天然保证）。
#   4. 边界不变量：sort([]) 返回 []；sort([e]) 返回 [e]。
#   5. 无假性排序不变量：result 必须同时满足有序性 + 元素守恒。
#
# 实现选型（契约 §4：实现自由选择具体算法，公开面只有 sort）：
#   本实现选用**快速排序（quicksort）**（教材 §10.3.2 / 王道 8.3.2）——
#   avg O(n log n)、worst O(n²)，原地分区的递归实现，R 的值语义下返回新向量。
#   具体算法选择是实现细节，不进入公开 API（契约 §6）。
#
# 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
#   教材伪码为 1-based 数组下标 1..n，本库内部一律 0-based；R 的向量天然
#   1-based，内部换算在此收口。
#
# SPEC_ID（契约 §6，函数库层声明，非对象常量——runner 对账用）：
#   "dslib.sorting@1"

#' dslib sort: Sorting algorithm function library
#'
#' @description 排序算法函数库（开发文档 §9 M6「算法函数库」），非容器。
#'   `sort` 是无状态纯函数：输入整数数组，返回升序排列的新数组（不修改输入
#'   数组）。行为完全对齐三语言共享契约 `spec/algorithms/sorting.md`
#'   （spec_version 1）。
#'
#' @details 教材对应：严蔚敏第 10 章 内部排序、王道第 8 章 排序。
#'
#'   实现选用快速排序（quicksort，§10.3.2），avg O(n log n)、worst O(n²)。
#'   具体算法选择是实现细节，公开面只有 `sort`。
#'
#'   升序全局决策（非严格递增，重复元素保留）。稳定性不验证（矩阵只验证
#'   有序性 + 元素守恒）。
#'
#'   纯函数语义：不修改输入数组（R 值语义天然保证），返回新有序数组。
#'
#'   `SPEC_ID` 为函数库层声明 `"dslib.sorting@1"`（非对象常量——runner 对账用）。
#'
#' @param arr 同质整数数组（FORMAT.md §2 白名单；可为空数组 `integer(0)`）。
#' @return `arr` 的升序排列（新整数向量，不修改输入）。
#' @examples
#' dslib_sort(c(3, 1, 4, 1, 5, 9, 2, 6))  # 1 1 2 3 4 5 6 9
#' dslib_sort(integer(0))                  # integer(0)
#' dslib_sort(42)                          # 42
#' @export
dslib_sort <- function(arr) {
  # 转为整数向量（保证同质整数；R 的 c() 已为向量）
  v <- as.integer(arr)
  n <- length(v)
  # 边界不变量：空数组 / 单元素恒有序（不变量 4）
  if (n <= 1L) {
    return(v)
  }
  # 快速排序（递归，R 值语义返回新向量——不修改输入）
  quicksort_(v)
}

# 快速排序内部实现（不导出，公开面只有 dslib_sort）。
# 教材 §10.3.2：选取分区基准，分区使左段 ≤ pivot < 右段，递归排序两段。
# R 值语义：返回新向量（不修改输入 v）。
quicksort_ <- function(v) {
  n <- length(v)
  if (n <= 1L) {
    return(v)
  }
  # 分区基准：取最后一个元素（教材常见选法）
  pivot <- v[[n]]
  # 分区：左段 ≤ pivot，右段 > pivot
  left <- v[v <= pivot]
  # 去掉一个 pivot（避免无限递归——左右段合计 n-1）
  left <- left[-length(left)]
  right <- v[v > pivot]
  # 递归排序两段 + 拼接（pivot 居中，重复元素保留）
  c(quicksort_(left), pivot, quicksort_(right))
}

# SPEC_ID（函数库层声明，非对象常量——runner 对账用）。
# 不同于容器的 active binding，这里是普通字符常量，runner 直接访问。
dslib_sorting_spec_id <- "dslib.sorting@1"
