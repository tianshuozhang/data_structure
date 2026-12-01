# dslib::BST —— 二叉排序树（二叉查找树，纯键集），dslib 三语言实现之 R 版。
#
# 契约：spec/containers/bst.md @ spec_version 1（SPEC_ID 见类内 active binding）。
#
# 教材对应（契约 §1）：
#   - 严蔚敏《数据结构（C 语言版）》§9.2 动态查找表——§9.2.1 二叉排序树
#     （定义、插入、删除、查找）。
#   - 王道《数据结构考研复习指导》第 5 章 5.4.1 二叉排序树（含删除三情形）。
#
# 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
#   教材伪码为 1-based 下标，本库内部一律 0-based；BST 本实现用环境结点
#   （二叉链表载体），不存在数组下标，「0-based」在本类对应「指针式导航
#   （无下标语义）」，位序换算仅见于 heap/binarytree 的顺序载体。
#
# 状态不变量（契约 §2）在本类的对应物：
#   1. BST 性质（判定性，递归）：任意结点的左子树键全 < 根键 < 右子树键
#      （严格不等，递归闭合）——中序遍历严格递增（assert_inorder 可验证
#      的等价形态）；
#   2. 键唯一性：insert 对已存在键抛 KEY_EXISTS（fail before mutate），
#      树中不存在重复键；
#   3. size() == size_（私有计数，O(1) 观测）；
#   4. empty() == (size() == 0)；空树 erase/find 抛 NOT_FOUND、min/max
#      抛 EMPTY；contains 空树恒 FALSE 不抛错；
#   5. 抛错路径不改任何状态（fail before mutate，不变量 5）。
#
# 载体（契约 §1：存储载体为实现细节，本实现选二叉链表——BST 的教材
# 本体表示）：每个结点是含 key/left/right 三字段的 environment（R 无
# 指针，environment 引用语义即 R 惯用的结点模拟，与 linklist 同机制）：
#   new_node <- new.env(parent = emptyenv()); new_node$key <- ...
# 结点构造统一走 private$new_node_（单一入口，避免复制粘贴）。
#
# R6 引用语义（契约 §3 R 条目）：
#   BST$new() 返回引用语义对象；赋值（b <- a）为别名，不复制；
#   深拷贝必须显式调用 $clone()（本类自实现递归深拷贝，见 public$clone）。
#
# 词表方法 size/empty 的暴露方式（与九类同构，见 stack_class.R 同注释）：
#   public method + SPEC_ID active binding。
#
# 中序遍历有序性教学（契约 §4 补充约定）：中序序列由矩阵保留断言词
# assert_inorder 承载（runner 统一实现），实现公开面不出现遍历方法名
#（00-naming §1.6）——本类公开方法严格止于词表九方法。

