# frozen_string_literal: true

# Ds::UnionFind —— 并查集（Union-Find / DSU / 等价类关系管理），dslib
# 实现之 Ruby 版。
#
# 契约：spec/containers/unionfind.md @ spec_version 1（SPEC_ID 见类内常量）。
#
# 教材对应（契约 §1）：
#   - 严蔚敏《数据结构（C 语言版）》§6.2 树和森林——等价类问题（MFSet 集合
#     表示：树形表示、find/union 操作、路径压缩与按秩合并优化）。
#   - 王道《数据结构考研复习指导》（2026 版）第 5 章树与二叉树：5.5.2 并查集。
#
# 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
#   教材伪码为 1-based 下标，本库内部一律 0-based（本结构无下标方法）；
#   存储载体（父指针映射）为实现细节，契约只约束行为。
#
# **裁剪决策注记（契约 §1，本结构为 M3 尾批词表契合度最低的结构）**：
#   并查集核心操作 union(a,b) 不在 00-naming.md 词表内——本版诚实裁剪：
#   不提供 union 操作，容器只承载「元素集初始化 + 所属集合查询」最小子集。
#   - insert(e)：初始化单元素等价类（parent[e]=e，e 自成一类）；
#   - find(e)：返回 e 所属集合的根代表元（本版无 union 故恒返回 e 自身）；
#   - contains / size / empty / clear：通用只读观测；
#   - union / erase / min / max：不提供（词表缺口，§6 登记）。
#
# **insert / find 语义设计决策（契约 §1）**：
#   - insert(e) = 初始化单元素等价类（与 bst 的有序插入语义不同——元素自成
#     一类，无合并则 find(e) 恒返回 e 自身）；
#   - find(e) = 返回根代表元（沿 parent 链向上至 parent[r]==r）；
#   - 路径压缩为实现内部优化，不改变 find 返回值语义（根标识不变）。
#
# 载体（父指针映射 + 秩映射，契约 §1：实现细节）：@parent 为 Hash（元素 →
# 父元素），@rank 为 Hash（元素 → 秩，union 提案后按秩合并用，本版无 union
# 故秩初始化为 0 不变化）。根满足 parent[r]==r。
#
# 复杂度表（契约 §4；本版无 union，退化为 O(1)）：
#   | 方法     | best | avg | worst | space | 备注                          |
#   |----------|------|-----|-------|-------|-------------------------------|
#   | insert   | O(1) | O(1)| O(1)  | O(1)  | 哈希映射插入                 |
#   | find     | O(1) | O(1)| O(1)  | O(1)  | 本版单元素集合根即自身       |
#   | contains | O(1) | O(1)| O(1)  | O(1)  | 哈希映射键查询               |
#   | size     | O(1) | O(1)| O(1)  | O(1)  | @size 计数字段               |
#   | empty    | O(1) | O(1)| O(1)  | O(1)  |                               |
#   | clear    | O(1) | O(n)| O(n)  | O(1)  | 映射清空                     |
#
# 引用语义（契约 §3 Ruby 条目）：Ds::UnionFind.new 返回引用语义对象；
#   赋值为别名；深拷贝由使用方自行 Marshal。
#
# 方法级错误约定（契约 §4，errors.json ruby 列）：
#   - insert(e)：e 已存在抛 RuntimeError（dslib.KEY_EXISTS，fail before mutate）。
#   - find(e)：e 不存在抛 KeyError（dslib.NOT_FOUND）。
#   - contains(e)：空并查集恒假，无错误路径。
module Ds
  # 并查集（静态观测器，本版无 union）。规范顺序为元素值升序，每元素对应
  # 其 find 根代表元（契约 §5）；错误码见 spec/errors.json。
  class UnionFind
    include Enumerable

    # 与矩阵文件头 spec_version 对账的版本标识（契约 §6 / FORMAT.md §5）。
    SPEC_ID = "dslib.unionfind@1"

    # 构造空并查集（契约 §3：不接受参数）。
    def initialize
      @parent = {}
      @rank = {}
      @size = 0
    end

    # 初始化单元素等价类：parent[e]=e（根自指），rank[e]=0，size 增 1。
    # e 已存在抛 RuntimeError（dslib.KEY_EXISTS，fail before mutate）。O(1)。
    def insert(e)
      raise RuntimeError, "dslib.KEY_EXISTS: element #{e} already exists in UnionFind" if @parent.key?(e)

      @parent[e] = e
      @rank[e] = 0
      @size += 1
      nil
    end

    # 只读返回 e 所属集合的根代表元（沿 parent 链向上至 parent[r]==r）。
    # 本版无 union 故恒返回 e 自身（e 即根）。路径压缩可启用但不改变根返回
    # 语义。e 不存在抛 KeyError（dslib.NOT_FOUND）。O(1)（本版单元素集合）。
    def find(e)
      raise KeyError, "dslib.NOT_FOUND: element #{e} not found in UnionFind" unless @parent.key?(e)

      root_of(e)
    end

    # 谓词：元素 e 已初始化返回真，否则假；空并查集恒假。O(1)。无错误路径。
    def contains(e)
      @parent.key?(e)
    end

    # 已初始化元素个数。O(1)。
    def size
      @size
    end

    # 空返回真，否则假。O(1)。
    def empty
      @size.zero?
    end

    # 清空全部元素（parent/rank 映射清空），size == 0。O(n)。
    def clear
      @parent.clear
      @rank.clear
      @size = 0
      nil
    end

    # 只读迭代（Enumerable 入口）：按元素值升序（契约 §5 规范顺序），每元素
    # 对应其 find 根代表元——yield 根代表元（本版恒为元素自身）。不暴露可变
    # 内部状态。
    def each
      @parent.keys.sort.each { |e| yield find(e) }
      self
    end

    private

    # 沿 parent 链向上至根（parent[r]==r）。路径压缩（find 时将路径上结点
    # 直接挂到根）——本版单元素集合无优化效果，但实现启用以备 union 提案。
    def root_of(e)
      cur = e
      until @parent[cur] == cur
        # 路径压缩：将 cur 直接挂到祖父（halving path compression）。
        @parent[cur] = @parent[@parent[cur]] if @parent.key?(@parent[cur])
        cur = @parent[cur]
      end
      cur
    end
  end
end
