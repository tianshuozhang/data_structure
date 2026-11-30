# dslib::SeqList —— 顺序表（线性表的顺序存储实现），dslib 五语言实现之 R 版。
#
# 契约：spec/containers/seqlist.md @ spec_version 1（SPEC_ID 见类内 active binding）。
#
# 教材对应（契约 §1）：
#   - 严蔚敏《数据结构（C 语言版）》§2.2 线性表的顺序表示和实现
#     （顺序表定义、InsertList/DeleteList 伪码、移动元素代价分析）。
#   - 王道《数据结构考研复习指导》第 2 章线性表，2.2 顺序表（约 P38 起）。
#
# 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
#   教材伪码为 1-based 下标（第 i 个元素记 L.elem[i-1]，ListInsert 的合法
#   i 为 [1, n+1]），本库公开方法一律 0-based：合法读/写/删下标为
#   [0, size-1]，合法插入下标为 [0, size]（i==0 头插、i==size 尾插）。
#   注意：R 自身向量下标是 1-based，公开 0-based 下标 i 对应内部载体位置
#   i+1（get_at/set_at 等方法内的 +1L 即此翻译点）。使用教材例题时
#   下标须整体减一。
#
# 状态不变量（契约 §2）在本类的对应物：
#   1. size() == size_（size_ 恒等于 length(items_)，规模即载体长度）；
#   2. 对任意合法 i：get_at(i) == items_[[i+1]]（规范顺序即下标正序，契约 §5）；
#   3. empty() == (size() == 0)；空表 get_at/set_at/remove_at 必抛错，
#      contains 恒返回 FALSE 不抛错；
#   4. 抛错路径不改任何状态（fail before mutate，各方法先检查后变更）。
#
# 载体（契约 §1：载体是实现细节，扩容策略为实现自由度）：
#   内部用 list 向量作连续存储载体（元素可异质，教学库惯例）：R 的 list
#   向量按需增长恰好满足契约「append 均摊 O(1)」的承诺；list 内部按下标
#   直接寻址，get_at/set_at O(1)（顺序存储独有优势）。载体的其他能力
#   （names/attributes 等）不外泄（契约 §4 方法集封闭）。
#
# R6 引用语义（契约 §3 R 条目）：
#   SeqList$new() 返回引用语义对象；赋值为别名；深拷贝必须显式 $clone()。
#
# 词表方法 size/empty 的暴露方式（本实现的选择）：
#   采用 public method（$size() / $empty() 带括号调用），与 get_at 等其余
#   词表方法保持同构的调用形态；SPEC_ID 用 active binding（只读类常量）。

