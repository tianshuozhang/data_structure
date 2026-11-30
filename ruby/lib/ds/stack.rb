# frozen_string_literal: true

# Ds::Stack —— 栈（LIFO 受限线性表），dslib 五语言实现之 Ruby 版。
#
# 契约：spec/containers/stack.md @ spec_version 1（SPEC_ID 见类内常量）。
#
# 教材对应（契约 §1）：
#   - 严蔚敏《数据结构（C 语言版）》§3.1 抽象数据类型栈的定义、§3.2 栈的应用
#     （数制转换 / 括号匹配）、§3.4 队列（对照阅读）。
#   - 王道《数据结构考研复习指导》第 3 章栈和队列，3.1 栈（约 P57 起）：
#     顺序栈与链栈基本操作。
#
# 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
#   教材伪码中栈顶指针采用 1-based 下标（top==0 表示空栈），本库内部一律
#   0-based：栈顶恒为内部序列最后一个元素（下标 size-1），空栈即内部序列
#   长度为 0，不使用教材的 top==0 哨兵约定。
#
# 复杂度表（契约 §4；顺序载体按均摊）：
#   | 方法  | best | avg  | worst | space | 备注                       |
#   |-------|------|------|-------|-------|----------------------------|
#   | push  | O(1) | O(1) | O(1)  | O(1)  | 顺序实现按均摊（扩容摊薄） |
#   | pop   | O(1) | O(1) | O(1)  | O(1)  |                            |
#   | top   | O(1) | O(1) | O(1)  | O(1)  |                            |
#   | size  | O(1) | O(1) | O(1)  | O(1)  |                            |
#   | empty | O(1) | O(1) | O(1)  | O(1)  |                            |
#   | clear | O(1) | O(n) | O(n)  | O(1)  | Array#clear 逐元素释放 O(n) |
#
# 存储载体（契约 §1：载体是实现细节，本实现选顺序存储）：
#   内部用 Array 作顺序载体（Ruby Array 即动态数组），栈底在数组头、栈顶在
#   数组尾——这是「顺序栈」的标准教学形制（教材 §3.1 顺序栈的 Ruby 对应物）；
#   push/pop 对应数组尾端操作，均摊 O(1)。
#
# 引用语义（契约 §3 Ruby 条目）：
#   Ds::Stack.new 返回引用语义对象；赋值（b = a）为别名，不复制；深拷贝由
#   使用方自行 Marshal / dup（本版不提供专用 clone 方法）。
module Ds
  # 栈（LIFO）。规范顺序为栈底→栈顶（契约 §5）；错误码见 spec/errors.json。
  class Stack
    include Enumerable

    # 与矩阵文件头 spec_version 对账的版本标识（契约 §6 / FORMAT.md §5）。
    SPEC_ID = "dslib.stack@1"

    # 构造空栈（契约 §3：不接受参数，本版不提供容量参数）。
    def initialize
      @items = []
    end

    # 压栈：e 成为新栈顶，size 增 1。均摊 O(1)。无错误路径（契约 §4 #1）。
    def push(e)
      @items.push(e)
      nil
    end

    # 出栈：移除栈顶元素并返回被移除元素，size 减 1。O(1)。
    #
    # 前置条件：栈非空；空栈抛 RuntimeError，消息含 "dslib.EMPTY"
    # （errors.json 的 ruby 列）。先检查后变更（fail before mutate）。
    def pop
      raise RuntimeError, "dslib.EMPTY: pop from empty stack" if @items.empty?
      @items.pop
    end

    # 只读返回栈顶元素，不改状态。O(1)。空栈抛 RuntimeError（dslib.EMPTY）。
    def top
      raise RuntimeError, "dslib.EMPTY: top from empty stack" if @items.empty?
      @items.last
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

    # 只读迭代（Enumerable 入口）：按规范顺序（栈底→栈顶，契约 §5）逐元素
    # 交给块并返回 self；不暴露可变内部状态（each 之后栈内容不变）。
    # include Enumerable 后，map / to_a / include? 等派生方法共享该顺序。
    def each
      @items.each { |e| yield e }
      self
    end
  end
end