#' dslib BST: Binary Search Tree (key-only, R6 class)
#'
#' @description R6 类实现的二叉排序树（纯键集、不携带卫星数据），行为完全
#'   对齐三语言共享契约 `spec/containers/bst.md`（spec_version 1）。
#'   方法集：`insert / erase / find / contains / min / max / size / empty /
#'   clear`，名称与语义逐条取自契约，与 C++ / Python 实现可交叉验证。
#'
#' @details 教材对应：严蔚敏《数据结构（C 语言版）》§9.2.1、王道复习指导
#'   第 5 章 5.4.1。
#'
#'   载体：二叉链表——结点为含 key/left/right 的 environment（R 无指针，
#'   environment 引用语义模拟结点）。
#'
#'   键值域：整数纯键集；键唯一（重复 insert 抛 KEY_EXISTS）；中序遍历
#'   严格递增（由矩阵 `assert_inorder` 断言承载，不进公开 API）。
#'
#'   `find(k)` 只读返回键本身（key-only 语义下返回值信息量在「找到 vs
#'   抛错」二值性，未找到抛 NOT_FOUND 即哨兵路径以异常承载）。
#'
#'   R6 引用语义：`BST$new()` 返回引用语义对象，赋值为别名，不复制；
#'   深拷贝必须显式调用 `$clone()`——递归复制子树，clone 后两个对象
#'   （含子树）互不影响。
#'
#'   错误约定（`spec/errors.json`）：重复键 `insert` 抛 `simpleError`
#'   消息含 `"dslib.KEY_EXISTS"`；空树/键不存在 `erase/find` 抛
#'   `"dslib.NOT_FOUND"`；空树 `min/max` 抛 `"dslib.EMPTY"`；先检查
#'   后变更（fail before mutate）。
#'
#'   `SPEC_ID` 为类常量（active binding，只读），取值 `"dslib.bst@1"`，
#'   与矩阵文件头 `spec_version` 对账（FORMAT.md §5）。
#'
#'   复杂度（契约 §4）：insert/erase/find/contains/min/max 树高支配——
#'   平衡 ~O(log n)、退化单枝 O(n)（实现注释两种形态见各方法）；
#'   size/empty O(1)；clear O(1)（根引用置空）。
#'
#' @return 构造器 `BST$new()` 返回一个新的 R6 `BST` 对象（引用语义）。
#' @examples
#' t <- BST$new()
#' t$insert(5)
#' t$insert(3)
#' t$insert(8)
#' t$size()     # 3
#' t$find(3)    # 3
#' t$min()      # 3
#' t$max()      # 8
#' t$erase(3)
#' t$size()     # 2
#' @export
BST <- R6::R6Class(
  classname = "dslib.BST",
  cloneable = FALSE,
  public = list(
    # 插入：e 沿 BST 性质下降到空位、作为新叶插入，size 增 1。
    # O(树高)：平衡 ~log n / 退化单枝 n（契约 §4 #1 注明两种形态）。
    # 前置条件：e 不与已有键重复；已存在抛 simpleError 消息含
    # "dslib.KEY_EXISTS"，fail before mutate（沿树下降**先**到重键
    # 或空位才动状态——检查与变更同一遍下降，抛错时树未动）。
    insert = function(e) {
      if (is.null(private$root_)) {
        private$root_ <- private$new_node_(e)
        private$count_ <- private$count_ + 1L
        return(invisible(NULL))
      }
      cur <- private$root_
      repeat {
        if (identical(cur$key, e)) {
          stop("dslib.KEY_EXISTS: insert: key already exists in BST",
               call. = FALSE)
        }
        go_left <- e < cur$key
        nxt <- if (go_left) cur$left else cur$right
        if (is.null(nxt)) {
          if (go_left) {
            cur$left <- private$new_node_(e)
          } else {
            cur$right <- private$new_node_(e)
          }
          private$count_ <- private$count_ + 1L
          return(invisible(NULL))
        }
        cur <- nxt
      }
    },
    # 按键删除：删除键为 e 的结点，教材三情形（王道 5.4.1 / 严蔚敏
    # §9.2.1 删除算法）：叶——直接摘除；单孩子——孩子顶替；双孩子——
    # 直接前驱（左子树最右结点）的键填入被删结点，再删该前驱结点
    # （前驱必无右孩子，归约叶/单孩子情形）。O(树高)。
    # 前置条件：树非空且存在键 e；否则抛 simpleError 消息含
    # "dslib.NOT_FOUND"（fail before mutate：先定位、定位失败即抛错，
    # 树不动）。
    erase = function(e) {
      # 定位被删结点及其父（沿性质下降一遍；root 的 parent 为 NULL）。
      parent <- NULL
      cur <- private$root_
      found <- FALSE
      repeat {
        if (is.null(cur)) {
          break  # 下降到空位：未命中
        }
        if (identical(cur$key, e)) {
          found <- TRUE
          break
        }
        parent <- cur
        cur <- if (e < cur$key) cur$left else cur$right
      }
      if (!found) {
        stop("dslib.NOT_FOUND: erase: key not found in BST", call. = FALSE)
      }
      # 接孩子：对 root 的情形 parent 为 NULL。
      pick_child <- function() {
        if (is.null(cur$left)) cur$right
        else if (is.null(cur$right)) cur$left
        else NULL  # 双孩子：走前驱替代分支
      }
      if (is.null(cur$left) || is.null(cur$right)) {
        # 情形 1+2 合并：叶（两 NULL → pick NULL）或单孩子（孩子顶替）。
        child <- pick_child()
        if (is.null(parent)) {
          private$root_ <- child
        } else if (identical(parent$left, cur)) {
          parent$left <- child
        } else {
          parent$right <- child
        }
        private$count_ <- private$count_ - 1L
        return(invisible(NULL))
      }
      # 情形 3 双孩子：直接前驱（左子树最右结点）的键填入被删结点，
      # 再摘前驱（前驱必无右孩子——单孩子摘除复用同构代码）。
      pred_parent <- cur
      pred <- cur$left
      repeat {
        if (is.null(pred$right)) {
          break
        }
        pred_parent <- pred
        pred <- pred$right
      }
      cur$key <- pred$key
      pred_child <- pred$left  # 前驱必无右孩子，唯一可能的孩子是左
      if (identical(pred_parent$left, pred)) {
        pred_parent$left <- pred_child
      } else {
        pred_parent$right <- pred_child
      }
      private$count_ <- private$count_ - 1L
      invisible(NULL)
    },
    # 只读查找：返回键 e 本身（key-only：返回值的信息量在「找到 vs 抛错」
    # 二值性——哨兵路径以异常承载，00-naming §1.2）。O(树高)。
    # 前置条件：树非空且存在键 e；否则抛 NOT_FOUND（映射同 erase）。
    # 不改状态。
    find = function(e) {
      cur <- private$root_
      repeat {
        if (is.null(cur)) {
          stop("dslib.NOT_FOUND: find: key not found in BST", call. = FALSE)
        }
        if (identical(cur$key, e)) {
          return(cur$key)
        }
        cur <- if (e < cur$key) cur$left else cur$right
      }
    },
    # 谓词：存在键 e 返回 TRUE，否则 FALSE；空树恒 FALSE。O(树高)。
    # 不改状态（与 find 同一下降路径，出口换谓词）。
    contains = function(e) {
      cur <- private$root_
      repeat {
        if (is.null(cur)) {
          return(FALSE)
        }
        if (identical(cur$key, e)) {
          return(TRUE)
        }
        cur <- if (e < cur$key) cur$left else cur$right
      }
    },
    # 只读最小键：最左下结点。O(树高)（沿左链下降：平衡 ~log n、
    # 退化单枝 n）。前置条件：树非空；空树抛 EMPTY。
    min = function() {
      cur <- private$root_
      if (is.null(cur)) {
        stop("dslib.EMPTY: min from empty BST", call. = FALSE)
      }
      repeat {
        if (is.null(cur$left)) {
          return(cur$key)
        }
        cur <- cur$left
      }
    },
    # 只读最大键：最右下结点。O(树高)（沿右链下降）。前置条件：树非空；
    # 空树抛 EMPTY。
    max = function() {
      cur <- private$root_
      if (is.null(cur)) {
        stop("dslib.EMPTY: max from empty BST", call. = FALSE)
      }
      repeat {
        if (is.null(cur$right)) {
          return(cur$key)
        }
        cur <- cur$right
      }
    },
    # 结点个数。O(1)。只读观测（契约 §2 不变量 3 的直接对应物）。
    size = function() private$count_,
    # 空返回 TRUE，否则 FALSE。O(1)。只读观测（契约 §2 不变量 4）。
    empty = function() private$count_ == 0L,
    # 清空全部结点，size == 0。O(1)（root 置 NULL + 计数清零；
    # 结点环境由 GC 回收，对应 C++ 递归析构）。
    clear = function() {
      private$root_ <- NULL
      private$count_ <- 0L
      invisible(NULL)
    },
    # 深拷贝（契约 §3 R 条目）：递归深拷贝——返回全新 R6 对象，clone 后
    # 两个对象（含子树）无共享结点、互不影响。实现方式：先序遍历原树收集
    # 键序列（private$walk_preorder_，递归），对 fresh 逐个 insert 重放
    # ——先序插入重建恒等 BST（每个结点的全部祖先在先序中先于它出现，
    # 沿性质下降的路径逐点相同），重放只触碰新对象的公开接口，天然保证
    # 与原树无任何共享结点（对照 C++ 拷贝构造的递归深拷贝）。
    clone = function() {
      fresh <- BST$new()
      keys <- private$walk_preorder_(private$root_)
      for (i in seq_along(keys)) {
        fresh$insert(keys[[i]])
      }
      fresh
    }
  ),
  active = list(
    # 类常量（只读 active binding，契约 §6：与矩阵 spec/tests/bst.json
    # 头部 spec_version 对账；无 setter，赋值即报错——只读语义）。
    SPEC_ID = function() private$spec_id_
  ),
  private = list(
    # 二叉链表载体：根结点（NULL = 空树）。
    root_ = NULL,
    # 实际结点个数（O(1) 观测的计数，契约 §2 不变量 3）。
    count_ = 0L,
    # 类常量（active binding SPEC_ID 的后备字段，只读语义由 active 保证）。
    spec_id_ = "dslib.bst@1",
    # 结点构造（单一入口）：R 无指针，environment 引用语义模拟结点——
    # 与 linklist 用环境模拟结点同一机制；键为整数标量，left/right 为
    # 结点环境或 NULL（空孩子）。
    new_node_ = function(key) {
      node <- new.env(parent = emptyenv())
      node$key <- key
      node$left <- NULL
      node$right <- NULL
      node
    },
    # 先序收集键序列（根 → 左 → 右，严蔚敏 §6.3）：clone 的重放素材
    # （先序插入重建恒等 BST），不进入公开 API（00-naming §1.6）。
    walk_preorder_ = function(node) {
      if (is.null(node)) {
        return(list())
      }
      c(list(node$key), private$walk_preorder_(node$left),
        private$walk_preorder_(node$right))
    }
  )
)
