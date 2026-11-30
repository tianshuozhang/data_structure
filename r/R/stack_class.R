# dslib::Stack —— 栈（LIFO 受限线性表），dslib 五语言实现之 R 版。
#
# 契约：spec/containers/stack.md @ spec_version 1（SPEC_ID 见类内 active binding）。
#
# 教材对应（契约 §1）：
#   - 严蔚敏《数据结构（C 语言版）》§3.1 抽象数据类型栈的定义、§3.2 栈的应用。
#   - 王道《数据结构考研复习指导》第 3 章 3.1 栈（约 P57 起）。
#
# 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
#   教材伪码中栈顶采用 1-based 下标（top==0 表示空栈），本库公开方法一律
#   0-based：栈顶恒为内部序列的最后一个元素（下标 size-1），空栈判定即
#   「内部序列长度为 0」，不使用教材的 top==0 哨兵约定。
#
# 状态不变量（契约 §2）在本类的对应物：
#   1. size() == size_（size_ 恒等于 length(items_)，规模即载体长度）；
#   2. 栈顶 = items_ 的末尾元素；
#   3. empty() == (size() == 0)，空栈 top()/pop() 抛 dslib.EMPTY；
#   4. 抛错路径不改任何状态（fail before mutate，pop/top 先检查后变更）。
#
# 载体（契约 §1：载体是实现细节，本实现选顺序存储）：
#   内部用 list 向量作顺序载体，栈顶即末尾元素；push 的 O(1) 为
#   R 向量尾接的均摊（偶发整段复制摊薄），与 C++ vector 版同理。
#
# R6 引用语义（契约 §3 R 条目）：
#   Stack$new() 返回引用语义对象；赋值（b <- a）为别名，不复制；
#   深拷贝必须显式调用 $clone()（本类自实现深拷贝，见 public$clone）。
#
# 词表方法 size/empty 的暴露方式（本实现的选择）：
#   采用 public method（$size() / $empty() 带括号调用），不用 active
#   binding——与 push/pop 等其余词表方法保持同构的调用形态；
#   SPEC_ID 则用 active binding（只读类常量，$SPEC_ID 不带括号）。

