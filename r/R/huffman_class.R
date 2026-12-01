# dslib::Huffman —— 哈夫曼树（在线归一语义：无参构造 + 逐权值 insert 归一），
# dslib 五语言实现之 R 版。
#
# 契约：spec/containers/huffman.md @ spec_version 1（SPEC_ID 见类内 active
# binding）。
#
# 教材对应（契约 §1）：
#   - 王道《数据结构考研复习指导》（2026 版）第 5 章树与二叉树：
#     5.5 树与森林——5.5.1 哈夫曼树（带权路径长度、哈夫曼树定义、构造算法、
#     哈夫曼编码）。
#   - 严蔚敏《数据结构（C 语言版）》§6.3 遍历二叉树之后的应用讨论
#     （部分版次 §6.4/§6.5）——以王道 5.5.1 为核准口径，严著对照。
#
# 0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
#   哈夫曼树无下标公开操作（森林/树指针式导航，无下标语义）；教材伪码的
#   1-based 下标约定对本类无对应物，故本类不涉及下标换算。
#
# insert 语义重绑定为「哈夫曼语义」（契约 §4 方法 1，与 bst/avl/rbtree
# 的「单键有序插入」语义分叉——00-naming §1.2 允许结构特化）：
#   `insert(w)` = ① 新建权值 w 的孤儿叶入森林；② 立即归一——森林 ≥ 2 棵
#   时反复合并两棵根权最小树（教材合并规则：新根权 = 两子树根权之和，
#   根权小者为左子树），直至森林恰 1 棵。每次 insert 后森林恒归一（0 或
#   1 棵树），树形快照确定可对账。
#
# **诚实注记（契约 §1 教学定位注记，防误导）**：「立即归一」的**在线**
# 哈夫曼在部分权值序列下**不等于**教材「全部权值就位后一次构造」的最优
# 哈夫曼树（WPL 可能次优）。本容器承载的是哈夫曼「合并规则」的在线化
# 演示（贪心合并、根权计算、树形演化）；WPL 最优性依赖全部权值就位，属
# 一次性构造语义——待词表扩展提案（构造重载 build / WPL 计算均 §6 登记）。
#
# 归一合并不变量（确定性口径，契约 §2 不变量 4）：每轮归一中「取两棵根权
# 最小树」的并列打破规则——根权相同时，先入森林者优先（插入次序早的树
# 优先被取）；左右位分配——两树中根权较小者为左子树，根权并列时后入森林
# 者（较晚进入森林的那棵）为左子树（先入者优先被取作第二棵，即右子树）。
# 教材未规定并列情形（哈夫曼树不唯一），本契约定死该全序规则以保证五
# 语言树形逐位一致（矩阵 assert_preorder 依赖此确定性）。
#
# 状态不变量（契约 §2）在本类的对应物：
#   1. 哈夫曼形态不变量：森林中每棵树为二叉树；非空且已归一（size() > 0
#      时森林恰 1 棵树）。叶 = 历次 insert 的权值叶（叶值 = 用户插入的
#      权值，允许同值）；内部结点 = 合并产生的和值结点（非用户数据，
#      contains 不匹配）；
#   2. 结点计数不变量（本结构特有口径）：size() == 树中全部结点个数
#      （叶 + 内部和值结点——与 bst 的「键个数」语义不同）；推论 k 次
#      insert 后 size == 2k-1；
#   3. 父权和不变量（合并正确性，判定性）：每个内部结点 x.key ==
#      x.left 子树根权 + x.right 子树根权（白盒校验职责见 §4 补充约定）；
#   4. 归一合并不变量（确定性口径，见上方）；
#   5. empty() == (size() == 0)；contains 空容器恒 FALSE 不抛错；
#   6. 无抛错方法（insert 不查重——权值允许重复；无 erase/find/min/max），
#      不变量以「insert 的归一循环原子完成」为口径：任何公开方法不产生
#      半归一状态。
#
# 载体（契约 §1：森林数组/二叉链表等为实现细节）：本实现选二叉链表 +
#   森林用 R list 承载。归一语义下森林至多 2 棵（insert 后立即归一），
#   list 规模极小（≤2），O(k) 扫描即 O(1)。每轮合并：森林取两棵 → 新根
#   environment 持有两子树所有权 → 森林只剩新根。归一后 forest_[[1]]
#   即归一后的唯一树根（size() > 0 时）。
#
# R6 引用语义（契约 §3 R 条目）：
#   Huffman$new() 返回引用语义对象；赋值（b <- a）为别名，不复制；
#   深拷贝必须显式调用 $clone()（本类自实现递归深拷贝，见 public$clone）。
#
# 词表方法 size/empty 的暴露方式（与九类同构，见 stack_class.R 同注释）：
#   public method + SPEC_ID active binding。

