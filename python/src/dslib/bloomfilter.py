"""dslib.bloomfilter — 布隆过滤器（Bloom Filter：位数组 + 多哈希函数概率性集合），
dslib 五语言实现之 Python 版。

教材对应（契约 bloomfilter.md §1）：
  - 严蔚敏《数据结构（C 语言版）》不覆盖布隆过滤器。**本结构以教材外补充为核准
    口径**，严著不覆盖此结构。
  - 王道《数据结构考研复习指导》（2026 版）布隆过滤器属教材外补充（王道查找章
    第 7 章以散列表结尾，布隆过滤器未进入正文）。**本契约核准口径：布隆过滤器
    对应王道第 7 章查找的教材外补充（概率数据结构）。** 408 考纲无要求，
    本结构属 M5 教材外补充定位。

核心特性（概率数据结构）：
  可能有假阳性（false positive——未插入元素被报告为「可能存在」），但绝无假阴性
  （false negative——已插入元素恒报告为「存在」）。contains 的 true 不保证元素
  真的存在，false 保证元素不存在。

词表契合度注记（本结构词表契合度中等）：
  insert / contains 在词表内（§1.2）。但 contains 的假阳性语义与词表「谓词」
  语义存在张力。本版裁剪：erase 不提供（需计数布隆过滤器变体）；find 不提供
  （不存储元素本身）；min/max 不适用。本版最小集：insert / contains / size /
  empty / clear。

insert 语义：insert(e) = 将 e 经 k 个哈希函数映射到位数组的 k 个位置全部置 1
（幂等置位，不查重——与 bst/hash 的 KEY_EXISTS 口径不同）。size 语义：
size() = insert 操作总次数（含幂等重复，非精确元素数，非位数组中 1 的个数）。

contains 语义（契约核心诚实注记）：
  e 已 insert → 恒返回 true（无假阴性，布隆过滤器核心保证）；
  e 未 insert → 可能返回 true（假阳性）或 false（真阴性）。
  矩阵中 contains 的 out 断言仅对「已 insert 的元素」记 true（无假阴性保证）；
  对「未 insert 的元素」不安排 contains 的 out 断言（假阳性跨语言不一致）。

assert_items 快照口径：恒为空数组 []（布隆过滤器不存储元素本身，只存位标记）。
矩阵中 assert_items 仅用于空容器初始化对账。

0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
  布隆过滤器为位级操作，无 1-based 下标问题；位数组内部 0-based。

状态不变量（契约 §2，本类的对应物）：
  1. 无假阴性不变量（核心保证）：对任意已 insert(e) 的元素 e，contains(e) 恒
     返回 true（e 的 k 个哈希位在 insert 时全部置 1，contains 检查时恒为 1）。
  2. 幂等置位不变量：对同一元素 e 多次 insert(e)，位数组状态与单次相同；但
     size 每次增 1（insert 操作计数，含重复）。
  3. 位数组单调性：insert 只置 1 不清零 → 1 的个数单调不减（clear 除外）。
  4. size() == insert 操作总次数（含幂等重复）。
  5. empty() == (size() == 0)；空布隆过滤器 contains 恒 false（真阴性）。
  6. fail before mutate：本结构无抛错方法（insert 幂等置位不查重）。

存储载体（契约 §1：存储载体为实现细节，本实现选位数组 + 双哈希函数）：
  _bits: bytearray（位数组，每 byte 存 8 位）；_bit_size 为总位数。
  哈希函数：双哈希（h1 = e 的 hash，h2 = e 的另一 hash），k 个位置 =
  (h1 + i * h2) % _bit_size（i = 0..k-1）。实现自由选择，只要保证无假阴性。
  assert_items 快照 = 恒 []。

复杂度表（契约 §4；k = 哈希函数个数，m = 位数组大小）：
  | 方法     | best | avg  | worst | space | 备注                            |
  |----------|------|------|-------|-------|---------------------------------|
  | insert   | O(k) | O(k) | O(k)  | O(m)  | k 次哈希 + k 位置 1             |
  | contains | O(k) | O(k) | O(k)  | O(1)  | k 次哈希 + k 位检查             |
  | size     | O(1) | O(1) | O(1)  | O(1)  | _count 字段                     |
  | empty    | O(1) | O(1) | O(1)  | O(1)  |                                 |
  | clear    | O(1) | O(m) | O(m)  | O(1)  | 位数组清零 O(m)                  |

引用语义（契约 §3 Python 条目）：
  Python 对象默认引用语义：赋值（b = a）为别名，不复制；深拷贝须显式
  copy.deepcopy(a)。

契约：spec/containers/bloomfilter.md @ spec_version 1（SPEC_ID 见类内常量）。
"""