#' dslib Stack: LIFO Stack (R6 class)
#'
#' @description R6 类实现的栈（后进先出的受限线性表），行为完全对齐五语言
#'   共享契约 `spec/containers/stack.md`（spec_version 1）。方法集：
#'   `push / pop / top / size / empty / clear`，名称与语义逐条取自契约，
#'   与本库其他语言实现可交叉验证。
#'
#' @details 教材对应：严蔚敏《数据结构（C 语言版）》§3.1、王道复习指导
#'   第 3 章 3.1。
#'
#'   下标约定：公开方法一律 0-based（教材伪码为 1-based；栈顶恒为内部
#'   序列末尾元素，空栈判定即长度为 0）。
#'
#'   R6 引用语义：`Stack$new()` 返回引用语义对象，赋值（`b <- a`）为别名，
#'   不复制；深拷贝必须显式调用 `$clone()`——按契约返回完全独立的新对象
#'   （经公开 API 逐元素重放的深拷贝，clone 后两个对象互不影响）。
#'
#'   错误约定（`spec/errors.json`）：空栈 `pop()/top()` 抛 `simpleError`，
#'   消息以 `"dslib.EMPTY"` 开头（`stop()` 产生）；先检查后变更
#'   （fail before mutate：抛错路径下 size 与元素序列保持不变）。
#'
#'   `SPEC_ID` 为类常量（active binding，只读），取值 `"dslib.stack@1"`，
#'   与矩阵文件头 `spec_version` 对账（防漂移，FORMAT.md §5）。
#'
#'   复杂度（契约 §4）：push/pop/top/size/empty 均 O(1)（push 按均摊）；
#'   clear O(1)~O(n)（list 载体重建，元素析构遍历）。
#'
#' @return 构造器 `Stack$new()` 返回一个新的 R6 `Stack` 对象（引用语义）。
#' @examples
#' s <- Stack$new()
#' s$push(1)
#' s$push(2)
#' s$top()   # 2
#' s$pop()   # 2
#' s$size()  # 1
#' @export
Stack <- R6::R6Class(
  classname = "dslib.Stack",
  # cloneable = FALSE：不注入 R6 内置 clone（其 deep=FALSE 默认是浅拷贝，
  # 且会与同名自定义方法冲突），改由下方 public$clone 自实现契约 §3 R
  # 条目要求的「深拷贝」语义。
  cloneable = FALSE,
  public = list(
    # 压栈：e 成为新栈顶，size 增 1。均摊 O(1)（list 尾接摊薄）。
    # 前置条件：无；错误行为：无（本版不定义容量上限，契约 §4 #1）。
    push = function(e) {
      private$size_ <- private$size_ + 1L
      private$items_[[private$size_]] <- e  # list 载体按位尾接（元素原样入栈，不展开）
      invisible(NULL)
    },
    # 出栈：移除栈顶元素并「返回被移除元素」，size 减 1。O(1)。
    # 前置条件：栈非空；空栈抛 simpleError，消息含 "dslib.EMPTY"。
    # 先检查后变更：抛错路径下 size 与元素序列不变（fail before mutate）。
    pop = function() {
      if (private$size_ == 0L) {
        stop("dslib.EMPTY: pop from empty stack", call. = FALSE)
      }
      n <- private$size_
      e <- private$items_[[n]]  # 先取出被移除元素（元素在变更载体前离开栈顶）
      private$items_ <- private$items_[-n]  # list 载体：尾删即重建（教学可读优先）
      private$size_ <- n - 1L
      e
    },
    # 只读栈顶：返回 items_ 的末尾元素，不改状态。O(1)。
    # 前置条件：栈非空；空栈抛 dslib.EMPTY（同 pop 的映射与 fail before mutate）。
    top = function() {
      if (private$size_ == 0L) {
        stop("dslib.EMPTY: top from empty stack", call. = FALSE)
      }
      private$items_[[private$size_]]
    },
    # 元素个数。O(1)。只读观测（契约 §2 不变量 1 的直接对应物）。
    size = function() private$size_,
    # 空返回 TRUE，否则 FALSE。O(1)。只读观测（契约 §2 不变量 3）。
    empty = function() private$size_ == 0L,
    # 清空全部元素，size == 0。O(1)~O(n)：list 载体整体重建（析构遍历）。
    clear = function() {
      private$items_ <- list()
      private$size_ <- 0L
      invisible(NULL)
    },
    # 深拷贝（契约 §3 R 条目）：返回逐元素独立的全新 R6 对象，
    # clone 后两个对象互不影响。实现方式：new 一个空栈，沿规范顺序
    # （栈底→栈顶）经公开 API push 重放——重放只触碰新对象的公开
    # 接口，天然保证与原对象无任何共享引用（对照 C++ 逐元素值拷贝）。
    clone = function() {
      fresh <- Stack$new()
      for (k in seq_along(private$items_)) {
        fresh$push(private$items_[[k]])
      }
      fresh
    }
  ),
  active = list(
    # 类常量（只读 active binding，契约 §6：与矩阵 spec/tests/stack.json
    # 头部 spec_version 对账；无 setter，赋值即报错——只读语义）。
    SPEC_ID = function() private$spec_id_
  ),
  private = list(
    # 顺序载体：栈底在头、栈顶在尾（规范顺序 = 栈底→栈顶，契约 §5）。
    items_ = list(),
    # 实际元素个数（恒等于 length(items_)，契约 §2 不变量 1 的字段对应物）。
    size_ = 0L,
    # 类常量（active binding SPEC_ID 的后备字段，只读语义由 active 保证）。
    spec_id_ = "dslib.stack@1"
  )
)
