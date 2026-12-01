# frozen_string_literal: true

# bloomfilter 测试：spec/tests/bloomfilter.json 矩阵逐 case 转写 + 契约附加用例。
#
# 覆盖（契约 §7）：
#   - 矩阵 case 1~7：空布隆过滤器构造（contains 恒 false）、单元素 insert、
#     成体系多元素 insert（无假阴性）、幂等 insert（size 每次增 1）、clear
#     后可继续 insert、大数组 contains 全 true；
#   - 本结构无 error 用例（无抛错方法，§4）；
#   - SPEC_ID 对账（开发文档 §3.4）；
#   - 引用语义（Marshal 深拷贝）；
#   - 无假阴性不变量白盒校验（契约 §2 不变量 1）；
#   - 幂等置位不变量（契约 §2 不变量 2）。
#
# 矩阵文件头对账（spec/tests/bloomfilter.json：{"adt":"bloomfilter","spec_version":1}）。

require "minitest/autorun"
require_relative "../lib/ds"

# 矩阵 case 1~7 转写。
class BloomFilterMatrixTest < Minitest::Test
  # case 1：空布隆过滤器构造（contains 恒 false）。
  def test_case_1_empty
    bf = Ds::BloomFilter.new
    assert_equal 0, bf.size
    assert bf.empty
    refute bf.contains(7)
  end

  # case 2：单元素 insert（size=1, contains(e)=true 无假阴性）。
  def test_case_2_single_insert
    bf = Ds::BloomFilter.new
    bf.insert(5)
    assert_equal 1, bf.size
    assert bf.contains(5)
    refute bf.empty
  end

  # case 3：成体系多元素 insert（size 对账 + 逐元素 contains true）。
  def test_case_3_multiple_inserts
    bf = Ds::BloomFilter.new
    [5, 3, 8, 1].each { |e| bf.insert(e) }
    assert_equal 4, bf.size
    assert bf.contains(5)
    assert bf.contains(3)
    assert bf.contains(8)
    assert bf.contains(1)
  end

  # case 4：幂等 insert（同元素多次 insert：size 每次增 1，contains 恒 true）。
  def test_case_4_idempotent_insert
    bf = Ds::BloomFilter.new
    bf.insert(7)
    bf.insert(7)
    bf.insert(7)
    assert_equal 3, bf.size
    assert bf.contains(7)
  end

  # case 5：多元素 insert + contains 全 true。
  def test_case_5_multiple_contains
    bf = Ds::BloomFilter.new
    [10, 20, 30].each { |e| bf.insert(e) }
    assert bf.contains(10)
    assert bf.contains(20)
    assert bf.contains(30)
  end

  # case 6：clear 后可继续 insert。
  def test_case_6_clear_then_insert
    bf = Ds::BloomFilter.new
    bf.insert(5)
    bf.insert(3)
    bf.clear
    assert_equal 0, bf.size
    assert bf.empty
    bf.insert(7)
    assert_equal 1, bf.size
    assert bf.contains(7)
  end

  # case 7：大数组 insert（size=5 + 逐元素 contains true + empty false）。
  def test_case_7_large_insert
    bf = Ds::BloomFilter.new
    [1, 2, 3, 4, 5].each { |e| bf.insert(e) }
    assert_equal 5, bf.size
    assert bf.contains(1)
    assert bf.contains(2)
    assert bf.contains(3)
    assert bf.contains(4)
    assert bf.contains(5)
    refute bf.empty
  end
end

# SPEC_ID 对账（契约 §6）。
class BloomFilterSpecIdTest < Minitest::Test
  def test_spec_id
    assert_equal "dslib.bloomfilter@1", Ds::BloomFilter::SPEC_ID
  end
end

# 契约附加用例：无假阴性不变量 / 幂等置位 / 引用语义。
class BloomFilterAdditionalTest < Minitest::Test
  # 无假阴性不变量（契约 §2 不变量 1）：对任意已 insert 元素 e，contains(e)
  # 恒返回 true。大规模随机测试。
  def test_no_false_negatives
    bf = Ds::BloomFilter.new
    elements = (1..100).to_a
    elements.each { |e| bf.insert(e) }
    elements.each { |e| assert bf.contains(e), "false negative for #{e}" }
  end

  # 幂等置位不变量（契约 §2 不变量 2）：同一元素多次 insert，contains 不变。
  def test_idempotent_insert_preserves_contains
    bf = Ds::BloomFilter.new
    bf.insert(42)
    first = bf.contains(42)
    10.times { bf.insert(42) }
    assert_equal first, bf.contains(42)
    assert_equal 11, bf.size # size = insert 操作次数（含幂等重复）
  end

  # 引用语义：b = a 为别名；Marshal 深拷贝独立。
  def test_reference_semantics
    a = Ds::BloomFilter.new
    a.insert(1)
    b = a
    b.insert(2)
    assert_equal 2, a.size
    assert_same a, b

    c = Marshal.load(Marshal.dump(a))
    c.insert(3)
    assert_equal 2, a.size
    assert_equal 3, c.size
  end

  # 空布隆过滤器 contains 恒 false（无位置 1，真阴性——契约 §2 不变量 5）。
  def test_empty_contains_always_false
    bf = Ds::BloomFilter.new
    [0, 1, 42, 100, -1, 999].each { |e| refute bf.contains(e) }
  end

  # clear 后 contains 恒 false（回到全零状态）。
  def test_clear_resets_contains
    bf = Ds::BloomFilter.new
    [1, 2, 3].each { |e| bf.insert(e) }
    bf.clear
    [1, 2, 3].each { |e| refute bf.contains(e) }
  end
end
