"""dslib.hash — 哈希表（Hash Table / 散列表，链地址法），dslib 五语言实现之
Python 版。

教材对应（契约 hash.md §1）：
  - 严蔚敏《数据结构（C 语言版）》第 9 章 动态查找表——§9.3 哈希表（哈希表的
    定义、构造方法、处理冲突的方法——链地址法与开放定址法、哈希表的查找分析）。
    **本契约核准口径：哈希表对应严蔚敏 §9.3。**
  - 王道《数据结构考研复习指导》（2026 版）第 7 章 查找：7.4 散列表（7.4.1 基本
    概念、7.4.2 散列函数构造、7.4.3 处理冲突的方法、7.4.4 散列查找及性能分析）。
    **本契约核准口径：哈希表对应王道 7.4。**

链地址法 vs 开放定址法决策（本版关键约定）：
  本版定死为链地址法（separate chaining）。理由：erase 语义最清晰（从桶链表
  摘除，无墓碑问题）；不依赖装填因子严格维护（无 rehash 复杂度）；教学标准实现。
  开放定址法变体待词表扩展提案（§6 登记）。

词表契合度注记（本结构词表契合度高）：
  insert / erase / find / contains / size / empty / clear 全部在 00-naming.md
  词表内。本结构无需任何词表外方法（与 bst 同为词表契合度最高的结构之一）。

insert 语义：insert(e) = 哈希 e 到桶 h(e)，将 e 链入桶链表尾部；e 已存在抛
KEY_EXISTS。find 语义：find(e) 返回找到的键本身（key-only 口径，返回值恒等于
e）。erase 语义：erase(e) 从桶链表摘除 e；e 不存在抛 NOT_FOUND。

assert_items 快照口径：插入序（按 insert 调用次序排列）。哈希表是无序结构，
无天然排序规范，插入序是唯一不依赖哈希函数/桶数选择的确定性口径。erase 后
保持剩余键的原始插入相对序（不重排）。

0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
  教材伪码为 1-based 下标（桶编号 1..m），本库内部一律 0-based（桶编号 0..m-1）；
  哈希函数 h(e) = ... % m（m = 桶数，实现内部选择）。

状态不变量（契约 §2，本类的对应物）：
  1. 哈希映射不变量：每个已插入键 e 存在于恰好一个桶 buckets[h(e)] 的链表中。
  2. 键唯一性：桶数组中不存在重复键；insert 对已存在键抛 KEY_EXISTS。
  3. size() == 桶数组中全部链表的键总数。
  4. empty() == (size() == 0)；空哈希表上 erase/find 抛 NOT_FOUND、contains 恒 False。
  5. 插入序不变量：assert_items 快照 = 按 insert 调用次序排列的键序列；
     erase 后剩余键保持原始插入相对序（不重排）。
  6. fail before mutate：insert（KEY_EXISTS）与 erase（NOT_FOUND）抛错路径下
     桶数组不变。

存储载体（契约 §1：存储载体为实现细节，本实现选桶数组 + 链表）：
  buckets: list[list[int]]（每桶为键链表）；_insert_order: list[int] 记录插入序
  （erase 时从中移除，保持剩余键相对序——不变量 5）。
  assert_items 快照 = _insert_order 的当前内容（插入序，erase 后已移除）。

复杂度表（契约 §4；n = 键个数，m = 桶数）：
  | 方法     | best | avg  | worst | space | 备注                                  |
  |----------|------|------|-------|-------|---------------------------------------|
  | insert   | O(1) | O(1) | O(n)  | O(1)  | 平均 O(1) 哈希 + 链表尾插             |
  | erase    | O(1) | O(1) | O(n)  | O(1)  | 平均 O(1)；最坏 O(n) 同桶全扫         |
  | find     | O(1) | O(1) | O(n)  | O(1)  | 同 erase 定位                         |
  | contains | O(1) | O(1) | O(n)  | O(1)  | 同 find，出口换谓词                   |
  | size     | O(1) | O(1) | O(1)  | O(1)  | _size 字段                            |
  | empty    | O(1) | O(1) | O(1)  | O(1)  |                                       |
  | clear    | O(1) | O(n) | O(n)  | O(1)  | 桶数组 + 插入序清空                    |

引用语义（契约 §3 Python 条目）：
  Python 对象默认引用语义：赋值（b = a）为别名，不复制；深拷贝须显式
  copy.deepcopy(a)。

契约：spec/containers/hash.md @ spec_version 1（SPEC_ID 见类内常量）。
"""

