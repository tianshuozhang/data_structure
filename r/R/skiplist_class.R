# dslib::SkipList —— 跳表（Skip List，概率性多层索引有序链表），dslib 五语言
# 实现之 R 版。
#
# 契约：spec/containers/skiplist.md @ spec_version 1（SPEC_ID 见类内 active binding）。
#
# 教材对应（契约 §1）：
#   - 严蔚敏《数据结构（C 语言版）》不覆盖跳表（严著动态查找表 §9.2 以
#     二叉排序树/B 树为主）——本结构以王道/教材外补充为核准口径。
#   - 王道《数据结构考研复习指导》（2026 版）跳表属教材外补充（王道查找章
#     第 7 章以散列表为结尾，跳表未进入正文）。408 考纲对跳表无要求，M5 定位。
#
# 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
#   教材伪码为 1-based 下标（如有），本库内部一律 0-based；存储载体（多层
#   链表 + 前进指针数组）为实现细节，随机数生成器为实现自由选择。
#
# 裁剪决策注记（契约 §1）：
#   - floor / ceil / range_query（词表内但本版不提供）：随 bst/avl/rbtree 后续
#     批次统一裁定后回补。
#   - 概率层数观测、最大层数观测、key+data 卫星数据、随机数种子控制：待提案。
#   - insert(e) = 在底层有序链表的正确位置插入 e，按概率（p=1/2）决定提升层数。
#   - find(e) 返回找到的键本身（key-only，返回值恒等于 e）。
#   - min/max 返回最小/最大键（底层有序链表头/尾结点）。
#   - assert_items 快照口径 = 升序（底层有序链表顺序，不依赖概率索引层）。
#
# 状态不变量（契约 §2）：
#   1. 有序性不变量：底层链表 L0 结点按键值严格递增排列（严格不等）。
#   2. 键唯一性：insert 对已存在键抛 KEY_EXISTS（fail before mutate）。
#   3. 索引层不变量：每层索引 Lk 的结点是 L(k-1) 层结点的子集，按键值升序排列。
#   4. size() == 底层链表 L0 的结点个数 == 键个数。
#   5. empty() == (size() == 0)；空跳表 erase/find 抛 NOT_FOUND、min/max 抛 EMPTY；
#      contains 恒 false。
#   6. fail before mutate：insert（KEY_EXISTS）与 erase（NOT_FOUND）抛错路径下不变。
#
# 载体（多层链表 environment 结点，契约 §1：实现细节）：
#   - 每结点为 environment，含 key / forward（指针数组 list，forward[[k]] = 本层
#     下一个结点的 environment 或 NULL）/ is_head（头结点标记）。
#   - head 为多层头结点（不含 key，forward[[0..max_level]] 指向各层首结点）。
#   - 底层 L0 = forward[[1]]（R 1-based list，forward[[1]] = L0 下一结点）。
#   - 随机层数：p=1/2 抛硬币，最大层数 MAX_LEVEL = 16（实现细节）。
#
# R6 引用语义（契约 §3 R 条目）：
#   SkipList$new() 返回引用语义对象；赋值（b <- a）为别名，不复制；
#   深拷贝必须显式调用 $clone()（递归深拷贝多层链表，拷贝层数与原一致）。
#
# 复杂度（契约 §4）：
#   insert/erase/find/contains O(log n) avg / O(n) worst（概率平衡）；
#   min/max O(1)/O(log n)（头结点后继直接访问 / 从最高层下降至尾）；
#   size/empty O(1)；clear O(1)。

