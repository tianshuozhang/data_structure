# dslib::BinaryTree —— 裸二叉树（无键值语义、无排序不变量），
# 完全二叉树补位插入 + 按值删除，dslib 三语言实现之 R 版。
#
# 契约：spec/containers/binarytree.md @ spec_version 1
#（SPEC_ID 见类内 active binding）。
#
# 教材对应（契约 §1）：
#   - 严蔚敏《数据结构（C 语言版）》§6.1 二叉树的定义、§6.2 二叉树的性质与
#     存储结构（§6.2.2 顺序存储）、§6.3 遍历二叉树。
#   - 王道《数据结构考研复习指导》第 5 章树与二叉树：5.2.1 定义与特性、
#     5.2.2 存储结构、5.2.3 遍历。
#
# 0-based 与教材 1-based 差异说明（契约 §1/§2 / 开发文档 §6）：
#   教材完全二叉树位序为 1-based（位序 i 的孩子为 2i/2i+1、双亲为
#   floor(i/2)）；本库内部一律 0-based：位序 i 的孩子为 2i+1/2i+2、
#   双亲为 (i-1) %/% 2（整除下取）。insert 补位即 0-based 位序 size 起填，
#   erase 末结点即 0-based 位序 size-1。
#
# 状态不变量（契约 §2）在本类的对应物：
#   1. size() == size_（size_ 恒等于 length(items_)，规模即载体长度）；
#   2. 完全二叉树形态不变量：结点恒占据 0-based 位序 0..size-1，无空洞
#      （insert 逐次补位 + erase 末结点填补的直接推论；层序序列即
#      items_ 本身的位序正序）；
#   3. empty() == (size() == 0)；空树 contains 恒 FALSE 不抛错；
#   4. erase 按值删除的确定口径：层序序列（位序）中第一个值为 e 的结点；
#   5. 抛错路径不改任何状态（fail before mutate：erase 先检查后变更）；
#   6. 无唯一性不变量：允许同值结点并存（insert 不查重、不抛 KEY_EXISTS，
#      与 BST 对照）。
#
# 载体（契约 §1：层序补位 insert 与末结点填补 erase 采用顺序载体最自然，
# 下标即完全二叉树位序，本实现选定 list 顺序载体；二叉链表/顺序为实现
# 细节，契约只约束行为）：
#   items_[[i]] 即 0-based 位序 i 的结点值；孩子 2i+1/2i+2、双亲
#   (i-1) %/% 2。完全树恒成立（不变量 2），无需链式结构即可保证全部可观测
#   行为与契约推演逐位一致。
#
# R6 引用语义（契约 §3 R 条目）：
#   BinaryTree$new() 返回引用语义对象；赋值（b <- a）为别名，不复制；
#   深拷贝必须显式调用 $clone()（本类自实现深拷贝，见 public$clone）。
#
# 词表方法 size/empty 的暴露方式（与九类同构，见 stack_class.R 同注释）：
#   public method（$size() / $empty() 带括号）+ SPEC_ID active binding。

