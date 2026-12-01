# frozen_string_literal: true

# Ds::BST —— 二叉排序树（Binary Sort Tree / 二叉查找树），dslib 实现之
# Ruby 版。
#
# 契约：spec/containers/bst.md @ spec_version 1（SPEC_ID 见类内常量）。
#
# 教材对应（契约 §1）：
#   - 严蔚敏《数据结构（C 语言版）》§9.2 动态查找表——§9.2.1 二叉排序树
#     （定义、插入、删除、查找；核准口径：BST 对应 §9.2.1）。
#   - 王道《数据结构考研复习指导》第 5 章树与二叉树：5.4 树的应用——
#     5.4.1 二叉排序树（含删除三情形）。
#
# 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
#   教材伪码为 1-based 下标，本库公开方法一律 0-based（本结构无下标方法，
#   此条随契约 §1 全局约定）；存储载体（二叉链表）为实现细节，契约只约束
#   行为。
#
# 词表契合度注记（契约 §1）：
#   BST 是树族中词表契合度最高的结构——insert / erase / find / contains /
#   min / max 全部在 00-naming 词表内（§1.2 查找与成员 + §1.5 有序结构），
#   本结构无需任何词表外方法。
#   - find：00-naming §2 避让表载明「Ruby Enumerable#find 语义冲突——规范
#     方法仍名 find，语义以契约为准；Ruby 端文档必须标注差异」。本类定义
#     #find 且**不 include Enumerable**（见 each 注记），find 语义即契约
#     语义：找到返回键本身、未找到抛 KeyError（dslib.NOT_FOUND），与
#     Enumerable#find（返回首个块真值元素 / nil）完全不同——本注释即避让表
#     要求的「差异标注」。
#   - floor / ceil / range_query：词表 §1.5 已在词表内但本版不定义不实现
#     （契约 §1 裁剪：返回值/哨兵口径随 M3 后续批次统一裁定，首版三语言
#     一致禁提供，契约 §6 登记）。
#
# 裁剪决策注记（契约 §1）：
#   - 中序遍历（BST 有序性的直接呈现）不走公开 API：由矩阵保留断言词
#     assert_inorder 承载（FORMAT.md §3）；先序/后序快照断言（assert_preorder
#     / assert_postorder）用于对账删除后的树形结构（runner 统一实现）；
#   - 本版为纯键集（key-only，不携带卫星数据）：find(k) 返回 k 本身（返回值
#     信息量在「找到 vs 抛错」的二值性，契约 §4 #3）；key+data 待提案；
#   - 「按序列建树」重载、深度、取根/孩子、结构相等：待词表扩展提案。
#
# 载体（二叉链表，契约 §1：实现细节）：结点用 Struct（key + left + right，
# 成员名避开 Ruby 关键字——无 next 类陷阱）；left/right 为 Node 或 nil
# （空子树）。
#
# 复杂度表（契约 §4；h = 树高：平衡 ~log n、退化单枝 n——两种形态实现
# 注释须点明，本表如实分列）：
#   | 方法     | best | avg     | worst | space | 备注                          |
#   |----------|------|---------|-------|-------|-------------------------------|
#   | insert   | O(1) | O(log n)| O(n)  | O(1)  | 沿性质下降至空位              |
#   | erase    | O(1) | O(log n)| O(n)  | O(1)  | 定位 + 情形 3 双下降          |
#   | find     | O(1) | O(log n)| O(n)  | O(1)  | 沿性质下降                    |
#   | contains | O(1) | O(log n)| O(n)  | O(1)  | 与 find 同一下降路径         |
#   | min      | O(1) | O(log n)| O(n)  | O(1)  | 沿左链下降                    |
#   | max      | O(1) | O(log n)| O(n)  | O(1)  | 沿右链下降                    |
#   | size     | O(1) | O(1)    | O(1)  | O(1)  | @size 计数字段               |
#   | empty    | O(1) | O(1)    | O(1)  | O(1)  |                               |
#   | clear    | O(1) | O(n)    | O(n)  | O(1)  | root 置 nil，结点由 GC 回收  |
#
# 引用语义（契约 §3 三语言分立口径下随 Ruby 惯例）：Ds::BST.new 返回引用
#   语义对象；赋值为别名；深拷贝由使用方自行 Marshal（递归深拷贝，含全部
#   子树；dup 仅浅拷贝——递归结构的 dup 不递归，须用 Marshal，本条为
#   树结构的 Ruby 端差异注明）。
#
# 方法级错误约定（契约 §4，errors.json ruby 列）：
#   - insert(e)：沿性质下降，已存在键抛 RuntimeError（dslib.KEY_EXISTS）；
#     先检查后变更（fail before mutate，契约 §2 不变量 5）。
#   - erase(e)：教材三情形（叶直接摘除 / 单孩子顶替 / 双孩子以直接前驱
#     替代并删除该前驱）。空树或键不存在抛 KeyError（dslib.NOT_FOUND）。
#   - find(e)：找到返回键本身；空树或键不存在抛 KeyError（dslib.NOT_FOUND）
#     ——「哨兵路径以异常承载」（契约 §4 #3）。
#   - contains(e)：空树恒假，无错误路径。
#   - min/max：最左下/最右下结点键。空树抛 RuntimeError（dslib.EMPTY）。
module Ds
  # 二叉排序树。规范顺序为中序（严格递增的有序键序列，契约 §5）；错误码见
  # spec/errors.json。
  class BST
    # 注意：**不 include Enumerable**。契约规范顺序（中序）虽良定义，但
    # Enumerable 派生的 #find（返回首个块真值元素/nil）与契约 #find（返回键
    # 本身/抛 KeyError）语义冲突且签名不同（块 vs 参数）——00-naming §2
    # 避让表裁定「规范方法仍名 find，语义以契约为准」，不混入 Enumerable
    # 即不存在遮蔽/混淆（中序观测走 runner 的 assert_inorder，公开面保持
    # 契约九方法）。

    # 与矩阵文件头 spec_version 对账的版本标识（契约 §6 / FORMAT.md §5）。
    SPEC_ID = "dslib.bst@1"

    # 二叉链表结点（key + left + right；成员名避开 Ruby 关键字）。
    Node = Struct.new(:key, :left, :right)

    # 构造空树（契约 §3：不接受参数；结点用 insert 逐个插入构建——BST
    # 建树 = 逐个 insert，教材口径）。
    def initialize
      @root = nil
      @size = 0
    end

    # 插入：e 作为新叶结点插入（沿 BST 性质下降到空位，教材插入算法）。
    # O(树高)。已存在键抛 RuntimeError（dslib.KEY_EXISTS，fail before
    # mutate：下降沿途不改任何结点，抛错路径树不变）。空树快捷路径之外，
    # 下降循环由 descend_and_insert 承担（教学骨架与控制流分层的对应物）。
    def insert(e)
      if @root.nil?
        @root = Node.new(e, nil, nil)
        @size += 1
        return nil
      end
      descend_and_insert(@root, e)
    end

    # 按键删除：教材三情形（王道 5.4.1 / 严蔚敏 §9.2.1）——叶直接摘除 /
    # 单孩子顶替 / 双孩子以直接前驱（左子树最右结点）的键填入被删结点、
    # 再删该前驱（前驱必无右孩子，归约叶/单孩子情形）。O(树高)。
    # 空树或键不存在抛 KeyError（dslib.NOT_FOUND，先定位后变更）。
    def erase(e)
      cur, parent = locate(e)
      raise KeyError, "dslib.NOT_FOUND: key #{e} not found in BST" if cur.nil?

      detach(cur, parent)
      nil
    end

    # 只读查找：返回键 e 本身（key-only：返回值的信息量在「找到 vs 抛错」
    # 二值性——哨兵路径以异常承载，00-naming §1.2 / 契约 §4 #3）。O(树高)。
    # 空树或键不存在抛 KeyError（dslib.NOT_FOUND）。不改状态。
    # 注意：本方法与 Ruby 内建 Enumerable#find 语义完全不同（00-naming §2
    # 避让表要求的差异标注，见类注释）。
    def find(e)
      cur, = locate(e)
      raise KeyError, "dslib.NOT_FOUND: key #{e} not found in BST" if cur.nil?

      cur.key
    end

    # 谓词：存在键 e 返回真，否则假；空树恒假。O(树高)。与 find 同一下降
    # 路径，出口换谓词。无错误路径。
    def contains(e)
      cur, = locate(e)
      !cur.nil?
    end

    # 只读最小键（最左下结点）。O(树高)。空树抛 RuntimeError（dslib.EMPTY）。
    def min
      raise RuntimeError, "dslib.EMPTY: min from empty BST" if @root.nil?

      cur = @root
      cur = cur.left until cur.left.nil?
      cur.key
    end

    # 只读最大键（最右下结点）。O(树高)。空树抛 RuntimeError（dslib.EMPTY）。
    def max
      raise RuntimeError, "dslib.EMPTY: max from empty BST" if @root.nil?

      cur = @root
      cur = cur.right until cur.right.nil?
      cur.key
    end

    # 结点个数。O(1)。契约 §2 不变量 3 的直接对应物（@size 计数字段）。
    def size
      @size
    end

    # 空树返回真，否则假。O(1)。契约 §2 不变量 4。
    def empty
      @size.zero?
    end

    # 清空全部结点，size == 0（root 置 nil + 计数清零；结点由 GC 回收，
    # 对应 C++ 递归析构 / R 版 root 置 NULL）。O(1)。
    def clear
      @root = nil
      @size = 0
      nil
    end
  end

  # ---------------------------------------------------------------------------
  # BST 第二节（private 辅助层，同一文件内 reopen class BST）：本节 reopen
  # 使 ClassLength 度量按节独立（rubocop 门禁要求的既有手法，与
  # matrix_runner.rb 文件头的分节注记同口径——非风格选择）。内容：下降
  # 定位（locate）/ 插入下降（descend_and_insert/attach_leaf）/ 删除三情形
  # 骨架（detach/attach/replace_by_predecessor）。
  # ---------------------------------------------------------------------------
  class BST
    private

    # 沿性质下降定位键 e（erase/find/contains 的共用骨架）：返回被命中
    # 结点与其父（[cur, parent]；未命中 cur 为 nil，根结点的 parent 为 nil）。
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

    # 非空树的插入下降循环（insert 的循环体分层）：沿性质下降至空位挂新
    # 叶；途中命中已存在键抛 KEY_EXISTS（fail before mutate：下降沿途不
    # 改任何结点）。
    def descend_and_insert(cur, e)
      loop do
        if e == cur.key
          raise RuntimeError, "dslib.KEY_EXISTS: key #{e} already exists in BST"
        end
        go_left = e < cur.key
        nxt = go_left ? cur.left : cur.right
        if nxt.nil?
          attach_leaf(cur, go_left, e)
          @size += 1
          return nil
        end
        cur = nxt
      end
    end

    # 把新叶 e 挂到 cur 的 go_left 方向（下降到空位时的单点接线）。
    def attach_leaf(cur, go_left, e)
      child = Node.new(e, nil, nil)
      if go_left
        cur.left = child
      else
        cur.right = child
      end
      nil
    end

    # 摘除结点 cur（父 parent，根结点时 parent 为 nil）并接回孩子——
    # 教材三情形的公共骨架：叶/单孩子走「孩子顶替」（pick_child 为 nil
    # 即叶），双孩子走「直接前驱替代」。
    def detach(cur, parent)
      if cur.left.nil? || cur.right.nil?
        child = cur.left || cur.right # 叶 → nil、单孩子 → 孩子
        attach(parent, cur, child)
        @size -= 1
        return nil
      end
      replace_by_predecessor(cur) # 双孩子：前驱键填入 + 摘前驱
      @size -= 1
      nil
    end

    # 把 child 接到 parent 原 cur 所在的方向（parent 为 nil 即 cur 是根：
    # 孩子直接成为新根）。
    def attach(parent, cur, child)
      if parent.nil?
        @root = child
      elsif parent.left.equal?(cur)
        parent.left = child
      else
        parent.right = child
      end
      nil
    end

    # 双孩子情形（契约 §4 #2 情形 3）：直接前驱（左子树最右结点）的键填入
    # 被删结点，再摘前驱（前驱必无右孩子——单孩子摘除）。
    def replace_by_predecessor(cur)
      pred_parent = cur
      pred = cur.left
      until pred.right.nil?
        pred_parent = pred
        pred = pred.right
      end
      cur.key = pred.key
      # 摘前驱：前驱必无右孩子，唯一可能的孩子是左。
      if pred_parent.left.equal?(pred)
        pred_parent.left = pred.left
      else
        pred_parent.right = pred.left
      end
      nil
    end
  end
end