from collections.abc import Iterator
from typing import ClassVar

_BIT_SIZE: int = 256    # 位数组大小（实现内部选择，契约不指定）
_HASH_K: int = 3       # 哈希函数个数 k（实现内部选择，契约不指定）
_HASH_SEED: int = 0x9E3779B9  # 黄金比率常数（第二哈希的种子，实现内部选择）


class BloomFilter:
    """布隆过滤器（概率性集合，只增不删，幂等置位，contains 含假阳性）。

    规范顺序恒为空（assert_items = []，不存储元素）；无 error 用例（insert 幂等
    不查重）；错误码见 spec/errors.json（本结构无抛错方法）。
    """

    SPEC_ID: ClassVar[str] = "dslib.bloomfilter@1"

    def __init__(self) -> None:
        """构造空布隆过滤器（全零位数组），不接受参数（契约 §3）。"""
        self._bits: bytearray = bytearray(_BIT_SIZE // 8)  # 位数组（byte 为单位）
        self._count: int = 0  # insert 操作总次数（含幂等重复，§1 size 语义）

    def _positions(self, e: int) -> list[int]:
        """计算 e 的 k 个哈希位位置（实现内部，非公开 API）。

        双哈希法：h1 = abs(hash(e)) % m，h2 = abs(hash(e * seed)) % m，
        第 i 个位置 = (h1 + i * h2) % m（i = 0..k-1）。双哈希保证 k 个位置
        分布均匀，且对同一 e 确定性一致（无假阴性保证——不变量 1）。
        """
        h1 = abs(hash(e)) % _BIT_SIZE
        h2 = abs(hash(e * _HASH_SEED)) % _BIT_SIZE
        return [(h1 + i * h2) % _BIT_SIZE for i in range(_HASH_K)]

    def _set_bit(self, pos: int) -> None:
        """将位数组第 pos 位置 1（幂等，已为 1 保持 1）。"""
        self._bits[pos // 8] |= 1 << (pos % 8)

    def _get_bit(self, pos: int) -> bool:
        """读取位数组第 pos 位（True = 1，False = 0）。"""
        return bool(self._bits[pos // 8] & (1 << (pos % 8)))

    def insert(self, e: int) -> None:
        """将 e 经 k 个哈希函数映射到位数组的 k 个位置全部置 1（幂等）；count 增 1。

        O(k)。接受任意整数，幂等置位不查重（与 bst/hash 的 KEY_EXISTS 口径不同——
        概率数据结构特性，重复 insert 无副作用）。无抛错路径。
        """
        for pos in self._positions(e):
            self._set_bit(pos)  # 幂等置位（已为 1 保持 1，不变量 2）
        self._count += 1  # insert 操作计数（含重复，§1 size 语义）

    def contains(self, e: int) -> bool:
        """存在性查询，含假阳性语义（契约核心诚实注记）。

        O(k)。e 已 insert → 恒返回 true（无假阴性，不变量 1）；e 未 insert →
        可能返回 true（假阳性——哈希位碰撞）或 false（真阴性）。
        true 不保证元素存在，false 保证元素不存在。空布隆过滤器恒 false（真阴性）。
        无抛错路径（谓词路径不抛错）。
        """
        return all(self._get_bit(pos) for pos in self._positions(e))

    def size(self) -> int:
        """insert 操作总次数（含幂等重复，非精确元素数——§1 size 语义决策）。

        O(1)。诚实注记：此 size 是「操作计数」而非「精确元素数」——布隆过滤器
        无法精确知道有多少不同元素已插入（位数组无法反推）。
        """
        return self._count

    def empty(self) -> bool:
        """空返回真（count == 0），否则假。O(1)。契约 §2 不变量 5。"""
        return self._count == 0

    def clear(self) -> None:
        """位数组全部清零，count == 0（回到全零初始状态）。

        O(m)（位数组清零，契约 §4 #5）。
        """
        for i in range(len(self._bits)):
            self._bits[i] = 0
        self._count = 0

    # ---- 惯用别名（契约 §3.1 别名规则：不进入矩阵等价测试的核心断言） ----
    # 注：布隆过滤器不可迭代（不存储元素，无元素序列——契约 §5），不提供 __iter__。

    def __len__(self) -> int:
        """惯用别名：len(bf) == bf.size()（§3.1，非矩阵规范方法）。"""
        return self._count
