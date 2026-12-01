# frozen_string_literal: true

# Ds::Huffman —— 哈夫曼树（在线归一哈夫曼容器），dslib 实现之 Ruby 版。
#
# 契约：spec/containers/huffman.md @ spec_version 1（SPEC_ID 见类内常量）。
#
# 教材对应（契约 §1）：
#   - 王道《数据结构考研复习指导》（2026 版）第 5 章树与二叉树：
#     5.5.1 哈夫曼树（带权路径长度 WPL、构造算法：森林归一合并两棵根权
#     最小树、新根权 = 两子树根权和）。
#   - 严蔚敏《数据结构（C 语言版）》§6.3 遍历之后的应用讨论（哈夫曼树
#     及其应用）。
#
# 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
#   教材伪码为 1-based，本库内部一律 0-based（本结构无下标方法）；存储
#   载体（森林数组 + 二叉链表结点）为实现细节，契约只约束行为。
#
# **insert 语义设计决策（本契约核心决策，契约 §1）**：
#   insert(w) = ① 新建权值 w 的孤儿叶入森林；② **立即归一**——森林 ≥ 2 棵
#   时反复合并两棵根权最小树（新根权 = 两子树根权和，根权小者为左子树），
#   至森林恰 1 棵。即每次 insert 后森林恒归一（0 或 1 棵树）。
#   与 bst/avl/rbtree 的 insert（单键有序插入，size 增 1）语义不同：huffman
#   的 insert size 增量为 1（首叶）或 2（叶 + 新内部结点），k 次 insert 后
#   size = 2k−1（不变量 2 推论）。
#
# **并列打破规则（契约 §2 不变量 4，确定性口径）**：
#   - 取两棵根权最小树：根权并列时，**先入森林者优先**（森林数组中较早
#     的优先被取）；
#   - 左右位分配：**根权小者为左子树**；根权并列时，**后入森林者为左子树**
#     （先入者被取作第二棵即右子树）。
#   教材未规定并列情形（哈夫曼树不唯一），本契约定死该全序规则以保证
#   五语言树形逐位一致（矩阵 assert_preorder / assert_items 依赖此确定性）。
#
# 词表契合度注记（契约 §1，本结构为 M3 次批词表契合度最低的结构）：
#   哈夫曼的教材核心操作（给定权值序列构造 build / WPL 计算）均不在
#   00-naming.md 词表内——本版裁剪为「容器」形态：无参构造 + insert(w)
#   （哈夫曼语义重绑定）+ contains / size / empty / clear。
#   - insert：词表 §1.2，语义重绑定为「权值叶入森林 + 归一」（§1 决策）；
#   - contains：词表 §1.2，按**叶权值**匹配（内部和值结点不参与匹配）；
#   - size / empty / clear：词表 §1.1；
#   - erase / find / min / max 不提供（哈夫曼无序，§1 裁剪）；
#   - WPL 计算 / build 构造重载 / encode 编码 / 取叶列表 / 深度 / 非正权值
#     错误码：均待词表扩展提案（§6 登记），首版不自创。
#
# 裁剪决策注记（契约 §1「insert 语义设计决策」）：
#   - 在线归一 ≠ 教材全量构造的最优哈夫曼（WPL 可能次优——中间和值继续
#     入森林产生链化）；本容器承载哈夫曼「合并规则」的在线化演示，WPL
#     最优性依赖全部权值就位，属一次性构造语义（待 build 提案，§6 登记）。
#   - 此差异点即矩阵教学对账素材（§7 case 按在线归一语义推演）。
#
# 载体（森林数组 + 二叉链表结点，契约 §1：实现细节）：@forest 为树数组
#（归一后至多 1 棵）；结点 Struct(key + left + right)；left/right 为 Node
# 或 nil。森林数组顺序 = 入森林次序（并列打破规则依赖：先入者索引小）。
#
# 复杂度表（契约 §4；归一语义下森林规模 ≤ 2，合并循环每轮 O(k ≤ 2) = O(1)）：
#   | 方法     | best | avg | worst | space | 备注                                   |
#   |----------|------|-----|-------|-------|----------------------------------------|
#   | insert   | O(1) | O(1)| O(1)  | O(1)  | 叶入森林 + 归一（森林 ≤ 2）           |
#   | contains | O(1) | O(n)| O(n)  | O(1)  | 全树叶扫描（叶数 ≤ (size+1)/2）       |
#   | size     | O(1) | O(1)| O(1)  | O(1)  | @size 计数字段                        |
#   | empty    | O(1) | O(1)| O(1)  | O(1)  |                                       |
#   | clear    | O(1) | O(n)| O(n)  | O(1)  | forest.clear，结点由 GC 回收          |
#
# 引用语义（契约 §3 三语言分立口径下随 Ruby 惯例）：Ds::Huffman.new 返回引用
#   语义对象；赋值为别名；深拷贝由使用方自行 Marshal（递归深拷贝，含全部
#   子树；dup 仅浅拷贝，递归结构的 dup 不递归，须用 Marshal）。
#
# 方法级错误约定（契约 §4）：
#   - insert(e)：无错误路径（权值允许重复，不查重、不抛 KEY_EXISTS；非正
#     权值错误码本版不定义，行为未定义，待提案——实现不得擅自抛词表外异常）。
#   - contains(e)：空容器恒假，无错误路径。
#   - size/empty/clear：无错误路径。
module Ds
  # 哈夫曼树（在线归一容器）。规范顺序为层序（契约 §5）；错误码见
  # spec/errors.json（本结构无抛错方法——错误码空集）。
  class Huffman
    # 与矩阵文件头 spec_version 对账的版本标识（契约 §6 / FORMAT.md §5）。
    SPEC_ID = "dslib.huffman@1"

    # 二叉链表结点（key + left + right；叶 = left/right 均 nil，key = 权值；
    # 内部和值结点 key = 两子树根权和）。
    Node = Struct.new(:key, :left, :right)

    # 构造空容器（契约 §3：不接受参数；权值用 insert 逐个入森林 + 归一）。
    def initialize
      @forest = []
      @size = 0
    end

    # 插入权值 e：① 新建权值 e 的孤儿叶入森林；② 归一——森林 ≥ 2 棵时反
    # 复合并两棵根权最小树（并列与左右位全序规则见契约 §2 不变量 4：根权
    # 小者为左子树，并列时后入森林者为左），新内部结点权 = 两子树根权和，
    # 至森林恰 1 棵。O(1)（归一语义下森林 ≤ 2）。无错误路径（允许重复权值）。
    def insert(e)
      leaf = Node.new(e, nil, nil)
      @forest.push(leaf)
      @size += 1
      merge_until_one
      nil
    end

    # 谓词：按**叶权值**匹配（叶 = 用户插入的权值；内部和值结点不是用户
    # 数据、不参与匹配，契约 §2 不变量 1 / §4 方法 2）。存在值为 e 的**叶**
    # 返回真，否则假；空容器恒假。O(n) 全树叶扫描。无错误路径。
    def contains(e)
      @forest.each do |tree|
        return true if leaf_has?(tree, e)
      end
      false
    end

    # 全部结点个数（叶 + 内部和值结点，契约 §2 不变量 2——与 bst 的「键
    # 个数」语义不同）。k 次 insert 后 size = 2k−1。O(1)。
    def size
      @size
    end

    # 空容器返回真，否则假。O(1)。
    def empty
      @size.zero?
    end

    # 清空全部结点（森林归零），size == 0。O(n)（Array#clear 逐项释放）。
    def clear
      @forest.clear
      @size = 0
      nil
    end

    # runner 会话工厂的白盒只读取口：归一后森林至多 1 棵，返回其根（nil
    # 若空容器）。用于 matrix_runner 的 tree_dfs_node 遍历 + 层序快照。
    def _root
      @forest.empty? ? nil : @forest[0]
    end
  end

  # ---------------------------------------------------------------------------
  # Huffman 第二节（private 合并 + 叶扫描层，reopen class Huffman 分节）：
  # 归一合并循环（merge_until_one）/ 取两棵根权最小树（pick_two_min）/
  # 叶权值扫描（leaf_has?）。
  # ---------------------------------------------------------------------------
  class Huffman
    private

    # 归一合并循环：森林 ≥ 2 棵时，取两棵根权最小树合并为一棵（新内部
    # 结点权 = 两子树根权和，按全序规则分配左右位），至森林恰 1 棵。
    # 每轮合并净增 1 个内部结点（size 在 insert 时已 +1 计入叶，内部结点
    # 在此 +1）。
    def merge_until_one
      return if @forest.length < 2

      # 取两棵根权最小树的索引：i = first（根权最小，并列时先入者优先，
      # 即索引较小），j = second（根权次小，并列时后入）。
      first_idx, second_idx = pick_two_min_indices
      # 先取出引用（按索引大小顺序删除避免索引移位：先删大索引）。
      lo = [first_idx, second_idx].min
      hi = [first_idx, second_idx].max
      # delete_at 返回被删元素；先删 hi（不影响 lo 的位置），再删 lo。
      # 但需保留 first/second 的语义（first = 根权最小者，second = 次小者）
      # —— 按 first_idx/second_idx 分别取引用，再按索引删除。
      first = @forest[first_idx]
      second = @forest[second_idx]
      # 按索引从大到小删除（避免索引移位）。
      @forest.delete_at(hi)
      @forest.delete_at(lo)
      # 左右位分配（契约 §2 不变量 4）：
      #   根权小者为左；并列时后入森林者（second，较晚进入）为左。
      if first.key < second.key
        left = first
        right = second
      else
        left = second # 包含并列（first.key == second.key）与 first 较大
        right = first
      end
      merged = Node.new(first.key + second.key, left, right)
      @forest.push(merged)
      @size += 1
      merge_until_one
    end

    # 取森林中两棵根权最小树的**索引**（并列打破规则：根权相同时先入森林者
    # 优先，即索引较小的优先被取为 first/较小索引）。返回 [i, j]：
    # 按 [key, 入森林索引] 稳定排序取前两棵的索引。
    def pick_two_min_indices
      indexed = @forest.each_with_index.map { |t, i| [t.key, i] }
      sorted = indexed.sort_by { |k, i| [k, i] }
      [sorted[0][1], sorted[1][1]]
    end

    # 叶权值扫描（contains 的递归实现）：树中是否存在权值为 e 的**叶**
    #（left/right 均 nil）。内部和值结点不匹配（契约 §2 不变量 1）。
    def leaf_has?(node, e)
      return false if node.nil?

      return node.key == e if node.left.nil? && node.right.nil?

      leaf_has?(node.left, e) || leaf_has?(node.right, e)
    end
  end
end
