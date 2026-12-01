# dslib::RbTree —— 红黑树（BST + 结点着色 + 五条红黑性质），dslib 五语言
# 实现之 R 版。
#
# 契约：spec/containers/rbtree.md @ spec_version 1（SPEC_ID 见类内 active
# binding）。
#
# 教材对应（契约 §1）：
#   - 王道《数据结构考研复习指导》（2026 版）第 7 章查找：
#     7.3 查找——7.3.3 红黑树（7.3.3.1 定义和性质、7.3.3.2 插入、
#     7.3.3.3 删除）。**本契约核准口径：红黑树对应王道 7.3.3**。
#   - 严蔚敏《数据结构（C 语言版）》：不覆盖红黑树（严著仅 §9.2 二叉排序
#     树与 B 树）——本结构以王道 7.3.3 为唯一教材口径，实现文件头注明。
#
# 0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
#   红黑树无下标公开操作（指针式导航，无下标语义）；教材伪码的 1-based
#   下标约定对本类无对应物，故本类不涉及下标换算。
#
# 插入修复（王道 7.3.3.2 / CLRS RB-INSERT-FIXUP 口径）：新结点染红后按
# BST 规则插入为叶；按三类情形自下而上修复——叔红共染（父、叔变黑、祖
# 变红，上溯继续）/ 叔黑旋转（叔为黑或不存在：按 LL/RR/LR/RL 四型做
# 1–2 次旋转 + 变色，修复终止）；根恒染黑（性质 2，每次插入收尾）。
# 修复至多 O(log n) 次变色 + 至多 2 次旋转（旋转 O(1) 摊还——与 AVL
# 插入至多一次旋转的对比）。
#
# 删除修复（王道 7.3.3.3 / CLRS RB-DELETE-FIXUP）：按 BST 三情形定位删除
#（bst.md §4 方法 2 同口径：叶/单孩子顶替/双孩子取直接前驱；被移植顶替
# 的结点继承被删结点的颜色——CLRS 口径）；被移除是黑结点时出现「黑高
# 不足（双黑）」，按四类情形修复（兄弟红、兄弟黑且两侄红/一红/全黑——
# 变色 + 至多 3 次旋转，上溯处理）；被移除是红结点则性质自动保持、无修复。
#
# 状态不变量（契约 §2）在本类的对应物：
#   1. BST 性质（继承 bst.md §2 不变量 1）：左子树键全 < 根键 < 右子树键
#      （严格不等，递归闭合）——中序遍历严格递增；
#   2. 红黑性质五条（本结构判定性，王道 7.3.3.1）：①每结点非红即黑；
#      ②根黑；③叶（NULL 即 NIL）黑；④红结点的两个孩子必黑（不红红）；
#      ⑤每结点到其所有后代叶的简单路径黑高相同（黑路同）；推论 n 内部
#      结点红黑树高 ≤ 2·log₂(n+1)；
#   3. 键唯一性：insert 对已存在键抛 KEY_EXISTS（fail before mutate）；
#   4. size() == count_（NIL/哨兵不计入——本实现用 NULL 作 NIL，无显式
#      哨兵结点，count_ 只数内部结点）；
#   5. empty() == (size() == 0)；空树 erase/find 抛 NOT_FOUND、min/max 抛
#      EMPTY；contains 空树恒 FALSE 不抛错；
#   6. 抛错路径不改任何状态（fail before mutate）。
#
# 存储载体（契约 §1：含颜色域的二叉链表为实现细节）：结点为含
# key/left/right/color/parent 五字段的 environment（R 无指针，environment
# 引用语义模拟结点；parent 字段为删除修复上溯所需——与 C++ 裸指针 parent
# 同教学口径，唯一区别是 R 用 environment 引用替代裸指针）。
#
# R6 引用语义（契约 §3 R 条目）：
#   RbTree$new() 返回引用语义对象；赋值（b <- a）为别名，不复制；
#   深拷贝必须显式调用 $clone()（本类自实现递归深拷贝，见 public$clone）。
#
# 词表方法 size/empty 的暴露方式（与九类同构，见 stack_class.R 同注释）：
#   public method + SPEC_ID active binding。

