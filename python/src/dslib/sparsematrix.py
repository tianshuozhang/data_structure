"""dslib.sparsematrix — 稀疏矩阵（三元组顺序表），dslib 三语言实现之 Python 版。

教材对应（契约 sparsematrix.md §1）：
  - 严蔚敏《数据结构（C 语言版）》§5.3 矩阵的压缩存储——§5.3.2 稀疏矩阵
    （TSMatrix 三元组顺序表：行号/列号/值按行序为主序存放非零元）；
    §5.2 数组的顺序表示（地址计算基础）。
  - 王道《数据结构考研复习指导》（2026 版）第 5 章数组和广义表：5.2 矩阵的
    压缩存储——5.2.2 稀疏矩阵的压缩存储（三元组表）。

0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
  教材 TSMatrix 三元组的行号/列号为 1-based（1 ≤ i ≤ mu、1 ≤ j ≤ nu），
  本库一律 0-based：row/col 只要求非负（本版无形状上界，契约 §2 #3）。
  使用教材例题时行号/列号须整体减一。

裁剪决策（契约 §1「词表缺口与裁剪决策」）：
  - 按位观测按「一维展开下标」处理：get_at(i) 读三元组顺序表第 i 个非零元
    （i ∈ [0, nnz-1]）；二维封装 get_at(i, j) 待词表扩展提案；
  - 不设形状参数（rows/cols）：一律无参构造，形状由内容隐含（教学口径：
    行数 = 最大行号+1、列数 = 最大列号+1）；
  - 导入靠 append/insert_at 逐三元组构建，读出靠 size/get_at 只读观测
    （不用任何导入导出方法名——词表无对应）；
  - 转置等矩阵算法待 M6 算法函数库词表提案，本版不提供；
  - 值域：三元组值为非零整数（零元隐含不存——稀疏矩阵表示法的根本约定）。

复杂度表（契约 §4；「移动项数」即三元组顺序表的搬移代价）：
  | 方法       | best | avg  | worst  | space | 备注                                  |
  |------------|------|------|--------|-------|---------------------------------------|
  | get_at     | O(1) | O(1) | O(1)   | O(1)  | 下标随机访问                          |
  | set_at     | O(1) | O(1) | O(n)   | O(1)  | 本实现取邻居比较方案 O(1)，契约如实   |
  | insert_at  | O(1) | O(n) | O(n)   | O(1)  | 移动 size-i 项；i==size 0 次移动      |
  | remove_at  | O(1) | O(n) | O(n)   | O(1)  | 移动 size-1-i 项                      |
  | append     | O(1) | O(1) | O(1)   | O(1)  | 表尾 O(1) 校验 + list 均摊扩容        |
  | contains   | O(1) | O(n) | O(n)   | O(1)  | 顺序扫描（三元组三者皆等比较）        |
  | size       | O(1) | O(1) | O(1)   | O(1)  | 返回 nnz（非 rows*cols，见方法注释）  |
  | empty      | O(1) | O(1) | O(1)   | O(1)  |                                       |
  | clear      | O(1) | O(n) | O(n)   | O(1)  | list.clear 逐项释放 O(n)              |

三元组的 Python 载体（任务单 DOD 自选项）：tuple[int, int, int]——
(row, col, value) 三整数元组，对照 C++ Triple 聚合体 / R 长度 3 的 integer
向量。tuple 不可变（值语义、可 == 比较），与「一个三元组 = 三个整数的聚合」
一一对应；get_at 返回 tuple 即返回值拷贝，天然只读。

引用语义（契约 §3 Python 条目）：
  Python 对象默认引用语义：赋值（b = a）为别名，不复制；深拷贝须显式
  copy.deepcopy(a)。

契约：spec/containers/sparsematrix.md @ spec_version 1（SPEC_ID 见类内常量）。
"""

from collections.abc import Iterator
from typing import ClassVar

Triple = tuple[int, int, int]  # (row, col, value)：三元组的对账形态（契约 §5）