from collections.abc import Iterator
from typing import ClassVar

_INITIAL_BUCKETS: int = 16  # 初始桶数（实现内部选择，契约不指定）


class Hash:
    """哈希表（链地址法，纯键集、键唯一）。

    规范顺序为插入序（按 insert 调用次序，erase 后保持剩余键相对序）；
    错误码见 spec/errors.json。
    """

    SPEC_ID: ClassVar[str] = "dslib.hash@1"

    def __init__(self) -> None:
        """构造空哈希表（初始桶数 _INITIAL_BUCKETS），不接受参数（契约 §3）。"""
        self._buckets: list[list[int]] = [[] for _ in range(_INITIAL_BUCKETS)]
        self._insert_order: list[int] = []  # 插入序记录（不变量 5）
        self._size: int = 0

    def _hash(self, e: int) -> int:
        """哈希函数：e 的绝对值取模桶数（实现内部，非公开 API）。

        Python 的 % 对负数返回非负结果（-3 % 16 == 13），故无需额外 abs；
        但为跨语言确定性（C++ % 对负数结果实现定义），统一用 abs(e) % m。
        """
        return abs(e) % len(self._buckets)

    def insert(self, e: int) -> None:
        """哈希 e 到桶 h(e)，将 e 链入桶链表尾部；size 增 1。

        O(1) 平均 / O(n) 最坏（同桶全扫查重）。e 已存在抛 ValueError
        （dslib.KEY_EXISTS，fail before mutate——桶数组不变，契约 §2 不变量 2/6）。
        """
        idx = self._hash(e)
        bucket = self._buckets[idx]
        if e in bucket:
            raise ValueError(f"dslib.KEY_EXISTS: key {e} already in hash table")
        bucket.append(e)  # 链入桶链表尾部
        self._insert_order.append(e)  # 插入序记录（不变量 5）
        self._size += 1

    def erase(self, e: int) -> None:
        """哈希 e 到桶 h(e)，在桶链表中找到 e 并摘除；size 减 1。

        O(1) 平均 / O(n) 最坏。空哈希表或键不存在抛 KeyError（dslib.NOT_FOUND，
        fail before mutate——桶数组不变，契约 §2 不变量 6）。erase 后插入序序列
        中 e 移除（剩余键保持原始插入相对序——不变量 5）。
        """
        idx = self._hash(e)
        bucket = self._buckets[idx]
        try:
            pos = bucket.index(e)  # 桶链表中定位 e
        except ValueError:
            raise KeyError(f"dslib.NOT_FOUND: key {e} not in hash table") from None
        del bucket[pos]  # 从桶链表摘除
        self._insert_order.remove(e)  # 从插入序序列移除（保持剩余相对序）
        self._size -= 1

    def find(self, e: int) -> int:
        """只读返回被找到的键本身（key-only 口径，返回值恒等于 e）。

        O(1) 平均 / O(n) 最坏。哈希 e 到桶，在桶链表中查找 e，命中则返回 e；
        空哈希表或键不存在抛 KeyError（dslib.NOT_FOUND）。不改状态。
        """
        idx = self._hash(e)
        bucket = self._buckets[idx]
        if e in bucket:
            return e
        raise KeyError(f"dslib.NOT_FOUND: key {e} not in hash table")

    def contains(self, e: int) -> bool:
        """存在键 e 返回真，否则假；空哈希表恒假。O(1) 平均 / O(n) 最坏。"""
        return e in self._buckets[self._hash(e)]

    def size(self) -> int:
        """键个数。O(1)。契约 §2 不变量 3。"""
        return self._size

    def empty(self) -> bool:
        """空返回真，否则假。O(1)。契约 §2 不变量 4。"""
        return self._size == 0

    def clear(self) -> None:
        """全部桶链表清空，size == 0。O(n)（桶数组 + 插入序清空）。"""
        for bucket in self._buckets:
            bucket.clear()
        self._insert_order.clear()
        self._size = 0

    # ---- 惯用别名（契约 §3.1 别名规则：不进入矩阵等价测试的核心断言） ----

    def __iter__(self) -> Iterator[int]:
        """只读迭代：按插入序产出键（契约 §5 规范顺序）。

        对 _insert_order 做快照后迭代，不暴露可变内部状态。
        """
        return iter(list(self._insert_order))

    def __len__(self) -> int:
        """惯用别名：len(h) == h.size()（§3.1，非矩阵规范方法）。"""
        return self._size
