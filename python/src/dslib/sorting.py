"""dslib.sorting — 排序算法函数库（sorting），dslib 五语言实现之 Python 版。

教材对应（契约 sorting.md §1）：
  - 严蔚敏《数据结构（C 语言版）》第 10 章 内部排序：§10.1 概述、§10.2 插入排序
    （直接插入/折半插入/希尔）、§10.3 交换排序（冒泡/快速）、§10.4 选择排序
    （简单选择/堆排序）、§10.5 归并排序（2-路归并）、§10.6 基数排序、§10.7 比较。
    **本契约核准口径：排序对应严蔚敏第 10 章。**
  - 王道《数据结构考研复习指导》（2026 版）第 8 章 排序：8.1 基本概念、8.2 插入
    排序、8.3 交换排序、8.4 选择排序、8.5 归并排序、8.6 基数排序。
    **本契约核准口径：排序对应王道第 8 章。**

定位（算法函数库，非容器——契约 §1）：
  排序是 M6 算法函数库（开发文档 §9），非容器结构。sort 为无状态纯函数
  （输入数组 → 输出有序数组），不维护内部状态、不可实例化为对象。
  没有 SPEC_ID 对象常量（函数库层声明 SPEC_ID = "dslib.sorting@1" 仅供 runner 对账）。

词表契合度注记：
  sort 不在 00-naming.md 容器词表内（容器操作词表为 insert/erase/find/contains
  等）。sort 属 M6 算法函数库独立词表（本契约在 spec/algorithms/ 新目录定义）。
  提案落地前，本契约作为 M6 算法函数库的独立词表依据。

sort 语义（契约 §1 核心决策）：
  sort(arr) = 对输入整数数组 arr 进行升序排序，返回新的有序数组（纯函数，
  不修改输入数组——五语言一致）。空数组 [] 返回 []；单元素数组 [e] 返回 [e]。
  升序全局决策（非严格递增，重复元素保留——与 bst 的严格不等不同）。
  稳定性不验证（矩阵只验证有序性，不验证稳定性——实现自由选择具体算法）。

本实现选择归并排序（merge sort）作为具体算法：
  - 归并排序稳定（重复元素相对序保持），avg/worst 均 O(n log n)，space O(n)；
  - 归并排序的纯函数语义最清晰（返回新数组，不修改输入——天然适配）；
  - 具体算法选择为实现自由（契约 §4：矩阵不约束复杂度，只验证输入→输出）。

函数行为不变量（契约 §2）：
  1. 有序性：sort(arr) 返回数组 result 满足 result[i] <= result[i+1]（升序）。
  2. 元素守恒：result 是 arr 的排列（多重度集合相同，仅顺序改变）；
     len(result) == len(arr)。
  3. 纯函数：sort(arr) 不修改输入数组 arr（返回新数组）。
  4. 边界：sort([]) 返回 []；sort([e]) 返回 [e]。

0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
  教材伪码为 1-based 数组下标（1..n），本库内部一律 0-based（0..n-1）；
  归并排序的分割点/合并循环均按 0-based 实现。

复杂度（契约 §4；n = 数组长度）：
  | 函数 | best      | avg       | worst     | space | 备注                        |
  |------|-----------|-----------|-----------|-------|-----------------------------|
  | sort | O(n log n)| O(n log n)| O(n log n)| O(n)  | 归并排序（稳定，纯函数）    |

契约：spec/algorithms/sorting.md @ spec_version 1。
"""

from typing import Final

SPEC_ID: Final[str] = "dslib.sorting@1"
"""函数库层声明（非对象常量——runner 对账用，契约 §6）。"""


def sort(arr: list[int]) -> list[int]:
    """对输入整数数组进行升序排序，返回新的有序数组（纯函数，不修改输入）。

    归并排序实现（稳定，O(n log n) avg/worst，space O(n)）。

    Args:
        arr: 同质整数数组（FORMAT.md §2 白名单；可为空数组 []）。

    Returns:
        arr 的升序排列（新数组，输入 arr 不被修改——纯函数语义，契约 §2 不变量 3）。
        空数组返回 []；单元素返回 [e]（边界不变量 4）。

    无抛错路径（纯函数，对任意同质整数数组恒返回有效有序数组——契约 §4）。
    """
    n = len(arr)
    if n <= 1:
        return list(arr)  # 空或单元素恒有序（边界不变量 4）；返回副本（纯函数）
    mid = n // 2
    left = sort(arr[:mid])    # 递归排序左半（返回新数组）
    right = sort(arr[mid:])   # 递归排序右半（返回新数组）
    return _merge(left, right)  # 合并两有序数组（返回新数组）


def _merge(left: list[int], right: list[int]) -> list[int]:
    """合并两个升序整数数组为一个升序数组（归并排序的合并步骤）。

    归并排序的合并：双指针逐位比较，较小者先入结果。稳定（等值时左半先入，
    保持相对序——但本版矩阵不验证稳定性，此处稳定性为实现层口径完备性保留）。
    返回新数组（不修改输入——纯函数语义）。
    """
    result: list[int] = []
    i = 0
    j = 0
    while i < len(left) and j < len(right):
        if left[i] <= right[j]:  # <= 保持稳定（等值左半先入）
            result.append(left[i])
            i += 1
        else:
            result.append(right[j])
            j += 1
    # 剩余元素直接尾接（至多一个子数组有剩余）
    result.extend(left[i:])
    result.extend(right[j:])
    return result
