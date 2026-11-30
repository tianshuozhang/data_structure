# dslib::Deque —— 双端队列（两端受限插入/删除的线性表），dslib 五语言实现之 R 版。
#
# 契约：spec/containers/deque.md @ spec_version 1（SPEC_ID 见类内 active binding）。
#
# 教材对应（契约 §1）：
#   - 严蔚敏《数据结构（C 语言版）》§3.4 队列（双端队列为队列的拓展形态，
#     对照阅读其队列定义与受限讨论）。
#   - 王道《数据结构考研复习指导》第 3 章栈和队列，3.2 队列
#     （双端队列/受限双端队列考点，约 P64 起）。
#
# 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
#   教材伪码为 1-based 下标（如循环数组版 Q[1..m]），本实现载体无公开下标
#   方法，规范顺序（头→尾，契约 §5）即结点链次序，不存在教材的 1-based 哨兵位。
#
# 状态不变量（契约 §2）在本类的对应物：
#   1. size() == size_（size_ == 双哨兵之间的结点个数）；
#   2. 规范顺序（头→尾）= head_$next 沿 next 到 tail_；pop_front 移除首元素、
#      pop_back 移除末元素；
#   3. empty() == (size() == 0)，空队列即头尾哨兵互指，pop_front/pop_back
#      抛 dslib.EMPTY；
#   4. 抛错路径不改任何状态（fail before mutate，两个 pop 先检查后变更）。
#
# 存储载体（契约 §1：载体是实现细节，本契约只约束行为）：
#   教材讨论的双端队列常用循环数组（严蔚敏 §3.4 队列的循环存储）。R 没有廉价
#   的「数组头插」（list 前插需整体后移 O(n)，vector 无原生双端），要兑现契约
#   「两端 O(1)」的承诺，最直接的载体是双向链（环境结点 + prev/next 引用）：
#     - 头尾双哨兵（不存数据）：任意端点操作的前驱/后继恒存在，
#       push/pop 无「是否为空」特判（消灭教材版 if 分支）；
#     - push_front 在头哨兵之后接线、push_back 在尾哨兵之前接线、
#       pop_front/pop_back 分别摘头/摘尾，均严格 O(1)；
#     - 环境是 R 的可变引用语义载体（环境内 $ 赋值即改写共享状态），
#       prev/next 存对方的引用（别名，非拷贝）——对应 C++ 版
#       「unique_ptr 链持有、prev 裸指针只读回指」的教学分工。
#   教材循环数组版留作 examples/（教学赛道交付物），行为契约完全一致。
#   载体的其他能力（按下标随机访问等）不外泄，公开 API 严格限于契约 §4 七方法。
#
# R6 引用语义（契约 §3 R 条目）：
#   Deque$new() 返回引用语义对象；赋值为别名；深拷贝必须显式 $clone()
#   （本类自实现逐元素重放式深拷贝，见 public$clone）。

