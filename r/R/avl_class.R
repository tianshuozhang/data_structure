# dslib::Avl —— 平衡二叉树（AVL：BST + 平衡因子维护），dslib 五语言实现之
# R 版。
#
# 契约：spec/containers/avl.md @ spec_version 1（SPEC_ID 见类内 active binding）。
#
# 教材对应（契约 §1）：
#   - 王道《数据结构考研复习指导》（2026 版）第 5 章树与二叉树：
#     5.4 树的应用——5.4.2 平衡二叉树（AVL 定义、平衡因子 BF、插入的
#     LL/RR/LR/RL 四型旋转调整、删除的逐层再平衡）。
#   - 严蔚敏《数据结构（C 语言版）》§9.2.1 二叉排序树小节内的平衡二叉树
#     讨论附节。
#
# 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
#   教材伪码为 1-based 下标，本库公开方法一律 0-based（本结构无下标方法，
#   此条随契约 §1 全局约定）；存储载体（二叉链表 + 高度域）为实现细节，
#   契约只约束行为。
#
# 平衡因子方案（契约 §1：实现可选 BF 域或高度域换算，两者等价；本实现
# 选用**高度域**——node$height = 子树高度，NULL 高度 = 0，
# BF = height(left) - height(right)；高度域换算 BF 的工程常见方案）。
#
# 词表契合度注记（契约 §1，沿 bst.md §1 同一口径）：
#   AVL 与 BST 词表契合度相同——insert / erase / find / contains / min /
#   max 全部在 00-naming.md 词表内（§1.2 + §1.5），size / empty / clear
#   在 §1.1。本结构无需任何词表外方法。
#   - floor / ceil / range_query：词表 §1.5 在词表内但本版不定义不实现
#     （契约 §1 裁剪，§6 登记）。
#   - 旋转（LL/RR/LR/RL）是实现内部手段，**不进公开方法集**（00-naming
#     §1.6）；旋转形态可观测对账走矩阵的 assert_preorder（契约 §4 补充约定）。
#
# 裁剪决策注记（契约 §1，与 bst.md §1 逐条对齐）：
#   - 中序遍历不走公开 API（由矩阵 assert_inorder 承载）；先序/后序快照
#     由 runner 统一实现；本类不暴露遍历方法。
#   - 纯键集（key-only）：find(k) 返回 k 本身；
#   - 平衡不变量（BF ∈ {-1,0,1}）无公开观测面——白盒校验列为单元测试
#     实现层职责（契约 §4 补充约定）。
#
# 状态不变量（契约 §2）在本类的对应物：
#   1. BST 性质（继承 bst.md §2 不变量 1）：左子树键全 < 根键 < 右子树键
#      （严格不等，递归闭合）——中序遍历严格递增；
#   2. 平衡不变量（本结构判定性，王道 5.4.2）：对任意结点 x，
#      BF(x) = height(left) - height(right) ∈ {-1, 0, 1}；递归闭合。推论
#      n 个结点 AVL 树高 h = O(log n)（insert/erase/find 的 O(log n) 依据）；
#   3. 键唯一性：insert 对已存在键抛 KEY_EXISTS（fail before mutate）；
#   4. size() == count_（O(1) 观测，私有计数）；
#   5. empty() == (size() == 0)；空树 erase/find 抛 NOT_FOUND、min/max
#      抛 EMPTY；contains 空树恒 FALSE 不抛错；
#   6. 抛错路径不改任何状态（fail before mutate）。
#
# 载体（二叉链表 + 高度域，契约 §1：实现细节）：结点为含
# key/left/right/height 四字段的 environment（R 无指针，environment 引用
# 语义模拟结点——与 bst 用环境模拟结点同一机制）；left/right 为结点环境
# 或 NULL（空子树，高度 0）。
#
# 插入/删除实现选型：**递归式**（教材递归下降 + 回溯再平衡，王道 5.4.2
# 口径）。递归骨架在回溯时返回（可能旋转后的）新子树根，父链由递归赋值
# 自然接回（node$left <- insert_rec_(node$left, e)），无需父指针——与
# C++ unique_ptr 链式 AVL 同构（对照 ruby/avl.rb 同口径）。
#
# R6 引用语义（契约 §3 R 条目）：
#   Avl$new() 返回引用语义对象；赋值（b <- a）为别名，不复制；
#   深拷贝必须显式调用 $clone()（本类自实现递归深拷贝，见 public$clone）。
#
# 复杂度（契约 §4；AVL 树高恒 O(log n)——正是 AVL 存在意义，与 BST 退化
# O(n) 的关键差异）：
#   insert/erase/find/contains/min/max O(log n)（树高支配——平衡保证）；
#   size/empty O(1)；clear O(1)。
#
# 词表方法 size/empty 的暴露方式（与九类同构，见 stack_class.R 同注释）：
#   public method + SPEC_ID active binding。