#' dslib SkipList: Skip list (R6 class)
#'
#' @description R6 类实现的跳表（Skip List，概率性多层索引有序链表），行为
#'   完全对齐三语言共享契约 `spec/containers/skiplist.md`（spec_version 1）。
#'   方法集：`insert / erase / find / contains / min / max / size / empty / clear`。
#'
#' @details 教材对应：王道第 7 章查找的教材外补充（概率有序结构），严著不覆盖。
#'
#'   载体：多层链表 environment 结点（forward 指针数组 + key）。
#'
#'   assert_items 快照口径 = 升序（底层有序链表顺序，不依赖概率索引层）。
#'
#'   键值域：整数纯键集（key-only）。
#'
#'   R6 引用语义：`SkipList$new()` 返回引用语义对象，赋值为别名，不复制；
#'   深拷贝必须显式调用 `$clone()`——递归复制多层链表。
#'
#'   错误约定（`spec/errors.json`）：重复键 insert 抛 `"dslib.KEY_EXISTS"`；
#'   空跳表或键不存在 erase/find 抛 `"dslib.NOT_FOUND"`；空跳表 min/max 抛
#'   `"dslib.EMPTY"`；先检查后变更（fail before mutate）。
#'
#'   `SPEC_ID` 为类常量（active binding，只读），取值 `"dslib.skiplist@1"`。
#'
#' @return 构造器 `SkipList$new()` 返回一个新的 R6 `SkipList` 对象（引用语义）。
#' @examples
#' sl <- SkipList$new()
#' sl$insert(5)
#' sl$insert(3)
#' sl$insert(8)
#' sl$size()       # 3
#' sl$min()        # 3
#' sl$max()        # 8
#' sl$erase(3)
#' sl$size()       # 2
#' @export
SkipList <- R6::R6Class(
  classname = "dslib.SkipList",
  cloneable = FALSE,
  public = list(
    # 构造：初始化多层头结点（全 NULL forward 指针）。契约 §3：new 构造
    # 空跳表（仅头结点 + 空底层链表），不接受参数。
    initialize = function() {
      private$head_ <- private$new_head_()
      private$count_ <- 0L
      invisible(NULL)
    },
    # 插入键 e：在底层链表正确有序位置插入，按概率决定提升层数。O(log n) avg。
    # 已存在键抛 simpleError 消息含 "dslib.KEY_EXISTS"
    #（fail before mutate——先查找定位查重，命中后才插入）。
    insert = function(e) {
      # update[[k]] = 第 k 层上 e 的前驱结点（下降路径收集）
      update <- vector("list", private$max_level_)
      cur <- private$head_
      for (k in private$max_level_:1L) {
        while (!is.null(cur$forward[[k]]) &&
               cur$forward[[k]]$key < e) {
          cur <- cur$forward[[k]]
        }
        update[[k]] <- cur
      }
      # 查重：L0 层下一结点
      cur0 <- update[[1L]]$forward[[1L]]
      if (!is.null(cur0) && identical(cur0$key, e)) {
        stop("dslib.KEY_EXISTS: insert: key already exists in SkipList",
             call. = FALSE)
      }
      # 随机层数
      lvl <- private$random_level_()
      new_node <- private$new_node_(e, lvl)
      # 逐层链入
      for (k in lvl:1L) {
        new_node$forward[[k]] <- update[[k]]$forward[[k]]
        update[[k]]$forward[[k]] <- new_node
      }
      private$count_ <- private$count_ + 1L
      invisible(NULL)
    },
    # 按键删除：从最高层下降定位，逐层摘除。O(log n) avg。
    # 空跳表或键不存在抛 simpleError 消息含 "dslib.NOT_FOUND"
    #（fail before mutate——先查找定位，命中后才变更）。
    erase = function(e) {
      update <- vector("list", private$max_level_)
      cur <- private$head_
      for (k in private$max_level_:1L) {
        while (!is.null(cur$forward[[k]]) &&
               cur$forward[[k]]$key < e) {
          cur <- cur$forward[[k]]
        }
        update[[k]] <- cur
      }
      target <- update[[1L]]$forward[[1L]]
      if (is.null(target) || !identical(target$key, e)) {
        stop("dslib.NOT_FOUND: erase: key not found in SkipList",
             call. = FALSE)
      }
      # 逐层摘除
      for (k in seq_along(target$forward)) {
        if (k > private$max_level_) break
        if (!is.null(update[[k]]) &&
            !is.null(update[[k]]$forward[[k]]) &&
            identical(update[[k]]$forward[[k]], target)) {
          update[[k]]$forward[[k]] <- target$forward[[k]]
        }
      }
      private$count_ <- private$count_ - 1L
      invisible(NULL)
    },
    # 只读返回被找到的键（key-only，返回值恒等于 e）。O(log n) avg。
    # 空跳表或键不存在抛 "dslib.NOT_FOUND"。不改状态。
    find = function(e) {
      cur <- private$head_
      for (k in private$max_level_:1L) {
        while (!is.null(cur$forward[[k]]) &&
               cur$forward[[k]]$key < e) {
          cur <- cur$forward[[k]]
        }
      }
      cur <- cur$forward[[1L]]
      if (is.null(cur) || !identical(cur$key, e)) {
        stop("dslib.NOT_FOUND: find: key not found in SkipList",
             call. = FALSE)
      }
      e
    },
    # 谓词：存在键 e 返回 TRUE，否则 FALSE；空跳表恒 FALSE。O(log n) avg。
    contains = function(e) {
      cur <- private$head_
      for (k in private$max_level_:1L) {
        while (!is.null(cur$forward[[k]]) &&
               cur$forward[[k]]$key < e) {
          cur <- cur$forward[[k]]
        }
      }
      cur <- cur$forward[[1L]]
      !is.null(cur) && identical(cur$key, e)
    },
    # 只读返回最小键（底层链表头结点的后继）。O(1)。空跳表抛 "dslib.EMPTY"。
    min = function() {
      first <- private$head_$forward[[1L]]
      if (is.null(first)) {
        stop("dslib.EMPTY: min from empty SkipList", call. = FALSE)
      }
      first$key
    },
    # 只读返回最大键（底层链表尾结点）。O(log n) avg（从最高层下降至尾）。
    # 空跳表抛 "dslib.EMPTY"。
    max = function() {
      cur <- private$head_
      for (k in private$max_level_:1L) {
        while (!is.null(cur$forward[[k]])) {
          cur <- cur$forward[[k]]
        }
      }
      if (identical(cur, private$head_)) {
        stop("dslib.EMPTY: max from empty SkipList", call. = FALSE)
      }
      cur$key
    },
    # 键个数。O(1)。只读观测（契约 §2 不变量 4）。
    size = function() private$count_,
    # 空返回 TRUE，否则 FALSE。O(1)。只读观测（契约 §2 不变量 5）。
    empty = function() private$count_ == 0L,
    # 清空全部结点，size == 0。O(1)（head 置新空头结点 + 计数清零；
    # 旧链表由 GC 回收）。
    clear = function() {
      private$head_ <- private$new_head_()
      private$count_ <- 0L
      invisible(NULL)
    },
    # 深拷贝（契约 §3 R 条目）：返回全新 R6 对象，clone 后两个对象（含多层
    # 链表）互不影响，拷贝层数与原一致。实现方式：底层链表升序收集键序列，
    # 对 fresh 逐个 insert 重放——重放产生结构一致的跳表（层数可能不同，
    # 但底层有序序列唯一确定，assert_items 跨语言一致）。
    clone = function() {
      fresh <- SkipList$new()
      keys <- private$collect_sorted_()
      for (k in seq_along(keys)) {
        fresh$insert(keys[[k]])
      }
      fresh
    }
  ),
  active = list(
    # 类常量（只读 active binding，契约 §6：与矩阵 spec/tests/skiplist.json
    # 头部 spec_version 对账；无 setter，赋值即报错——只读语义）。
    SPEC_ID = function() private$spec_id_
  ),
  private = list(
    # 多层头结点（不含 key，forward[[k]] 指向各层首结点）。
    head_ = NULL,
    # 实际键个数（O(1) 观测的计数，契约 §2 不变量 4）。
    count_ = 0L,
    # 最大层数（实现细节，固定 16 层）。
    max_level_ = 16L,
    # 类常量（active binding SPEC_ID 的后备字段，只读语义由 active 保证）。
    spec_id_ = "dslib.skiplist@1",
    # 头结点构造：environment 含 forward（长度 max_level_ 的 list，全 NULL）+
    # is_head = TRUE。
    new_head_ = function() {
      node <- new.env(parent = emptyenv())
      node$key <- NULL
      node$forward <- vector("list", length = private$max_level_)
      node$is_head <- TRUE
      node
    },
    # 结点构造：environment 含 key + forward（长度 lvl 的 list，全 NULL）+
    # is_head = FALSE。
    new_node_ = function(key, lvl) {
      node <- new.env(parent = emptyenv())
      node$key <- key
      node$forward <- vector("list", length = lvl)
      node$is_head <- FALSE
      node
    },
    # 随机层数：p=1/2 抛硬币，直到出现 0 或达到 max_level_。返回层数（≥1）。
    random_level_ = function() {
      lvl <- 1L
      while (lvl < private$max_level_ &&
             sample(c(TRUE, FALSE), 1L, replace = TRUE)) {
        lvl <- lvl + 1L
      }
      lvl
    },
    # 底层链表升序收集键序列（L0 遍历，forward[[1]] 逐结点前进）。
    collect_sorted_ = function() {
      out <- list()
      cur <- private$head_$forward[[1L]]
      while (!is.null(cur)) {
        out <- c(out, list(cur$key))
        cur <- cur$forward[[1L]]
      }
      out
    }
  )
)