#' dslib Deque: Double-Ended Queue (R6 class)
#'
#' @title dslib Deque: 双端队列
#' @description R6 类实现的双端队列（两端均允许插入与删除的受限线性表），
#'   行为完全对齐五语言共享契约 `spec/containers/deque.md`
#'   （spec_version 1）。方法集：`push_front / push_back / pop_front /
#'   pop_back / size / empty / clear`，名称与语义逐条取自契约。
#' @details
#' 教材对应：严蔚敏《数据结构（C 语言版）》§3.4、王道复习指导第 3 章 3.2。
#'
#' 载体：环境结点双向链（头尾双哨兵，哨兵消灭空表特判）——R 无廉价数组
#'   头插，双向链是「两端 O(1)」承诺的最直接载体；两端 push/pop 均严格
#'   O(1)；clear O(1)~O(n)（结点链交 R 垃圾回收逐个释放）。
#'   规范顺序（头→尾，契约 §5）：即 push_back 次序视角，`push_front`
#'   插入的元素出现在该顺序更靠前的位置。
#'
#' 两端观测语义（契约 §4 裁定）：本版不提供 `front` / `back` 只读观测方法
#'   ——词表未为双端行提供 `back`，两端语义由 `pop_front()` / `pop_back()`
#'   的返回值承载；实现不得擅自补齐只读观测。
#'
#' R6 引用语义：`Deque$new()` 返回引用语义对象，赋值（`b <- a`）为别名；
#'   深拷贝必须显式调用 `$clone()`——逐元素重放式深拷贝，clone 后两个
#'   对象互不影响（测试含 clone 独立性用例）。
#'
#' 错误约定（`spec/errors.json`）：空队列 `pop_front()/pop_back()` 抛
#'   `simpleError`，消息含 `"dslib.EMPTY"`，先检查后变更（fail before
#'   mutate：抛错路径下 size 与元素序列不变）。
#'
#' `SPEC_ID` 为类常量（active binding，只读），取值 `"dslib.deque@1"`，
#'   与矩阵文件头 `spec_version` 对账（防漂移）。
#' @return 构造器 `Deque$new()` 返回一个新的 R6 `Deque` 对象（引用语义）。
#' @examples
#' d <- Deque$new()
#' d$push_back(2)
#' d$push_front(1)
#' d$push_back(3)   # 规范顺序 [1, 2, 3]
#' d$pop_front()    # 1
#' d$pop_back()     # 3
#' d$size()         # 1
#' @export
Deque <- R6::R6Class(
  classname = "dslib.Deque",
  cloneable = FALSE,  # 深拷贝由 public$clone 自实现（契约 §3 R 条目）
  public = list(
    #' 构造空队列（契约 §3：`new()` 不接受参数，本版不提供容量参数）。
    #' 空链 = 头尾哨兵互指：构造即不变量成立（双向对称性天然满足，
    #' 无需任何特判——哨兵设计的核心收益）。
    initialize = function() {
      private$head_ <- new.env(parent = emptyenv())
      private$tail_ <- new.env(parent = emptyenv())
      private$head_$next <- private$tail_
      private$tail_$prev <- private$head_
      private$size_ <- 0L
    },
    #' 头端压入：e 成为规范顺序（头→尾）的第一个元素，size 增 1。严格 O(1)。
    #' 前置条件：无；错误行为：无（本版不定义容量上限，契约 §4 #1）。
    push_front = function(e) {
      # 在头哨兵与其现后继之间接线：王道教材四步指针操作的哨兵版。
      node <- private$make_node_(e)
      succ <- private$head_$next  # 现头元素（或空链时的尾哨兵）——恒存在
      node$prev <- private$head_
      node$next <- succ
      succ$prev <- node
      private$head_$next <- node
      private$size_ <- private$size_ + 1L
      invisible(self)
    },
    #' 尾端压入：e 成为规范顺序（头→尾）的最后一个元素，size 增 1。严格 O(1)。
    #' 前置条件：无；错误行为：无（契约 §4 #2）。
    push_back = function(e) {
      # 在尾哨兵与其现前驱（现尾元素，或空链时的头哨兵——恒存在）之间接线。
      private$link_after_(private$tail_$prev, e)
      invisible(self)
    },
    #' 头端弹出：移除规范顺序第一个元素并「返回被移除元素」，size 减 1。O(1)。
    #' 前置条件：队列非空；空队列抛 simpleError，消息含 "dslib.EMPTY"。
    #' 头端观测语义由本返回值承载（契约 §4 裁定：不提供 front 只读观测）。
    #' 先检查后变更：抛错路径下 size 与元素序列不变（fail before mutate）。
    pop_front = function() {
      if (self$empty()) {
        stop("dslib.EMPTY: pop_front from empty deque", call. = FALSE)
      }
      private$unlink_(private$head_$next)
    },
    #' 尾端弹出：移除规范顺序最后一个元素并「返回被移除元素」，size 减 1。O(1)。
    #' 前置条件：队列非空；空队列抛 simpleError，消息含 "dslib.EMPTY"。
    #' 尾端观测语义由本返回值承载（契约 §4 裁定：不提供 back 只读观测）。
    #' 先检查后变更（fail before mutate）。
    pop_back = function() {
      if (self$empty()) {
        stop("dslib.EMPTY: pop_back from empty deque", call. = FALSE)
      }
      private$unlink_(private$tail_$prev)
    },
    #' 元素个数。O(1)。只读观测（契约 §2 不变量 1 的直接对应物）。
    size = function() private$size_,
    #' 空返回 TRUE，否则 FALSE。O(1)。只读观测（契约 §2 不变量 3）。
    empty = function() private$size_ == 0L,
    #' 清空全部元素，size == 0。O(1)~O(n)：头尾哨兵重新互指，旧结点链
    #' 失去引用后交 R 垃圾回收逐个释放（契约 §4 #7 的析构遍历路径）。
    clear = function() {
      private$head_$next <- private$tail_
      private$tail_$prev <- private$head_
      private$size_ <- 0L
      invisible(self)
    },
    #' 深拷贝（契约 §3 R 条目）：沿头→尾逐元素重放入新队列，clone 后两个
    #' 对象互不影响。O(n)。list 载体的浅拷贝会共享结点环境（引用语义），
    #' 故必须逐元素重放重建独立结点链。
    clone = function() {
      fresh <- Deque$new()
      p <- private$head_$next
      while (!identical(p, private$tail_)) {
        fresh$push_back(p$value)
        p <- p$next
      }
      fresh
    }
  ),
  active = list(
    #' 类常量（契约 §6：与矩阵 spec/tests/deque.json 头部 spec_version 对账）。
    SPEC_ID = function() private$spec_id_
  ),
  private = list(
    # 头哨兵（不存数据）：push_front / pop_front 的恒存在支点。
    head_ = NULL,
    # 尾哨兵（不存数据）：push_back / pop_back 的恒存在支点。
    tail_ = NULL,
    # 元素个数（不含哨兵）。契约 §2 不变量 1 的直接对应物。
    size_ = 0L,
    # 类常量（active binding SPEC_ID 的后备字段）。
    spec_id_ = "dslib.deque@1",

    # 新建数据结点：环境即 R 的可变引用语义载体（prev/next 存别名非拷贝）。
    make_node_ = function(e) {
      node <- new.env(parent = emptyenv())
      node$value <- e
      node$prev <- NULL
      node$next <- NULL
      node
    },
    # 在 pred 之后接入新结点 e：pred 的现后继成为新结点的后继。
    # 王道教材双链表插入四步（s->prev=p; s->next=p->next;
    # p->next->prev=s; p->next=s）的环境版，pred 恒存在（哨兵保证）。
    link_after_ = function(pred, e) {
      node <- private$make_node_(e)
      succ <- pred$next
      node$prev <- pred
      node$next <- succ
      succ$prev <- node
      pred$next <- node
      private$size_ <- private$size_ + 1L
      invisible(NULL)
    },
    # 摘除数据结点 node：前驱与后继互指，返回被移除元素。
    # node 恒为数据结点（调用方已做非空检查，哨兵保证前驱后继恒存在）。
    # 返回值在摘链后读取——结点已离开链，但其环境仍存活（调用方持有引用），
    # value 读取安全；按值返回，调用方与链再无共享。
    unlink_ = function(node) {
      e <- node$value  # 先取值再摘链（元素在结点离开链前离开队列）
      node$prev$next <- node$next
      node$next$prev <- node$prev
      private$size_ <- private$size_ - 1L
      e
    }
  )
)