def _less_rc(a: Triple, b: Triple) -> bool:
    """(row, col) 字典序严格比较（契约 §2 不变量 2 的「行序为主序」排列依据）：
    先比行号、同行再比列号。供 set_at/insert_at/append 的邻域校验共用
    （单一事实源；对照 C++ less_rc / R less_rc）。
    """
    if a[0] != b[0]:
        return a[0] < b[0]
    return a[1] < b[1]


class SparseMatrix:
    """稀疏矩阵（三元组顺序表）。

    规范顺序为 (row, col) 字典序严格递增（行序为主序）；错误码见
    spec/errors.json。状态不变量（契约 §2）：三元组按 (row, col) 字典序
    严格递增（无重复坐标）、坐标非负、value != 0（零元隐含不存）。
    """

    SPEC_ID: ClassVar[str] = "dslib.sparsematrix@1"

    def __init__(self) -> None:
        """构造全零矩阵（空三元组表，契约 §3：一律无参构造；初始三元组用
        append/insert_at 逐个构建）。
        """
        self._items: list[Triple] = []

    def get_at(self, i: int) -> Triple:
        """只读返回三元组顺序表第 i 项 (row, col, value)，不改状态。O(1)。

        i < 0 抛 ValueError（dslib.INVALID）；i > size-1 抛 IndexError
        （dslib.BOUNDS）。一维展开下标（契约 §1 裁剪口径）。
        """
        if i < 0:
            raise ValueError("dslib.INVALID: negative index in SparseMatrix")
        if i >= len(self._items):
            raise IndexError("dslib.BOUNDS: index out of range in SparseMatrix")
        return self._items[i]

    def set_at(self, i: int, e: Triple) -> None:
        """第 i 项三元组被 e 替换，size 不变。O(1)（邻居比较方案，契约 §4 #2）。

        前置条件：i ∈ [0, size-1] 且替换后仍满足 §2 全部不变量（坐标非负、
        value != 0、与前后邻居字典序严格递增 ⇒ 无重复）。下标非法同 get_at；
        e 非法（非三元组 / 负坐标 / 零值 / 违反字典序）抛 ValueError
        （dslib.INVALID）；先检查后变更（fail before mutate）。
        """
        if i < 0:
            raise ValueError("dslib.INVALID: negative index in SparseMatrix")
        if i >= len(self._items):
            raise IndexError("dslib.BOUNDS: index out of range in SparseMatrix")
        self._check_triple(e)
        # 替换项的字典序邻域：前驱（items[i-1] < e）与后继（e < items[i+1]）。
        # 严格不等 ⇒ 无重复坐标；整体严格递增由不变量 2 传递保证。
        if i > 0 and not _less_rc(self._items[i - 1], e):
            raise ValueError("dslib.INVALID: triple out of lexicographic order in SparseMatrix")
        if i < len(self._items) - 1 and not _less_rc(e, self._items[i + 1]):
            raise ValueError("dslib.INVALID: triple out of lexicographic order in SparseMatrix")
        self._items[i] = e

    def insert_at(self, i: int, e: Triple) -> None:
        """e 成为三元组表第 i 项，原 [i, size-1] 各右移一位，size 增 1。

        avg/worst O(n)（移动 size-i 项；i==size 为 0 次移动，等价表尾追加，
        契约 §4 #3）。i > size 抛 IndexError（dslib.BOUNDS）；i < 0 或 e 非法
        （非三元组 / 负坐标 / 零值 / 乱序或重复）抛 ValueError
        （dslib.INVALID）；先检查后变更（fail before mutate）。
        """
        if i < 0:
            raise ValueError("dslib.INVALID: negative index in SparseMatrix")
        if i > len(self._items):
            raise IndexError("dslib.BOUNDS: index out of range in SparseMatrix")
        self._check_triple(e)
        # e 的字典序邻域：严格大于前驱（items[i-1] < e）、严格小于后继
        # （e < items[i]，i == size 时无后继）。严格不等 ⇒ 无重复坐标。
        if i > 0 and not _less_rc(self._items[i - 1], e):
            raise ValueError("dslib.INVALID: triple out of lexicographic order in SparseMatrix")
        if i < len(self._items) and not _less_rc(e, self._items[i]):
            raise ValueError("dslib.INVALID: triple out of lexicographic order in SparseMatrix")
        self._items.insert(i, e)

    def remove_at(self, i: int) -> Triple:
        """移除第 i 项三元组并返回被移除三元组，size 减 1。

        avg/worst O(n)（移动 size-1-i 项）；i < 0 抛 ValueError
        （dslib.INVALID），其余越界（含空表任何 i）抛 IndexError
        （dslib.BOUNDS）；先检查后变更。
        """
        if i < 0:
            raise ValueError("dslib.INVALID: negative index in SparseMatrix")
        if i >= len(self._items):
            raise IndexError("dslib.BOUNDS: index out of range in SparseMatrix")
        return self._items.pop(i)

    def append(self, e: Triple) -> None:
        """表尾追加：e 成为新表尾，size 增 1。O(1)（表尾校验 + 均摊扩容）。

        前置条件：e 合法（坐标非负、value != 0）且 (row, col) 严格大于现有
        表尾（不大于即乱序或重复）。e 非法抛 ValueError（dslib.INVALID）：
        重复坐标 / 零值 / 乱序三类（契约 §7）；先检查后变更。
        与 insert_at(size, e) 在 e 合法时语义等价（契约 §4 补充约定）。
        """
        self._check_triple(e)
        if self._items and not _less_rc(self._items[-1], e):
            # 不严格大于表尾：或与表尾重复坐标，或字典序乱序——统一 INVALID。
            raise ValueError(
                "dslib.INVALID: triple not strictly after the last one in SparseMatrix"
            )
        self._items.append(e)

    def contains(self, e: Triple) -> bool:
        """按值查找：表中存在与 e 完全相等（row、col、value 三者皆等）的三元组
        返回真，否则假；空表恒假，不抛错（契约 §2 #4）。O(n)（顺序扫描）。

        谓词无前置条件、无错误路径：非三元组形态实参恒返回假（contains 是
        谓词不是校验器——校验只在变更路径，对齐 C++/R 版口径）。
        """
        return e in self._items

    def size(self) -> int:
        """非零元个数 nnz。O(1)。

        契约 §2 不变量 1 的直接对应物（载体长度）。注意：返回的是三元组
        表长（教材矩阵「元素个数」= rows*cols 不在此——本版无形状状态，
        两个「个数」的区分即三元组表的根本约定，契约 §4 #7）。
        """
        return len(self._items)

    def empty(self) -> bool:
        """全零矩阵（非零元个数为 0）返回真，否则假。O(1)。契约 §2 #4。"""
        return not self._items

    def clear(self) -> None:
        """清空全部三元组，size == 0（全零矩阵）。O(n)（契约 §4 #9；
        本版无形状状态，无形状可清）。
        """
        self._items.clear()

    @staticmethod
    def _check_triple(e: object) -> None:
        """三元组内容合法性的统一前置检查（契约 §2 #3）：形态（长度 3 的
        三整数 tuple）+ 坐标非负 + value != 0。（字典序与无重复的位置相关
        性由各调用点对邻居比较，无法在此静态判定。）

        非法形态统一抛 ValueError（dslib.INVALID）——fail before mutate：
        非法元素在入口即被拒，表状态不受影响（不变量 5）。
        """
        if (
            not isinstance(e, tuple)
            or len(e) != 3
            or not all(isinstance(x, int) and not isinstance(x, bool) for x in e)
        ):
            raise ValueError(
                "dslib.INVALID: triple must be (row, col, value) integers in SparseMatrix"
            )
        row, col, value = e
        if row < 0 or col < 0:
            raise ValueError("dslib.INVALID: negative coordinate in SparseMatrix")
        if value == 0:
            raise ValueError("dslib.INVALID: zero value is not stored in SparseMatrix")

    # ---- 惯用别名（契约 §3.1 别名规则：不进入矩阵等价测试的核心断言） ----

    def __iter__(self) -> Iterator[Triple]:
        """只读迭代：按规范顺序（(row, col) 字典序）产出三元组（契约 §5）。"""
        return iter(list(self._items))

    def __len__(self) -> int:
        """惯用别名：len(m) == m.size()（§3.1，非矩阵规范方法）。"""
        return len(self._items)
