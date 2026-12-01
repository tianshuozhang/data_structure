# frozen_string_literal: true

# Ds::BinaryTree —— 裸二叉树（无键值语义、无排序不变量；完全二叉树补位插入
# + 按值删除），dslib 实现之 Ruby 版。
#
# 契约：spec/containers/binarytree.md @ spec_version 1（SPEC_ID 见类内常量）。
#
# 教材对应（契约 §1）：
#   - 严蔚敏《数据结构（C 语言版）》§6.1 二叉树的定义（递归定义、五种基本
#     形态）、§6.2 性质与存储结构（§6.2.2 顺序存储与二叉链表）、§6.3 遍历
#     二叉树（先序/中序/后序递归算法）。
#   - 王道《数据结构考研复习指导》第 5 章树与二叉树：5.2.1 定义及特性、
#     5.2.2 存储结构、5.2.3 遍历。层序遍历对照 5.3.1。
#
# 0-based 与教材 1-based 差异说明（契约 §1/§2 / 开发文档 §6）：
#   教材完全二叉树位序为 1-based（位序 i 的孩子为 2i/2i+1、双亲为
#   floor(i/2)）；本库内部一律 0-based：位序 i 的孩子为 2i+1/2i+2、双亲为
#   (i-1)/2（整除下取）。insert 补位即 0-based 位序 size 起填，erase 末
#   结点即 0-based 位序 size-1。使用教材例题时位序须整体减一。
#
# 裁剪决策注记（契约 §1「词表缺口与裁剪决策」）：
#   - insert(e) 语义定为「按完全二叉树补位插入」（层序遍历遇到的第一个
#     空缺子结点位）；从空树起逐次补位，树恒为完全二叉树（不变量 4）；
#   - erase(e) 按值删除：删层序序列中第一个值为 e 的结点，层序最末结点
#     （完全树中必为叶）摘下填补被删位；删不存在值抛 dslib.NOT_FOUND；
#   - 遍历观测（先序/中序/后序）不走公开 API：由矩阵保留断言词
#     assert_preorder / assert_inorder / assert_postorder（FORMAT.md §3）
#     承载，runner 统一实现（遍历算法在 matrix_runner.rb 的树族断言区）；
#     层序快照由 assert_items 承载（= 本类规范顺序，契约 §5）；
#   - find 本版不提供（谓词 contains 足够）、min/max 不提供（裸树无序）；
#     遍历方法名/取根取孩子/depth/建树重载均待词表扩展提案（契约 §6）；
#   - 无唯一性不变量：允许同值结点并存（insert 不查重、不抛 KEY_EXISTS，
#     与 BST 对照）；erase/contains 对同值结点以层序第一个为确定口径。
#
# 载体（契约 §1：层序补位 insert 与末结点填补 erase 采用顺序载体最自然，
# 下标即完全二叉树位序，本实现选定 Array 顺序载体；二叉链表/顺序为实现
# 细节，契约只约束行为）：
#   @items[i] 即 0-based 位序 i 的结点值；孩子 2i+1/2i+2、双亲 (i-1)/2。
#   完全树恒成立（不变量 4），无需链式结构即可保证全部可观测行为与契约
#   推演逐位一致（对照 R 版 binarytree_class.R 的同型选择）。
#
# 复杂度表（契约 §4；顺序载体）：
#   | 方法     | best | avg     | worst | space | 备注                                   |
#   |----------|------|---------|-------|-------|----------------------------------------|
#   | insert   | O(1) | O(1)    | O(1)  | O(1)  | 顺序载体位序直达尾接（均摊扩容另计）   |
#   | erase    | O(1) | O(n)    | O(n)  | O(1)  | 定位 O(n) 层序扫描 + 填补 O(1)         |
#   | contains | O(1) | O(n)    | O(n)  | O(1)  | 全树扫描（不区分同值个数）            |
#   | size     | O(1) | O(1)    | O(1)  | O(1)  |                                        |
#   | empty    | O(1) | O(1)    | O(1)  | O(1)  |                                        |
#   | clear    | O(1) | O(n)    | O(n)  | O(1)  | Array#clear 逐项释放 O(n)              |
#
# 引用语义（契约 §3；M3 契约为三语言分立口径，Ruby 车道随 M1/M2 的 Ruby
# 惯例口径）：Ds::BinaryTree.new 返回引用语义对象；赋值为别名；深拷贝由
# 使用方自行 Marshal / dup（本版不提供专用 clone 方法）。
#
# 方法级错误约定（契约 §4）：
#   - insert(e)：层序补位（位序 size），无错误路径（允许同值，不变量 6）。
#   - erase(e)：删层序第一个值为 e 的结点（末结点补位）。空树或不存在 e
#     抛 KeyError（dslib.NOT_FOUND——errors.json ruby 列：NOT_FOUND 映射
#     KeyError）；先检查后变更（fail before mutate，契约 §2 不变量 5）。
#   - contains(e)：空树恒假，无错误路径。
module Ds
  # 裸二叉树（恒完全二叉树）。规范顺序为层序（契约 §5）；错误码见
  # spec/errors.json。
  class BinaryTree
    include Enumerable

    # 与矩阵文件头 spec_version 对账的版本标识（契约 §6 / FORMAT.md §5）。
    SPEC_ID = "dslib.binarytree@1"

    # 构造空树（契约 §3：不接受参数；结点用 insert 逐个层序补位构建；
    # 「按先序序列建树」「按完全二叉树数组建树」重载待词表提案）。
    def initialize
      @items = []
    end

    # 层序补位插入：e 放入位序 size+1（0-based 位序 size）处，size 增 1。
    # 完全树补位在顺序载体下即尾接，O(1)（契约 §4 #1：顺序载体位序直达）。
    # 无错误路径（接受任意整数结点值，允许同值结点，不变量 6）。
    def insert(e)
      @items.push(e)
      nil
    end

    # 按值删除：删层序序列中第一个值为 e 的结点——层序最末结点（位序
    # size-1，完全树中必为叶，契约 §1 论证）摘下、填补被删位（其余位序
    # 不变，树仍为完全二叉树）；被删结点恰为最末结点则直接摘下。
    # 定位 O(n)（层序扫描）+ 填补 O(1)。空树或不存在 e 抛 KeyError
    # （dslib.NOT_FOUND）；先检查后变更（fail before mutate）。
    def erase(e)
      target = @items.index(e)
      if target.nil?
        raise KeyError, "dslib.NOT_FOUND: value not found in BinaryTree"
      end

      last = @items.pop # 末结点摘下（size 先减 1）
      @items[target] = last if target < @items.length # 末结点补位（非自删）
      nil
    end

    # 谓词：树中存在值为 e 的结点返回真，否则假；空树恒假；不区分同值结点
    # 个数（契约 §4 #3）。O(n) 全树扫描。无错误路径。
    def contains(e)
      @items.include?(e)
    end

    # 结点个数。O(1)。契约 §2 不变量 2 的直接对应物（载体长度）。
    def size
      @items.length
    end

    # 空树返回真，否则假。O(1)。契约 §2 不变量 3。
    def empty
      @items.empty?
    end

    # 清空全部结点，size == 0（clear 后可继续 insert，回到空树补位）。
    # O(n)（Array#clear 逐项释放，契约 §4 #6）。
    def clear
      @items.clear
      nil
    end

    # 只读迭代（Enumerable 入口）：按规范顺序（层序 = 位序正序，契约 §5）
    # 逐结点值交给块并返回 self；不暴露可变内部状态。
    def each
      @items.each { |e| yield e }
      self
    end
  end
end
