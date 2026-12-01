# frozen_string_literal: true

# Ds::Str —— 串（元素类型限定为字符的线性表），dslib 五语言实现之 Ruby 版。
#
# 契约：spec/containers/string.md @ spec_version 1（SPEC_ID 见类内常量）。
#
# 教材对应（契约 §1）：
#   - 严蔚敏《数据结构（C 语言版）》§4.1 串类型的定义（串的逻辑结构、基本
#     操作集）、§4.2 串的表示和实现（定长顺序/堆分配/块链——本实现即顺序
#     存储形态）。§4.3 串的模式匹配算法（BF/KMP）不属本容器契约（算法归
#     M6 算法函数库，见裁剪注记）。
#   - 王道《数据结构考研复习指导》第 4 章串：4.1 串的定义和实现、4.2 串的
#     模式匹配。
#
# 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
#   教材伪码为 1-based 下标，本库公开方法一律 0-based：合法读/写/删下标为
#   [0, size-1]，合法插入下标为 [0, size]（i==0 头插、i==size 尾插）。
#
# 类名说明（任务单 DOD / 契约 §1 / §3 五语言分立口径）：类名 Str 而非
#   String——PHP 端 String 为语言保留字，五语言统一 PHP 类名 DsLib\Str，
#   C++/R 版采用同名 Str 保持跨语言类名一致（cpp/include/ds/string.hpp 与
#   r/R/string_class.R 文件头注记）；Ruby 随此口径取 Ds::Str（Ds:: 与 Ruby
#   内建 String 不同名空间本无冲突，取 Str 纯为跨语言类名一致）。矩阵 adt
#   名与 runner 注册键仍为 "string"（spec/tests/string.json 文件名口径）。
#
# 裁剪决策注记（契约 §1「词表缺口与裁剪决策」）：
#   - 方法集裁剪到 00-naming 词表内九方法（get_at/set_at/insert_at/
#     remove_at/append/size/empty/clear/contains），即「字符线性表」全套；
#   - 子串 substr、拼接 concat、串比较 compare、按串定位 index、空白判断等
#     教材串操作无词表对应，一律不自创，待词表扩展提案（契约 §6）；
#   - KMP 匹配（含 BF、next 数组）属 M6 算法函数库范畴（开发文档 §9），
#     本容器不定义任何匹配入口；
#   - 本版不设最大串长上限（区别于教材定长 MAXSTRLEN 截断语义，契约 §2 #5）。
#
# 载体（契约 §1「存储载体是实现细节」/ 契约 §4 补充约定）：
#   元素载体为长度 1 的 String（契约 §4 明文：Ruby 端单字符 string）——与
#   矩阵值域的「短字符串（长度 1 特例）」逐位一一对应，get_at/remove_at
#   返回值即矩阵观测形态，无需转换层。内部用 Array 作顺序载体（Ruby Array
#   即动态数组：一元一字符紧凑存取、append 均摊 O(1)，对应教材 §4.2 堆
#   分配顺序存储）。
#
# 复杂度表（契约 §4；「移动字符个数」即教材按位插入/删除的代价分析对象）：
#   | 方法       | best | avg  | worst | space | 备注                                  |
#   |------------|------|------|-------|-------|---------------------------------------|
#   | get_at     | O(1) | O(1) | O(1)  | O(1)  | 下标直接寻址（顺序存储独有优势）      |
#   | set_at     | O(1) | O(1) | O(1)  | O(1)  |                                       |
#   | insert_at  | O(1) | O(n) | O(n)  | O(1)  | 移动 size-i 个字符；i==size 时 0 移动 |
#   | remove_at  | O(1) | O(n) | O(n)  | O(1)  | 移动 size-1-i 个字符                  |
#   | append     | O(1) | O(1) | O(n)  | O(1)  | best/avg 按均摊（Array 扩容摊薄）     |
#   | contains   | O(1) | O(n) | O(n)  | O(1)  | 顺序扫描（按值定位的谓词化版本）      |
#   | size       | O(1) | O(1) | O(1)  | O(1)  |                                       |
#   | empty      | O(1) | O(1) | O(1)  | O(1)  |                                       |
#   | clear      | O(1) | O(n) | O(n)  | O(1)  | Array#clear 逐元素释放 O(n)            |
#
# 引用语义（契约 §3 Ruby 条目）：
#   Ds::Str.new 返回引用语义对象；赋值（b = a）为别名，不复制；深拷贝由
#   使用方自行 Marshal / dup（本版不提供专用 clone 方法）。
#
# 方法级错误约定（契约 §4，逐方法）：
#   - get_at(i)：只读返回下标 i 的字符。i < 0 抛 ArgumentError
#     （dslib.INVALID）；i > size-1 抛 RuntimeError（dslib.BOUNDS）。
#   - set_at(i, e)：下标 i 的字符被 e 替换，size 不变。e 必须为单个字符
#     （长度 1 的 String），非法抛 ArgumentError（dslib.INVALID）；下标
#     错误同 get_at。
#   - insert_at(i, e)：e 成为新下标 i 的字符，原 [i, size-1] 右移一位，
#     size 增 1（i==size 等价尾插）。i < 0 或 e 非法抛 INVALID；i > size
#     抛 BOUNDS。
#   - remove_at(i)：移除下标 i 的字符并返回被移除字符，size 减 1。i < 0 抛
#     INVALID，其余越界（含空串任何 i）抛 BOUNDS。
#   - append(e)：尾插，均摊 O(1)；e 非法（非单字符）抛 INVALID。
#   - contains(e)：按值查找谓词化，空串恒假，无错误路径（契约 §4 #6）。
#   所有下标方法先检查后变更（fail before mutate，契约 §2 不变量 4）。
module Ds
  # 串（字符线性表）。规范顺序为下标正序（契约 §5）；错误码见 spec/errors.json。
  class Str
    include Enumerable

    # 与矩阵文件头 spec_version 对账的版本标识（契约 §6 / FORMAT.md §5）。
    SPEC_ID = "dslib.string@1"

    # 构造空串（契约 §3：不接受参数，本版不提供带初始串面值的构造重载——
    # 初始内容用 append 逐字符构建）。
    def initialize
      @items = []
    end

    # 只读返回下标 i 的字符（长度 1 的 String）。O(1)。
    # 负数抛 INVALID、越界抛 BOUNDS。
    def get_at(i)
      check_index(i)
      @items[i]
    end

    # 下标 i 的字符被 e 替换，size 不变。O(1)。e 必须单字符；错误同 get_at。
    def set_at(i, e)
      check_index(i)
      check_char(e)
      @items[i] = e
      nil
    end

    # e 成为新下标 i 的字符，右移原 [i, size-1]，size 增 1。i 合法 [0, size]
    # （i==size 即尾插，与 append 等价——契约 §4 补充约定）。
    def insert_at(i, e)
      check_insert_index(i)
      check_char(e)
      @items.insert(i, e)
      nil
    end

    # 移除下标 i 的字符并返回被移除字符，size 减 1。i 合法 [0, size-1]。
    def remove_at(i)
      check_index(i)
      @items.delete_at(i)
    end

    # e 成为新末尾字符，size 增 1。均摊 O(1)；e 必须单字符（非法抛 INVALID）。
    def append(e)
      check_char(e)
      @items.push(e)
      nil
    end

    # 按值查找（Index 谓词化）：存在等值字符返回真，空串恒假。O(n)。
    def contains(e)
      @items.include?(e)
    end

    # 字符个数（即教材「串长」）。O(1)。契约 §2 不变量 1 的直接对应物。
    def size
      @items.length
    end

    # 空串返回真，否则假。O(1)。契约 §2 不变量 3。
    def empty
      @items.empty?
    end

    # 清空全部字符，size == 0。O(n)（Array#clear 逐元素释放，契约 §4 #9）。
    def clear
      @items.clear
      nil
    end

    # 只读迭代（Enumerable 入口）：按规范顺序（字符正序，契约 §5）逐字符
    # 交给块并返回 self；不暴露可变内部状态。
    def each
      @items.each { |e| yield e }
      self
    end

    private

    # 「一元一字符」的入口校验（契约 §4：字符载体为长度 1 的 String）。
    # 只设在变更路径（set_at/insert_at/append）；contains 无错误路径
    # （非法输入恒 false，契约 §4 #6）。
    def check_char(e)
      return if e.is_a?(String) && e.length == 1

      raise ArgumentError,
            "dslib.INVALID: element must be a single-character string in Str"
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