#' dslib SeqList: Sequential List (R6 class)
#'
#' @description R6 类实现的顺序表（线性表的顺序存储实现），行为完全对齐五语言
#'   共享契约 `spec/containers/seqlist.md`（spec_version 1）。方法集：
#'   `get_at / set_at / insert_at / remove_at / append / size / empty /
#'   clear / contains`，名称与语义逐条取自契约，与本库其他语言实现可交叉验证。
#'
#' @details 教材对应：严蔚敏《数据结构（C 语言版）》§2.2、王道复习指导
#'   第 2 章 2.2。
#'
#'   下标约定：公开方法一律 0-based（教材伪码为 1-based；合法读/写/删下标
#'   `[0, size-1]`，合法插入下标 `[0, size]`，`i == size` 即尾插、与
#'   `append` 等价）。R 向量内部是 1-based，公开下标到载体位置的翻译
#'   封装在各方法内（`+1L`），不外泄。
#'
#'   R6 引用语义：`SeqList$new()` 返回引用语义对象，赋值（`b <- a`）为别名，
#'   不复制；深拷贝必须显式调用 `$clone()`——返回逐元素独立的全新对象
#'   （经公开 API 重放的深拷贝，clone 后两个对象互不影响）。
#'
#'   错误约定（`spec/errors.json`）：越界（`i > size-1`）抛 `simpleError`
#'   消息含 `"dslib.BOUNDS"`；负下标抛 `simpleError` 消息含
#'   `"dslib.INVALID"`。先检查后变更（fail before mutate）。
#'
#'   `SPEC_ID` 为类常量（active binding，只读），取值 `"dslib.seqlist@1"`，
#'   与矩阵文件头 `spec_version` 对账（防漂移，FORMAT.md §5）。
#'
#'   复杂度（契约 §4）：get_at/set_at/size/empty O(1)；insert_at/remove_at
#'   O(n)（搬移 size-i / size-1-i 个元素）；append 均摊 O(1)；contains O(n)；
#'   clear O(1)~O(n)。
#'
#' @return 构造器 `SeqList$new()` 返回一个新的 R6 `SeqList` 对象（引用语义）。
#' @examples
#' s <- SeqList$new()
#' s$append(1)
#' s$append(2)
#' s$get_at(0)        # 1
#' s$insert_at(1, 9)  # 中间插入，变为 [1, 9, 2]
#' s$remove_at(0)     # 返回被移除元素 1
#' s$contains(9)      # TRUE
#' @export
SeqList <- R6::R6Class(
  classname = "dslib.SeqList",
  # cloneable = FALSE：不注入 R6 内置 clone（浅拷贝），深拷贝由
  # public$clone 自实现（契约 §3 R 条目）。
  cloneable = FALSE,
  public = list(
    # 只读返回下标 i 的元素，不改状态。O(1)（下标直接寻址）。
    # 前置条件：i ∈ [0, size-1]；i > size-1 抛 BOUNDS、i < 0 抛 INVALID。
    get_at = function(i) {
      private$check_read_index(i)
      private$items_[[i + 1L]]  # 公开 0-based → R 载体 1-based 的翻译点
    },
    # 下标 i 的元素替换为 e，size 不变。O(1)。
    # 前置条件与错误行为同 get_at；先检查后改写（fail before mutate）。
    set_at = function(i, e) {
      private$check_read_index(i)
      private$items_[[i + 1L]] <- e
      invisible(NULL)
    },
    # 插入：e 成为新下标 i 的元素，原 [i, size-1] 各右移一位，size 增 1。
    # O(n)：搬移 size-i 个元素（教材按位插入的移动代价分析）。
    # 前置条件：i ∈ [0, size]（i==0 头插、i==size 尾插与 append 等价）；
    # i > size 抛 BOUNDS、i < 0 抛 INVALID；先检查后变更。
    insert_at = function(i, e) {
      private$check_insert_index(i)
      # R 惯例：append(x, values, after) 在 after 之后插入；公开下标 i 的
      # 插入位即载体位置 i（1-based 的「第 i 个之后」），故 after = i。
      # i == size 时 after == size，恰为尾插（与 append 等价，契约 §4 #3）。
      private$items_ <- append(private$items_, list(e), after = i)
      private$size_ <- private$size_ + 1L
      invisible(NULL)
    },
    # 删除：移除下标 i 的元素并「返回被移除元素」，其右元素各左移一位，size 减 1。
    # O(n)：搬移 size-1-i 个元素（教材按位删除的移动代价分析）。
    # 前置条件：i ∈ [0, size-1]；越界（含空表任何 i）抛 BOUNDS、负数抛 INVALID；
    # 先检查后变更（fail before mutate）。
    remove_at = function(i) {
      private$check_read_index(i)
      # 先取出被移除元素（元素在变更载体前离开顺序表），再左移搬移。
      e <- private$items_[[i + 1L]]
      private$items_ <- private$items_[-(i + 1L)]
      private$size_ <- private$size_ - 1L
      e
    },
    # 追加：e 成为新末尾元素，size 增 1。均摊 O(1)（向量按需增长摊薄）。
    # 前置条件：无；错误行为：无（本版不定义容量上限）。
    # 与 insert_at(size, e) 语义等价（契约 §4 补充约定）。
    append = function(e) {
      private$size_ <- private$size_ + 1L
      private$items_[[private$size_]] <- e
      invisible(NULL)
    },
    # 按值查找（LocateElem 的谓词化）：存在与 e 相等的元素返回 TRUE，否则 FALSE。
    # O(n)：顺序扫描；空表恒 FALSE，不抛错。显式循环（教学库惯例，避免 sapply）。
    # 相等判定按值（isTRUE(x == e)）：与 linklist 一致，对齐契约「按值相等」。
    contains = function(e) {
      for (k in seq_along(private$items_)) {
        if (isTRUE(private$items_[[k]] == e)) {
          return(TRUE)
        }
      }
      FALSE
    },
    # 元素个数。O(1)。只读观测（契约 §2 不变量 1 的直接对应物）。
    size = function() private$size_,
    # 空返回 TRUE，否则 FALSE。O(1)。只读观测（契约 §2 不变量 3）。
    empty = function() private$size_ == 0L,
    # 清空全部元素，size == 0。O(1)~O(n)：载体整体重建（析构遍历）。
    clear = function() {
      private$items_ <- list()
      private$size_ <- 0L
      invisible(NULL)
    },
    # 深拷贝（契约 §3 R 条目）：返回逐元素独立的全新 R6 对象，clone 后
    # 两个对象互不影响。实现方式：new 一个空表，沿规范顺序（下标正序）
    # 经公开 API append 重放——只触碰新对象的公开接口，天然保证与原
    # 对象无任何共享引用（对照 C++ 逐元素值拷贝）。
    clone = function() {
      fresh <- SeqList$new()
      for (k in seq_along(private$items_)) {
        fresh$append(private$items_[[k]])
      }
      fresh
    }
  ),
  active = list(
    # 类常量（只读 active binding，契约 §6：与矩阵 spec/tests/seqlist.json
    # 头部 spec_version 对账；无 setter，只读语义）。
    SPEC_ID = function() private$spec_id_
  ),
  private = list(
    # 读/写/删类合法下标 [0, size-1] 的统一前置检查（fail before mutate 入口）。
    # 越界（i > size-1，含空表任何 i）→ BOUNDS；负下标 → INVALID；
    # 消息含 "dslib.<CODE>"（errors.json：R 端均 simpleError）。
    check_read_index = function(i) {
      if (!is.numeric(i) || length(i) != 1L || is.na(i) || i != trunc(i)) {
        stop("dslib.INVALID: non-integer index in SeqList", call. = FALSE)
      }
      if (i < 0) {
        stop("dslib.INVALID: negative index in SeqList", call. = FALSE)
      }
      if (i >= private$size_) {
        stop("dslib.BOUNDS: index out of range in SeqList", call. = FALSE)
      }
    },
    # 插入类合法下标 [0, size] 的统一前置检查（i == size 合法：尾插）。
    check_insert_index = function(i) {
      if (!is.numeric(i) || length(i) != 1L || is.na(i) || i != trunc(i)) {
        stop("dslib.INVALID: non-integer index in SeqList", call. = FALSE)
      }
      if (i < 0) {
        stop("dslib.INVALID: negative index in SeqList", call. = FALSE)
      }
      if (i > private$size_) {
        stop("dslib.BOUNDS: index out of range in SeqList", call. = FALSE)
      }
    },
    # 连续载体：规范顺序即下标正序（契约 §5），R list 向量按下标直接寻址。
    items_ = list(),
    # 实际元素个数（恒等于 length(items_)，契约 §2 不变量 1 的字段对应物）。
    size_ = 0L,
    # 类常量（active binding SPEC_ID 的后备字段）。
    spec_id_ = "dslib.seqlist@1"
  )
)
