# frozen_string_literal: true

# Ds::SparseMatrix —— 稀疏矩阵（三元组顺序表），dslib 五语言实现之 Ruby 版。
#
# 契约：spec/containers/sparsematrix.md @ spec_version 1（SPEC_ID 见类内常量）。
#
# 教材对应（契约 §1）：
#   - 严蔚敏《数据结构（C 语言版）》§5.3 矩阵的压缩存储——§5.3.2 稀疏矩阵
#     （TSMatrix 三元组顺序表：行号/列号/值按行序为主序存放非零元）。
#   - 王道《数据结构考研复习指导》第 5 章数组和广义表：5.2 矩阵的压缩存储
#     ——5.2.2 稀疏矩阵的压缩存储（三元组表）。
#
# 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
#   教材 TSMatrix 三元组的行号/列号为 1-based（1 ≤ i ≤ mu、1 ≤ j ≤ nu），
#   本库一律 0-based：row/col 只要求非负（本版无形状上界，契约 §2 #3）。
#   使用教材例题时行号/列号须整体减一。
#
# 裁剪决策注记（契约 §1「词表缺口与裁剪决策」）：
#   - 按位观测按「一维展开下标」处理：get_at(i) 读三元组顺序表第 i 个非零元
#     （i ∈ [0, nnz-1]）；二维封装 get_at(i, j) 双下标语义待词表扩展提案；
#   - 不设形状参数（rows/cols）：本版一律无参构造，行/列号只要求非负，矩阵
#     形状由内容隐含（教学口径：行数 = 最大行号+1、列数 = 最大列号+1）；
#   - 导入靠 append/insert_at 逐三元组构建，读出靠 size/get_at 只读观测；
#   - 转置等矩阵算法待 M6 算法函数库词表提案，本版不提供；
#   - 值域：三元组值为非零整数（零元隐含不存——稀疏矩阵表示法的根本约定）。
#
# 三元组的承载（任务单 DOD：Triple 用 Struct 且成员名避开 next）：
#   Triple = Struct.new(:row, :col, :value)——成员名 row/col/value 全部
#   避开 Ruby 关键字/内建陷阱（next 是循环跳转关键字，M1 的 LinkList::Node
#   用 succ 替代 next 已立先例；本类无指针链，直接取 row/col/value 语义名，
#   与 cpp/include/ds/sparsematrix.hpp 的 struct Triple 一一对应）。
#   Struct 生成的 == 逐成员比较（Comparable 语义），与契约 §4 #6 contains
#   「row、col、value 三者皆等」的语义恰好一致。
#
# 复杂度表（契约 §4；「移动项数」即三元组顺序表的搬移代价）：
#   | 方法       | best | avg  | worst | space | 备注                                        |
#   |------------|------|------|-------|-------|---------------------------------------------|
#   | get_at     | O(1) | O(1) | O(1)  | O(1)  | 下标直接寻址（顺序存储独有优势）            |
#   | set_at     | O(1) | O(1) | O(1)  | O(1)  | 邻居比较方案（与前后邻居各比较一次）        |
#   | insert_at  | O(1) | O(n) | O(n)  | O(1)  | 移动 size-i 项；i==size 时 0 次移动         |
#   | remove_at  | O(1) | O(n) | O(n)  | O(1)  | 移动 size-1-i 项                            |
#   | append     | O(1) | O(1) | O(1)  | O(1)  | 表尾 O(1) 校验 + Array 均摊扩容             |
#   | contains   | O(1) | O(n) | O(n)  | O(1)  | 顺序扫描（三元组三者皆等的比较）           |
#   | size       | O(1) | O(1) | O(1)  | O(1)  | 返回 nnz（非 rows*cols，见方法注释）       |
#   | empty      | O(1) | O(1) | O(1)  | O(1)  |                                             |
#   | clear      | O(1) | O(n) | O(n)  | O(1)  | Array#clear 逐项释放 O(n)                   |
#
# 引用语义（契约 §3 Ruby 条目）：
#   Ds::SparseMatrix.new 返回引用语义对象；赋值（b = a）为别名，不复制；深拷
#   贝由使用方自行 Marshal / dup（本版不提供专用 clone 方法）。
#
# 方法级错误约定（契约 §4，逐方法）：
#   - get_at(i)：只读返回第 i 项三元组（Triple）。i < 0 抛 ArgumentError
#     （dslib.INVALID）；i > size-1 抛 RuntimeError（dslib.BOUNDS）。
#   - set_at(i, e)：第 i 项被 e 替换，size 不变。下标非法同 get_at；e 非法
#     （非三元组 / 负坐标 / 零值 / 破坏字典序）抛 INVALID。
#   - insert_at(i, e)：e 成为第 i 项，原 [i, size-1] 右移一位，size 增 1
#     （i==size 等价 append——但 e 仍须合法且严格大于表尾）。i > size 抛
#     BOUNDS；i < 0 或 e 非法抛 INVALID。
#   - remove_at(i)：移除第 i 项并返回被移除三元组，size 减 1。i < 0 抛
#     INVALID，其余越界（含空表任何 i）抛 BOUNDS。
#   - append(e)：e 成为新表尾，size 增 1。e 非法（坐标为负 / 零值 / 不严格
#     大于表尾即乱序或重复）抛 INVALID——契约 §7 要求的三类矩阵特有 INVALID。
#   - contains(e)：三者皆等则真；空表恒假，无错误路径。
#   全部变更路径先检查后变更（fail before mutate，契约 §2 不变量 5）。
module Ds
  # 稀疏矩阵（三元组顺序表）。规范顺序为 (row, col) 字典序严格递增
  # （行序为主序，契约 §5）；错误码见 spec/errors.json。
  class SparseMatrix
    include Enumerable

    # 与矩阵文件头 spec_version 对账的版本标识（契约 §6 / FORMAT.md §5）。
    SPEC_ID = "dslib.sparsematrix@1"

    # 三元组（教材 TSMatrix 的 Triple 对应物）：row 行号、col 列号（皆
    # 0-based、非负）、value 非零元值。Struct 生成的 == / eql? 逐成员比较，
    # 恰为 contains 的「三者皆等」语义；成员名避开 next 等关键字陷阱。
    Triple = Struct.new(:row, :col, :value)

    # 构造全零矩阵（空三元组表，契约 §3：一律无参构造，与矩阵工厂模式对齐；
    # 初始三元组用 append/insert_at 逐个构建）。
    def initialize
      @items = []
    end

    # 只读返回三元组顺序表第 i 项（一维展开下标，契约 §1 裁剪口径）。
    # O(1)。负数抛 INVALID、越界抛 BOUNDS。
    def get_at(i)
      check_index(i)
      @items[i]
    end

    # 第 i 项三元组被 e 替换，size 不变。O(1)（邻居比较方案：与前后邻居
    # 各比较一次即 O(1)，契约 §4 #2 如实注明）。下标非法同 get_at；e 非法
    # 或替换后破坏字典序抛 INVALID。
    def set_at(i, e)
      check_index(i)
      check_triple(e)
      if i.positive? && !less_rc(@items[i - 1], e)
        raise ArgumentError, "dslib.INVALID: triple out of lexicographic order in SparseMatrix"
      end
      if i < @items.length - 1 && !less_rc(e, @items[i + 1])
        raise ArgumentError, "dslib.INVALID: triple out of lexicographic order in SparseMatrix"
      end
      @items[i] = e
      nil
    end

    # e 成为三元组表第 i 项，原 [i, size-1] 各右移一位，size 增 1。
    # O(1)/O(n)/O(n)：移动 size-i 项。i > size 抛 BOUNDS；i < 0 或 e 非法
    # （负坐标/零值/乱序或重复）抛 INVALID。
    def insert_at(i, e)
      check_insert_index(i)
      check_triple(e)
      if i.positive? && !less_rc(@items[i - 1], e)
        raise ArgumentError, "dslib.INVALID: triple out of lexicographic order in SparseMatrix"
      end
      if i < @items.length && !less_rc(e, @items[i])
        raise ArgumentError, "dslib.INVALID: triple out of lexicographic order in SparseMatrix"
      end
      @items.insert(i, e)
      nil
    end

    # 移除第 i 项三元组并返回被移除三元组，size 减 1。O(1)/O(n)/O(n)。
    # i 合法 [0, size-1]；负数 INVALID、其余越界（含空表任何 i）BOUNDS。
    def remove_at(i)
      check_index(i)
      @items.delete_at(i)
    end

    # 表尾追加：e 成为新表尾，size 增 1。O(1)（表尾 O(1) 校验 + 均摊扩容）。
    # e 非法（坐标为负/零值/不严格大于表尾即乱序或重复）抛 INVALID——
    # 三类矩阵特有 INVALID（契约 §7）。与 insert_at(size, e) 在 e 合法时
    # 语义等价（契约 §4 补充约定）。
    def append(e)
      check_triple(e)
      if !@items.empty? && !less_rc(@items.last, e)
        raise ArgumentError,
              "dslib.INVALID: triple not strictly after the last one in SparseMatrix"
      end
      @items.push(e)
      nil
    end

    # 表中存在与 e 完全相等（row、col、value 三者皆等）的三元组返回真，
    # 否则假；空表恒假。O(n) 顺序扫描（Struct#== 逐成员比较）。
    def contains(e)
      @items.include?(e)
    end

    # 非零元个数 nnz。O(1)。注意：返回的是三元组表长（教材矩阵「元素个数」
    # = rows*cols 不在此——本版无形状状态，两个「个数」的区分即三元组表的
    # 根本约定，契约 §4 #7）。
    def size
      @items.length
    end

    # 全零矩阵（非零元个数为 0）返回真，否则假。O(1)。
    def empty
      @items.empty?
    end

    # 清空全部三元组，size == 0（本版无形状状态，无形状可清）。O(n)。
    def clear
      @items.clear
      nil
    end

    # 只读迭代（Enumerable 入口）：按规范顺序（(row, col) 字典序严格递增，
    # 契约 §5）逐三元组交给块并返回 self；不暴露可变内部状态。
    def each
      @items.each { |e| yield e }
      self
    end

    private

    # (row, col) 字典序比较（契约 §2 不变量 2 的排列依据）：先比行号、
    # 同行再比列号。供 set_at/insert_at/append 的邻域校验共用（单一事实源，
    # 对照 C++ 版 less_rc）。
    def less_rc(a, b)
      a.row != b.row ? a.row < b.row : a.col < b.col
    end

    # 读/写/删的下标前置检查（合法 [0, size-1]）：负数 INVALID、越界 BOUNDS。
    def check_index(i)
      if i.negative?
        raise ArgumentError, "dslib.INVALID: negative index #{i}"
      end
      return unless i >= @items.length

      raise RuntimeError,
            "dslib.BOUNDS: index #{i} out of range (size #{@items.length})"
    end

    # 插入的下标前置检查（合法 [0, size]，i==size 即表尾追加）。
    def check_insert_index(i)
      if i.negative?
        raise ArgumentError, "dslib.INVALID: negative index #{i}"
      end
      return unless i > @items.length

      raise RuntimeError,
            "dslib.BOUNDS: index #{i} out of range (size #{@items.length})"
    end

    # 三元组内容合法性的前置检查（契约 §2 不变量 3）：必须为 Triple 且坐标
    # 非负、value != 0（零元隐含不存）。字典序与无重复的位置相关性由各调用
    # 点对邻居比较，无法在此静态判定。
    def check_triple(e)
      return if e.is_a?(Triple) && e.row.is_a?(Integer) && e.col.is_a?(Integer) &&
                e.value.is_a?(Integer) && !e.row.negative? && !e.col.negative? &&
                !e.value.zero?

      raise ArgumentError,
            "dslib.INVALID: triple must be [row, col, value] with " \
            "non-negative coordinates and non-zero value in SparseMatrix"
    end
  end
end