#' dslib Avl: AVL balanced binary search tree (R6 class)
#'
#' @description R6 类实现的平衡二叉树（AVL：BST + 平衡因子维护），行为完全
#'   对齐三语言共享契约 `spec/containers/avl.md`（spec_version 1）。
#'   方法集：`insert / erase / find / contains / min / max / size / empty /
#'   clear`，名称与语义逐条取自契约，与 C++ / Python 实现可交叉验证。
#'
#' @details 教材对应：王道《数据结构考研复习指导》（2026 版）5.4.2、严蔚敏
#'   《数据结构（C 语言版）》§9.2.1 AVL 讨论。
#'
#'   载体：二叉链表 + 高度域——结点为含 key/left/right/height 的
#'   environment（R 无指针，environment 引用语义模拟结点）。
#'
#'   平衡因子维护：高度域方案（BF = height(left) - height(right)，
#'   NULL 高度 = 0）；插入至多一处失衡、删除逐层多处失衡，按 LL/RR/LR/RL
#'   四型旋转恢复（王道 5.4.2）。
#'
#'   键值域：整数纯键集；键唯一（重复 insert 抛 KEY_EXISTS）；中序遍历
#'   严格递增（由矩阵 `assert_inorder` 断言承载，不进公开 API）。
#'
#'   `find(k)` 只读返回键本身（key-only 语义）。
#'
#'   R6 引用语义：`Avl$new()` 返回引用语义对象，赋值为别名，不复制；
#'   深拷贝必须显式调用 `$clone()`——递归复制子树，clone 后两个对象
#'   （含子树）互不影响。
#'
#'   错误约定（`spec/errors.json`）：重复键 `insert` 抛 `simpleError`
#'   消息含 `"dslib.KEY_EXISTS"`；空树/键不存在 `erase/find` 抛
#'   `"dslib.NOT_FOUND"`；空树 `min/max` 抛 `"dslib.EMPTY"`；先检查
#'   后变更（fail before mutate）。
#'
#'   `SPEC_ID` 为类常量（active binding，只读），取值 `"dslib.avl@1"`，
#'   与矩阵文件头 `spec_version` 对账（FORMAT.md §5）。
#'
#'   复杂度（契约 §4）：insert/erase/find/contains/min/max O(log n)（AVL
#'   树高恒 O(log n)——与 BST 的 O(n) 退化情形的关键差异，正是 AVL 存在
#'   意义）；size/empty O(1)；clear O(1)。
#'
#' @return 构造器 `Avl$new()` 返回一个新的 R6 `Avl` 对象（引用语义）。
#' @examples
#' t <- Avl$new()
#' t$insert(1)
#' t$insert(2)
#' t$insert(3)
#' t$size()     # 3
#' t$min()      # 1
#' t$max()      # 3
#' t$erase(2)
#' t$size()     # 2
#' @export
Avl <- R6::R6Class(
  classname = "dslib.Avl",
  cloneable = FALSE,
  public = list(
    # 插入：e 作为新叶按 BST 性质插入，自下而上检查平衡，至多一处失衡按
    # 四型旋转恢复（王道 5.4.2）。O(log n)。已存在键抛 simpleError 消息含
    # "dslib.KEY_EXISTS"（fail before mutate——下降沿途不改任何结点，抛错
    # 路径树不变）。
    insert = function(e) {
      private$root_ <- private$insert_rec_(private$root_, e)
      private$count_ <- private$count_ + 1L
      invisible(NULL)
    },
    # 按键删除：教材三情形（bst.md §4 方法 2 同口径，双孩子取直接前驱）+
    # 自被删位置逐层向上再平衡（删除可能多处失衡，王道 5.4.2 删除讨论）。
    # O(log n)。空树或键不存在抛 simpleError 消息含 "dslib.NOT_FOUND"
    #（fail before mutate——先沿下降定位，命中后才变更）。
    erase = function(e) {
      # found 标记用 environment 承载——递归内层共享同一标量（R 的 <- 在
      # 嵌套函数内只创建局部副本，环境的字段赋值才是共享写，与 linklist
      # 用环境模拟结点同一机制；对照 ruby 用 [false] 数组承载的等价写法）。
      found_env <- new.env(parent = emptyenv())
      found_env$found <- FALSE
      result <- private$erase_rec_(private$root_, e, found_env)
      if (!found_env$found) {
        stop("dslib.NOT_FOUND: erase: key not found in AVL", call. = FALSE)
      }
      private$root_ <- result
      private$count_ <- private$count_ - 1L
      invisible(NULL)
    },
    # 只读查找：返回键 e 本身（key-only）。O(log n)。
    # 空树或键不存在抛 simpleError 消息含 "dslib.NOT_FOUND"。不改状态。
    find = function(e) {
      cur <- private$root_
      repeat {
        if (is.null(cur)) {
          stop("dslib.NOT_FOUND: find: key not found in AVL", call. = FALSE)
        }
        if (identical(cur$key, e)) {
          return(cur$key)
        }
        cur <- if (e < cur$key) cur$left else cur$right
      }
    },
    # 谓词：存在键 e 返回 TRUE，否则 FALSE；空树恒 FALSE。O(log n)。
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
    # 只读最小键：最左下结点。O(log n)。前置条件：树非空；空树抛 EMPTY。
    min = function() {
      cur <- private$root_
      if (is.null(cur)) {
        stop("dslib.EMPTY: min from empty AVL", call. = FALSE)
      }
      repeat {
        if (is.null(cur$left)) {
          return(cur$key)
        }
        cur <- cur$left
      }
    },
    # 只读最大键：最右下结点。O(log n)。前置条件：树非空；空树抛 EMPTY。
    max = function() {
      cur <- private$root_
      if (is.null(cur)) {
        stop("dslib.EMPTY: max from empty AVL", call. = FALSE)
      }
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
    # 结点环境由 GC 回收，对应 C++ 递归析构）。
    clear = function() {
      private$root_ <- NULL
      private$count_ <- 0L
      invisible(NULL)
    },
    # 深拷贝（契约 §3 R 条目）：递归深拷贝——返回全新 R6 对象，clone 后
    # 两个对象（含子树）无共享结点、互不影响。实现方式：先序遍历原树收集
    # 键序列（private$walk_preorder_，递归），对 fresh 逐个 insert 重放
    # ——先序插入重建恒等 AVL（每个结点的全部祖先在先序中先于它出现，
    # 沿性质下降的路径逐点相同，平衡回溯结果逐点一致），重放只触碰新对象
    # 的公开接口，天然保证与原树无任何共享结点（对照 C++ 拷贝构造的递归
    # 深拷贝；对照 bst_class.R clone 同口径）。
    clone = function() {
      fresh <- Avl$new()
      keys <- private$walk_preorder_(private$root_)
      for (i in seq_along(keys)) {
        fresh$insert(keys[[i]])
      }
      fresh
    }
  ),
  active = list(
    # 类常量（只读 active binding，契约 §6：与矩阵 spec/tests/avl.json
    # 头部 spec_version 对账；无 setter，赋值即报错——只读语义）。
    SPEC_ID = function() private$spec_id_
  ),
  private = list(
    # 二叉链表 + 高度域载体：根结点（NULL = 空树）。
    root_ = NULL,
    # 实际结点个数（O(1) 观测的计数，契约 §2 不变量 4）。
    count_ = 0L,
    # 类常量（active binding SPEC_ID 的后备字段，只读语义由 active 保证）。
    spec_id_ = "dslib.avl@1",
    # 结点构造（单一入口）：environment 模拟结点，含 key/left/right/height
    # 四字段（高度域方案：height = 子树高度，NULL 高度 = 0）。
    new_node_ = function(key) {
      node <- new.env(parent = emptyenv())
      node$key <- key
      node$left <- NULL
      node$right <- NULL
      node$height <- 1L
      node
    },
    # 结点高度（NULL = 0，否则取 node$height）。
    height_ = function(node) {
      if (is.null(node)) 0L else node$height
    },
    # 平衡因子 BF = height(left) - height(right)（王道 5.4.2 口径）。
    balance_factor_ = function(node) {
      if (is.null(node)) {
        return(0L)
      }
      private$height_(node$left) - private$height_(node$right)
    },
    # 更新结点高度（取左右孩子高度较大者 + 1）。
    update_height_ = function(node) {
      if (is.null(node)) {
        return(invisible(NULL))
      }
      hl <- private$height_(node$left)
      hr <- private$height_(node$right)
      node$height <- (if (hl >= hr) hl else hr) + 1L
      invisible(NULL)
    },
    # 递归插入（教材递归式 AVL 插入）：沿 BST 性质下降至空位挂新叶，回溯
    # 时更新高度并检查失衡。命中已存在键抛 KEY_EXISTS（fail before mutate）。
    # 返回（可能旋转后的）子树根。
    insert_rec_ = function(node, e) {
      if (is.null(node)) {
        return(private$new_node_(e))
      }
      if (identical(node$key, e)) {
        stop("dslib.KEY_EXISTS: insert: key already exists in AVL",
             call. = FALSE)
      }
      if (e < node$key) {
        node$left <- private$insert_rec_(node$left, e)
      } else {
        node$right <- private$insert_rec_(node$right, e)
      }
      private$update_height_(node)
      private$rebalance_(node)
    },
    # 递归删除（教材递归式 AVL 删除 + 逐层再平衡）：沿 BST 性质下降定位键，
    # 命中后按三情形摘除（叶 / 单孩子 / 双孩子取直接前驱），回溯时更新高度
    # 并再平衡（删除可能多处失衡，逐层处理）。found 标记命中/未命中
    #（found 是 environment 共享标量，递归调用层共享同一标记）。
    # 返回（可能再平衡后的）子树根。
    erase_rec_ = function(node, e, found_env) {
      if (is.null(node)) {
        return(NULL)
      }
      if (e < node$key) {
        node$left <- private$erase_rec_(node$left, e, found_env)
      } else if (e > node$key) {
        node$right <- private$erase_rec_(node$right, e, found_env)
      } else {
        # 命中：e == node$key
        found_env$found <- TRUE
        if (is.null(node$left)) {
          return(node$right)  # 叶 → NULL、右单孩子 → 右孩子
        }
        if (is.null(node$right)) {
          return(node$left)   # 左单孩子 → 左孩子
        }
        # 双孩子：取直接前驱（左子树最右结点）的键填入，再递归删该前驱。
        pred <- private$max_node_(node$left)
        node$key <- pred$key
        node$left <- private$erase_rec_(node$left, pred$key, found_env)
      }
      private$update_height_(node)
      private$rebalance_(node)
    },
    # 左子树最右结点（直接前驱载体，bst.md §4 方法 2 情形 3 同口径）。
    max_node_ = function(node) {
      cur <- node
      repeat {
        if (is.null(cur$right)) {
          return(cur)
        }
        cur <- cur$right
      }
    },
    # 再平衡（插入至多一处、删除逐层多处，同一逻辑）：按 BF 与孩子 BF
    # 判定四型并旋转恢复。插入与删除共用——删除时 BF=0 的孩子判为
    # LL/RR（单旋），王道 5.4.2 删除讨论的合并处理（对照 ruby/avl.rb）。
    rebalance_ = function(node) {
      bf <- private$balance_factor_(node)
      if (bf > 1L) {
        # 左重：LL 或 LR
        if (private$balance_factor_(node$left) >= 0L) {
          return(private$rotate_right_(node))  # LL 型：右旋
        }
        node$left <- private$rotate_left_(node$left)  # LR 型：先左旋左孩子
        return(private$rotate_right_(node))           # 再右旋
      }
      if (bf < -1L) {
        # 右重：RR 或 RL
        if (private$balance_factor_(node$right) <= 0L) {
          return(private$rotate_left_(node))  # RR 型：左旋
        }
        node$right <- private$rotate_right_(node$right)  # RL 型：先右旋右孩子
        return(private$rotate_left_(node))               # 再左旋
      }
      node
    },
    # 右旋（以 node 为轴，左孩子上提）——LL 型修复；返回新子树根。
    # 教材：node 的左孩子 L 上提，node 下沉为 L 的右孩子，L 的原右子树
    # 成为 node 的左子树。
    rotate_right_ = function(node) {
      l <- node$left
      node$left <- l$right
      l$right <- node
      private$update_height_(node)
      private$update_height_(l)
      l
    },
    # 左旋（以 node 为轴，右孩子上提）——RR 型修复；返回新子树根。
    # 教材：node 的右孩子 R 上提，node 下沉为 R 的左孩子，R 的原左子树
    # 成为 node 的右子树。
    rotate_left_ = function(node) {
      r <- node$right
      node$right <- r$left
      r$left <- node
      private$update_height_(node)
      private$update_height_(r)
      r
    },
    # 先序收集键序列（根 → 左 → 右，严蔚敏 §6.3）：clone 的重放素材
    #（先序插入重建恒等 AVL），不进入公开 API（00-naming §1.6）。
    walk_preorder_ = function(node) {
      if (is.null(node)) {
        return(list())
      }
      c(list(node$key), private$walk_preorder_(node$left),
        private$walk_preorder_(node$right))
    }
  )
)
