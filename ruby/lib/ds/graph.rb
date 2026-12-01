# frozen_string_literal: true

# Ds::Graph —— 图（顶点集管理容器），dslib 实现之 Ruby 版。
#
# 契约：spec/containers/graph.md @ spec_version 1（SPEC_ID 见类内常量）。
#
# 教材对应（契约 §1）：
#   - 严蔚敏《数据结构（C 语言版）》第 7 章图（邻接矩阵/邻接表、遍历、算法）。
#   - 王道《数据结构考研复习指导》第 6 章图。
#
# 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
#   教材伪码 1-based 顶点编号 1..n，本库内部 0-based（顶点编号约定 ≥ 0，
#   非负整数）；存储载体为实现细节，契约只约束行为。
#
# **裁剪决策注记（契约 §1，本结构为全库词表契合度最低的结构）**：
#   图的核心操作（add_edge/remove_edge/neighbors/degree/has_edge）全部不在
#   00-naming.md 词表内——本版诚实裁剪：不提供任何边操作，容器只承载
#   「顶点集管理」最小子集。
#   - insert(e) = 添加孤立顶点 e（初始无邻接边，度为 0）；
#   - contains / size / empty / clear：通用只读观测；
#   - find / erase / min / max / 边操作 / BFS/DFS/算法：不提供（词表缺口，
#     §6 登记）。
#
# **诚实注记（契约 §1）**：本版图容器退化为「顶点集管理器」——图的教材
#   核心（边集、邻接关系、遍历、算法）全部不在本版契约范围内。完整图结构
#   待词表扩展提案。
#
# 载体（顶点集，契约 §1：实现细节）：@vertices 为 Set/Hash 维护顶点编号集
# 合；本版无边操作，邻接结构为预留空位（实现可选择邻接矩阵或邻接表，本版
# 用 Hash 集合维护顶点编号，最小实现）。
#
# 复杂度表（契约 §4）：
#   | 方法     | best | avg | worst | space | 备注                          |
#   |----------|------|-----|-------|-------|-------------------------------|
#   | insert   | O(1) | O(1)| O(1)  | O(1)  | 顶点集插入                   |
#   | contains | O(1) | O(1)| O(1)  | O(1)  |                               |
#   | size     | O(1) | O(1)| O(1)  | O(1)  | @size 计数字段               |
#   | empty    | O(1) | O(1)| O(1)  | O(1)  |                               |
#   | clear    | O(1) | O(n)| O(n)  | O(1)  | 顶点集清空                   |
#
# 引用语义（契约 §3 Ruby 条目）：Ds::Graph.new 返回引用语义对象；赋值为别名；
#   深拷贝由使用方自行 Marshal。
#
# 方法级错误约定（契约 §4，errors.json ruby 列）：
#   - insert(e)：顶点 e 已存在抛 RuntimeError（dslib.KEY_EXISTS，fail before
#     mutate）。
#   - contains(e)：空图恒假，无错误路径。
module Ds
  # 图（顶点集管理容器，本版无边操作）。规范顺序为顶点编号升序（契约 §5）；
  # 错误码见 spec/errors.json。
  class Graph
    include Enumerable

    # 与矩阵文件头 spec_version 对账的版本标识（契约 §6 / FORMAT.md §5）。
    SPEC_ID = "dslib.graph@1"

    # 构造空图（空顶点集）。契约 §3：不接受参数。
    def initialize
      @vertices = {}
      @size = 0
    end

    # 添加孤立顶点 e（在顶点集中添加 e，初始无邻接边——本版无边操作，顶点
    # 孤立）。size 增 1。e 已存在抛 RuntimeError（dslib.KEY_EXISTS，fail
    # before mutate）。O(1)。
    def insert(e)
      raise RuntimeError, "dslib.KEY_EXISTS: vertex #{e} already exists in Graph" if @vertices.key?(e)

      @vertices[e] = true
      @size += 1
      nil
    end

    # 谓词：顶点 e 存在返回真，否则假；空图恒假。O(1)。无错误路径。
    def contains(e)
      @vertices.key?(e)
    end

    # 顶点个数。O(1)。
    def size
      @size
    end

    # 空图返回真，否则假。O(1)。
    def empty
      @size.zero?
    end

    # 清空顶点集，size == 0。O(n)。
    def clear
      @vertices.clear
      @size = 0
      nil
    end

    # 只读迭代（Enumerable 入口）：按顶点编号升序（契约 §5 规范顺序）逐顶点
    # 交给块并返回 self。不暴露可变内部状态。
    def each
      @vertices.keys.sort.each { |v| yield v }
      self
    end
  end
end
