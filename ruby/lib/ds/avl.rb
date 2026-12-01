# frozen_string_literal: true

# Ds::Avl —— 平衡二叉树（AVL 树），dslib 实现之 Ruby 版。
#
# 契约：spec/containers/avl.md @ spec_version 1（SPEC_ID 见类内常量）。
#
# 教材对应（契约 §1）：
#   - 王道《数据结构考研复习指导》（2026 版）第 5 章树与二叉树：
#     5.4.2 平衡二叉树（AVL 定义、平衡因子 BF、插入的 LL/RR/LR/RL 四型
#     旋转调整、删除的逐层再平衡）。
#   - 严蔚敏《数据结构（C 语言版）》§9.2.1 二叉排序树小节内的平衡二叉树
#     讨论附节。
#
# 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
#   教材伪码为 1-based 下标，本库公开方法一律 0-based（本结构无下标方法，
#   此条随契约 §1 全局约定）；存储载体（二叉链表 + 高度域）为实现细节，
#   契约只约束行为。
#
# 平衡因子方案（契约 §1：实现可选 BF 域或高度域换算，两者等价；本实现
# 选用**高度域**——node.height = 子树高度，nil 高度 = 0，BF = height(left)
# - height(right)；高度域换算 BF 的工程常见方案）。
#
# 词表契合度注记（契约 §1，沿 bst.md §1 同一口径）：
#   AVL 与 BST 词表契合度相同——insert / erase / find / contains / min /
#   max 全部在 00-naming.md 词表内（§1.2 + §1.5），size / empty / clear
#   在 §1.1。本结构无需任何词表外方法。
#   - find：00-naming §2 避让表同 bst——规范方法仍名 find，语义以契约为准
#     （找到返回键本身、未找到抛 KeyError），不 include Enumerable（同 bst）。
#   - floor / ceil / range_query：词表 §1.5 在词表内但本版不定义不实现
#     （契约 §1 裁剪，§6 登记）。
#   - 旋转（LL/RR/LR/RL）是实现内部手段，**不进公开方法集**（00-naming
#     §1.6）；旋转形态可观测对账走矩阵的 assert_preorder（契约 §4 补充约定）。
#
# 裁剪决策注记（契约 §1，与 bst.md §1 逐条对齐）：
#   - 中序遍历不走公开 API（由矩阵 assert_inorder 承载）；先序/后序快照
#     由 runner 统一实现；本类不 include Enumerable；
#   - 纯键集（key-only）：find(k) 返回 k 本身；
#   - 平衡不变量（BF ∈ {-1,0,1}）无公开观测面——白盒校验列为单元测试
#     实现层职责（契约 §4 补充约定）。
#
# 载体（二叉链表 + 高度域，契约 §1：实现细节）：结点 Struct(key + left +
# right + height)；left/right 为 Node 或 nil（空子树，高度 0）。
#
# 插入/删除实现选型：**递归式**（教材递归下降 + 回溯再平衡，王道 5.4.2
# 口径）。递归骨架在回溯时返回（可能旋转后的）新子树根，父链由递归赋值
# 自然接回（node.left = insert_rec(node.left, e)），无需父指针——与
# C++ unique_ptr 链式 AVL 同构。
#
# 复杂度表（契约 §4；AVL 树高恒 O(log n)——正是 AVL 存在意义，与 BST 退化
# O(n) 的关键差异）：
#   | 方法     | best | avg     | worst   | space | 备注                              |
#   |----------|------|---------|---------|-------|-----------------------------------|
#   | insert   | O(1) | O(log n)| O(log n)| O(1)  | 递归下降 + 至多一次旋转          |
#   | erase    | O(1) | O(log n)| O(log n)| O(1)  | 递归下降 + 逐层至多一次旋转      |
#   | find     | O(1) | O(log n)| O(log n)| O(1)  | 沿性质下降                        |
#   | contains | O(1) | O(log n)| O(log n)| O(1)  | 与 find 同路径                    |
#   | min      | O(1) | O(log n)| O(log n)| O(1)  | 沿左链下降                        |
#   | max      | O(1) | O(log n)| O(log n)| O(1)  | 沿右链下降                        |
#   | size     | O(1) | O(1)    | O(1)    | O(1)  | @size 计数字段                   |
#   | empty    | O(1) | O(1)    | O(1)    | O(1)  |                                  |
#   | clear    | O(1) | O(n)    | O(n)    | O(1)  | root 置 nil，结点由 GC 回收       |
#
# 引用语义（契约 §3 三语言分立口径下随 Ruby 惯例）：Ds::Avl.new 返回引用
#   语义对象；赋值为别名；深拷贝由使用方自行 Marshal（递归深拷贝，含全部
#   子树与高度域；dup 仅浅拷贝，递归结构的 dup 不递归，须用 Marshal）。
#
# 方法级错误约定（契约 §4，errors.json ruby 列）：
#   - insert(e)：沿性质下降，已存在键抛 RuntimeError（dslib.KEY_EXISTS）；
#     先检查后变更（fail before mutate）。
#   - erase(e)：教材三情形（叶 / 单孩子 / 双孩子取直接前驱）+ 自下而上
#     逐层再平衡。空树或键不存在抛 KeyError（dslib.NOT_FOUND）。
#   - find(e)：找到返回键本身；空树或键不存在抛 KeyError（dslib.NOT_FOUND）。
#   - contains(e)：空树恒假，无错误路径。
#   - min/max：最左下/最右下结点键。空树抛 RuntimeError（dslib.EMPTY）。
module Ds
  # 平衡二叉树（AVL）。规范顺序为中序（严格递增键序列，契约 §5）；错误码
  # 见 spec/errors.json。
  class Avl
    # 不 include Enumerable（同 bst：find 避让，中序观测走 runner 断言词）。

    # 与矩阵文件头 spec_version 对账的版本标识（契约 §6 / FORMAT.md §5）。
    SPEC_ID = "dslib.avl@1"

    # 二叉链表结点（key + left + right + height；高度域方案，nil 高度 = 0）。
    Node = Struct.new(:key, :left, :right, :height)

    # 构造空树（契约 §3：不接受参数；结点用 insert 逐个插入构建）。
    def initialize
      @root = nil
      @size = 0
    end

    # 插入：e 作为新叶按 BST 性质插入，自下而上检查平衡，至多一处失衡按
    # 四型旋转恢复（王道 5.4.2）。O(log n)。已存在键抛 RuntimeError
    # （dslib.KEY_EXISTS，fail before mutate——下降沿途不改任何结点，抛错
    # 路径树不变）。
    def insert(e)
      @root = insert_rec(@root, e)
      @size += 1
      nil
    end

    # 按键删除：教材三情形（bst.md §4 方法 2 同口径，双孩子取直接前驱）+
    # 自被删位置逐层向上再平衡（删除可能多处失衡，王道 5.4.2 删除讨论）。
    # O(log n)。空树或键不存在抛 KeyError（dslib.NOT_FOUND，fail before
    # mutate——先沿下降定位，命中后才变更）。
    def erase(e)
      found = [false]
      @root = erase_rec(@root, e, found)
      raise KeyError, "dslib.NOT_FOUND: key #{e} not found in AVL" unless found[0]

      @size -= 1
      nil
    end

    # 只读查找：返回键 e 本身（key-only）。O(log n)。
    # 空树或键不存在抛 KeyError（dslib.NOT_FOUND）。不改状态。
    def find(e)
      cur, = locate(e)
      raise KeyError, "dslib.NOT_FOUND: key #{e} not found in AVL" if cur.nil?

      cur.key
    end

    # 谓词：存在键 e 返回真，否则假；空树恒假。O(log n)。无错误路径。
    def contains(e)
      cur, = locate(e)
      !cur.nil?
    end

    # 只读最小键（最左下结点）。O(log n)。空树抛 RuntimeError（dslib.EMPTY）。
    def min
      raise RuntimeError, "dslib.EMPTY: min from empty AVL" if @root.nil?

      cur = @root
      cur = cur.left until cur.left.nil?
      cur.key
    end

    # 只读最大键（最右下结点）。O(log n)。空树抛 RuntimeError（dslib.EMPTY）。
    def max
      raise RuntimeError, "dslib.EMPTY: max from empty AVL" if @root.nil?

      cur = @root
      cur = cur.right until cur.right.nil?
      cur.key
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
  # Avl 第二节（private 辅助层，同一文件内 reopen class Avl）：本节 reopen
  # 使 ClassLength 度量按节独立（rubocop 门禁要求的既有手法，与 bst.rb
  # 同口径）。内容：下降定位（locate）/ 递归插入（insert_rec）/ 递归删除
  # （erase_rec + detach_min）/ 高度与 BF 工具。
  # ---------------------------------------------------------------------------
  class Avl
    private

    # 沿性质下降定位键 e（find/contains 共用骨架）：返回 [cur, parent]。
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

    # 递归插入（教材递归式 AVL 插入）：沿 BST 性质下降至空位挂新叶，回溯
    # 时更新高度并检查失衡。命中已存在键抛 KEY_EXISTS（fail before mutate）。
    # 返回（可能旋转后的）子树根。
    def insert_rec(node, e)
      if node.nil?
        return Node.new(e, nil, nil, 1)
      end
      if e == node.key
        raise RuntimeError, "dslib.KEY_EXISTS: key #{e} already exists in AVL"
      end

      if e < node.key
        node.left = insert_rec(node.left, e)
      else
        node.right = insert_rec(node.right, e)
      end
      update_height(node)
      rebalance(node)
    end

    # 递归删除（教材递归式 AVL 删除 + 逐层再平衡）：沿 BST 性质下降定位键，
    # 命中后按三情形摘除（叶 / 单孩子 / 双孩子取直接前驱），回溯时更新高度
    # 并再平衡（删除可能多处失衡，逐层处理）。found[0] 标记命中/未命中。
    # 返回（可能再平衡后的）子树根。
    def erase_rec(node, e, found)
      return nil if node.nil?

      if e < node.key
        node.left = erase_rec(node.left, e, found)
      elsif e > node.key
        node.right = erase_rec(node.right, e, found)
      else
        # 命中：e == node.key
        found[0] = true
        if node.left.nil?
          return node.right # 叶 → nil、右单孩子 → 右孩子
        elsif node.right.nil?
          return node.left  # 左单孩子 → 左孩子
        end
        # 双孩子：取直接前驱（左子树最右结点）的键填入，再递归删该前驱。
        pred = max_node(node.left)
        node.key = pred.key
        node.left = erase_rec(node.left, pred.key, found)
        # found 已为 true（前驱必存在），无需重置
      end
      update_height(node)
      rebalance(node)
    end

    # 左子树最右结点（直接前驱载体，bst.md §4 方法 2 情形 3 同口径）。
    def max_node(node)
      cur = node
      cur = cur.right until cur.right.nil?
      cur
    end

    # 结点高度（nil = 0）。
    def height(node)
      node.nil? ? 0 : node.height
    end

    # 平衡因子 BF = height(left) - height(right)（王道 5.4.2 口径）。
    def balance_factor(node)
      return 0 if node.nil?

      height(node.left) - height(node.right)
    end

    # 更新结点高度（取左右孩子高度较大者 + 1）。
    def update_height(node)
      return if node.nil?

      node.height = 1 + [height(node.left), height(node.right)].max
    end
  end

  # ---------------------------------------------------------------------------
  # Avl 第三节（private 旋转层，reopen class Avl 分节）：四型旋转
  # （LL/RR/LR/RL）+ 插入/删除共用的再平衡判定。
  # ---------------------------------------------------------------------------
  class Avl
    private

    # 再平衡（插入至多一处、删除逐层多处，同一逻辑）：按 BF 与孩子 BF
    # 判定四型并旋转恢复。插入与删除共用——删除时 BF=0 的孩子判为
    # LL/RR（单旋），王道 5.4.2 删除讨论的合并处理。
    def rebalance(node)
      bf = balance_factor(node)
      if bf > 1
        # 左重：LL 或 LR
        if balance_factor(node.left) >= 0
          rotate_right(node) # LL 型：右旋
        else
          node.left = rotate_left(node.left) # LR 型：先左旋左孩子
          rotate_right(node)                 # 再右旋
        end
      elsif bf < -1
        # 右重：RR 或 RL
        if balance_factor(node.right) <= 0
          rotate_left(node) # RR 型：左旋
        else
          node.right = rotate_right(node.right) # RL 型：先右旋右孩子
          rotate_left(node)                     # 再左旋
        end
      else
        node
      end
    end

    # 右旋（以 node 为轴，左孩子上提）——LL 型修复；返回新子树根。
    # 教材：node 的左孩子 L 上提，node 下沉为 L 的右孩子，L 的原右子树
    # 成为 node 的左子树。
    def rotate_right(node)
      l = node.left
      node.left = l.right
      l.right = node
      update_height(node)
      update_height(l)
      l
    end

    # 左旋（以 node 为轴，右孩子上提）——RR 型修复；返回新子树根。
    # 教材：node 的右孩子 R 上提，node 下沉为 R 的左孩子，R 的原左子树
    # 成为 node 的右子树。
    def rotate_left(node)
      r = node.right
      node.right = r.left
      r.left = node
      update_height(node)
      update_height(r)
      r
    end
  end
end
