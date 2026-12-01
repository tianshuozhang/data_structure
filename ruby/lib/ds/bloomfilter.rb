# frozen_string_literal: true

# Ds::BloomFilter —— 布隆过滤器（Bloom Filter），dslib 实现之 Ruby 版。
#
# 契约：spec/containers/bloomfilter.md @ spec_version 1（SPEC_ID 见类内常量）。
#
# 教材对应（契约 §1）：
#   - 严蔚敏《数据结构（C 语言版）》不覆盖布隆过滤器——以教材外补充为核准
#     口径。
#   - 王道《数据结构考研复习指导》布隆过滤器属教材外补充（概率数据结构）。
#     408 考纲无要求，本结构属 M5 教材外补充定位。
#
# **裁剪决策注记（契约 §1）**：
#   - erase 不提供（标准布隆过滤器不支持删除，需计数变体，§6 登记）；
#   - find 不提供（布隆过滤器不存储元素本身，无法返回，§6 登记）；
#   - min/max 不适用（无序结构）；
#   - 本版只承载「插入（置位）+ 存在性查询（含假阳性）」最小子集。
#
# **insert / contains / size 语义设计决策（契约 §1）**：
#   - insert(e) = 幂等置位（k 个哈希位全部置 1，不查重，不抛 KEY_EXISTS）；
#   - contains(e) = 存在性查询，**含假阳性**（已 insert 恒 true 无假阴性，
#     未 insert 可能 true 假阳性或 false 真阴性）；
#   - size = insert 操作总次数（含幂等重复，非精确元素数）。
#
# **assert_items 快照口径（契约 §5）**：恒为空数组 []（布隆过滤器不存储元素
# 本身）。矩阵中 assert_items 仅用于空容器初始化对账。
#
# 载体（位数组 + 多哈希函数，契约 §1：实现细节）：@bits 为位数组（用
# Integer 数组按位存储或 Ruby Integer 位运算），@count 为 insert 操作计数。
# 哈希函数个数 k=3，位数组大小 m=256（实现选择常数——跨语言一致性靠
# 「已 insert 元素 contains 恒 true（无假阴性）」保证，不靠哈希函数选择）。
#
# 复杂度表（契约 §4；k = 哈希函数个数，m = 位数组大小）：
#   | 方法     | best | avg | worst | space | 备注                          |
#   |----------|------|-----|-------|-------|-------------------------------|
#   | insert   | O(k) | O(k)| O(k)  | O(m)  | k 个哈希位置 1               |
#   | contains | O(k) | O(k)| O(k)  | O(1)  | k 个哈希位检查               |
#   | size     | O(1) | O(1)| O(1)  | O(1)  | @count 操作计数              |
#   | empty    | O(1) | O(1)| O(1)  | O(1)  |                               |
#   | clear    | O(1) | O(m)| O(m)  | O(1)  | 位数组清零                   |
#
# 引用语义（契约 §3 Ruby 条目）：Ds::BloomFilter.new 返回引用语义对象；赋值
#   为别名；深拷贝由使用方自行 Marshal。
#
# 方法级错误约定（契约 §4）：
#   - insert(e)：无错误路径（幂等置位不查重，对任意整数不抛错）。
#   - contains(e)：无错误路径（谓词不抛错）。
#   - size/empty/clear：无错误路径。
module Ds
  # 布隆过滤器（概率数据结构）。规范顺序不适用（assert_items 恒为 []，契约
  # §5）；无错误码（无抛错方法）。
  class BloomFilter
    # 不 include Enumerable：不可迭代（不存储元素，无元素序列可遍历，契约 §5）。

    # 与矩阵文件头 spec_version 对账的版本标识（契约 §6 / FORMAT.md §5）。
    SPEC_ID = "dslib.bloomfilter@1"

    # 位数组大小（实现选择常数）。
    BIT_SIZE = 256

    # 哈希函数个数（实现选择常数）。
    HASH_COUNT = 3

    # 构造空布隆过滤器（全零位数组）。契约 §3：不接受参数。
    def initialize
      @bits = Array.new(BIT_SIZE, false)
      @count = 0
    end

    # 插入元素 e：经 k 个哈希函数映射到位数组的 k 个位置，全部置 1（幂等，
    # 已为 1 的位保持 1）。size（操作计数）增 1。无错误路径。O(k)。
    def insert(e)
      hash_positions(e).each { |pos| @bits[pos] = true }
      @count += 1
      nil
    end

    # 存在性查询（含假阳性语义，契约 §4 核心诚实注记）：
    # e 已 insert → 恒返回 true（无假阴性，布隆过滤器核心保证）；
    # e 未 insert → 可能 true（假阳性）或 false（真阴性）。
    # 空布隆过滤器对任意 e 恒 false（无位置 1）。O(k)。无错误路径。
    def contains(e)
      hash_positions(e).all? { |pos| @bits[pos] }
    end

    # insert 操作总次数（含幂等重复，§1 size 语义决策——非精确元素数）。O(1)。
    def size
      @count
    end

    # 空（size == 0）返回真，否则假。O(1)。
    def empty
      @count.zero?
    end

    # 清零位数组 + 操作计数归 0（回到全零初始状态）。O(m)。
    def clear
      @bits = Array.new(BIT_SIZE, false)
      @count = 0
      nil
    end

    private

    # k 个哈希函数的位位置（实现选择：基于 Ruby Integer#hash 的多轮混合）。
    # 跨语言哈希函数不一致，但无假阴性保证靠「insert 时 k 位全置 1，contains
    # 检查 k 位全为 1」——只要 insert 与 contains 用同一哈希函数即可。
    def hash_positions(e)
      base = e.hash
      (0...HASH_COUNT).map do |i|
        # 多轮混合：第 i 个哈希函数 = (base ^ (i * 2654435761)) % BIT_SIZE
        #（Knuth 乘法哈希常数，实现选择，不保证跨语言一致——假阳性率跨语言
        # 不一致，但无假阴性保证一致）。
        ((base ^ (i * 2654435761)).abs) % BIT_SIZE
      end
    end
  end
end
