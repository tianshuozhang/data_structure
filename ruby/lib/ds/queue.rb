# frozen_string_literal: true

# Ds::Queue —— 队列（FIFO 受限线性表），dslib 五语言实现之 Ruby 版。
#
# 契约：spec/containers/queue.md @ spec_version 1（SPEC_ID 见类内常量）。
#
# 教材对应（契约 §1）：
#   - 严蔚敏《数据结构（C 语言版）》§3.4 队列（抽象数据类型队列的定义、
#     链队列与循环队列）。
#   - 王道《数据结构考研复习指导》第 3 章栈和队列，3.2 队列（约 P64 起）：
#     队列的基本操作、循环队列与链式存储。
#
# 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
#   教材伪码（循环队列）为 1-based 下标（front==rear 表示空、牺牲一格判满
#   等哨兵技巧），本库内部一律 0-based，且这些内部技巧不进入行为契约（契约
#   §1）；对外可观测的只有「队头→队尾」的元素序列。
#
# 复杂度表（契约 §4；载体 = Array，均摊如实标注）：
#   | 方法     | best | avg       | worst | space | 备注                                 |
#   |----------|------|-----------|-------|-------|--------------------------------------|
#   | enqueue  | O(1) | O(1)      | O(1)  | O(1)  | 尾端追加（均摊；单次扩容最坏 O(n)）  |
#   | dequeue  | O(1) | O(1) 均摊 | O(n)  | O(1)  | Array#shift（见「载体与教学取舍」）  |
#   | front    | O(1) | O(1)      | O(1)  | O(1)  | Array#first                          |
#   | size     | O(1) | O(1)      | O(1)  | O(1)  | 载体长度                             |
#   | empty    | O(1) | O(1)      | O(1)  | O(1)  |                                      |
#   | clear    | O(1) | O(n)      | O(n)  | O(1)  | Array#clear 逐元素释放 O(n)          |
#
# 存储载体与教学取舍（契约 §1：载体是实现细节，本实现选顺序存储 = Array）：
#   教材 §3.4 讨论两种载体——链队列（头出尾入各 O(1)）与循环队列（取模回绕
#   复用数组空间，判满/判空牺牲一格）。本实现选 Array + Array#shift 作队头
#   出队，取舍理由（三条逐一注明）：
#     - Ruby 的 Array#shift 在 MRI 有「共享数组 + 头指针前移」的内部优化——
#       即教材循环队列「数组头端不搬移」目标的运行时内建版，均摊 O(1)、
#       单次最坏 O(n)（如实标注，与契约 §4 的严格 O(1) 差一档，教学取舍）；
#     - 「头索引」自实现（@head 偏移）的坑：长期不取空的队列会积累已出队的
#       陈旧前缀（无界增长），正确自实现需中段压缩，注释负担超过教学收益，
#       不采用（留作 examples/ 教学赛道）；
#     - 真·循环队列需定容底层数组，与契约 §3「不提供容量参数」冲突，不采用。
#
# 引用语义（契约 §3 Ruby 条目）：
#   Ds::Queue.new 返回引用语义对象；赋值（b = a）为别名，不复制；深拷贝由
#   使用方自行 Marshal / dup（本版不提供专用 clone 方法）。
module Ds
  # 队列（FIFO）。规范顺序为队头→队尾（入队次序，契约 §5）；错误码见 spec/errors.json。
  class Queue
    include Enumerable

    # 与矩阵文件头 spec_version 对账的版本标识（契约 §6 / FORMAT.md §5）。
    SPEC_ID = "dslib.queue@1"

    # 构造空队列（契约 §3：不接受参数，不提供定容循环队列容量参数）。
    def initialize
      @items = []
    end

    # 入队：e 成为新队尾，size 增 1。均摊 O(1)。无错误路径（契约 §4 #1）。
    def enqueue(e)
      @items.push(e)
      nil
    end

    # 出队：移除队头元素并返回被移除元素，size 减 1。均摊 O(1)（文件头取舍）。
    #
    # 前置条件：队列非空；空队列抛 RuntimeError，消息含 "dslib.EMPTY"
    # （errors.json 的 ruby 列）。先检查后变更（fail before mutate）。
    def dequeue
      check_nonempty("dequeue")
      @items.shift
    end

    # 只读返回队头元素，不改状态。O(1)。空队列抛 RuntimeError（dslib.EMPTY）。
    def front
      check_nonempty("front")
      @items.first
    end

    # 元素个数。O(1)。契约 §2 不变量 1 的直接对应物（载体长度）。
    def size
      @items.length
    end

    # 空返回真，否则假。O(1)。契约 §2 不变量 3。
    def empty
      @items.empty?
    end

    # 清空全部元素，size == 0。O(n)（Array#clear 逐元素释放，契约 §4 #6）。
    def clear
      @items.clear
      nil
    end

    # 只读迭代（Enumerable 入口）：按规范顺序（队头→队尾，契约 §5）逐元素
    # 交给块并返回 self；不暴露可变内部状态。
    def each
      @items.each { |e| yield e }
      self
    end

    private

    # 空队列前置检查（dequeue/front 共用）：抛 RuntimeError（dslib.EMPTY）。
    def check_nonempty(op)
      return unless @items.empty?

      raise RuntimeError, "dslib.EMPTY: #{op} from empty queue"
    end
  end
end
