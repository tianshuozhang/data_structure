# frozen_string_literal: true

# Ds::Trie —— 字典树（Trie / 前缀树 / 字符树），dslib 实现之 Ruby 版。
#
# 契约：spec/containers/trie.md @ spec_version 1（SPEC_ID 见类内常量）。
#
# 教材对应（契约 §1）：
#   - 严蔚敏《数据结构（C 语言版）》未覆盖字典树——以王道为唯一教材口径。
#   - 王道《数据结构考研复习指导》（2026 版）第 5 章树与森林树的应用拓展中
#     提及字典树/前缀树。408 考纲要求较浅，本结构属 M3 尾批教材外补充定位。
#
# 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
#   教材伪码为 1-based 下标（如有），本库内部一律 0-based；存储载体（子结点
#   映射等）为实现细节，契约只约束行为。
#
# **裁剪决策注记（契约 §1）**：
#   - erase 不提供（词终标记清除 + 共享前缀路径回收的语义复杂性，§6 登记）；
#   - 前缀匹配查询（prefix_query / starts_with）不在词表，§6 登记；
#   - 本版只承载「完整字符串的插入 + 存在性查询 + find」最小子集。
#
# **insert / find 语义设计决策（契约 §1）**：
#   - insert(e) = 沿 e 的字符序列从根下降，逐字符创建/复用子结点，末字符
#     结点标记词终；e 已存在抛 KEY_EXISTS；
#   - find(e) = 沿字符序列下降至末字符结点，词终标记存在则返回 e，否则抛
#     NOT_FOUND（与 bst key-only 口径一致）；
#   - 值域为短字符串，字符集限定 a-z；空串或非 a-z 字符抛 INVALID。
#
# 载体（多叉树，契约 §1：实现细节）：结点 Struct（children Hash 字符→Node +
# terminal 布尔）；根结点对应空串，无词终标记。
#
# 复杂度表（契约 §4；|e| = 字符串长度）：
#   | 方法     | best  | avg   | worst | space | 备注                          |
#   |----------|-------|-------|-------|-------|-------------------------------|
#   | insert   | O(|e|)| O(|e|)| O(|e|)| O(|e|)| 下降深度支配                 |
#   | find     | O(|e|)| O(|e|)| O(|e|)| O(1)  |                               |
#   | contains | O(|e|)| O(|e|)| O(|e|)| O(1)  |                               |
#   | size     | O(1)  | O(1)  | O(1)  | O(1)  | @size 计数字段               |
#   | empty    | O(1)  | O(1)  | O(1)  | O(1)  |                               |
#   | clear    | O(1)  | O(n)  | O(n)  | O(1)  | 根重置，结点由 GC 回收       |
#
# 引用语义（契约 §3 Ruby 条目）：Ds::Trie.new 返回引用语义对象；赋值为别名；
#   深拷贝由使用方自行 Marshal。
#
# 方法级错误约定（契约 §4，errors.json ruby 列）：
#   - insert(e)：空串或非 a-z 抛 ArgumentError（dslib.INVALID）；e 已存在抛
#     RuntimeError（dslib.KEY_EXISTS，fail before mutate）。
#   - find(e)：空串或非 a-z 抛 ArgumentError（dslib.INVALID）；不存在抛
#     KeyError（dslib.NOT_FOUND）。
#   - contains(e)：空串或非 a-z 返回 false（谓词路径不报参数错）。
module Ds
  # 字典树。规范顺序为字典序（深度优先按子结点字符序 a-z 升序，契约 §5）；
  # 错误码见 spec/errors.json。
  class Trie
    # 不 include Enumerable：find 避让（同 bst 口径——规范方法名 find 语义以
    # 契约为准，不混入 Enumerable#find）。

    # 与矩阵文件头 spec_version 对账的版本标识（契约 §6 / FORMAT.md §5）。
    SPEC_ID = "dslib.trie@1"

    # 二叉链表结点（children = 字符→Node 映射，terminal = 词终标记）。
    Node = Struct.new(:children, :terminal)

    # 构造空 Trie（仅根结点，根无词终标记）。契约 §3：不接受参数。
    def initialize
      @root = Node.new({}, false)
      @size = 0
    end

    # 插入字符串 e：沿 e 的字符序列从根下降，逐字符创建/复用子结点（子结点
    # 按字符序 a-z 升序——Hash 在 Ruby 3+ 保插入序，深度优先收集时按字符序
    # 排序保证确定性），末字符结点标记词终。size 增 1。
    # e 为空或非 a-z 抛 ArgumentError（dslib.INVALID）；e 已存在抛 RuntimeError
    #（dslib.KEY_EXISTS，fail before mutate）。O(|e|)。
    def insert(e)
      validate_string!(e)
      node = descend_or_create(e)
      if node.terminal
        raise RuntimeError, "dslib.KEY_EXISTS: string \"#{e}\" already exists in Trie"
      end

      node.terminal = true
      @size += 1
      nil
    end

    # 只读查找：沿字符序列下降至末字符结点，词终标记存在则返回 e 本身
    #（key-only），否则抛 KeyError（dslib.NOT_FOUND）。e 为空或非 a-z 抛
    # ArgumentError（dslib.INVALID）。O(|e|)。不改状态。
    def find(e)
      validate_string!(e)
      node = descend(e)
      raise KeyError, "dslib.NOT_FOUND: string \"#{e}\" not found in Trie" if node.nil? || !node.terminal

      e
    end

    # 谓词：存在完整字符串 e（词终标记存在）返回真，否则假；空 Trie 恒假。
    # e 为空或非 a-z 返回 false（谓词路径不报参数错，契约 §4 补充约定）。
    # O(|e|)。无错误路径。
    def contains(e)
      return false unless valid_string?(e)

      node = descend(e)
      !node.nil? && node.terminal
    end

    # 已插入字符串个数（词终结点数）。O(1)。
    def size
      @size
    end

    # 空 Trie 返回真，否则假。O(1)。
    def empty
      @size.zero?
    end

    # 清空全部结点（回到仅根结点的空 Trie 状态），size == 0。O(n)。
    def clear
      @root = Node.new({}, false)
      @size = 0
      nil
    end

    private

    # 字符串校验：非空且字符均在 a-z 范围。
    def valid_string?(e)
      e.is_a?(String) && !e.empty? && e.each_char.all? { |c| c >= "a" && c <= "z" }
    end

    # 字符串校验抛错（insert/find 用）。
    def validate_string!(e)
      return if valid_string?(e)

      raise ArgumentError, "dslib.INVALID: string must be non-empty and contain only a-z characters"
    end

    # 沿字符序列下降（只读）：返回末字符对应结点，或 nil（路径不存在）。
    def descend(e)
      cur = @root
      e.each_char do |ch|
        child = cur.children[ch]
        return nil if child.nil?

        cur = child
      end
      cur
    end

    # 沿字符序列下降，逐字符创建/复用子结点（insert 用）。
    def descend_or_create(e)
      cur = @root
      e.each_char do |ch|
        child = cur.children[ch]
        if child.nil?
          child = Node.new({}, false)
          cur.children[ch] = child
        end
        cur = child
      end
      cur
    end
  end
end