#' dslib Huffman: Huffman Tree with online merge-on-insert (R6 class)
#'
#' @description R6 类实现的哈夫曼树（在线归一语义：无参构造 + 逐权值
#'   `insert(w)` 入森林 + 立即归一合并），行为完全对齐三语言共享契约
#'   `spec/containers/huffman.md`（spec_version 1）。方法集（最小集）：
#'   `insert / contains / size / empty / clear`，名称与语义逐条取自契约，
#'   与 C++ / Python 实现可交叉验证。
#'
#' @details 教材对应：王道《数据结构考研复习指导》（2026 版）5.5.1
#'   （严蔚敏《数据结构（C 语言版）》§6.3+ 应用讨论对照）。
#'
#'   载体：森林（R list）+ 二叉链表——结点为含 key/left/right/is_leaf/seq
#'   的 environment（seq 存入森林次序，并列打破规则用）。
#'
#'   insert 语义重绑定（契约 §4 方法 1）：`insert(w)` = 新建权值 w 的孤儿
#'   叶入森林 + 立即归一（森林 ≥ 2 棵时反复合并两棵根权最小树，新根权 =
#'   两子树根权之和，根权小者为左子树）；每次 insert 后森林恒归一。
#'
#'   size() 返回**全部结点个数**（叶 + 内部和值结点，契约 §2 不变量 2——
#'   与 bst 的「键个数」语义不同）；推论 k 次 insert 后 size == 2k-1。
#'
#'   contains 只匹配叶权值（内部和值结点不参与匹配，契约 §4 方法 2）；
#'   空容器恒假，不抛错。
#'
#'   **教学定位注记**：「立即归一」的在线哈夫曼在部分权值序列下不等于
#'   教材「全部权值就位后一次构造」的最优哈夫曼树（WPL 可能次优）——
#'   本容器承载的是哈夫曼「合并规则」的在线化演示；WPL 最优性属一次性
#'   构造语义，待词表扩展提案（§6 登记）。
#'
#'   R6 引用语义：`Huffman$new()` 返回引用语义对象，赋值为别名，不复制；
#'   深拷贝必须显式调用 `$clone()`——递归复制子树，clone 后两个对象
#'   （含子树）互不影响。
#'
#'   本结构**无抛错方法**（insert 不查重——权值允许重复；无
#'   erase/find/min/max，契约 §1 裁剪）。
#'
#'   `SPEC_ID` 为类常量（active binding，只读），取值
#'   `"dslib.huffman@1"`，与矩阵文件头 `spec_version` 对账（FORMAT.md §5）。
#'
#'   复杂度（契约 §4）：insert O(1)（归一循环每轮 O(k)，k ≤ 2）；contains
#'   O(n)（全树叶扫描）；size/empty O(1)；clear O(1)。
#'
#' @return 构造器 `Huffman$new()` 返回一个新的 R6 `Huffman` 对象
#'   （引用语义）。
#' @examples
#' h <- Huffman$new()
#' h$insert(1)
#' h$insert(3)
#' h$size()       # 3（叶 1, 3 + 内部和值 4）
#' h$contains(3)  # TRUE
#' h$contains(4)  # FALSE（4 是内部和值，非用户叶权值）
#' @export
Huffman <- R6::R6Class(
  classname = "dslib.Huffman",
  cloneable = FALSE,
  public = list(
    # 插入（哈夫曼语义重绑定，契约 §4 方法 1）：
    #   ① 新建权值 e 的孤儿叶入森林（seq 记入森林次序——并列打破规则用）；
    #   ② 归一：森林 ≥ 2 棵时反复合并两棵根权最小树（并列与左右位全序规则
    #      见不变量 4：根权小者为左子树，并列时后入森林者为左），新内部
    #      结点权 = 两子树根权之和（不变量 3），至森林恰 1 棵。
    #   size 增量 = 1（此前森林为空）或 2（新叶 + 新内部结点）。
    #   前置条件：e 为正整数（值域 §1；允许重复权值，无 KEY_EXISTS 检查）；
    #   错误行为：无（本版不定义非正权值错误码——非正参数行为未定义，待
    #   提案；实现不得擅自抛词表外异常）。
    insert = function(e) {
      leaf <- private$new_leaf_(e)
      private$forest_ <- c(private$forest_, list(leaf))
      private$count_ <- private$count_ + 1L  # 新叶计入全部结点个数（不变量 2）
      # 归一：森林 ≥ 2 棵时反复合并。
      repeat {
        if (length(private$forest_) < 2L) {
          break
        }
        private$merge_two_min_()
      }
      invisible(NULL)
    },
    # 谓词（按叶权值匹配，契约 §4 方法 2）：存在值为 e 的**叶**返回真，
    # 否则假；内部和值结点不参与匹配（不变量 1）。空容器恒假，不抛错。
    # O(n)：全树叶扫描；叶数 = insert 次数 ≤ (size+1)/2。
    contains = function(e) {
      if (length(private$forest_) == 0L) {
        return(FALSE)
      }
      private$contains_rec_(private$forest_[[1L]], e)
    },
    # 全部结点个数（叶 + 内部和值结点，契约 §4 方法 3——与 bst 的「键个数」
    # 语义不同）。O(1)。只读观测（不变量 2 的直接对应物）。
    size = function() private$count_,
    # 空返回 TRUE，否则 FALSE。O(1)。只读观测（不变量 5）。
    empty = function() private$count_ == 0L,
    # 清空全部结点，森林清空。O(1)（list 载体整体重建）。
    # clear 后可继续 insert（回到空容器重新归一，契约 §7）。
    clear = function() {
      private$forest_ <- list()
      private$count_ <- 0L
      private$seq_ <- 0L  # 入森林次序归零（clear 后重新从 0 计，确保
      # 并列打破规则口径一致，对照 cpp/huffman.hpp 同口径）
      invisible(NULL)
    },
    # 深拷贝（契约 §3 R 条目）：返回逐结点独立的全新 R6 对象，clone 后
    # 两个对象（含子树）互不影响。实现方式：**递归深拷贝整树**（逐结点
    # 复制 key/left/right/is_leaf/seq 字段，复制后两树无共享结点）——与
    # bst/avl/rbtree 的「先序重放」clone 口径不同：哈夫曼树非搜索树，先序
    # 重放不保证重建恒等树形（叶的入森林次序 = insert 调用次序，但叶在
    # 树遍历中的次序由归一规则决定、不等于 insert 次序），故必须递归深
    # 拷贝整树（对照 cpp/huffman.hpp copy_tree 递归深拷贝同口径）。
    clone = function() {
      fresh <- Huffman$new()
      if (length(private$forest_) == 0L) {
        return(fresh)
      }
      fresh_forest <- list()
      for (i in seq_along(private$forest_)) {
        fresh_forest <- c(fresh_forest,
                          list(private$copy_tree_(private$forest_[[i]])))
      }
      # 直接写入 fresh 的 private 载体（白盒通道——R6 的 obj$.__enclos_env__
      # $private 赋值；fresh 是本类实例，private 字段可由类内方法访问，
      # 但跨实例需经 __enclos_env__ 通道）。count_ 与 seq_ 同步复制。
      fresh_priv <- fresh$.__enclos_env__$private
      fresh_priv$forest_ <- fresh_forest
      fresh_priv$count_ <- private$count_
      fresh_priv$seq_ <- private$seq_
      fresh
    }
  ),
  active = list(
    # 类常量（只读 active binding，契约 §6：与矩阵
    # spec/tests/huffman.json 头部 spec_version 对账；无 setter，
    # 赋值即报错——只读语义）。
    SPEC_ID = function() private$spec_id_
  ),
  private = list(
    # 森林载体（归一语义下规模 ≤ 1：insert 后立即归一）。
    # forest_[[1]] 即归一后的唯一树根（size() > 0 时）；空容器时 forest_
    # 为空 list。
    forest_ = list(),
    # 全部结点个数（叶 + 内部和值，不变量 2）。
    count_ = 0L,
    # 入森林次序计数器（clear 归零；每次新叶/新内部入森林时取值后自增）。
    seq_ = 0L,
    # 类常量（active binding SPEC_ID 的后备字段，只读语义由 active 保证）。
    spec_id_ = "dslib.huffman@1",
    # 叶结点构造：environment 模拟结点，含 key/left/right/is_leaf/seq
    # 五字段。is_leaf = TRUE（contains 只匹配叶）；seq = 入森林次序
    #（并列打破规则用——先入 seq 小者优先被取）。
    new_leaf_ = function(key) {
      node <- new.env(parent = emptyenv())
      node$key <- key
      node$left <- NULL
      node$right <- NULL
      node$is_leaf <- TRUE
      node$seq <- private$seq_
      private$seq_ <- private$seq_ + 1L
      node
    },
    # 内部结点构造：is_leaf = FALSE；seq = 入森林次序（合并时刻）。
    new_internal_ = function(key, left, right) {
      node <- new.env(parent = emptyenv())
      node$key <- key
      node$left <- left
      node$right <- right
      node$is_leaf <- FALSE
      node$seq <- private$seq_
      private$seq_ <- private$seq_ + 1L
      node
    },
    # 取森林中根权最小的两棵树（并列打破规则，不变量 4）：
    #   排序 key = (root_weight, seq_ascending)——根权相同时先入森林者
    #   （seq 小者）优先被取。返回两棵树在 forest_ 中的下标
    #   （first = 最小，second = 次小；first 的 (weight, seq) <= second 的）。
    #   forest_ 规模恒 2（归一语义下至多 2，insert 后 ≥ 2 即归一到 1）。
    pick_two_min_ = function() {
      a <- private$forest_[[1L]]
      b <- private$forest_[[2L]]
      # 排序 key：(weight, seq)，先入（seq 小）者优先。
      a_first <- (a$key < b$key) ||
        (identical(a$key, b$key) && a$seq < b$seq)
      if (a_first) {
        return(list(first = 1L, second = 2L))
      }
      list(first = 2L, second = 1L)
    },
    # 合并森林中两棵根权最小树（不变量 3 + 4）：
    #   取两棵最小树 t1（first，(weight,seq) 较小者）、t2（second）；
    #   左右位：根权较小者为左；根权并列时后入森林者（seq 较大者）为左。
    #   即：t1.weight < t2.weight → left=t1, right=t2；
    #       t1.weight == t2.weight → left=t2（后入，seq 大），right=t1（先入）。
    #   新根权 = t1.weight + t2.weight；新根 seq = seq_（入森林次序）。
    #   forest_ 移除两棵、加入新根（规模从 2 → 1）。
    merge_two_min_ = function() {
      idx <- private$pick_two_min_()
      first <- idx$first
      second <- idx$second
      t1 <- private$forest_[[first]]
      t2 <- private$forest_[[second]]
      # 先移除下标较大者，避免下标偏移。
      hi <- max(first, second)
      lo <- min(first, second)
      private$forest_ <- private$forest_[-hi]
      private$forest_ <- private$forest_[-lo]
      # 左右位分配（不变量 4）。
      if (t1$key < t2$key) {
        left_node <- t1   # 根权较小者为左
        right_node <- t2
      } else if (t2$key < t1$key) {
        left_node <- t2
        right_node <- t1
      } else {  # 根权并列：后入森林者（seq 较大者）为左
        if (t1$seq > t2$seq) {  # t1 后入（seq 大）→ 左
          left_node <- t1
          right_node <- t2
        } else {
          left_node <- t2
          right_node <- t1
        }
      }
      new_weight <- left_node$key + right_node$key
      root <- private$new_internal_(new_weight, left_node, right_node)
      private$count_ <- private$count_ + 1L  # 新内部结点
      private$forest_ <- c(private$forest_, list(root))
      invisible(NULL)
    },
    # contains 递归：只匹配叶权值（内部和值不参与，不变量 1）。
    contains_rec_ = function(node, e) {
      if (is.null(node)) {
        return(FALSE)
      }
      if (isTRUE(node$is_leaf)) {
        return(identical(node$key, e))  # 叶：匹配权值
      }
      # 内部结点：不匹配，递归两子树。
      private$contains_rec_(node$left, e) ||
        private$contains_rec_(node$right, e)
    },
    # 递归深拷贝单棵子树（clone 用）：逐结点复制 key/left/right/is_leaf/seq
    # 五字段，复制后与原树无任何共享结点（对照 cpp/huffman.hpp copy_tree）。
    copy_tree_ = function(node) {
      if (is.null(node)) {
        return(NULL)
      }
      dst <- new.env(parent = emptyenv())
      dst$key <- node$key
      dst$is_leaf <- node$is_leaf
      dst$seq <- node$seq
      dst$left <- private$copy_tree_(node$left)
      dst$right <- private$copy_tree_(node$right)
      dst
    }
  )
)
