# frozen_string_literal: true

# Ds::DoublyLinkList —— 双向链表（doubly linked list, 带头结点），
# dslib 五语言实现之 Ruby 版。
#
# 契约：spec/containers/doublylinklist.md @ spec_version 1（SPEC_ID 见类内常量）。
#
# 教材对应（契约 §1）：
#   - 严蔚敏《数据结构（C 语言版）》§2.3 线性表的链式表示和实现——双向链表
#     小节（带头结点、prior/next 双向指针及插入/删除指针修改顺序）。
#   - 王道《数据结构考研复习指导》第 2 章线性表——双链表小节：带头结点双链表
#     的建立、插入（p->next->prior = s 等四步指针操作）与删除。
#
# 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
#   教材伪码为 1-based 下标，本库一律 0-based：合法读/写/删下标为
#   [0, size-1]，插入合法下标为 [0, size]（i==size 即尾插）。
#
# 复杂度表（契约 §4：上界承诺与 linklist 契约一致；双向性是实现自由度）：
#   | 方法       | best | avg  | worst | space | 备注                                     |
#   |------------|------|------|-------|-------|------------------------------------------|
#   | get_at     | O(1) | O(n) | O(n)  | O(1)  | 本实现头/尾两端就近走，尾端下标实际 O(1) |
#   | set_at     | O(1) | O(n) | O(n)  | O(1)  | 同上（尾端下标实际 O(1)，上界仍 O(n)）   |
#   | insert_at  | O(1) | O(n) | O(n)  | O(1)  | 定位 O(n) + 改链 O(1)；i==0/i==size O(1) |
#   | remove_at  | O(1) | O(n) | O(n)  | O(1)  | 同上                                     |
#   | append     | O(1) | O(1) | O(1)  | O(1)  | 持尾哨兵，严格 O(1)（与单链表差异点）   |
#   | size       | O(1) | O(1) | O(1)  | O(1)  | 维护 @size 字段                          |
#   | empty      | O(1) | O(1) | O(1)  | O(1)  |                                          |
#   | clear      | O(n) | O(n) | O(n)  | O(1)  | 逐结点解除链接                           |
#   | contains   | O(1) | O(n) | O(n)  | O(1)  | any? 经 each 沿链顺序比较                 |
#
# 存储载体（契约 §1：载体为实现细节，本实现为双哨兵双向循环链表）：
#   头/尾两个哨兵结点不存数据；空表即头尾哨兵互指，任意结点满足
#   「后继的 prev 即本结点」（双向对称性，契约 §2 不变量 2）。双哨兵消灭
#   教材版头/尾操作与空表插入的边界特判：任意「待操作位置」的前驱/后继
#   恒存在，insert_at/remove_at 不需要「是否为空/是否到尾」的 if 分支。
#   头/尾两端就近行走使尾端下标操作实际 O(1)（契约 §4 补充约定允许，
#   上界不变）。
#   结点后继字段命名 succ 而非 next：Ruby 的 next 是关键字（循环跳转），
#   结构体成员取名 next 会在赋值位置被误解析为局部变量赋值，教学库规避之。
#
# 引用语义（契约 §3 Ruby 条目）：
#   Ds::DoublyLinkList.new 返回引用语义对象；赋值（b = a）为别名，不复制；
#   深拷贝由使用方自行 Marshal / dup（本版不提供专用 clone 方法）。
#
# 方法级错误约定（契约 §4，与 linklist 契约逐条同义）：
#   - get_at(i) / set_at(i, e)：合法 i ∈ [0, size-1]；i < 0 抛 ArgumentError
#     （dslib.INVALID），越界抛 RuntimeError（dslib.BOUNDS）。
#   - insert_at(i, e)：合法 i ∈ [0, size]（i==size 等价尾插，实现即复用
#     insert_at(size, e)）；负数 INVALID、越界（i > size）BOUNDS。
#   - remove_at(i)：合法 i ∈ [0, size-1]；负数 INVALID，其余越界（含空表任何
#     i）BOUNDS。
#   所有下标方法先检查后变更（fail before mutate，契约 §2 不变量 4）。
#   改链四步（教材插入指针操作的 Ruby 对应）：
#   node.prev = succ.prev; node.succ = succ; succ.prev.succ = node; succ.prev = node。
#   改链两步（教材删除指针操作的 Ruby 对应）：
#   node.prev.succ = node.succ; node.succ.prev = node.prev。
#
# 类内方法注（教学注释汇总于文件头，控制类体行数对齐 rubocop 门禁）：
#   - SPEC_ID：与矩阵文件头 spec_version 对账（契约 §6 / FORMAT.md §5）。
#   - Node：内部结点（data + prev + succ），非公开 API；Ruby 实例变量即
#     引用，prev/succ 存对方引用——C++ 双向指针的教学对应物。
#   - initialize：头/尾哨兵互指成空环（对称性构造即成立）。
#   - insert_at(i, e)：i == @size 走尾哨兵接线（即 append 复用的路径）；
#     否则两端就近定位到下标 i 结点，在其前接线。
#   - remove_at(i)：两步摘链（见「改链两步」）。
#   - append(e)：即 insert_at(@size, e) 的复用（双哨兵下尾插无特判，
#     严格 O(1)——双链表持尾的契约承诺）。
#   - contains：any?（Enumerable 派生，经 each 沿链顺序比较，O(n)）。
#   - each：Enumerable 入口，按规范顺序（头→尾，契约 §5）只读产出，
#     不暴露结点/prev/succ 指针。
#   - private node_at(i)：两端就近定位——前半段从头哨兵沿 succ 走 i 步，
#     后半段从尾哨兵沿 prev 回走 size-i 步（尾端下标实际 O(1)）。
#   - private check_index(i, limit)：下标前置检查（读/写/删传 limit=@size，
#     插入传 limit=@size+1）；负数 INVALID、达限 BOUNDS。
module Ds
  # 带头结点双向循环链表。规范顺序为下标正序（头→尾）；错误码见 spec/errors.json。
  class DoublyLinkList
    include Enumerable

    SPEC_ID = "dslib.doublylinklist@1"

    Node = Struct.new(:data, :prev, :succ)

    def initialize
      @head = Node.new(nil, nil, nil)   # 头哨兵：不存数据
      @tail = Node.new(nil, nil, nil)   # 尾哨兵：不存数据
      @head.succ = @tail
      @head.prev = @tail
      @tail.prev = @head
      @tail.succ = @head
      @size = 0
    end

    def get_at(i)
      check_index(i, @size)
      node_at(i).data
    end

    def set_at(i, e)
      check_index(i, @size)
      node_at(i).data = e
    end

    def insert_at(i, e)
      check_index(i, @size + 1)
      succ = i == @size ? @tail : node_at(i)
      node = Node.new(e, succ.prev, succ)
      succ.prev.succ = node
      succ.prev = node
      @size += 1
    end

    def remove_at(i)
      check_index(i, @size)
      node = node_at(i)
      node.prev.succ = node.succ
      node.succ.prev = node.prev
      @size -= 1
      node.data
    end

    def append(e)
      insert_at(@size, e)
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
      @head.succ = @tail
      @head.prev = @tail
      @tail.prev = @head
      @tail.succ = @head
      @size = 0
    end

    def each
      p = @head.succ
      until p.equal?(@tail)
        yield p.data
        p = p.succ
      end
      self
    end

    private

    def node_at(i)
      if i < @size / 2
        p = @head.succ
        i.times { p = p.succ }
        p
      else
        p = @tail
        (@size - i).times { p = p.prev }
        p
      end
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
