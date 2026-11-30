# frozen_string_literal: true

# Ds::SeqList —— 顺序表（sequentially stored list），dslib 五语言实现之 Ruby 版。
#
# 契约：spec/containers/seqlist.md @ spec_version 1（SPEC_ID 见类内常量）。
#
# 教材对应（契约 §1）：
#   - 严蔚敏《数据结构（C 语言版）》§2.2 线性表的顺序表示和实现（顺序表定义、
#     InsertList/DeleteList 伪码、移动元素代价分析）。
#   - 王道《数据结构考研复习指导》第 2 章线性表，2.2 顺序表（约 P38 起）：
#     按位插入/删除、按值查找（LocateElem）。
#
# 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
#   教材伪码为 1-based 下标（第 i 个元素的下标 i），本库一律 0-based：合法读/
#   写/删下标为 [0, size-1]，插入合法下标为 [0, size]（i==size 即尾插）。
#
# 复杂度表（契约 §4；动态数组倍增扩容下 append 均摊 O(1)）：
#   | 方法       | best | avg  | worst  | space | 备注                                 |
#   |------------|------|------|--------|-------|--------------------------------------|
#   | get_at     | O(1) | O(1) | O(1)   | O(1)  | 下标随机访问（顺序表独有优势）       |
#   | set_at     | O(1) | O(1) | O(1)   | O(1)  |                                      |
#   | insert_at  | O(1) | O(n) | O(n)   | O(1)  | avg/worst 移动 size-i 个元素         |
#   | remove_at  | O(1) | O(n) | O(n)   | O(1)  | 移动 size-1-i 个元素                 |
#   | append     | O(1) | O(1) | O(n)   | O(1)  | best/avg 为均摊；单次扩容最坏 O(n)   |
#   | contains   | O(1) | O(n) | O(n)   | O(1)  | 顺序扫描（LocateElem 谓词化）        |
#   | size       | O(1) | O(1) | O(1)   | O(1)  |                                      |
#   | empty      | O(1) | O(1) | O(1)   | O(1)  |                                      |
#   | clear      | O(1) | O(n) | O(n)   | O(1)  | Array#clear 逐元素释放 O(n)          |
#
# 存储载体（契约 §1：载体是实现细节，本实现选动态数组）：
#   内部用 Array 作顺序载体（Ruby Array 即动态数组）；扩容策略是 Ruby 内建
#   Array 的实现细节，本文件只依赖「append 均摊 O(1)」的承诺（契约 §4 #5）。
#
# 引用语义（契约 §3 Ruby 条目）：
#   Ds::SeqList.new 返回引用语义对象；赋值（b = a）为别名，不复制；深拷贝由
#   使用方自行 Marshal / dup（本版不提供专用 clone 方法）。
#
# 方法级错误约定（契约 §4，逐方法）：
#   - get_at(i)：只读返回下标 i 的元素。i < 0 抛 ArgumentError（dslib.INVALID）；
#     i > size-1 抛 RuntimeError（dslib.BOUNDS）。
#   - set_at(i, e)：下标 i 的元素被 e 替换，size 不变。错误同 get_at。
#   - insert_at(i, e)：e 成为新下标 i 的元素，原 [i, size-1] 右移一位，
#     size 增 1（i==size 等价尾插）。i < 0 抛 INVALID；i > size 抛 BOUNDS。
#   - remove_at(i)：移除下标 i 的元素并返回被移除元素，size 减 1。i < 0 抛
#     INVALID，其余越界（含空表任何 i）抛 BOUNDS。
#   - append(e)：尾插，均摊 O(1)，无错误路径。
#   - contains(e)：按值查找谓词化，空表恒假，无错误路径。
#   所有下标方法先检查后变更（fail before mutate，契约 §2 不变量 4）。
module Ds
  # 顺序表。规范顺序为下标正序 0..size-1（契约 §5）；错误码见 spec/errors.json。
  class SeqList
    include Enumerable

    # 与矩阵文件头 spec_version 对账的版本标识（契约 §6 / FORMAT.md §5）。
    SPEC_ID = "dslib.seqlist@1"

    # 构造空表（契约 §3：不接受参数，本版不提供容量参数）。
    def initialize
      @items = []
    end

    # 只读返回下标 i 的元素。O(1)。负数抛 INVALID、越界抛 BOUNDS。
    def get_at(i)
      check_index(i)
      @items[i]
    end

    # 下标 i 的元素被 e 替换，size 不变。O(1)。错误同 get_at。
    def set_at(i, e)
      check_index(i)
      @items[i] = e
      nil
    end

    # e 成为新下标 i 的元素，右移原 [i, size-1]，size 增 1。i 合法 [0, size]。
    def insert_at(i, e)
      check_insert_index(i)
      @items.insert(i, e)
      nil
    end

    # 移除下标 i 的元素并返回被移除元素，size 减 1。i 合法 [0, size-1]。
    def remove_at(i)
      check_index(i)
      @items.delete_at(i)
    end

    # e 成为新末尾元素，size 增 1。均摊 O(1)；无错误路径（契约 §4 #5）。
    def append(e)
      @items.push(e)
      nil
    end

    # 按值查找（LocateElem 谓词化）：存在等值元素返回真，空表恒假。O(n)。
    def contains(e)
      @items.include?(e)
    end

    # 元素个数。O(1)。契约 §2 不变量 1 的直接对应物（载体长度）。
    def size
      @items.length
    end

    # 空返回真，否则假。O(1)。契约 §2 不变量 3。
    def empty
      @items.empty?
    end

    # 清空全部元素，size == 0。O(n)（Array#clear 逐元素释放，契约 §4 #9）。
    def clear
      @items.clear
      nil
    end

    # 只读迭代（Enumerable 入口）：按规范顺序（下标 0..size-1，契约 §5）逐元素
    # 交给块并返回 self；不暴露可变内部状态。
    def each
      @items.each { |e| yield e }
      self
    end

    private

    # 读/写/删的下标前置检查（合法 [0, size-1]）：负数 INVALID、越界 BOUNDS。
    def check_index(i)
      if i.negative?
        raise ArgumentError, "dslib.INVALID: negative index #{i}"
      end
      return unless i >= @items.length

      raise RuntimeError,
            "dslib.BOUNDS: index #{i} out of range (size #{@items.length})"
    end

    # 插入的下标前置检查（合法 [0, size]，i==size 即尾插）：负数 INVALID、
    # 越界 BOUNDS。
    def check_insert_index(i)
      if i.negative?
        raise ArgumentError, "dslib.INVALID: negative index #{i}"
      end
      return unless i > @items.length

      raise RuntimeError,
            "dslib.BOUNDS: index #{i} out of range (size #{@items.length})"
    end
  end
end
