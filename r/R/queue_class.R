# dslib::Queue —— 队列（FIFO 受限线性表），dslib 五语言实现之 R 版。
#
# 契约：spec/containers/queue.md @ spec_version 1（SPEC_ID 见类内 active binding）。
#
# 教材对应（契约 §1）：
#   - 严蔚敏《数据结构（C 语言版）》§3.4 队列（抽象数据类型队列的定义、
#     链队列与循环队列）。
#   - 王道《数据结构考研复习指导》第 3 章栈和队列，3.2 队列（约 P64 起）：
#     队列的基本操作、循环队列与链式存储。
#
# 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
#   教材伪码为 1-based 下标（如循环队列 front/rear 的 1-based 环绕取模），
#   本库队列无下标类公开方法，此差异仅体现在内部载体下标本就 0-based。
#
# 状态不变量（契约 §2）在本类的对应物：
#   1. size() == length(items_) + 1 - head_（队头索引到尾部的存活段长度）；
#   2. 队头 = items_ 存活段的首元素（规范顺序 = 队头→队尾，契约 §5）；
#   3. empty() == (size() == 0)，空队列 front()/dequeue() 抛 dslib.EMPTY；
#   4. 抛错路径不改任何状态（fail before mutate，dequeue/front 先检查后变更）。
#
# 存储载体（契约 §1：载体是实现细节，只约束行为不指定载体）：
#   教材 §3.4 的循环队列（顺序载体、front/rear 环绕取模、判空判满技巧）是
#   数据结构课的经典教学内容，但本实现选用更朴素的「list 向量 + 头索引」载体：
#     - items_ 是 R 的 list 向量（元素可异质，教学库惯例），enqueue 在尾部
#       追加（均摊 O(1)）；head_ 是队头在 items_ 中的下标（1-based）；
#     - dequeue 只把 head_ 右移一位（O(1)），不搬移元素——出队元素仍留在
#       items_ 里，但被 head_「挡在队外」，逻辑上已不在队列中；
#     - 对比教材循环队列：循环队列把「环绕取模」做成显式教学点（判满牺牲
#       一个格子），本实现改用头索引跳过已出队槽位，省去环绕取模与判满特判；
#       两者的行为契约完全一致（判满技巧不进入行为契约，契约 §1 明示）；
#     - 教材循环队列的完整实现留作 examples/ 演示（教学赛道交付物）。
#   代价说明：head_ 只增不减，长期大量入队出队会让 items_ 尾部无限增长。
#   教学版刻意不做周期性重整（保持代码可逐行读懂，复杂度表如实写均摊 O(1)）；
#   重整（dequeue 后把存活段整体前移）留作 examples/ 对照演示。
#
# R6 引用语义（契约 §3 R 条目）：
#   Queue$new() 返回引用语义对象；赋值为别名；深拷贝必须显式 $clone()
#   （本类自实现逐元素重放式深拷贝，见 public$clone）。

