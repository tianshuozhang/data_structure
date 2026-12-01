"""bloomfilter 测试：spec/tests/bloomfilter.json 矩阵逐 case 转写 + 契约附加用例。

覆盖（契约 §7）：
  - 矩阵 case 1~7：空布隆过滤器构造（含 contains 恒 false）、单元素 insert
    （assert_items 恒 []）、多元素 insert（size 对账 + contains 已 insert 元素
    返回 true——无假阴性保证）、幂等 insert（同一元素多次 insert size 每次增 1
    但 contains 恒 true）、clear 后可继续 insert、大数组（5 元素 contains 全 true）；
  - 本结构无 error 用例（无抛错方法，§4）——FORMAT.md §4 门禁为空集；
  - SPEC_ID 对账；引用语义；无假阴性不变量。

布隆过滤器是概率数据结构：contains 有假阳性（true 不保证元素存在），但无假阴性
（已 insert 元素恒返回 true）。assert_items 恒为 []（不存储元素本身）。
矩阵中 contains 的 out 断言仅对「已 insert 元素」记 true（无假阴性保证）。
"""

import copy

import pytest

from dslib.bloomfilter import BloomFilter

ADT = "bloomfilter"
SPEC_VERSION = 1


class TestBloomFilterMatrix:
    """矩阵 case 逐个转写。"""

    def test_case_1_empty(self) -> None:
        """case 1：空布隆过滤器构造 + assert_size/assert_items([]) + empty +
        contains(7) 返回 false（真阴性——空过滤器无位置 1）。"""
        bf = BloomFilter()
        assert bf.size() == 0
        assert bf.empty() is True
        assert bf.contains(7) is False  # 真阴性（空过滤器不假阳性）

    def test_case_2_single_insert(self) -> None:
        """case 2：单元素 insert 5（size=1，assert_items []——不存储元素，
        contains(5) 返回 true——无假阴性保证）。"""
        bf = BloomFilter()
        bf.insert(5)
        assert bf.size() == 1
        assert bf.contains(5) is True  # 无假阴性（已 insert 恒 true）
        assert bf.empty() is False

    def test_case_3_four_inserts(self) -> None:
        """case 3：insert 5,3,8,1（size=4，assert_items []，
        各已 insert 元素 contains 返回 true——无假阴性保证）。"""
        bf = BloomFilter()
        bf.insert(5)
        bf.insert(3)
        bf.insert(8)
        bf.insert(1)
        assert bf.size() == 4
        assert bf.contains(5) is True
        assert bf.contains(3) is True
        assert bf.contains(8) is True
        assert bf.contains(1) is True

    def test_case_4_idempotent_insert(self) -> None:
        """case 4：幂等 insert（同一元素 7 三次 insert：size=3，contains(7) 恒 true
        ——幂等置位不查重，与 bst/hash 的 KEY_EXISTS 行为对照）。"""
        bf = BloomFilter()
        bf.insert(7)
        bf.insert(7)
        bf.insert(7)
        assert bf.size() == 3  # insert 操作计数（含重复）
        assert bf.contains(7) is True  # 幂等置位，contains 恒 true

    def test_case_5_three_inserts_contains(self) -> None:
        """case 5：insert 10,20,30（各已 insert 元素 contains 返回 true）。"""
        bf = BloomFilter()
        bf.insert(10)
        bf.insert(20)
        bf.insert(30)
        assert bf.contains(10) is True
        assert bf.contains(20) is True
        assert bf.contains(30) is True

    def test_case_6_clear_and_reinsert(self) -> None:
        """case 6：clear 后可继续 insert（回到全零状态，size 归 0）。"""
        bf = BloomFilter()
        bf.insert(5)
        bf.insert(3)
        bf.clear()
        assert bf.size() == 0
        assert bf.empty() is True
        bf.insert(7)
        assert bf.size() == 1
        assert bf.contains(7) is True  # 无假阴性

    def test_case_7_five_inserts(self) -> None:
        """case 7：insert 1,2,3,4,5（size=5，各已 insert 元素 contains 返回 true，
        empty 返回 false）。"""
        bf = BloomFilter()
        bf.insert(1)
        bf.insert(2)
        bf.insert(3)
        bf.insert(4)
        bf.insert(5)
        assert bf.size() == 5
        assert bf.contains(1) is True
        assert bf.contains(2) is True
        assert bf.contains(3) is True
        assert bf.contains(4) is True
        assert bf.contains(5) is True
        assert bf.empty() is False


