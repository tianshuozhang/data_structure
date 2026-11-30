# frozen_string_literal: true

# Ds::LinkList —— 单链表（singly linked list），dslib 五语言实现之 Ruby 版。
#
# 契约：spec/containers/linklist.md @ spec_version 1（SPEC_ID 见类内常量）。
#
# 教材对应（契约 §1）：
#   - 严蔚敏《数据结构（C 语言版）》§2.3 线性表的链式表示和实现（单链表：
#     GetElem / ListInsert / ListDelete / 头插法与尾插法建表）。
#   - 王道《数据结构考研复习指导》第 2 章线性表，2.3 线性表的链式表示
#     （单链表基本操作、带头结点单链表）。
#
# 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
#   教材伪码为 1-based 下标，本库一律 0-based：合法读/写/删下标为
#   [0, size-1]，插入合法下标为 [0, size]（i==size 即尾插）。
#
# 复杂度表（契约 §4；与 seqlist 的唯一契约级差异：定位靠遍历，改链 O(1)）：
#   | 方法       | best | avg  | worst | space | 备注                                      |
#   |------------|------|------|-------|-------|-------------------------------------------|
#   | get_at     | O(1) | O(n) | O(n)  | O(1)  | 定位须沿链遍历 i 步                       |
#   | set_at     | O(1) | O(n) | O(n)  | O(1)  | 定位遍历后原位改写                        |
#   | insert_at  | O(1) | O(n) | O(n)  | O(1)  | i==0 头插 best O(1)；定位 O(n)+改链 O(1)  |
#   | remove_at  | O(1) | O(n) | O(n)  | O(1)  | i==0 best O(1)；定位 O(n)+改链 O(1)      |
#   | append     | O(1) | O(1) | O(1)  | O(1)  | 维护尾指针缓存（实现细节不外泄）          |
#   | size       | O(1) | O(1) | O(1)  | O(1)  | 维护 @size 字段（契约 §4 #6 要求 O(1)）   |
#   | empty      | O(1) | O(1) | O(1)  | O(1)  |                                           |
#   | clear      | O(n) | O(n) | O(n)  | O(1)  | 逐结点解除链接                            |
#   | contains   | O(1) | O(n) | O(n)  | O(1)  | any? 经 each 沿链顺序比较                 |
#
# 存储载体（契约 §1：载体为实现细节——为何不用 Array 而手写链）：
#   本实现用「哑头结点单链」作载体，而不像 seqlist 那样直接用 Array。这是
#   教学目的的刻意选择：链表的价值正在于「插入/删除只改指针、不搬移元素」
#   与「离散结点动态分配」这两点，只有亲手维护结点间的引用才能展示（Ruby 的
#   局部变量/实例变量本身就是引用，恰好是 C++ 指针的教学对应物）。若用
#   Array 载体，这两点全被 Array#insert 的整体搬移掩盖，链表教学就不成立了
#   ——Array 版本即 seqlist，两载体对照恰是「同一行为契约、不同存储代价」
#   的教材论点（契约 §4 两复杂度表的差异）。
#   结点后继字段命名 succ 而非 next：Ruby 的 next 是关键字（循环跳转），
#   结构体成员取名 next 会在赋值位置被误解析为局部变量赋值，教学库规避之。
#
# 引用语义（契约 §3 Ruby 条目）：
#   Ds::LinkList.new 返回引用语义对象；赋值（b = a）为别名，不复制；深拷贝由
#   使用方自行 Marshal / dup（本版不提供专用 clone 方法）。
#
# 方法级错误约定（契约 §4，与 seqlist 契约逐条同义）：
#   - get_at(i) / set_at(i, e)：合法 i ∈ [0, size-1]；i < 0 抛 ArgumentError
#     （dslib.INVALID），越界抛 RuntimeError（dslib.BOUNDS）。
#   - insert_at(i, e)：合法 i ∈ [0, size]（i==size 等价尾插）；负数 INVALID、
#     越界（i > size）BOUNDS。
#   - remove_at(i)：合法 i ∈ [0, size-1]；负数 INVALID，其余越界（含空表任何
#     i，空表非独立错误码场景）BOUNDS。
#   所有下标方法先检查后变更（fail before mutate，契约 §2 不变量 4）。
#
# 类内方法注（教学注释汇总于文件头，控制类体行数对齐 rubocop 门禁）：
#   - SPEC_ID：与矩阵文件头 spec_version 对账（契约 §6 / FORMAT.md §5）。
#   - Node：内部结点（data + succ），非公开 API；Ruby 实例变量即引用，
#     Node#succ 即 C++ 结点 next 指针的教学对应物。
#   - initialize：@head 哑头结点（不存数据，消灭头插特判）；@tail 尾指针缓存
#     （append 严格 O(1)）；@size 规模字段。
#   - insert_at / remove_at：改链 O(1)；尾插推进 / 删尾回退 @tail 缓存（内联
#     注释标出）。
#   - append：尾指针缓存直接接线，严格 O(1)。
#   - contains：any?（Enumerable 派生，经 each 沿链顺序比较，O(n)）。
#   - each：Enumerable 入口，按规范顺序（沿 succ 链，契约 §5）只读产出，
#     不暴露结点/succ 指针。
#   - private node_before(i)：哑头结点起步走 i 步取前驱；循环不变量——
#     走 k 步后 p 是下标 k 的前驱（p.succ 是下标 k 结点）。
#   - private check_index(i, limit)：下标前置检查（读/写/删传 limit=@size，
#     插入传 limit=@size+1）；负数 INVALID、达限 BOUNDS。
module Ds
  # 带头结点单链表。规范顺序为下标正序（沿 succ 链）；错误码见 spec/errors.json。
  class LinkList
    include Enumerable

    SPEC_ID = "dslib.linklist@1"

    Node = Struct.new(:data, :succ)

    def initialize
      @head = Node.new(nil, nil)       # 哑头结点：不存数据，消灭头插特判
      @tail = @head                    # 尾指针缓存：append 严格 O(1)
      @size = 0
    end

    def get_at(i)
      check_index(i, @size)
      node_before(i).succ.data
    end

    def set_at(i, e)
      check_index(i, @size)
      node_before(i).succ.data = e
    end

    def insert_at(i, e)
      check_index(i, @size + 1)
      prev = node_before(i)
      prev.succ = Node.new(e, prev.succ)
      @tail = prev if prev.equal?(@tail)   # 尾插（i == size）：推进尾指针缓存
      @size += 1
    end

    def remove_at(i)
      check_index(i, @size)
      prev = node_before(i)
      node = prev.succ
      prev.succ = node.succ
      @tail = prev if node.equal?(@tail)   # 删的是尾结点：回退尾指针缓存
      @size -= 1
      node.data
    end

    def append(e)
      @tail.succ = Node.new(e, nil)
      @tail = @tail.succ
      @size += 1
    end

    def contains(e)
      any? { |x| x == e }
    end

    def size
      @size
    end

    def empty
      @size.zero?
    end

    def clear
      @head.succ = nil
      @tail = @head
      @size = 0
    end

    def each
      p = @head.succ
      until p.nil?
        yield p.data
        p = p.succ
      end
      self
    end

    private

    def node_before(i)
      p = @head
      i.times { p = p.succ }
      p
    end

    def check_index(i, limit)
      if i.negative?
        raise ArgumentError, "dslib.INVALID: negative index #{i}"
      elsif i >= limit
        raise RuntimeError, "dslib.BOUNDS: index #{i} out of range (size #{@size})"
      end
    end
  end
end
