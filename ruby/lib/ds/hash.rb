# frozen_string_literal: true

# Ds::Hash —— 哈希表（链地址法 separate chaining），dslib 实现之 Ruby 版。
#
# 注意：本类名为 Ds::Hash，与 Ruby 标准库 Hash 同名但位于 Ds 命名空间下，
# 不冲突——使用方须写 Ds::Hash.new（非 Hash.new）。
#
# 契约：spec/containers/hash.md @ spec_version 1（SPEC_ID 见类内常量）。
#
# 教材对应（契约 §1）：
#   - 严蔚敏《数据结构（C 语言版）》§9.3 哈希表（构造方法、链地址法与开放
#     定址法、查找分析）。
#   - 王道《数据结构考研复习指导》第 7 章查找：7.4 散列表（7.4.3 处理冲突
#     的方法）。
#
# 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
#   教材伪码为 1-based，本库内部 0-based；哈希函数、桶数为实现细节。
#
# **链地址法决策（契约 §1）**：本版定死为链地址法——erase 语义清晰（从桶
# 链表摘除，无墓碑问题），不依赖装填因子严格维护。
#
# **insert / find 语义设计决策（契约 §1）**：
#   - insert(e) = 哈希 e 到桶 h(e)，链入桶链表尾部；e 已存在抛 KEY_EXISTS；
#   - find(e) = 哈希到桶，在桶链表查找，命中返回 e，否则抛 NOT_FOUND；
#   - 纯键集 key-only（与 bst 同口径）。
#
# **assert_items 快照口径（契约 §5）**：插入序——按 insert 调用次序排列。
#   erase 后保持剩余键的原始插入相对序（不重排）。实现用 @order 数组维护
#   插入序记录（与桶数组并行）。
#
# 载体（桶数组 + 链表，契约 §1：实现细节）：@buckets 为桶数组（每桶为键
# 数组/链表），@order 为插入序数组（assert_items 快照口径）。桶数定死为
# 16（实现选择，不影响跨语言一致性——插入序快照不依赖桶数/哈希函数）。
#
# 复杂度表（契约 §4）：
#   | 方法     | best | avg  | worst | space | 备注                                |
#   |----------|------|------|-------|-------|-------------------------------------|
#   | insert   | O(1) | O(1) | O(n)  | O(1)  | 哈希 + 链表尾插                     |
#   | erase    | O(1) | O(1) | O(n)  | O(1)  | 哈希 + 链表扫描摘除                |
#   | find     | O(1) | O(1) | O(n)  | O(1)  |                                     |
#   | contains | O(1) | O(1) | O(n)  | O(1)  |                                     |
#   | size     | O(1) | O(1) | O(1)  | O(1)  | @size 计数字段                     |
#   | empty    | O(1) | O(1) | O(1)  | O(1)  |                                     |
#   | clear    | O(1) | O(n) | O(n)  | O(1)  | 桶数组 + 插入序数组清空            |
#
# 引用语义（契约 §3 Ruby 条目）：Ds::Hash.new 返回引用语义对象；赋值为别名；
#   深拷贝由使用方自行 Marshal。
#
# 方法级错误约定（契约 §4，errors.json ruby 列）：
#   - insert(e)：键已存在抛 RuntimeError（dslib.KEY_EXISTS，fail before mutate）。
#   - erase(e)：空或键不存在抛 KeyError（dslib.NOT_FOUND）。
#   - find(e)：空或键不存在抛 KeyError（dslib.NOT_FOUND）。
#   - contains(e)：空恒假，无错误路径。
module Ds
  # 哈希表（链地址法）。规范顺序为插入序（契约 §5）；错误码见
  # spec/errors.json。
  class Hash
    include Enumerable

    # 与矩阵文件头 spec_version 对账的版本标识（契约 §6 / FORMAT.md §5）。
    SPEC_ID = "dslib.hash@1"

    # 桶数（实现选择常数，不影响跨语言一致性——插入序快照不依赖桶数）。
    BUCKET_COUNT = 16

    # 构造空哈希表（契约 §3：不接受参数；本版不提供按桶数构造重载）。
    def initialize
      @buckets = Array.new(BUCKET_COUNT) { [] }
      @order = []
      @size = 0
    end

    # 插入键 e：哈希到桶 h(e)，链入桶链表尾部 + 插入序数组尾部。size 增 1。
    # 键已存在抛 RuntimeError（dslib.KEY_EXISTS，fail before mutate）。O(1) avg。
    def insert(e)
      raise RuntimeError, "dslib.KEY_EXISTS: key #{e} already exists in Hash" if contains(e)

      @buckets[bucket_index(e)] << e
      @order << e
      @size += 1
      nil
    end

    # 按键删除：哈希到桶 h(e)，在桶链表中找到 e 并摘除；插入序数组中 e 移除
    #（保持剩余键原始插入相对序，不变量 5）。size 减 1。
    # 空或键不存在抛 KeyError（dslib.NOT_FOUND，fail before mutate）。O(1) avg。
    def erase(e)
      idx = bucket_index(e)
      bucket = @buckets[idx]
      pos = bucket.index(e)
      raise KeyError, "dslib.NOT_FOUND: key #{e} not found in Hash" if pos.nil?

      bucket.delete_at(pos)
      @order.delete(e)
      @size -= 1
      nil
    end

    # 只读查找：哈希到桶，在桶链表查找，命中返回 e（key-only），否则抛
    # KeyError（dslib.NOT_FOUND）。O(1) avg。不改状态。
    def find(e)
      idx = bucket_index(e)
      bucket = @buckets[idx]
      raise KeyError, "dslib.NOT_FOUND: key #{e} not found in Hash" unless bucket.include?(e)

      e
    end

    # 谓词：存在键 e 返回真，否则假；空哈希表恒假。O(1) avg。无错误路径。
    def contains(e)
      @buckets[bucket_index(e)].include?(e)
    end

    # 键个数。O(1)。
    def size
      @size
    end

    # 空返回真，否则假。O(1)。
    def empty
      @size.zero?
    end

    # 清空全部桶 + 插入序数组，size == 0。O(n)。
    def clear
      @buckets = Array.new(BUCKET_COUNT) { [] }
      @order.clear
      @size = 0
      nil
    end

    # 只读迭代（Enumerable 入口）：按插入序（契约 §5 规范顺序）逐键交给块
    # 并返回 self。不暴露可变内部状态。
    def each
      @order.each { |e| yield e }
      self
    end

    private

    # 哈希函数：e 的 Ruby Integer#hash 取模桶数（实现选择，不影响跨语言一致
    # 性——插入序快照不依赖哈希函数）。
    def bucket_index(e)
      e.hash.abs % BUCKET_COUNT
    end
  end
end
