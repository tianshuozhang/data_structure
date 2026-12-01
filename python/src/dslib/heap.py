"""dslib.heap — 小根堆（min-heap：完全二叉树顺序表示 + 堆序性质），dslib 三语言
实现之 Python 版。

教材对应（契约 heap.md §1）：
  - 严蔚敏《数据结构（C 语言版）》§10.4 选择排序——§10.4.2 堆排序（堆定义、
    完全二叉树顺序表示、HeapAdjust 筛选算法、建堆；插入上浮与移除极值在
    应用讨论）。
  - 王道《数据结构考研复习指导》（2026 版）第 8 章 8.4.2 堆排序（建堆、
    上滤/下滤）；完全二叉树性质基础见第 5 章 5.2.1/5.2.2。

0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
  教材（严 HeapAdjust）为 1-based 下标（结点 i 的孩子 2i/2i+1、双亲
  floor(i/2)）；本库内部一律 0-based：结点 i 的孩子 2i+1/2i+2、双亲
  (i-1)//2（整除下取）。

min-heap 全局决策（契约 §1 本版关键约定）：
  本库堆统一定为小根堆（不提供 max-heap 变体开关）——对齐 Python 标准库
  heapq 默认、与词表 §1.5 min 的观测语义最短路径衔接（堆顶即 min()，
  O(1)）。

裁剪决策（契约 §1「词表缺口与裁剪决策」）：
  - 取极值走词表内只读观测 min()（堆顶即最小元）；max() 不提供（小根堆上
    全局最大是 O(n) 叶层扫描，待 max-heap 变体提案一并裁）；
  - 删除极值（extract_min）不在词表 → erase(e) 按值删除替代：删层序中
    第一个值为 e 的结点，末位元素补位后下滤为主、必要时上滤恢复堆序
    ——「删堆顶」教学场景即 erase(堆顶值)；
  - 建堆（build-heap O(n) 自底向上）不在词表 → 无参构造 + 逐个 insert
    （上滤）替代；
  - 重复值允许多存（堆是多重集语义，与 Python heapq 同口径——insert 不
    查重、不抛 KEY_EXISTS，与 BST 的键唯一性对照）；erase(e) 删除位恒为
    层序中第一个 e（确定性口径，不变量 4）；
  - find 不提供（谓词 contains 足够）；
  - 值域：元素为整数（FORMAT.md §2 白名单）。

存储载体（契约 §1：堆是本库唯一契约级固定载体的结构——完全二叉树顺序
表示）：内部 list，_items[i] 即 0-based 位序 i 的元素；孩子 2i+1/2i+2、
双亲 (i-1)//2。assert_items 快照即 _items 本身（层序 = 数组顺序，§5）。

复杂度表（契约 §4；n = 元素个数）：
  | 方法     | best     | avg  | worst | space | 备注                                  |
  |----------|----------|------|-------|-------|---------------------------------------|
  | insert   | O(1)     | O(log n) | O(log n) | O(1) | 上滤至多树高次交换               |
  | erase    | O(log n) | O(n) | O(n)  | O(1)  | 定位层序首命中 O(n) + 调整 O(log n)   |
  | contains | O(1)     | O(n) | O(n)  | O(1)  | 顺序扫描（堆不支持高效按值查找）      |
  | min      | O(1)     | O(1) | O(1)  | O(1)  | 堆顶 _items[0]（堆序推论）             |
  | size     | O(1)     | O(1) | O(1)  | O(1)  |                                       |
  | empty    | O(1)     | O(1) | O(1)  | O(1)  |                                       |
  | clear    | O(1)     | O(n) | O(n)  | O(1)  | list.clear 逐元素释放 O(n)            |

引用语义（契约 §3 Python 条目）：
  Python 对象默认引用语义：赋值（b = a）为别名，不复制；深拷贝须显式
  copy.deepcopy(a)。

契约：spec/containers/heap.md @ spec_version 1（SPEC_ID 见类内常量）。
"""

from collections.abc import Iterator
from typing import ClassVar