class TestBloomFilterContract:
    """契约附加用例。"""

    def test_spec_id(self) -> None:
        """SPEC_ID 对账（契约 §6）。"""
        assert BloomFilter.SPEC_ID == f"dslib.{ADT}@{SPEC_VERSION}"

    def test_no_false_negative_invariant(self) -> None:
        """契约 §2 不变量 1：对任意已 insert(e) 的元素 e，contains(e) 恒返回 true。

        无假阴性是布隆过滤器的核心保证——反复验证大规模 insert 后的性质。
        """
        bf = BloomFilter()
        inserted: list[int] = []
        for e in range(100):
            bf.insert(e)
            inserted.append(e)
        # 所有已 insert 元素 contains 恒 true（无假阴性）
        for e in inserted:
            assert bf.contains(e) is True, f"false negative on {e}"

    def test_empty_contains_always_false(self) -> None:
        """契约 §2 不变量 5：空布隆过滤器 contains 对任意 e 恒 false（真阴性）。"""
        bf = BloomFilter()
        for e in (-100, -1, 0, 1, 50, 100, 999):
            assert bf.contains(e) is False

    def test_idempotent_insert_size_counts(self) -> None:
        """契约 §2 不变量 2/4：幂等 insert 不改位数组状态，但 size 每次增 1
        （size = insert 操作总次数，含重复——§1 size 语义决策）。"""
        bf = BloomFilter()
        bf.insert(42)
        size_after_1 = bf.size()
        bf.insert(42)  # 幂等置位
        bf.insert(42)  # 幂等置位
        assert bf.size() == size_after_1 + 2  # size 每次增 1（含重复）
        assert bf.contains(42) is True  # 幂等，contains 恒 true

    def test_clear_resets_bits(self) -> None:
        """契约 §4 #5：clear 后位数组全零（contains 回到真阴性状态）。"""
        bf = BloomFilter()
        bf.insert(1)
        bf.insert(2)
        bf.insert(3)
        assert bf.contains(1) is True
        bf.clear()
        # clear 后全零：已 insert 元素也不再 contains（位数组已清零）
        assert bf.contains(1) is False
        assert bf.contains(2) is False
        assert bf.contains(3) is False

    def test_negative_keys(self) -> None:
        """负整数键正常工作（哈希函数 abs(e) % m 处理负数）。"""
        bf = BloomFilter()
        bf.insert(-3)
        bf.insert(-1)
        bf.insert(0)
        assert bf.size() == 3
        assert bf.contains(-3) is True  # 无假阴性
        assert bf.contains(-1) is True
        assert bf.contains(0) is True


class TestBloomFilterReferenceSemantics:
    """引用语义（契约 §3 Python 条目）。"""

    def test_alias_is_reference(self) -> None:
        bf = BloomFilter()
        b = bf
        b.insert(1)
        assert bf.size() == 1
        assert bf is b

    def test_deepcopy_is_independent(self) -> None:
        bf = BloomFilter()
        bf.insert(5)
        bf.insert(3)
        b = copy.deepcopy(bf)
        assert b is not bf
        assert b.size() == 2
        b.insert(8)
        assert bf.size() == 2  # 原对象不受影响
        assert b.size() == 3

    def test_initial_state(self) -> None:
        bf = BloomFilter()
        assert bf.size() == 0
        assert bf.empty() is True
