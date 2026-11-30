# dslib::DoublyLinkList —— 双向链表（带头/尾双哨兵结点），dslib 五语言实现之 R 版。
#
# 契约：spec/containers/doublylinklist.md @ spec_version 1（SPEC_ID 见类内 active binding）。
#
# 教材对应（契约 §1）：
#   - 严蔚敏《数据结构（C 语言版）》§2.3 线性表的链式表示和实现——双向链表小节
#     （带头结点、prior/next 双向指针及插入/删除指针修改顺序）。
#   - 王道《数据结构考研复习指导》第 2 章线性表——双链表小节：插入
#     （p->next->prior = s 等四步指针操作）与删除。
#
# 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
#   教材伪码为 1-based 下标（位序 i 从 1 计），本库公开下标一律 0-based：
#   合法读/写/删下标 [0, size-1]，合法插入下标 [0, size]（i==size 等价尾插）。
#
# 状态不变量（契约 §2）在本类的对应物：
#   1. size() == size_（元素结点个数，不含头/尾哨兵）；
#   2. 双向对称性：任意结点 node 满足「node 的后继的 prev 即 node、
#      node 的前驱的 next 即 node」；正序（头哨兵沿 next）与逆序（尾哨兵沿
#      prev）得到同一元素序列的正序与反序；
#   3. empty() == (size() == 0)，空表即头尾哨兵互指，无有效下标，
#      get_at/set_at/remove_at 抛 dslib.BOUNDS、insert_at 负参抛 dslib.INVALID；
#   4. 抛错路径不改任何状态（fail before mutate，各方法先检查后变更）。
#
# 哨兵设计（头尾双哨兵，教学重点）：
#   教材（严蔚敏 §2.3 / 王道第 2 章）的带头结点双链表只有一个头结点，尾操作与
#   空表插入仍需特判「是否为空 / 是否到尾」。本实现再加一个尾哨兵，头尾两个
#   不存数据的哨兵首尾相接：
#     - 任意「待操作位置」的前驱/后继都恒存在——insert_at/remove_at 不再需要
#       「p 是头结点吗」「p 的 next 是空吗」的边界特判（消灭了教材中 if 分支）；
#     - 空表即 head_ <-> tail_ 互指，天然满足双向对称性，构造即不变量成立；
#     - append 直接在 tail_ 前插入，严格 O(1)，这是双链表持尾的契约承诺。
#
# 环境结点与 R 语义（对应 C++ 版「unique_ptr 链持有 + prev 裸指针只读回指」）：
#   环境是 R 的可变引用语义载体（环境内 $ 赋值即改写共享状态），每个结点一个
#   环境，prev/next 存对方的引用（别名，非拷贝）——与 C++ 版同构：R 环境引用
#   即 C++ 指针的教学对应物；结点离开链后失去引用，交由 R 垃圾回收
#   （对应 C++ unique_ptr 链的自动析构）。
#
# R6 引用语义（契约 §3 R 条目）：
#   DoublyLinkList$new() 返回引用语义对象；赋值为别名；深拷贝必须显式 $clone()
#   （本类自实现逐元素重放式深拷贝，见 public$clone）。