class Heap:
    """小根堆（多重集：允许重复值）。

    规范顺序为层序（= 数组顺序）；错误码见 spec/errors.json。状态不变量
    （契约 §2）：堆序（parent <= child，推论 _items[0] 即最小元）、完全
    二叉树形状（无空洞）、erase 删除位恒为层序中第一个 e（确定性口径）。
    """

    SPEC_ID: ClassVar[str] = "dslib.heap@1"

    def __init__(self) -> None:
        """构造空堆（契约 §3：不接受参数；元素用 insert 逐个插入（上滤）构建）。"""
        self._items: list[int] = []

    def insert(self, e: int) -> None:
        """e 追加到数组末尾（完全二叉树新补位），上滤（sift-up）至堆序恢复。

        O(log n)（上滤至多树高次交换；完全树高恒 ceil(log2(n+1))）。无错误
        路径（接受任意整数，允许重复值——堆序靠 <= 成立，契约 §2 不变量 1）。
        """
        self._items.append(e)
        self._sift_up(len(self._items) - 1)

    def erase(self, e: int) -> None:
        """删除层序中第一个值为 e 的结点：数组末位元素移入该位，下滤为主、
        必要时上滤恢复堆序（末位元素比移位后的新祖先小时上滤——填补位在
        祖先链上的退化情形，王道 8.4.2 删除调整，正确实现必须覆盖）。

        定位 O(n)（层序扫描）+ 调整 O(log n)。空堆或层序中不存在 e 抛
        KeyError，消息含 "dslib.NOT_FOUND"；fail before mutate：先检查后
        变更，抛错路径下 size 与数组内容不变（契约 §2 不变量 6）。
        """
        n = len(self._items)
        if n == 0:
            raise KeyError("dslib.NOT_FOUND: erase from empty heap")
        target = -1  # 层序首个命中位（0-based；哨兵 -1：合法位恒 ≥ 0）
        for i, x in enumerate(self._items):
            if x == e:
                target = i
                break  # 层序第一个命中即定位（确定性口径，不变量 4）
        if target == -1:
            raise KeyError("dslib.NOT_FOUND: erase: value not found in heap")
        last = self._items.pop()  # 末位摘下（size 先减 1）
        if target < n - 1:
            # 末位元素移入被删位，再调整（恢复堆序的唯一入口）。
            self._items[target] = last
            self._restore_at(target)

    def contains(self, e: int) -> bool:
        """层序中存在值为 e 的元素返回真，否则假；空堆恒假。O(n)。

        堆序无查找加速，顺序扫描（教材口径：堆不支持高效按值查找）。
        """
        return e in self._items

    def min(self) -> int:
        """只读返回堆顶最小元（_items[0]，堆序不变量推论）。O(1)。

        空堆抛 IndexError，消息含 "dslib.EMPTY"。这是 extract_min 不在
        词表下的极值只读观测方案（契约 §1 裁剪）。
        """
        if not self._items:
            raise IndexError("dslib.EMPTY: min from empty heap")
        return self._items[0]

    def size(self) -> int:
        """元素个数。O(1)。契约 §2 不变量 3 的直接对应物（载体长度）。"""
        return len(self._items)

    def empty(self) -> bool:
        """空堆返回真，否则假。O(1)。契约 §2 不变量 5。"""
        return not self._items

    def clear(self) -> None:
        """清空全部元素，size == 0。O(n)（list.clear 逐元素释放，契约 §4 #7）。"""
        self._items.clear()

    # ---- 堆序调整（教材 HeapAdjust 同构的筛选算法，私有实现细节）----

    def _sift_up(self, i: int) -> None:
        """上滤（教材「堆的插入」调整）：0-based 位序 i 起与祖先逐对比较，
        违反 parent <= child 则交换、直至堆序恢复。O(树高)。
        """
        while i > 0:
            p = (i - 1) // 2
            if self._items[p] <= self._items[i]:
                break  # 堆序已恢复（min-heap：parent <= child）
            self._items[p], self._items[i] = self._items[i], self._items[p]
            i = p

    def _sift_down(self, i: int) -> None:
        """下滤（HeapAdjust 同构）：0-based 位序 i 起与左右孩子较小者交换
        下沉，直至堆序恢复。O(树高)。
        """
        n = len(self._items)
        while True:
            left = 2 * i + 1
            right = 2 * i + 2
            smallest = i
            if left < n and self._items[left] < self._items[smallest]:
                smallest = left
            if right < n and self._items[right] < self._items[smallest]:
                smallest = right
            if smallest == i:
                break  # 不大于任何孩子：堆序已恢复
            self._items[i], self._items[smallest] = self._items[smallest], self._items[i]
            i = smallest

    def _restore_at(self, i: int) -> None:
        """erase 补位后的恢复：下滤为主、必要时上滤（王道 8.4.2 删除调整——
        补位元素比移位后的新祖先小时必须上滤，退化情形正确实现必须覆盖，
        契约 §4 #2）。两方向各至多一趟、至多一个方向真正动作。
        """
        self._sift_down(i)
        self._sift_up(i)

    # ---- 惯用别名（契约 §3.1 别名规则：不进入矩阵等价测试的核心断言） ----

    def __iter__(self) -> Iterator[int]:
        """只读迭代：按规范顺序（层序 = 数组顺序，契约 §5）产出元素。"""
        return iter(list(self._items))

    def __len__(self) -> int:
        """惯用别名：len(h) == h.size()（§3.1，非矩阵规范方法）。"""
        return len(self._items)
