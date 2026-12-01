# frozen_string_literal: true

# Ds::Deque —— 双端队列（double-ended queue），dslib 五语言实现之 Ruby 版。
#
# 契约：spec/containers/deque.md @ spec_version 1（SPEC_ID 见类内常量）。
#
# 教材对应（契约 §1）：
#   - 严蔚敏《数据结构（C 语言版）》§3.4 队列（双端队列为队列的拓展形态，
#     对照阅读其队列定义与受限讨论）。
#   - 王道《数据结构考研复习指导》第 3 章栈和队列，3.2 队列（双端队列/受限
#     双端队列考点，约 P64 起）。
#
# 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
#   教材伪码为 1-based 下标，本库一律 0-based。双端队列无下标类公开操作，
#   本条体现为内部载体一律 0-based（本实现内部即首尾两端）。
#
# 复杂度表（契约 §4；两端操作均摊 O(1)）：
#   | 方法       | best | avg  | worst | space | 备注                        |
#   |------------|------|------|-------|-------|-----------------------------|
#   | push_front | O(1) | O(n) | O(n)  | O(1)  | unshift 整体后移 O(n)      |
#   | push_back  | O(1) | O(1) | O(n)  | O(1)  | 尾端追加，均摊 O(1)         |
#   | pop_front  | O(1) | O(n) | O(n)  | O(1)  | shift 整体前移 O(n)        |
#   | pop_back   | O(1) | O(1) | O(1)  | O(1)  | 尾端弹出，严格 O(1)         |
#   | size       | O(1) | O(1) | O(1)  | O(1)  |                            |
#   | empty      | O(1) | O(1) | O(1)  | O(1)  |                            |
#   | clear      | O(1) | O(n) | O(n)  | O(1)  | Array#clear 逐元素释放 O(n) |
#
#   注：本表如实标注 Array#unshift/#shift 的 O(n) 搬移（见「载体与教学取舍」）
#   ——avg O(n) 与契约 §4「O(1)（顺序实现按均摊）」的承诺差一档，为本版
#   明示接受的教学取舍（下详），未来可换双哨兵双向链载体兑现严格两端 O(1)
#   （对照 r/R/deque_class.R 的双向链载体）。
#
# 存储载体与教学取舍（契约 §1：载体是实现细节，本实现选顺序存储 = Array）：
#   内部用 Array 作顺序载体，规范顺序 = 数组正序（头→尾）：push_back/pop_back
#   对应数组尾端（均摊/严格 O(1)）；push_front/pop_front 对应 unshift/shift
#   （数组整体搬移 O(n)）。
#   Array#unshift/#shift 的 O(n) 问题与本版取舍（任务单 §3 注记的明示项）：
#     - Ruby Array 头端插入/删除需把全部元素后移/前移（对比 push/pop 的
#       尾端 O(1)），Ruby 3+ 的 shift 已做内部优化（多次 shift 摊薄搬移），
#       但按最坏情形如实标注 O(n)；
#     - 本版**接受** Array 载体的 O(n) 头端：教学重点是「双端队列的行为
#       语义」（两端进出、规范顺序头→尾），载体代价在复杂度表如实标注即可
#       ——契约的行为断言（矩阵）不测性能，五语言行为一致性优先；
#     - 严格两端 O(1) 的载体是双哨兵双向链（对照同库 DoublyLinkList），留作
#       未来载体升级（行为契约零改动即可替换——「行为契约不依赖载体」原则
#       的正向收益示范）。
#
# 两端只读观测的边界裁定（契约 §4：本版不提供 front/back 只读观测方法）：
#   头端语义通过 pop_front 返回值承载，尾端语义通过 pop_back 返回值承载；
#   测试矩阵中观测两端元素一律用「push 后立即 pop」观测法。
#
# 引用语义（契约 §3 Ruby 条目）：
#   Ds::Deque.new 返回引用语义对象；赋值（b = a）为别名，不复制；深拷贝由
#   使用方自行 Marshal / dup（本版不提供专用 clone 方法）。
module Ds
  # 双端队列。规范顺序为头→尾（push_back 次序视角，契约 §5）；错误码见
  # spec/errors.json。
  class Deque
    include Enumerable

    # 与矩阵文件头 spec_version 对账的版本标识（契约 §6 / FORMAT.md §5）。
    SPEC_ID = "dslib.deque@1"

    # 构造空队列（契约 §3：不接受参数，本版不提供容量参数）。
    def initialize
      @items = []
    end

    # 头端压入：e 成为规范顺序第一个元素，size 增 1。
    #
    # Array#unshift 整体后移 O(n)（教学取舍：本版接受，见文件头「载体与
    # 教学取舍」）。无错误路径（契约 §4 #1）。
    def push_front(e)
      @items.unshift(e)
      nil
    end

    # 尾端压入：e 成为规范顺序最后一个元素，size 增 1。均摊 O(1)。
    # 无错误路径（契约 §4 #2）。
    def push_back(e)
      @items.push(e)
      nil
    end

    # 移除头端元素并返回被移除元素（规范顺序第一个），size 减 1。
    #
    # Array#shift 整体前移 O(n)（教学取舍同 push_front）。
    # 前置条件：队列非空；空队列抛 RuntimeError，消息含 "dslib.EMPTY"
    # （errors.json 的 ruby 列）。先检查后变更（fail before mutate）。
    def pop_front
      check_nonempty("pop_front")
      @items.shift
    end

    # 移除尾端元素并返回被移除元素（规范顺序最后一个），size 减 1。O(1)。
    #
    # 前置条件：队列非空；空队列抛 RuntimeError（dslib.EMPTY）。
    # 先检查后变更（fail before mutate）。
    def pop_back
      check_nonempty("pop_back")
      @items.pop
    end

    # 元素个数。O(1)。契约 §2 不变量 1 的直接对应物（载体长度）。
    def size
      @items.length
    end

    # 空返回真，否则假。O(1)。契约 §2 不变量 3。
    def empty
      @items.empty?
    end

    # 清空全部元素，size == 0。O(n)（Array#clear 逐元素释放，契约 §4 #7）。
    def clear
      @items.clear
      nil
    end

    # 只读迭代（Enumerable 入口）：按规范顺序（头→尾，契约 §5）逐元素交给块
    # 并返回 self；不暴露可变内部状态。
    def each
      @items.each { |e| yield e }
      self
    end

    private

    # 空队列前置检查（pop_front/pop_back 共用）：抛 RuntimeError（dslib.EMPTY）。
    def check_nonempty(op)
      return unless @items.empty?
      raise RuntimeError, "dslib.EMPTY: #{op} from empty deque"
    end
  end
end
