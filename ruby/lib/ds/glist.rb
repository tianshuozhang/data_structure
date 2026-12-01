# frozen_string_literal: true

# Ds::GList —— 广义表（递归定义的容器：元素为原子或子表），dslib 五语言
# 实现之 Ruby 版。
#
# 契约：spec/containers/glist.md @ spec_version 1（SPEC_ID 见类内常量）。
#
# 教材对应（契约 §1）：
#   - 严蔚敏《数据结构（C 语言版）》§5.4 广义表的定义（LS = (a1, …, an)，
#     表头/表尾/长度/深度）、§5.5 广义表的存储表示（头尾链表/扩展线性链表）。
#   - 王道《数据结构考研复习指导》第 5 章数组和广义表：5.3 广义表。
#
# 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
#   教材伪码为 1-based 下标（第 i 个元素记 GetTail^{i-1}(LS) 的表头），
#   本库公开方法一律 0-based：合法读/写/删下标为 [0, size-1]，合法插入下标
#   为 [0, size]（i==0 头插、i==size 尾插）。使用教材例题时下标须整体减一。
#
# 递归结构的表示（任务单 DOD：glist 子表以 Ds::GList 实例入表）：
#   每个顶层元素或为原子（一个整数），或为子表（又一个 Ds::GList 实例）——
#   Ruby 对象即引用，「子表可继续调用 glist 方法」（契约 §4 #1）由返回/
#   传入同一实例直接承载（对照 R 版返回表内 GList 实例本身的同型口径）：
#     - get_at(i)：原子返回整数；子表返回表内那个 GList 实例本身；
#     - insert_at/append/set_at：子表以引用入表（契约 §3 Ruby 条目）；
#     - contains 只对顶层原子生效：e 为 GList 实例时恒返回 false
#       （契约 §4 #6，子表对象不参与相等比较）。
#
# 裁剪决策注记（契约 §1「词表缺口与裁剪决策」）：
#   - 顶层按「元素类型为『原子或子表对象』的线性表」处理：get_at(i) 读第 i
#     个顶层元素；size 即顶层长度（教材「表长」n：只数顶层元素个数，不递归
#     展开——原子计 1、子表整体计 1）；
#   - 表头 GetHead / 表尾 GetTail、深度 depth、递归遍历 traverse、结构相等
#     等方法名均不在 00-naming 词表内，一律不自创，待词表扩展提案（契约 §6）；
#   - 本版原子值域为整数（FORMAT.md §2 白名单）；测试矩阵 ops 的元素参数仅
#     允许整数原子（契约 §4 补充约定）。
#
# 复杂度表（契约 §4；n = 顶层长度）：
#   | 方法       | best | avg  | worst | space | 备注                                  |
#   |------------|------|------|-------|-------|---------------------------------------|
#   | get_at     | O(1) | O(1) | O(1)  | O(1)  | 子表分支返回表内实例本身（不拷贝）    |
#   | set_at     | O(1) | O(1) | O(1)  | O(1)  |                                       |
#   | insert_at  | O(1) | O(n) | O(n)  | O(1)  | 移动 size-i 个元素                    |
#   | remove_at  | O(1) | O(n) | O(n)  | O(1)  | 移动 size-1-i 个元素                  |
#   | append     | O(1) | O(1) | O(n)  | O(1)  | best/avg 按均摊（Array 扩容摊薄）     |
#   | contains   | O(1) | O(n) | O(n)  | O(1)  | 顺序扫描（只比较原子，跳过子表项）    |
#   | size       | O(1) | O(1) | O(1)  | O(1)  | 顶层长度（不递归展开）                |
#   | empty      | O(1) | O(1) | O(1)  | O(1)  |                                       |
#   | clear      | O(1) | O(n) | O(n)  | O(1)  | Array#clear 逐项释放 O(n)             |
#
# 引用语义（契约 §3 Ruby 条目）：
#   Ds::GList.new 返回引用语义对象；赋值（b = a）为别名，不复制；深拷贝由
#   使用方自行 Marshal（**递归**深拷贝，含全部子表；dup 仅浅拷贝——两者
#   差异由本文件注明，契约 §3 原文）；作为元素插入的子表为引用（插入后外部
#   修改子表对象，表内可见）。
#
# 方法级错误约定（契约 §4，逐方法）：
#   - get_at(i)：只读返回第 i 个顶层元素（原子即整数；子表即该 GList 实例）。
#     i < 0 抛 ArgumentError（dslib.INVALID）；i > size-1 抛 RuntimeError
#     （dslib.BOUNDS）。
#   - set_at(i, e)：第 i 个元素被 e 替换，size 不变。下标错误同 get_at；
#     e 非法（非整数原子且非 GList 实例）抛 INVALID。
#   - insert_at(i, e)：e 成为新下标 i 的元素，原 [i, size-1] 右移一位，size
#     增 1（i==size 等价尾插）。i > size 抛 BOUNDS；i < 0 或 e 非法抛 INVALID。
#   - remove_at(i)：移除第 i 个元素并返回被移除元素（原子即整数；子表即该
#     GList 实例），size 减 1。i < 0 抛 INVALID，其余越界（含空表任何 i）
#     抛 BOUNDS。
#   - append(e)：尾插，均摊 O(1)；e 非法抛 INVALID。
#   - contains(e)：只对顶层原子生效；空表恒假，无错误路径。
#   全部变更路径先检查后变更（fail before mutate，契约 §2 不变量 5）。
module Ds
  # 广义表。规范顺序为顶层下标正序（契约 §5）；错误码见 spec/errors.json。
  class GList
    include Enumerable

    # 与矩阵文件头 spec_version 对账的版本标识（契约 §6 / FORMAT.md §5）。
    SPEC_ID = "dslib.glist@1"

    # 构造空表（契约 §3：不接受参数；顶层元素用 append/insert_at 逐个构建，
    # 子表元素先构造子表对象再插入）。
    def initialize
      @items = []
    end

    # 只读返回第 i 个顶层元素：原子返回整数；子表返回表内那个 GList 实例
    # 本身（引用语义，「可继续调用 glist 方法」的直接承载，契约 §4 #1）。
    # O(1)。负数抛 INVALID、越界抛 BOUNDS。
    def get_at(i)
      check_index(i)
      @items[i]
    end

    # 下标 i 的顶层元素被 e 替换，size 不变。O(1)。e 必须为整数原子或
    # GList 实例（非法抛 INVALID）；下标错误同 get_at。
    def set_at(i, e)
      check_index(i)
      check_element(e)
      @items[i] = e
      nil
    end

    # e 成为新下标 i 的顶层元素，右移原 [i, size-1]，size 增 1。
    # i 合法 [0, size]（i==size 即尾插，与 append 等价）；e 为原子或 GList
    # 实例（子表以引用入表）。i > size 抛 BOUNDS；i < 0 或 e 非法抛 INVALID。
    def insert_at(i, e)
      check_insert_index(i)
      check_element(e)
      @items.insert(i, e)
      nil
    end

    # 移除下标 i 的顶层元素并返回被移除元素（原子即整数；子表即该 GList
    # 实例——引用语义下与表内曾持有的同一实例），size 减 1。
    # i 合法 [0, size-1]；负数 INVALID、其余越界（含空表任何 i）BOUNDS。
    def remove_at(i)
      check_index(i)
      @items.delete_at(i)
    end

    # e 成为新末尾顶层元素，size 增 1。均摊 O(1)；e 必须为原子或 GList
    # 实例（非法抛 INVALID，契约 §2 #1「不存在第三种形态」的防御性落地）。
    def append(e)
      check_element(e)
      @items.push(e)
      nil
    end

    # 按值查找（只对顶层原子生效）：顶层元素中存在与 e 相等的原子返回真，
    # 否则假；子表项不参与比较、直接跳过；空表恒假，不抛错（契约 §2 #4）。
    # e 为 GList 实例（子表形态）时恒返回 false——子表对象不参与相等比较
    # （本版不定义结构相等，契约 §4 #6 的子表入参分支）。
    def contains(e)
      return false if e.is_a?(GList)

      @items.any? { |x| !x.is_a?(GList) && x == e }
    end

    # 顶层长度（教材「表长」n 口径：原子与子表各计 1，不递归展开——这是
    # 本契约的明确口径，契约 §4 #7）。O(1)。
    def size
      @items.length
    end

    # 空表返回真，否则假（(()) 不空：顶层有 1 个空子表，契约 §4 #8）。O(1)。
    def empty
      @items.empty?
    end

    # 清空：size == 0，顶层元素全部移除（子表元素整体移除，不递归清空子表
    # 内部——被移除的子表对象按引用语义随外部持有者生死，契约 §4 #9）。
    # O(n)（Array#clear 逐项释放）。
    def clear
      @items.clear
      nil
    end

    # 只读迭代（Enumerable 入口）：按规范顺序（顶层下标正序，契约 §5）逐
    # 顶层元素交给块并返回 self；产出原子整数与子表 GList 实例本身（与
    # get_at 同型口径），不暴露可变内部状态。
    def each
      @items.each { |e| yield e }
      self
    end

    private

    # 元素合法性的统一前置检查（契约 §2 #1「不存在第三种形态」在 Ruby
    # 弱类型上的防御性落地）：e 必须为整数原子或 GList 实例（子表）。
    # 非法（第三种形态：字符串/浮点/nil/数组/普通对象等）抛 INVALID——
    # fail before mutate：非法元素在入口即被拒，表状态不受影响。
    def check_element(e)
      return if e.is_a?(GList)
      return if e.is_a?(Integer)

      raise ArgumentError,
            "dslib.INVALID: element must be an integer atom or a GList in GList"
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

    # 插入的下标前置检查（合法 [0, size]，i==size 即尾插）。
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