#' dslib DoublyLinkList: Doubly Linked List with Sentinels (R6 class)
#'
#' @title dslib DoublyLinkList: 双向链表
#' @description R6 类实现的带头/尾双哨兵双向链表，行为完全对齐五语言共享契约
#'   `spec/containers/doublylinklist.md`（spec_version 1）。公开 API 与单链表
#'   契约完全同构（方法集、有效范围、错误码、迭代顺序均一致，契约 §1）。
#'   方法集：`get_at / set_at / insert_at / remove_at / append / size /
#'   empty / clear / contains`，名称与语义逐条取自契约。
#' @details
#' 教材对应：严蔚敏《数据结构（C 语言版）》§2.3、王道复习指导第 2 章双链表。
#'
#' 下标约定：公开方法一律 0-based（教材伪码为 1-based；合法读/写/删下标
#'   `[0, size-1]`，合法插入下标 `[0, size]`，`i == size` 即尾插、与 `append`
#'   等价）。规范顺序（契约 §5）：头→尾，即元素下标次序 0, 1, ..., size-1。
#'
#' 定位的双向性优化（契约 §4 补充约定）：`i` 在后半段时从尾哨兵沿 `prev`
#'   回走，使尾端定位实际 O(1)（王道「双链表找前驱 O(1)」的落点）；复杂度
#'   上界承诺不变（定位类仍按 O(n) 上界陈述）。
#'
#' R6 引用语义：`DoublyLinkList$new()` 返回引用语义对象，赋值（`b <- a`）
#'   为别名；深拷贝必须显式调用 `$clone()`——逐元素重放式深拷贝，clone 后
#'   两个对象互不影响（测试含 clone 独立性用例）。
#'
#' 错误约定（`spec/errors.json`）：`insert_at` 负下标抛 `simpleError` 消息
#'   含 `"dslib.INVALID"`；get_at/set_at/remove_at 越界及 insert_at 超范围
#'   （`i > size`）抛 `simpleError` 消息含 `"dslib.BOUNDS"`。先检查后变更
#'   （fail before mutate：抛错路径下 size 与元素序列不变）。
#'
#' `SPEC_ID` 为类常量（active binding，只读），取值
#'   `"dslib.doublylinklist@1"`，与矩阵文件头 `spec_version` 对账（防漂移）。
#' @return 构造器 `DoublyLinkList$new()` 返回一个新的 R6 `DoublyLinkList`
#'   对象（引用语义）。
#' @examples
#' l <- DoublyLinkList$new()
#' l$append(1)
#' l$append(3)
#' l$insert_at(1, 2)   # [1, 2, 3]
#' l$get_at(1)         # 2
#' l$remove_at(0)      # 返回 1
#' l$contains(3)       # TRUE
#' @export
DoublyLinkList <- R6::R6Class(
  classname = "dslib.DoublyLinkList",
  cloneable = FALSE,  # 深拷贝由 public$clone 自实现（契约 §3 R 条目）
  public = list(
    #' 构造空表（契约 §3：`new()` 不接受参数，本版不提供容量/初始元素参数）。
    #' 空表 = 头尾哨兵互指：构造即不变量成立（双向对称性天然满足）。
    initialize = function() {
      private$head_ <- new.env(parent = emptyenv())
      private$tail_ <- new.env(parent = emptyenv())
      private$head_$next <- private$tail_
      private$tail_$prev <- private$head_
      private$size_ <- 0L
    },
    #' 只读返回下标 i 的元素，不改状态。O(1)/O(n)：定位需沿链行走
    #' （尾端 i=size-1 实际 O(1)，从尾哨兵回走）。
    #' 前置条件：i ∈ [0, size-1]；越界（含空表任何 i）抛 BOUNDS。
    get_at = function(i) {
      private$check_read_index(i)
      private$locate_(i)$value
    },
    #' 下标 i 的元素替换为 e，size 不变。O(1)/O(n)（尾端实际 O(1)）。
    #' 前置条件与错误行为同 get_at；先检查后改写（fail before mutate）。
    set_at = function(i, e) {
      private$check_read_index(i)
      private$locate_(i)$value <- e
      invisible(self)
    },
    #' 插入：e 成为新下标 i 的元素，原 [i, size-1] 各右移一位，size 增 1。
    #' O(1)/O(n)：定位 O(n)，引用修改恒 O(1)。
    #' 前置条件：i ∈ [0, size]（i==size 尾插，与 append 等价）；
    #' i < 0 抛 INVALID、i > size 抛 BOUNDS；先检查后变更。
    insert_at = function(i, e) {
      private$check_insert_index(i)
      # 定位到「新结点的后继」：因有尾哨兵，i == size 时定位到尾哨兵，
      # 尾插无特判（哨兵消灭边界 if 分支）。
      succ <- private$locate_(i)
      pred <- succ$prev  # 前驱恒存在（头哨兵保证 i=0 无特判）
      # 王道教材四步指针操作（双链表插入）：先接新结点双指，再两侧回接。
      node <- private$make_node_(e)
      node$prev <- pred
      node$next <- succ
      succ$prev <- node
      pred$next <- node
      private$size_ <- private$size_ + 1L
      invisible(self)
    },
    #' 删除：移除下标 i 的元素并「返回被移除元素」，size 减 1。
    #' O(1)/O(n)（尾端实际 O(1)）。
    #' 前置条件：i ∈ [0, size-1]；越界（含空表任何 i）抛 BOUNDS；
    #' 先检查后变更（fail before mutate）。
    remove_at = function(i) {
      private$check_read_index(i)
      node <- private$locate_(i)  # 待删结点（哨兵保证其前驱后继恒存在）
      e <- node$value  # 先取出被移除元素（值在结点离开链前取出）
      pred <- node$prev
      succ <- node$next
      pred$next <- succ  # 摘链：前驱跨过待删结点直指后继
      succ$prev <- pred  # 双向对称性修复：后继回接到前驱
      private$size_ <- private$size_ - 1L
      e
    },
    #' 尾插：e 成为尾元素，size 增 1。严格 O(1)（持尾哨兵，契约 §4 #5；
    #' 无单链表「先走至尾」的 O(n) 情形）。
    #' 前置条件：无；错误行为：无。与 insert_at(size, e) 语义等价。
    append = function(e) {
      # 直接在尾哨兵之前接线（不经 locate_，tail_$prev 即现尾元素——恒存在）。
      pred <- private$tail_$prev
      node <- private$make_node_(e)
      node$prev <- pred
      node$next <- private$tail_
      private$tail_$prev <- node
      pred$next <- node
      private$size_ <- private$size_ + 1L
      invisible(self)
    },
    #' 元素个数（不含哨兵）。O(1)。只读观测（契约 §2 不变量 1 的直接对应物）。
    size = function() private$size_,
    #' 空返回 TRUE，否则 FALSE。O(1)。只读观测（契约 §2 不变量 3）。
    empty = function() private$size_ == 0L,
    #' 清空全部元素，size == 0。O(1)~O(n)：头尾哨兵重新互指，旧元素链
    #' 失去引用后交 R 垃圾回收逐个释放（对应 C++ 版 unique_ptr 链的递归析构）。
    clear = function() {
      private$head_$next <- private$tail_
      private$tail_$prev <- private$head_
      private$size_ <- 0L
      invisible(self)
    },
    #' 按值查找（LocateElem 的谓词化）：存在与 e 相等的元素返回 TRUE，否则 FALSE。
    #' O(n)：沿 next 链逐结点等值比较（==，契约 §4 #9；本版不提供自定义谓词）。
    #' 空表恒 FALSE，不抛错。显式循环（教学库惯例，避免 sapply）。
    contains = function(e) {
      p <- private$head_$next
      while (!identical(p, private$tail_)) {
        if (p$value == e) {
          return(TRUE)
        }
        p <- p$next
      }
      FALSE
    },
    #' 深拷贝（契约 §3 R 条目）：沿头→尾逐元素重放入新表，clone 后两个
    #' 对象互不影响。O(n)。list 载体的浅拷贝会共享结点环境（引用语义），
    #' 故必须逐元素重放重建独立结点链。
    clone = function() {
      fresh <- DoublyLinkList$new()
      p <- private$head_$next
      while (!identical(p, private$tail_)) {
        fresh$append(p$value)
        p <- p$next
      }
      fresh
    }
  ),
  active = list(
    #' 类常量（契约 §6：与矩阵 spec/tests/doublylinklist.json 头部
    #' spec_version 对账）。
    SPEC_ID = function() private$spec_id_
  ),
  private = list(
    # 头哨兵（不存数据）：其 next 链可达全部结点（含尾哨兵）。
    head_ = NULL,
    # 尾哨兵（不存数据）：append O(1) 与尾部定位的支点。
    tail_ = NULL,
    # 元素个数（不含哨兵）。契约 §2 不变量 1 的直接对应物。
    size_ = 0L,
    # 类常量（active binding SPEC_ID 的后备字段）。
    spec_id_ = "dslib.doublylinklist@1",

    # 读/写/删类合法下标 [0, size-1] 的统一前置检查（fail before mutate 入口）。
    # 越界（i > size-1，含空表任何 i）→ BOUNDS；负下标 → INVALID；
    # 消息含 "dslib.<CODE>"（errors.json：R 端均 simpleError）。
    check_read_index = function(i) {
      if (!is.numeric(i) || i != trunc(i)) {
        stop("dslib.INVALID: non-integer index in DoublyLinkList", call. = FALSE)
      }
      if (i < 0) {
        stop("dslib.INVALID: negative index in DoublyLinkList", call. = FALSE)
      }
      if (i >= self$size()) {
        stop("dslib.BOUNDS: index out of range in DoublyLinkList", call. = FALSE)
      }
    },
    # 插入类合法下标 [0, size] 的统一前置检查（i == size 合法：尾插）。
    # 与 check_read_index 的差异仅在越界上界：插入允许 i == size（尾插）。
    check_insert_index = function(i) {
      if (!is.numeric(i) || i != trunc(i)) {
        stop("dslib.INVALID: non-integer index in DoublyLinkList", call. = FALSE)
      }
      if (i < 0) {
        stop("dslib.INVALID: negative index in DoublyLinkList", call. = FALSE)
      }
      if (i > self$size()) {
        stop("dslib.BOUNDS: index out of range in DoublyLinkList", call. = FALSE)
      }
    },
    # 新建数据结点：环境即 R 的可变引用语义载体（prev/next 存别名非拷贝）。
    make_node_ = function(e) {
      node <- new.env(parent = emptyenv())
      node$value <- e
      node$prev <- NULL
      node$next <- NULL
      node
    },
    # 定位：返回「下标 i 的元素结点」；i == size() 时返回尾哨兵（供插入用）。
    # 双向性优化（契约 §4 补充约定）：i 在后半段时从尾哨兵沿 prev 回走，
    # 使尾端定位实际 O(1)——王道「双链表找前驱 O(1)」的落点；上界仍 O(n)。
    # 调用方（读/写/删/插）已做过边界检查，此处不再防御。
    locate_ = function(i) {
      n <- self$size()
      if (i > n / 2) {
        # 后半段：从尾哨兵沿 prev 回走（i == size-1 时零步即达；
        # i == size（仅插入合法触达）时定位到尾哨兵本身）。
        p <- private$tail_
        k <- n
        while (k > i) {
          p <- p$prev
          k <- k - 1L
        }
        return(p)
      }
      # 前半段：从头哨兵沿 next 正走（哨兵本身占位，走 i+1 步到下标 i）。
      p <- private$head_
      k <- -1L
      while (k < i) {
        p <- p$next
        k <- k + 1L
      }
      p
    }
  )
)
