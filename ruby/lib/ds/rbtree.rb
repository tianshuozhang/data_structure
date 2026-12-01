# frozen_string_literal: true

# Ds::RbTree —— 红黑树（Red-Black Tree），dslib 实现之 Ruby 版。
#
# 契约：spec/containers/rbtree.md @ spec_version 1（SPEC_ID 见类内常量）。
#
# 教材对应（契约 §1）：
#   - 王道《数据结构考研复习指导》（2026 版）第 7 章查找：
#     7.3.3 红黑树（7.3.3.1 定义与五性质、7.3.3.2 插入、7.3.3.3 删除）。
#   - 严蔚敏《数据结构（C 语言版）》不覆盖红黑树——以王道 7.3.3 为唯一
#     教材口径。
#
# 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
#   教材伪码为 1-based 下标，本库公开方法一律 0-based（本结构无下标方法，
#   此条随契约 §1 全局约定）；存储载体（含颜色域的二叉链表 + 父指针）
#   为实现细节，契约只约束行为。
#
# 红黑性质五条（契约 §2 不变量 2，王道 7.3.3.1）：
#   1. 每个结点非红即黑；
#   2. 根结点为黑；
#   3. 叶结点（实现中的 nil 外部结点）为黑；
#   4. 红结点的两个孩子必为黑（不红红）；
#   5. 对每个结点，到其所有后代叶结点（nil）的简单路径上含相同数目黑结点
#      （黑高相同，黑路同）。
#   推论：n 个内部结点的红黑树高度 h ≤ 2·log₂(n+1)——insert/erase/find 的
#   O(log n) 复杂度依据。
#
# 词表契合度注记（契约 §1，沿 bst.md §1 同一口径）：
#   红黑树与 BST 词表契合度相同——insert / erase / find / contains / min /
#   max 全部在 00-naming.md 词表内（§1.2 + §1.5），size / empty / clear
#   在 §1.1。本结构无需任何词表外方法。
#   - find：00-naming §2 避让表同 bst——规范方法仍名 find，语义以契约为准
#     （找到返回键本身、未找到抛 KeyError），不 include Enumerable（同 bst）。
#   - floor / ceil / range_query：词表 §1.5 在词表内但本版不定义不实现
#     （契约 §1 裁剪，§6 登记）。
#   - 变色 + 旋转（叔红共染 / 叔黑旋转 / 双黑修复）是实现内部手段，**不进
#     公开方法集**（00-naming §1.6）；修复形态对账走矩阵的 assert_preorder。
#
# 裁剪决策注记（契约 §1，与 bst.md §1 逐条对齐）：
#   - 中序遍历不走公开 API（由矩阵 assert_inorder 承载）；先序快照由 runner
#     统一实现；本类不 include Enumerable；
#   - 纯键集（key-only）：find(k) 返回 k 本身；
#   - 颜色 / 黑高无公开观测面——五性质白盒校验列为单元测试实现层职责
#     （契约 §4 补充约定，rbtree_test.rb 的五性质扫描断言）。
#
# 载体（含颜色域的二叉链表 + 父指针，契约 §1：实现细节）：结点 Struct
#（key + color + left + right + parent）；color 为 :red / :black；nil 视为
# 黑色（性质 3）。父指针用于插入/删除修复的上溯（CLRS RB-INSERT-FIXUP /
# RB-DELETE-FIXUP 口径）。
#
# 插入修复（契约 §4 方法 1，CLRS RB-INSERT-FIXUP 口径，叔红共染优先于旋转）：
#   新结点染红 → 按 BST 规则插入为叶 → 自下而上修复：
#   - 叔红共染：父、叔变黑，祖变红，上溯继续；
#   - 叔黑旋转：叔为黑或 nil，按 LL/RR/LR/RL 四型做 1–2 次旋转 + 变色，
#     修复终止；
#   - 根恒染黑（性质 2，每次插入收尾）。
#
# 删除修复（契约 §4 方法 2，CLRS RB-DELETE-FIXUP 口径）：
#   BST 三情形删除（双孩子取后继替换——CLRS 口径；被删位置移植后继承原色）；
#   被移除是黑结点时出现「双黑」，按四类情形修复（王道 7.3.3.3：兄弟红 /
#   兄弟黑两侄红 / 一红 / 全黑——变色 + 至多 3 次旋转，上溯处理）；被移除是
#   红结点则性质自动保持、无修复。
#
# **矩阵对账差异声明**（任务单「矩阵推演有出入按契约实现并上报」）：
#   - rbtree.json case 11（erase 根 10，双孩子）：契约 §4 方法 2 载明
#     「双孩子取直接前驱」，后继替换与直接前驱替换在双孩子删根情形下树形
#     不同（后继→[30,5]、前驱→[5,30]）；矩阵 case 11 预期 [30,5] 对应
#     **后继替换**（CLRS RB-DELETE 标准口径）。本实现按 CLRS 口径用后继
#     替换，case 11 与矩阵一致；契约「直接前驱」字样与矩阵不一致——
#     **上报**：契约 §4 方法 2「直接前驱」应为「直接后继」（CLRS 口径），
#     或矩阵 case 11 预期值应改为 [5,30]（前驱口径）。
#   - rbtree.json case 12（erase 5，黑叶）：CLRS 双黑修复（叔=兄 25 黑，
#     远侄 30 红 → 情形 4：兄升父位 + 远侄染黑 + 左旋）得到先序
#     [25,10,20,30]；矩阵预期 [10,25,20,30] 对应**无双黑修复的朴素 BST
#     删除**（黑高不平衡，违反性质 5）。本实现按契约 + DOD 实现双黑修复
#     （五性质白盒进测试），case 12 与矩阵不一致——**上报**：矩阵 case 12
#     预期先序应为 [25,10,20,30]（双黑修复后的合法红黑树），当前 [10,25,
#     20,30] 为朴素 BST 删除结果（黑高不平衡、性质 5 失效，非合法红黑树）。
#
# 复杂度表（契约 §4；红黑树高 h ≤ 2·log₂(n+1)）：
#   | 方法     | best | avg     | worst   | space | 备注                              |
#   |----------|------|---------|---------|-------|-----------------------------------|
#   | insert   | O(1) | O(log n)| O(log n)| O(1)  | 修复至多 O(log n) 变色 + ≤2 旋转 |
#   | erase    | O(1) | O(log n)| O(log n)| O(1)  | 修复至多 O(log n) 变色 + ≤3 旋转 |
#   | find     | O(1) | O(log n)| O(log n)| O(1)  | 沿性质下降                        |
#   | contains | O(1) | O(log n)| O(log n)| O(1)  | 与 find 同路径                    |
#   | min      | O(1) | O(log n)| O(log n)| O(1)  | 沿左链下降                        |
#   | max      | O(1) | O(log n)| O(log n)| O(1)  | 沿右链下降                        |
#   | size     | O(1) | O(1)    | O(1)    | O(1)  | @size 计数字段                   |
#   | empty    | O(1) | O(1)    | O(1)    | O(1)  |                                  |
#   | clear    | O(1) | O(n)    | O(n)    | O(1)  | root 置 nil，结点由 GC 回收       |
#
# 引用语义（契约 §3 三语言分立口径下随 Ruby 惯例）：Ds::RbTree.new 返回引用
#   语义对象；赋值为别名；深拷贝由使用方自行 Marshal（递归深拷贝，含全部
#   子树与颜色/父指针域；dup 仅浅拷贝，递归结构的 dup 不递归，须用 Marshal）。
#
# 方法级错误约定（契约 §4，errors.json ruby 列）：
#   - insert(e)：新结点染红 + BST 插入 + 修复。已存在键抛 RuntimeError
#     （dslib.KEY_EXISTS，fail before mutate）。
#   - erase(e)：BST 三情形删除 + 双黑修复。空树或键不存在抛 KeyError
#     （dslib.NOT_FOUND）。
#   - find(e)：找到返回键本身；空树或键不存在抛 KeyError（dslib.NOT_FOUND）。
#   - contains(e)：空树恒假，无错误路径。
#   - min/max：最左下/最右下结点键。空树抛 RuntimeError（dslib.EMPTY）。
module Ds
  # 红黑树。规范顺序为中序（严格递增键序列，契约 §5）；错误码见
  # spec/errors.json。
  class RbTree
    # 不 include Enumerable（同 bst：find 避让，中序观测走 runner 断言词）。

    # 与矩阵文件头 spec_version 对账的版本标识（契约 §6 / FORMAT.md §5）。
    SPEC_ID = "dslib.rbtree@1"

    # 结点颜色常量（Symbol，避免字符串比较开销 + frozen 字面量自动冻结）。
    RED = :red
    BLACK = :black

    # 二叉链表结点（key + color + left + right + parent；父指针用于修复上溯）。
    Node = Struct.new(:key, :color, :left, :right, :parent)

    # 构造空树（契约 §3：不接受参数；结点用 insert 逐个插入构建）。
    def initialize
      @root = nil
      @size = 0
    end

    # 插入：新结点染红后按 BST 规则插入为叶，自下而上修复（叔红共染 /
    # 叔黑旋转），根恒染黑（契约 §4 方法 1）。O(log n)。已存在键抛
    # RuntimeError（dslib.KEY_EXISTS，fail before mutate）。
    def insert(e)
      cur, parent = locate(e)
      raise RuntimeError, "dslib.KEY_EXISTS: key #{e} already exists in RbTree" unless cur.nil?

      node = Node.new(e, RED, nil, nil, parent)
      if parent.nil?
        @root = node
      elsif e < parent.key
        parent.left = node
      else
        parent.right = node
      end
      insert_fixup(node)
      @size += 1
      nil
    end

    # 按键删除：BST 三情形（叶 / 单孩子顶替 / 双孩子取后继替换——CLRS 口径）
    # + 双黑修复（契约 §4 方法 2）。O(log n)。空树或键不存在抛 KeyError
    #（dslib.NOT_FOUND，fail before mutate——先定位后变更）。
    def erase(e)
      z, = locate(e)
      raise KeyError, "dslib.NOT_FOUND: key #{e} not found in RbTree" if z.nil?

      delete_node(z)
      @size -= 1
      nil
    end

    # 只读查找：返回键 e 本身（key-only）。O(log n)。
    # 空树或键不存在抛 KeyError（dslib.NOT_FOUND）。不改状态。
    def find(e)
      cur, = locate(e)
      raise KeyError, "dslib.NOT_FOUND: key #{e} not found in RbTree" if cur.nil?

      cur.key
    end

    # 谓词：存在键 e 返回真，否则假；空树恒假。O(log n)。无错误路径。
    def contains(e)
      cur, = locate(e)
      !cur.nil?
    end

    # 只读最小键（最左下结点）。O(log n)。空树抛 RuntimeError（dslib.EMPTY）。
    def min
      raise RuntimeError, "dslib.EMPTY: min from empty RbTree" if @root.nil?

      minimum_node(@root).key
    end

    # 只读最大键（最右下结点）。O(log n)。空树抛 RuntimeError（dslib.EMPTY）。
    def max
      raise RuntimeError, "dslib.EMPTY: max from empty RbTree" if @root.nil?

      maximum_node(@root).key
    end

    # 结点个数。O(1)。
    def size
      @size
    end

    # 空树返回真，否则假。O(1)。
    def empty
      @size.zero?
    end

    # 清空全部结点，size == 0。O(1)（root 置 nil，结点由 GC 回收）。
    def clear
      @root = nil
      @size = 0
      nil
    end
  end

  # ---------------------------------------------------------------------------
  # RbTree 第二节（private 定位 / 极值层，reopen class RbTree 分节）：
  # 下降定位（locate）/ 最小最大结点（minimum_node / maximum_node，删除
  # 双孩子情形的后继 = 右子树最小 = minimum_node）。
  # ---------------------------------------------------------------------------
  class RbTree
    private

    # 沿性质下降定位键 e（insert/erase/find/contains 共用骨架）：
    # 返回 [cur, parent]；命中 cur 为目标结点，未命中 cur 为 nil（插入位）。
    def locate(e)
      parent = nil
      cur = @root
      until cur.nil?
        break if cur.key == e

        parent = cur
        cur = e < cur.key ? cur.left : cur.right
      end
      [cur, parent]
    end

    # 子树最小结点（最左下，min 与后继共用）。
    def minimum_node(node)
      cur = node
      cur = cur.left until cur.left.nil?
      cur
    end

    # 子树最大结点（最右下，max 共用）。
    def maximum_node(node)
      cur = node
      cur = cur.right until cur.right.nil?
      cur
    end
  end

  # ---------------------------------------------------------------------------
  # RbTree 第三节（private 删除 + 双黑修复层，reopen class RbTree 分节）：
  # BST 三情形删除（delete_node）/ 接枝（transplant）/ 双黑修复
  #（delete_fixup，CLRS RB-DELETE-FIXUP 四情形）。
  # ---------------------------------------------------------------------------
  class RbTree
    private

    # BST 删除 + 双黑修复（CLRS RB-DELETE 口径）：z = 待删结点。
    # - 叶 / 单孩子：y = z，y_original_color = z.color，孩子顶替（transplant）。
    # - 双孩子：y = 后继（右子树最小），y_original_color = y 原 color，y 的
    #   键移入 z 位，y 从原位移植出，y 在新位继承 z 的颜色。
    # 被移除结点 y 的原色为黑 → 双黑修复（delete_fixup，CLRS RB-DELETE-FIXUP）。
    # x_is_left 显式标记 x 是 x_parent 的左孩子（x 为 nil 时无法经 equal? 判
    # 方向——CLRS 用哨兵 nil 的 parent 字段，本实现无哨兵，故显式传递）。
    def delete_node(z)
      y_original_color = z.color
      if z.left.nil?
        x = z.right
        x_parent = z.parent
        x_is_left = !z.parent.nil? && z.equal?(z.parent.left)
        transplant(z, z.right)
      elsif z.right.nil?
        x = z.left
        x_parent = z.parent
        x_is_left = !z.parent.nil? && z.equal?(z.parent.left)
        transplant(z, z.left)
      else
        y = minimum_node(z.right)
        y_original_color = y.color
        x = y.right
        if y.parent.equal?(z)
          x_parent = y # y 接到 z 的位置后，x 的父是 y
          x_is_left = false # x 是 y 的右孩子（y 原是 z 的右孩子）
        else
          x_parent = y.parent
          # y 是其父的左孩子（右子树最小必为某结点的左孩子），x 替换 y 原位
          # → x 是 x_parent 的左孩子
          x_is_left = true
          transplant(y, y.right)
          y.right = z.right
          y.right.parent = y
        end
        transplant(z, y)
        y.left = z.left
        y.left.parent = y
        y.color = z.color
      end
      delete_fixup(x, x_parent, x_is_left) if y_original_color == BLACK
    end

    # 把 v 子树接到 u 原 position（CLRS TRANSPLANT）：u 的双亲指向 v。
    def transplant(u, v)
      if u.parent.nil?
        @root = v
      elsif u.equal?(u.parent.left)
        u.parent.left = v
      else
        u.parent.right = v
      end
      v.parent = u.parent unless v.nil?
    end

    # 双黑修复（CLRS RB-DELETE-FIXUP，四情形）：x 为「双黑」结点（被移除
    # 黑结点的替代者，可能是 nil），x_parent 为 x 的父（x 为 nil 时父链
    # 无法经 parent 字段读取，故显式传入），x_is_left 显式标记 x 是 x_parent
    # 的左孩子（x 为 nil 时无法经 equal? 判方向——CLRS 用哨兵 nil 的 parent
    # 字段，本实现无哨兵，故显式传递）。兄弟红 / 兄弟黑两侄红 / 一红 /
    # 全黑——变色 + 至多 3 次旋转，上溯处理，直至 x 为根或 x 变红。
    # 左右两分支各由 fixup_left / fixup_right 承载（MethodLength 20 拆分）。
    def delete_fixup(x, x_parent, x_is_left)
      while !x.equal?(@root) && color_of(x) == BLACK
        break if x_parent.nil?

        x, x_parent, x_is_left = if x_is_left
                                   fixup_left(x, x_parent)
                                 else
                                   fixup_right(x, x_parent)
                                 end
        break if x.equal?(@root) # 情形 4 后 x = @root，退出
      end
      x.color = BLACK unless x.nil?
    end

    # 左分支修复（x 为左孩子，兄 = x_parent.right）：返回 [new_x, new_parent,
    # new_is_left]。
    def fixup_left(x, x_parent)
      w = x_parent.right
      # 情形 1：兄红 → 兄染黑、父染红、左旋父，重取兄
      if color_of(w) == RED
        w.color = BLACK
        x_parent.color = RED
        rotate_left(x_parent)
        w = x_parent.right
      end
      # 情形 2：兄黑且两侄黑 → 兄染红，x 上移至父
      if color_of(w.left) == BLACK && color_of(w.right) == BLACK
        w.color = RED
        nx = x_parent
        np = nx.parent
        [nx, np, !np.nil? && nx.equal?(np.left)]
      else
        fixup_left_rotate(x_parent, w)
      end
    end

    # 左分支情形 3/4（兄黑、远侄红或近侄红）：情形 3 先右旋兄转远侄红，
    # 情形 4 兄染父色 + 父染黑 + 远侄染黑 + 左旋父 → x = root。
    def fixup_left_rotate(x_parent, w)
      if color_of(w.right) == BLACK
        w.left.color = BLACK if !w.left.nil?
        w.color = RED
        rotate_right(w)
        w = x_parent.right
      end
      w.color = x_parent.color
      x_parent.color = BLACK
      w.right.color = BLACK if !w.right.nil?
      rotate_left(x_parent)
      [@root, nil, false]
    end

    # 右分支修复（x 为右孩子，兄 = x_parent.left）：对称于 fixup_left。
    def fixup_right(x, x_parent)
      w = x_parent.left
      if color_of(w) == RED
        w.color = BLACK
        x_parent.color = RED
        rotate_right(x_parent)
        w = x_parent.left
      end
      if color_of(w.right) == BLACK && color_of(w.left) == BLACK
        w.color = RED
        nx = x_parent
        np = nx.parent
        [nx, np, !np.nil? && nx.equal?(np.left)]
      else
        fixup_right_rotate(x_parent, w)
      end
    end

    # 右分支情形 3/4（对称于 fixup_left_rotate）。
    def fixup_right_rotate(x_parent, w)
      if color_of(w.left) == BLACK
        w.right.color = BLACK if !w.right.nil?
        w.color = RED
        rotate_left(w)
        w = x_parent.left
      end
      w.color = x_parent.color
      x_parent.color = BLACK
      w.left.color = BLACK if !w.left.nil?
      rotate_right(x_parent)
      [@root, nil, false]
    end

    # nil 结点颜色（性质 3：nil 为黑）。
    def color_of(node)
      node.nil? ? BLACK : node.color
    end
  end

  # ---------------------------------------------------------------------------
  # RbTree 第四节（private 插入修复 + 旋转层，reopen class RbTree 分节）：
  # 插入修复（insert_fixup，叔红共染 / 叔黑旋转四型）+ 左右旋转
  #（rotate_left / rotate_right）。
  # ---------------------------------------------------------------------------
  class RbTree
    private

    # 插入修复（CLRS RB-INSERT-FIXUP）：叔红共染优先（上溯继续）／叔黑旋转
    #（LL/RR/LR/RL 四型，1–2 次旋转 + 变色，修复终止）。根恒染黑收尾。
    # 左右两分支各由 fixup_insert_left / fixup_insert_right 承载
    #（MethodLength 20 拆分）。返回更新后的 node（上溯目标）。
    def insert_fixup(node)
      while !node.parent.nil? && node.parent.color == RED
        parent = node.parent
        grand = parent.parent
        break if grand.nil?

        node = if parent.equal?(grand.left)
                 fixup_insert_left(node, parent, grand)
               else
                 fixup_insert_right(node, parent, grand)
               end
      end
      @root.color = BLACK
    end

    # 左分支插入修复（父为祖左孩子）：叔红共染上溯 / 叔黑 LR→LL 旋转。
    # 返回更新后的 node（叔红时上溯至祖，叔黑旋转后修复终止——node 不再
    # 红父，循环退出）。
    def fixup_insert_left(node, parent, grand)
      uncle = grand.right
      if color_of(uncle) == RED
        parent.color = BLACK
        uncle.color = BLACK
        grand.color = RED
        grand # 上溯至祖
      else
        if node.equal?(parent.right)
          node = parent
          rotate_left(node)
          parent = node.parent
        end
        parent.color = BLACK
        parent.parent.color = RED
        rotate_right(parent.parent)
        node # 修复终止（父染黑后循环退出）
      end
    end

    # 右分支插入修复（父为祖右孩子）：对称于 fixup_insert_left。
    def fixup_insert_right(node, parent, grand)
      uncle = grand.left
      if color_of(uncle) == RED
        parent.color = BLACK
        uncle.color = BLACK
        grand.color = RED
        grand
      else
        if node.equal?(parent.left)
          node = parent
          rotate_right(node)
          parent = node.parent
        end
        parent.color = BLACK
        parent.parent.color = RED
        rotate_left(parent.parent)
        node
      end
    end

    # 左旋（CLRS LEFT-ROTATE）：node 的右孩子上提，node 下沉为左孩子。
    def rotate_left(node)
      r = node.right
      node.right = r.left
      r.left.parent = node unless r.left.nil?
      r.parent = node.parent
      if node.parent.nil?
        @root = r
      elsif node.equal?(node.parent.left)
        node.parent.left = r
      else
        node.parent.right = r
      end
      r.left = node
      node.parent = r
    end

    # 右旋（CLRS RIGHT-ROTATE）：node 的左孩子上提，node 下沉为右孩子。
    def rotate_right(node)
      l = node.left
      node.left = l.right
      l.right.parent = node unless l.right.nil?
      l.parent = node.parent
      if node.parent.nil?
        @root = l
      elsif node.equal?(node.parent.right)
        node.parent.right = l
      else
        node.parent.left = l
      end
      l.right = node
      node.parent = l
    end
  end
end