#' dslib BinaryTree: bare Binary Tree with complete-tree insertion (R6 class)
#'
#' @description R6 类实现的裸二叉树（无键值语义、无排序不变量；本版插入
#'   语义为「按完全二叉树层序补位」），行为完全对齐三语言共享契约
#'   `spec/containers/binarytree.md`（spec_version 1）。方法集：
#'   `insert / erase / contains / size / empty / clear`，名称与语义逐条
#'   取自契约，与 C++ / Python 实现可交叉验证。
#'
#' @details 教材对应：严蔚敏《数据结构（C 语言版）》§6.1–§6.3、王道复习
#'   指导第 5 章 5.2。
#'
#'   下标约定：教材位序 1-based（位序 i 的孩子 2i/2i+1、双亲 floor(i/2)），
#'   本库内部一律 0-based（孩子 `2i+1`/`2i+2`、双亲 `(i-1)%/%2`）。
#'
#'   载体：完全二叉树顺序（数组）表示——`insert` 层序补位即位序 `size+1`
#'   处放入（0-based 位序 `size`）；`erase` 删层序第一个 e、末结点补位。
#'   从空树起逐次补位，结点恒填满 0-based 位序 0..size-1，树恒为完全
#'   二叉树（契约 §2 不变量 4）。
#'
#'   R6 引用语义：`BinaryTree$new()` 返回引用语义对象，赋值为别名，不复制；
#'   深拷贝必须显式调用 `$clone()`——clone 后两个对象（含子树）互不影响。
#'
#'   错误约定（`spec/errors.json`）：空树或不包含 e 的 `erase` 抛
#'   `simpleError`，消息含 `"dslib.NOT_FOUND"`（`stop()` 产生）；先检查
#'   后变更（fail before mutate）。
#'
#'   `SPEC_ID` 为类常量（active binding，只读），取值
#'   `"dslib.binarytree@1"`，与矩阵文件头 `spec_version` 对账
#'   （FORMAT.md §5）。
#'
#'   复杂度（契约 §4，顺序载体）：insert O(1)（位序直达尾接）；erase 定位
#'   O(n) 层序扫描 + O(1) 末结点填补；contains O(n)；size/empty O(1)；
#'   clear O(1)（载体整体重建）。
#'
#' @return 构造器 `BinaryTree$new()` 返回一个新的 R6 `BinaryTree` 对象
#'   （引用语义）。
#' @examples
#' t <- BinaryTree$new()
#' t$insert(1)
#' t$insert(2)
#' t$insert(3)
#' t$size()      # 3
#' t$contains(2) # TRUE
#' t$erase(1)
#' t$size()      # 2
#' @export
BinaryTree <- R6::R6Class(
  classname = "dslib.BinaryTree",
  cloneable = FALSE,
  public = list(
    # 层序补位插入：e 放入位序 size+1（0-based 位序 size）处，size 增 1。
    # 完全树补位在顺序载体下即尾接，O(1)（契约 §4 #1：顺序载体位序直达）。
    # 前置条件：无（接受任意元素，允许同值结点，契约 §2 不变量 6）；
    # 错误行为：无。
    insert = function(e) {
      private$items_ <- c(private$items_, list(e))
      invisible(NULL)
    },
    # 按值删除：删层序序列中第一个值为 e 的结点——层序最末结点（位序
    # size-1，完全树中必为叶）摘下、填补被删位（挂到被删结点的父结点
    # 原方向）；被删结点恰为层序最末结点则直接摘下；其余结点位序不变，
    # 树仍为完全二叉树。定位 O(n)（层序扫描）+ 填补 O(1)。
    # 前置条件：树非空且存在值为 e 的结点；空树或未含 e 抛 simpleError，
    # 消息含 "dslib.NOT_FOUND"；先检查后变更（fail before mutate，
    # 抛错路径下 size 与树结构不变，契约 §2 不变量 5）。
    erase = function(e) {
      if (private$size_() == 0L) {
        stop("dslib.NOT_FOUND: erase from empty binary tree", call. = FALSE)
      }
      target <- NA_integer_  # 层序序列中第一个命中位（0-based；全树无 NA 值域）
      for (i in seq_along(private$items_)) {
        if (identical(private$items_[[i]], e)) {
          target <- i
          break  # 第一个命中即定位（层序确定口径，契约 §2 不变量 4）
        }
      }
      if (is.na(target)) {
        stop("dslib.NOT_FOUND: erase: value not found in binary tree",
             call. = FALSE)
      }
      n <- private$size_()
      last <- private$items_[[n]]
      if (identical(target, n)) {
        private$items_ <- private$items_[-n]  # 恰为末结点：直接摘下
      } else {
        # 末结点值写入被删位、尾位移除——其余位序不变（末结点必为叶，
        # 无子树搬移问题，契约 §1 论证）。
        private$items_[[target]] <- last
        private$items_ <- private$items_[-n]
      }
      invisible(NULL)
    },
    # 谓词：树中存在值为 e 的结点返回 TRUE，否则 FALSE；空树恒 FALSE。
    # O(n)（全树扫描；不区分同值结点个数，契约 §4 #3）。不改状态。
    contains = function(e) {
      for (i in seq_along(private$items_)) {
        if (identical(private$items_[[i]], e)) {
          return(TRUE)
        }
      }
      FALSE
    },
    # 结点个数。O(1)。只读观测（契约 §2 不变量 2 的直接对应物）。
    size = function() private$size_(),
    # 空返回 TRUE，否则 FALSE。O(1)。只读观测（契约 §2 不变量 3）。
    empty = function() private$size_() == 0L,
    # 清空全部结点，size == 0。O(1)（list 载体整体重建，契约 §4 #6）。
    clear = function() {
      private$items_ <- list()
      invisible(NULL)
    },
    # 深拷贝（契约 §3 R 条目）：返回逐元素独立的全新 R6 对象，clone 后
    # 两个对象（含子树）互不影响。实现方式：new 一个空树，沿层序（=
    # items_ 位序正序，契约 §5 规范顺序）经公开 API insert 重放——重放
    # 只触碰新对象的公开接口，天然保证与原对象无任何共享引用。
    clone = function() {
      fresh <- BinaryTree$new()
      for (i in seq_along(private$items_)) {
        fresh$insert(private$items_[[i]])
      }
      fresh
    }
  ),
  active = list(
    # 类常量（只读 active binding，契约 §6：与矩阵
    # spec/tests/binarytree.json 头部 spec_version 对账；无 setter，
    # 赋值即报错——只读语义）。
    SPEC_ID = function() private$spec_id_
  ),
  private = list(
    # 顺序载体：完全二叉树位序正序（0-based 位序 i 的孩子 2i+1/2i+2、
    # 双亲 (i-1) %/% 2；层序序列即本载体正序，契约 §5）。
    items_ = list(),
    # 实际结点个数（恒等于 length(items_)，契约 §2 不变量 2 的字段
    # 对应物）。
    size_ = function() length(private$items_),
    # 类常量（active binding SPEC_ID 的后备字段，只读语义由 active 保证）。
    spec_id_ = "dslib.binarytree@1"
  )
)