#' dslib Queue: FIFO Queue (R6 class)
#'
#' @title dslib Queue: 队列
#' @description R6 类实现的队列（先进先出的受限线性表），行为完全对齐五语言
#'   共享契约 `spec/containers/queue.md`（spec_version 1）。方法集：
#'   `enqueue / dequeue / front / size / empty / clear`，名称与语义逐条
#'   取自契约，与本库其他语言实现可交叉验证。
#' @details
#' 教材对应：严蔚敏《数据结构（C 语言版）》§3.4、王道复习指导第 3 章 3.2。
#'
#' 载体：list 向量 + 头索引（教学对比教材循环队列：头索引跳过已出队槽位，
#'   省去环绕取模与判满特判；循环队列完整版留作 examples/）。enqueue 均摊
#'   O(1)；dequeue/front O(1)（仅搬移头索引，不搬移元素）；clear O(1)
#'   （头尾索引重置，契约 §4 #6 注明的 O(1) 实现路径）。
#'
#' 规范顺序（契约 §5）：队头→队尾，即入队次序。
#'
#' R6 引用语义：`Queue$new()` 返回引用语义对象，赋值（`b <- a`）为别名；
#'   深拷贝必须显式调用 `$clone()`——逐元素重放式深拷贝，clone 后两个
#'   对象互不影响（测试含 clone 独立性用例）。
#'
#' 错误约定（`spec/errors.json`）：空队列 `dequeue()/front()` 抛
#'   `simpleError`，消息含 `"dslib.EMPTY"`（`stop()` 产生），先检查后变更
#'   （fail before mutate：抛错路径下 size 与元素序列不变）。
#'
#' `SPEC_ID` 为类常量（active binding，只读），取值 `"dslib.queue@1"`，
#'   与矩阵文件头 `spec_version` 对账（防漂移，FORMAT.md §5）。
#' @return 构造器 `Queue$new()` 返回一个新的 R6 `Queue` 对象（引用语义）。
#' @examples
#' q <- Queue$new()
#' q$enqueue(1)
#' q$enqueue(2)
#' q$front()     # 1
#' q$dequeue()   # 1（FIFO：先进先出）
#' q$size()      # 1
#' @export
Queue <- R6::R6Class(
  classname = "dslib.Queue",
  cloneable = FALSE,  # 深拷贝由 public$clone 自实现（契约 §3 R 条目）
  public = list(
    #' 入队：e 成为新队尾，size 增 1。均摊 O(1)（list 向量尾接摊薄）。
    #' 前置条件：无；错误行为：无（本版不定义容量上限，契约 §4 #1）。
    enqueue = function(e) {
      n <- length(private$items_)
      private$items_[[n + 1L]] <- e
      invisible(self)
    },
    #' 出队：移除队头元素并「返回被移除元素」，size 减 1。O(1)。
    #' 前置条件：队列非空；空队列抛 simpleError，消息含 "dslib.EMPTY"。
    #' 先检查后变更：抛错路径下 size 与元素序列不变（fail before mutate）。
    dequeue = function() {
      if (self$empty()) {
        stop("dslib.EMPTY: dequeue from empty queue", call. = FALSE)
      }
      # 先取出被移除元素（元素在变更索引前离开队头），再右移头索引。
      e <- private$items_[[private$head_]]
      private$head_ <- private$head_ + 1L
      e
    },
    #' 只读队头：返回存活段首元素，不改状态。O(1)。
    #' 前置条件：队列非空；空队列抛 dslib.EMPTY（同 dequeue 的映射）。
    front = function() {
      if (self$empty()) {
        stop("dslib.EMPTY: front from empty queue", call. = FALSE)
      }
      private$items_[[private$head_]]
    },
    #' 元素个数。O(1)。只读观测（契约 §2 不变量 1 的直接对应物：
    #' 存活段长度 = 尾后空位下标 - 头下标）。
    size = function() length(private$items_) + 1L - private$head_,
    #' 空返回 TRUE，否则 FALSE。O(1)。只读观测（契约 §2 不变量 3）。
    empty = function() self$size() == 0L,
    #' 清空全部元素，size == 0。O(1)（头尾索引重置；旧载体交 R 垃圾回收，
    #' 契约 §4 #6 注明的「循环队列头尾指针重置则为 O(1)」实现路径）。
    clear = function() {
      private$items_ <- list()
      private$head_ <- 1L
      invisible(self)
    },
    #' 深拷贝（契约 §3 R 条目）：沿队头→队尾逐元素重放入新队列，clone 后
    #' 两个对象互不影响。O(n)（重放 n 次 enqueue，即逐元素复制）。
    clone = function() {
      fresh <- Queue$new()
      k <- private$head_
      n <- length(private$items_)
      while (k <= n) {
        fresh$enqueue(private$items_[[k]])
        k <- k + 1L
      }
      fresh
    }
  ),
  active = list(
    #' 类常量（契约 §6：与矩阵 spec/tests/queue.json 头部 spec_version 对账）。
    SPEC_ID = function() private$spec_id_
  ),
  private = list(
    # 载体：队头→队尾依序存放（含已出队的历史槽位，见文件头「存储载体」）。
    items_ = list(),
    # 队头下标（items_ 中第一个「仍在队内」的槽位；1-based R 下标）。
    head_ = 1L,
    # 类常量（active binding SPEC_ID 的后备字段）。
    spec_id_ = "dslib.queue@1"
  )
)