#' dslib RbTree: Red-Black Tree (R6 class)
#'
#' @description R6 类实现的红黑树（BST + 结点着色 + 五条红黑性质维持近似
#'   平衡），行为完全对齐三语言共享契约 `spec/containers/rbtree.md`
#'   （spec_version 1）。方法集：`insert / erase / find / contains / min /
#'   max / size / empty / clear`，名称与语义逐条取自契约，与 C++ / Python
#'   实现可交叉验证。
#'
#' @details 教材对应：王道《数据结构考研复习指导》（2026 版）7.3.3
#'   （严蔚敏《数据结构（C 语言版）》不覆盖红黑树，本结构以王道为唯一
#'   教材口径）。
#'
#'   载体：二叉链表 + 颜色 + parent 指针——结点为含 key/left/right/color/
#'   parent 的 environment（parent 为删除修复上溯所需）。
#'
#'   插入修复（CLRS RB-INSERT-FIXUP）：叔红共染 / 叔黑旋转；根恒染黑。
#'   删除修复（CLRS RB-DELETE-FIXUP）：双黑修复（四类情形，变色 + 至多
#'   3 次旋转）。
#'
#'   键值域：整数纯键集；键唯一（重复 insert 抛 KEY_EXISTS）；中序遍历
#'   严格递增（由矩阵 `assert_inorder` 断言承载，不进公开 API）。
#'
#'   R6 引用语义：`RbTree$new()` 返回引用语义对象，赋值为别名，不复制；
#'   深拷贝必须显式调用 `$clone()`——递归复制子树，clone 后两个对象
#'   （含子树）互不影响。
#'
#'   错误约定（`spec/errors.json`）：重复键 `insert` 抛 `simpleError`
#'   消息含 `"dslib.KEY_EXISTS"`；空树/键不存在 `erase/find` 抛
#'   `"dslib.NOT_FOUND"`；空树 `min/max` 抛 `"dslib.EMPTY"`；先检查
#'   后变更（fail before mutate）。
#'
#'   `SPEC_ID` 为类常量（active binding，只读），取值 `"dslib.rbtree@1"`，
#'   与矩阵文件头 `spec_version` 对账（FORMAT.md §5）。
#'
#'   复杂度（契约 §4）：insert/erase/find/contains/min/max O(log n)
#'   （红黑树高度 h ≤ 2·log₂(n+1)）；size/empty O(1)；clear O(1)。
#'
#' @return 构造器 `RbTree$new()` 返回一个新的 R6 `RbTree` 对象（引用语义）。
#' @examples
#' t <- RbTree$new()
#' t$insert(5)
#' t$insert(3)
#' t$insert(8)
#' t$size()     # 3
#' t$min()      # 3
#' t$max()      # 8
#' t$erase(3)
#' t$size()     # 2
#' @export
RbTree <- R6::R6Class(
  classname = "dslib.RbTree",
  cloneable = FALSE,
  public = list(
    # 插入：新结点染红后按 BST 规则插入为叶（王道 7.3.3.2），然后按三类
    # 情形自下而上修复（CLRS RB-INSERT-FIXUP 口径）：叔红共染 / 叔黑旋转；
    # 根恒染黑。O(log n)：下降 + 修复均 O(log n)，旋转至多 2 次
    #（O(1) 摊还——与 AVL 插入至多一次旋转的对比）。
    # 前置条件：e 不与树中已有键重复；已存在抛 simpleError 消息含
    # "dslib.KEY_EXISTS"（fail before mutate：先沿树下降定位，下降到重键
    # 即抛、未执行任何改接，树不动）。
    insert = function(e) {
      parent <- NULL
      cur <- private$root_
      go_left <- FALSE
      repeat {
        if (is.null(cur)) {
          break
        }
        parent <- cur
        if (identical(cur$key, e)) {
          stop("dslib.KEY_EXISTS: insert: key already exists in RbTree",
               call. = FALSE)
        }
        if (e < cur$key) {
          cur <- cur$left
          go_left <- TRUE
        } else {
          cur <- cur$right
          go_left <- FALSE
        }
      }
      node <- private$new_node_(e, "RED")
      node$parent <- parent
      if (is.null(parent)) {
        private$root_ <- node
      } else if (go_left) {
        parent$left <- node
      } else {
        parent$right <- node
      }
      private$count_ <- private$count_ + 1L
      private$insert_fixup_(node)
      invisible(NULL)
    },
    # 按键删除：按 BST 三情形定位删除（bst.md §4 方法 2 同口径：叶/单孩子
    # 顶替/双孩子取直接前驱）；被移植顶替的结点继承被删结点的颜色（CLRS
    # 口径）；被移除是黑结点时出现「黑高不足（双黑）」，按四类情形修复
    #（王道 7.3.3.3）；被移除是红结点则性质自动保持、无修复。O(log n)。
    # 前置条件：树非空且存在键 e；否则抛 simpleError 消息含
    # "dslib.NOT_FOUND"；fail before mutate。
    erase = function(e) {
      z <- private$root_
      repeat {
        if (is.null(z)) {
          break
        }
        if (identical(z$key, e)) {
          break
        }
        z <- if (e < z$key) z$left else z$right
      }
      if (is.null(z)) {
        stop("dslib.NOT_FOUND: erase: key not found in RbTree", call. = FALSE)
      }
      private$delete_node_(z)
      private$count_ <- private$count_ - 1L
      invisible(NULL)
    },
    # 只读查找：返回键 e 本身（key-only）。O(log n)。
    # 空树或键不存在抛 simpleError 消息含 "dslib.NOT_FOUND"。不改状态。
    find = function(e) {
      cur <- private$root_
      repeat {
        if (is.null(cur)) {
          stop("dslib.NOT_FOUND: find: key not found in RbTree", call. = FALSE)
        }
        if (identical(cur$key, e)) {
          return(cur$key)
        }
        cur <- if (e < cur$key) cur$left else cur$right
      }
    },
    # 谓词：存在键 e 返回 TRUE，否则 FALSE；空树恒 FALSE。O(log n)。
    # 不改状态。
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
    # 只读最小键：最左下结点。O(log n)。前置条件：树非空；空树抛 EMPTY。
    min = function() {
      if (is.null(private$root_)) {
        stop("dslib.EMPTY: min from empty RbTree", call. = FALSE)
      }
      cur <- private$root_
      repeat {
        if (is.null(cur$left)) {
          return(cur$key)
        }
        cur <- cur$left
      }
    },
    # 只读最大键：最右下结点。O(log n)。前置条件：树非空；空树抛 EMPTY。
    max = function() {
      if (is.null(private$root_)) {
        stop("dslib.EMPTY: max from empty RbTree", call. = FALSE)
      }
      cur <- private$root_
      repeat {
        if (is.null(cur$right)) {
          return(cur$key)
        }
        cur <- cur$right
      }
    },
    # 结点个数。O(1)。只读观测（契约 §2 不变量 4 的直接对应物）。
    size = function() private$count_,
    # 空返回 TRUE，否则 FALSE。O(1)。只读观测（契约 §2 不变量 5）。
    empty = function() private$count_ == 0L,
    # 清空全部结点，size == 0。O(1)（root 置 NULL + 计数清零；
    # 结点环境由 GC 回收）。
    clear = function() {
      private$root_ <- NULL
      private$count_ <- 0L
      invisible(NULL)
    },
    # 深拷贝（契约 §3 R 条目）：递归深拷贝——返回全新 R6 对象，clone 后
    # 两个对象（含子树）无共享结点、互不影响。实现方式：先序遍历原树收集
    # 键序列（private$walk_preorder_），对 fresh 逐个 insert 重放——先序
    # 插入重建恒等红黑树（每个结点的全部祖先在先序中先于它出现，沿性质
    # 下降的路径逐点相同，修复结果逐点一致），重放只触碰新对象的公开
    # 接口，天然保证与原树无任何共享结点（对照 C++ 拷贝构造的递归深拷贝
    # ——颜色/parent 重建由重放过程中的修复算法自然产生，无需单独拷贝
    # 颜色域；对照 bst_class.R clone 同口径）。
    clone = function() {
      fresh <- RbTree$new()
      keys <- private$walk_preorder_(private$root_)
      for (i in seq_along(keys)) {
        fresh$insert(keys[[i]])
      }
      fresh
    }
  ),
  active = list(
    # 类常量（只读 active binding，契约 §6：与矩阵 spec/tests/rbtree.json
    # 头部 spec_version 对账；无 setter，赋值即报错——只读语义）。
    SPEC_ID = function() private$spec_id_
  ),
  private = list(
    # 二叉链表 + 颜色 + parent 载体：根结点（NULL = 空树 = NIL）。
    root_ = NULL,
    # 实际内部结点个数（NIL 不计入——无显式哨兵，count_ 只数内部结点）。
    count_ = 0L,
    # 类常量（active binding SPEC_ID 的后备字段，只读语义由 active 保证）。
    spec_id_ = "dslib.rbtree@1",
    # 结点构造（单一入口）：environment 模拟结点，含 key/left/right/
    # color/parent 五字段。color = "RED" 或 "BLACK"（字符串承载——R 无
    # enum，字符串最直观且教学对应；NULL 结点视为 BLACK，性质 3 自然成立）。
    new_node_ = function(key, color) {
      node <- new.env(parent = emptyenv())
      node$key <- key
      node$left <- NULL
      node$right <- NULL
      node$color <- color
      node$parent <- NULL
      node
    },
    # ---- 颜色辅助（NIL 即 NULL，性质 3「叶为黑」对应 NULL 视为黑）----
    is_red_ = function(node) {
      !is.null(node) && identical(node$color, "RED")
    },
    is_black_ = function(node) {
      is.null(node) || identical(node$color, "BLACK")
    },
    # 取结点在其父处的环境字段引用（赋值即改接）。
    set_link_ = function(node, child) {
      p <- node$parent
      if (is.null(p)) {
        private$root_ <- child
      } else if (identical(p$left, node)) {
        p$left <- child
      } else {
        p$right <- child
      }
      if (!is.null(child)) {
        child$parent <- p
      }
    },
    # 左旋（CLRS LEFT-ROTATE）：y（x 的右孩子）上升，x 下沉为 y 的左孩子。
    #   x              y
    #  / \            / \
    # a   y   →     x   c
    #    / \        / \
    #   b   c      a   b
    # parent 指针一并维护。
    rotate_left_ = function(x) {
      y <- x$right
      x$right <- y$left
      if (!is.null(y$left)) {
        y$left$parent <- x
      }
      y$parent <- x$parent
      private$set_link_(x, y)  # y 接管 x 原链位（含 parent 指针）
      y$left <- x
      x$parent <- y
      invisible(NULL)
    },
    # 右旋（CLRS RIGHT-ROTATE）：y（x 的左孩子）上升，x 下沉为 y 的右孩子。
    # 对称于 rotate_left_。
    rotate_right_ = function(x) {
      y <- x$left
      x$left <- y$right
      if (!is.null(y$right)) {
        y$right$parent <- x
      }
      y$parent <- x$parent
      private$set_link_(x, y)
      y$right <- x
      x$parent <- y
      invisible(NULL)
    },
    # 插入修复（CLRS RB-INSERT-FIXUP / 王道 7.3.3.2 口径）：
    #   while x 的父是红（性质 4 被违反）：
    #     父是祖的左孩子 → 叔 = 祖的右孩子（对称情形同理）：
    #       叔红：父、叔变黑、祖变红，x = 祖 上溯（叔红共染）；
    #       叔黑（或 NIL）：
    #         LR（x 是父的右孩子）：x = 父，左旋父 → 归约为 LL；
    #         LL（x 是父的左孩子）：父变黑、祖变红，右旋祖，修复终止。
    #     父是祖的右孩子 → 镜像（叔 = 祖的左孩子；RL/RR）。
    #   root 恒染黑（性质 2，收尾）。
    insert_fixup_ = function(x) {
      repeat {
        p <- x$parent
        if (is.null(p) || !private$is_red_(p)) {
          break  # 父非红：性质 4 未违反
        }
        g <- p$parent  # g 必存在：p 红 → p 非根 → p 有父
        if (identical(g$left, p)) {
          u <- g$right  # 叔
          if (private$is_red_(u)) {  # 叔红共染
            p$color <- "BLACK"
            u$color <- "BLACK"
            g$color <- "RED"
            x <- g
            next
          }
          if (identical(p$right, x)) {  # LR：先左旋父，归约 LL
            x <- p
            private$rotate_left_(x)
            p <- x$parent
          }
          p$color <- "BLACK"  # LL
          g$color <- "RED"
          private$rotate_right_(g)
        } else {  # 镜像：父是祖的右孩子
          u <- g$left
          if (private$is_red_(u)) {
            p$color <- "BLACK"
            u$color <- "BLACK"
            g$color <- "RED"
            x <- g
            next
          }
          if (identical(p$left, x)) {  # RL：先右旋父，归约 RR
            x <- p
            private$rotate_right_(x)
            p <- x$parent
          }
          p$color <- "BLACK"  # RR
          g$color <- "RED"
          private$rotate_left_(g)
        }
      }
      private$root_$color <- "BLACK"  # 性质 2：根恒染黑
      invisible(NULL)
    },
    # transplant：以子树 u 顶替 v 在其父处的链位（CLRS TRANSPLANT 口径）。
    # u 可能为 NULL（NIL 顶替——v 被摘除，其位变空）。parent 指针维护。
    transplant_ = function(v, u) {
      private$set_link_(v, u)
      # set_link_ 已设 u$parent <- v$parent；v 脱链后不再被引用。
      invisible(NULL)
    },
    # 删除实现（统一三情形，键填入路径——与 bst 同构，教学对应最直接）：
    #   情形 1/2（z 至少一孩子空）：y = z，x 顶替 y，y_original_color = y.color；
    #   情形 3（z 双孩子）：y = 直接前驱（左子树最右），y 必无右孩子；
    #     y 的键填入 z（只改键、z 颜色不变——颜色继承通过 y_original_color
    #     记录 y 原色决定 fixup），摘 y（y 的左孩子顶替 y）；
    #   y_original_color 为黑时调 delete_fixup_。
    delete_node_ = function(z) {
      if (is.null(z$left) || is.null(z$right)) {
        # 情形 1/2：y = z
        y <- z
        y_original_color <- y$color
        x <- if (!is.null(y$left)) y$left else y$right
        x_parent <- y$parent
        x_is_left <- if (is.null(x_parent)) FALSE else identical(x_parent$left, y)
        private$transplant_(y, x)
      } else {
        # 情形 3：y = 直接前驱（左子树最右，bst.md 同口径）
        y <- z$left
        repeat {
          if (is.null(y$right)) {
            break
          }
          y <- y$right
        }
        y_original_color <- y$color
        x <- y$left  # y 无右孩子，x = y 的左孩子（可能 NULL）
        if (identical(y$parent, z)) {
          # y 是 z 的直接左孩子：摘 y 后 x 顶替 y 在 z 左链的位
          x_parent <- z  # x 的新父是 z（z 保留本体，键被替换）
          x_is_left <- TRUE
          private$transplant_(y, x)
          z$key <- y$key  # 前驱键填入 z（颜色不变）
        } else {
          # y 不是 z 直接左孩子：y 在 z 左子树右链最底
          x_parent <- y$parent
          x_is_left <- FALSE  # y 是其父的右孩子
          private$transplant_(y, x)
          z$key <- y$key
        }
      }
      if (identical(y_original_color, "BLACK")) {
        private$delete_fixup_(x, x_parent, x_is_left)
      }
      invisible(NULL)
    },
    # 删除修复（CLRS RB-DELETE-FIXUP / 王道 7.3.3.3 口径）：
    #   x 处「黑高不足（双黑）」。x 可能为 NULL（NIL），用 x_parent +
    #   x_is_left 定位方向（NIL 无法从自身查 parent/sibling）。
    #   while x 非根且 x 黑：
    #     x 是父的左孩子 → 兄弟 w = 父的右孩子（镜像同理）：
    #       情形 1：w 红（兄弟红）→ 父变红、w 变黑、左旋父，w = 新兄弟；
    #       情形 2：w 黑且 w 两孩子均黑 → w 变红，x = 父（上溯）；
    #       情形 3：w 黑、w 左孩红右孩黑 → w 左孩变黑、w 变红、右旋 w，
    #               w = 新兄弟（归约为情形 4）；
    #       情形 4：w 黑、w 右孩红 → w 染父色、父变黑、w 右孩变黑、左旋父，
    #               x = root（修复终止）。
    #     x 是父的右孩子 → 镜像。
    #   x 染黑（收尾：确保性质 2）。
    delete_fixup_ = function(x, x_parent, x_is_left) {
      node <- x
      parent <- x_parent
      is_left <- x_is_left
      # CLRS while 循环：x 非根且 x 黑（NIL 视为黑）。node 为 NULL 时
      # is_black_ 返回 TRUE，parent 非空即继续；parent 为空（NIL 顶替后
      # 整树空，不会调到本函数——delete_node_ 在 y_original_color 为黑
      # 时才调用，此时 parent 至少是 y 的原父，非空）。
      keep_going <- TRUE
      while (keep_going) {
        if (identical(node, private$root_)) {
          break  # x 为根：退出
        }
        if (!private$is_black_(node)) {
          break  # x 红：双黑条件不成立，退出（收尾染黑）
        }
        if (is_left) {
          w <- parent$right  # 兄弟
          if (private$is_red_(w)) {  # 情形 1：兄弟红
            parent$color <- "RED"
            w$color <- "BLACK"
            private$rotate_left_(parent)
            w <- parent$right
          }
          if (private$is_black_(w$left) && private$is_black_(w$right)) {  # 情形 2
            w$color <- "RED"
            node <- parent
            parent <- node$parent
            if (!is.null(parent)) {
              is_left <- identical(parent$left, node)
            } else {
              keep_going <- FALSE  # 上溯到根外：下一轮 while 条件判 root
            }
          } else {
            if (private$is_black_(w$right)) {  # 情形 3
              w$left$color <- "BLACK"
              w$color <- "RED"
              private$rotate_right_(w)
              w <- parent$right
            }
            w$color <- parent$color  # 情形 4
            parent$color <- "BLACK"
            if (!is.null(w$right)) {
              w$right$color <- "BLACK"
            }
            private$rotate_left_(parent)
            node <- private$root_
            keep_going <- FALSE  # 情形 4 后修复终止
          }
        } else {  # 镜像
          w <- parent$left
          if (private$is_red_(w)) {
            parent$color <- "RED"
            w$color <- "BLACK"
            private$rotate_right_(parent)
            w <- parent$left
          }
          if (private$is_black_(w$left) && private$is_black_(w$right)) {
            w$color <- "RED"
            node <- parent
            parent <- node$parent
            if (!is.null(parent)) {
              is_left <- identical(parent$left, node)
            } else {
              keep_going <- FALSE
            }
          } else {
            if (private$is_black_(w$left)) {
              w$right$color <- "BLACK"
              w$color <- "RED"
              private$rotate_left_(w)
              w <- parent$left
            }
            w$color <- parent$color
            parent$color <- "BLACK"
            if (!is.null(w$left)) {
              w$left$color <- "BLACK"
            }
            private$rotate_right_(parent)
            node <- private$root_
            keep_going <- FALSE
          }
        }
      }
      if (!is.null(node)) {
        node$color <- "BLACK"  # 收尾：确保性质 2
      }
      invisible(NULL)
    },
    # 先序收集键序列（根 → 左 → 右，严蔚敏 §6.3）：clone 的重放素材
    #（先序插入重建恒等红黑树），不进入公开 API（00-naming §1.6）。
    walk_preorder_ = function(node) {
      if (is.null(node)) {
        return(list())
      }
      c(list(node$key), private$walk_preorder_(node$left),
        private$walk_preorder_(node$right))
    }
  )
)
