# frozen_string_literal: true

# Ds::SkipList —— 跳表（Skip List），dslib 实现之 Ruby 版。
#
# 契约：spec/containers/skiplist.md @ spec_version 1（SPEC_ID 见类内常量）。
#
# 教材对应（契约 §1）：
#   - 严蔚敏《数据结构（C 语言版）》不覆盖跳表——以王道/教材外补充为核准口径。
#   - 王道《数据结构考研复习指导》跳表属教材外补充（概率有序结构）。
#     408 考纲无要求，本结构属 M5 教材外补充定位。
#
# 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
#   教材伪码为 1-based（如有），本库内部 0-based；存储载体为实现细节。
#
# **insert / find / min / max 语义设计决策（契约 §1）**：
#   - insert(e) = 在底层有序链表正确位置插入 e + 概率多层索引提升；
#   - find(e) = 从最高层下降查找，命中返回 e（key-only）；
#   - min/max = 底层链表头/尾结点（最左/最右键）。
#
# **概率层数的跨语言一致性（契约 §1 关键决策）**：
#   索引层数由随机数决定，跨语言不一致 → assert_items 快照口径为**底层有序
#   链表升序**（不依赖索引层），跨语言一致。矩阵只用 assert_items + assert_size，
#   不用 assert_preorder 等（跳表非树结构）。
#
# 载体（多层链表 + 前进指针数组，契约 §1：实现细节）：结点 Struct(key +
# forward 数组，forward[k] 指向本层下一结点）；头结点为哨兵。底层 L0 为
# 完整有序链表。随机层数用抛硬币（p=1/2）。
#
# 复杂度表（契约 §4）：
#   | 方法     | best | avg      | worst | space  | 备注                          |
#   |----------|------|----------|-------|--------|-------------------------------|
#   | insert   | O(1) | O(log n) | O(n)  | O(log n)| 概率平衡                    |
#   | erase    | O(1) | O(log n) | O(n)  | O(1)   |                               |
#   | find     | O(1) | O(log n) | O(n)  | O(1)   |                               |
#   | contains | O(1) | O(log n) | O(n)  | O(1)   |                               |
#   | min      | O(1) | O(1)     | O(1)  | O(1)   | 头结点后继                   |
#   | max      | O(1) | O(log n) | O(n)  | O(1)   |                               |
#   | size     | O(1) | O(1)     | O(1)  | O(1)   |                               |
#   | empty    | O(1) | O(1)     | O(1)  | O(1)   |                               |
#   | clear    | O(1) | O(n)     | O(n)  | O(1)   |                               |
#
# 引用语义（契约 §3 Ruby 条目）：Ds::SkipList.new 返回引用语义对象；赋值为
#   别名；深拷贝由使用方自行 Marshal。
#
# 方法级错误约定（契约 §4，errors.json ruby 列）：
#   - insert(e)：键已存在抛 RuntimeError（dslib.KEY_EXISTS，fail before mutate）。
#   - erase(e)：空或键不存在抛 KeyError（dslib.NOT_FOUND）。
#   - find(e)：空或键不存在抛 KeyError（dslib.NOT_FOUND）。
#   - min/max：空跳表抛 RuntimeError（dslib.EMPTY）。
module Ds
  # 跳表（概率有序结构）。规范顺序为升序（底层有序链表顺序，契约 §5）；
  # 错误码见 spec/errors.json。
  class SkipList
    include Enumerable

    # 与矩阵文件头 spec_version 对账的版本标识（契约 §6 / FORMAT.md §5）。
    SPEC_ID = "dslib.skiplist@1"

    # 最大层数上限（实现选择常数，不影响 assert_items 升序快照）。
    MAX_LEVEL = 32

    # 结点（key + forward 数组，forward[k] 指向第 k 层下一结点）。
    Node = Struct.new(:key, :forward)

    # 构造空跳表（仅头结点，头结点 forward 数组全 nil）。契约 §3：不接受参数。
    def initialize
      @head = Node.new(nil, Array.new(MAX_LEVEL, nil))
      @level = 0 # 当前最高索引层（0 = 仅底层 L0）
      @size = 0
    end

    # 插入键 e：在底层有序链表正确位置插入 + 概率多层索引提升。size 增 1。
    # 键已存在抛 RuntimeError（dslib.KEY_EXISTS，fail before mutate）。O(log n) avg。
    def insert(e)
      update = Array.new(MAX_LEVEL, @head)
      cur = @head
      (0..@level).reverse_each do |i|
        cur = cur.forward[i] while !cur.forward[i].nil? && cur.forward[i].key < e
        update[i] = cur
      end
      nxt = cur.forward[0]
      raise RuntimeError, "dslib.KEY_EXISTS: key #{e} already exists in SkipList" if !nxt.nil? && nxt.key == e

      lvl = random_level
      @level = lvl if lvl > @level
      node = Node.new(e, Array.new(MAX_LEVEL, nil))
      (0..lvl).each do |i|
        node.forward[i] = update[i].forward[i]
        update[i].forward[i] = node
      end
      @size += 1
      nil
    end

    # 按键删除：从最高层下降定位，逐层摘除键为 e 的结点。size 减 1。
    # 空或键不存在抛 KeyError（dslib.NOT_FOUND，fail before mutate）。O(log n) avg。
    def erase(e)
      update = Array.new(MAX_LEVEL, @head)
      cur = @head
      (0..@level).reverse_each do |i|
        cur = cur.forward[i] while !cur.forward[i].nil? && cur.forward[i].key < e
        update[i] = cur
      end
      target = cur.forward[0]
      raise KeyError, "dslib.NOT_FOUND: key #{e} not found in SkipList" if target.nil? || target.key != e

      (0..@level).each do |i|
        break if update[i].forward[i].nil? || !update[i].forward[i].equal?(target)

        update[i].forward[i] = target.forward[i]
      end
      # 降低 @level：若顶层已空则下降
      @level -= 1 while @level > 0 && @head.forward[@level].nil?
      @size -= 1
      nil
    end

    # 只读查找：从最高层下降查找 e，命中返回 e（key-only），否则抛 KeyError
    #（dslib.NOT_FOUND）。O(log n) avg。不改状态。
    def find(e)
      node = find_node(e)
      raise KeyError, "dslib.NOT_FOUND: key #{e} not found in SkipList" if node.nil?

      e
    end

    # 谓词：存在键 e 返回真，否则假；空跳表恒假。O(log n) avg。无错误路径。
    def contains(e)
      !find_node(e).nil?
    end

    # 只读最小键（底层链表头结点的后继）。O(1)。空跳表抛 RuntimeError
    #（dslib.EMPTY）。
    def min
      raise RuntimeError, "dslib.EMPTY: min from empty SkipList" if @head.forward[0].nil?

      @head.forward[0].key
    end

    # 只读最大键（底层链表尾结点）。O(log n) avg。空跳表抛 RuntimeError
    #（dslib.EMPTY）。
    def max
      raise RuntimeError, "dslib.EMPTY: max from empty SkipList" if @head.forward[0].nil?

      cur = @head
      (0..@level).reverse_each do |i|
        cur = cur.forward[i] while !cur.forward[i].nil?
      end
      cur.key
    end

    # 键个数。O(1)。
    def size
      @size
    end

    # 空返回真，否则假。O(1)。
    def empty
      @size.zero?
    end

    # 清空全部结点（回到仅头结点的空跳表状态），size == 0。O(n)。
    def clear
      @head = Node.new(nil, Array.new(MAX_LEVEL, nil))
      @level = 0
      @size = 0
      nil
    end

    # 只读迭代（Enumerable 入口）：按升序（底层有序链表顺序，契约 §5）逐键
    # 交给块并返回 self。不暴露可变内部状态。
    def each
      cur = @head.forward[0]
      until cur.nil?
        yield cur.key
        cur = cur.forward[0]
      end
      self
    end

    private

    # 查找键为 e 的结点（只读，底层入口经多层索引加速）。返回 Node 或 nil。
    def find_node(e)
      cur = @head
      (0..@level).reverse_each do |i|
        cur = cur.forward[i] while !cur.forward[i].nil? && cur.forward[i].key < e
      end
      nxt = cur.forward[0]
      return nil if nxt.nil? || nxt.key != e

      nxt
    end

    # 随机层数（抛硬币 p=1/2，上限 MAX_LEVEL-1）。跨语言随机数序列不一致
    # 但不影响 assert_items 升序快照（底层链表有序序列唯一确定）。
    def random_level
      lvl = 0
      lvl += 1 while rand < 0.5 && lvl < MAX_LEVEL - 1
      lvl
    end
  end
end
