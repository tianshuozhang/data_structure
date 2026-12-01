# dslib::Heap —— 小根堆（min-heap：完全二叉树顺序表示 + 堆序性质），
# dslib 三语言实现之 R 版。
#
# 契约：spec/containers/heap.md @ spec_version 1（SPEC_ID 见类内 active binding）。
#
# 教材对应（契约 §1）：
#   - 严蔚敏《数据结构（C 语言版）》§10.4 选择排序——§10.4.2 堆排序
#     （堆定义、HeapAdjust 筛选、建堆；插入上浮与移除极值在应用讨论）。
#   - 王道《数据结构考研复习指导》第 8 章 8.4.2 堆排序（建堆、上滤/下滤）；
#     完全二叉树性质基础见第 5 章 5.2.1/5.2.2。
#
# 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
#   教材（严 HeapAdjust）为 1-based 下标（结点 i 的孩子 2i/2i+1、双亲
#   floor(i/2)）；本库内部一律 0-based：结点 i 的孩子 2i+1/2i+2、双亲
#   (i-1)%/%2（整除下取）。
#
# 状态不变量（契约 §2）在本类的对应物：
#   1. 堆序不变量（min-heap，判定性）：对任意 i，若孩子 j ∈ {2i+1, 2i+2}
#      且 j < size，则 items_[[i+1]] <= items_[[j+1]]（R list 1-based 承载
#      0-based 位序，见载体注释）——推论 items_[[1]] 即最小元（min 的
#      O(1) 依据）；
#   2. 完全二叉树形状不变量：数组按完全二叉树顺序表示解读、无空洞——
#      insert 尾插、erase 末位填补均保持；
#   3. size() == length(items_)：规模即载体长度；
#   4. 层序（数组顺序）不变量：assert_items 快照即 items_ 本身；erase(e)
#      删除目标恒为层序中第一个值为 e 的元素（重复值下删除位唯一确定）；
#   5. empty() == (size() == 0)；空堆 erase 抛 NOT_FOUND、min 抛 EMPTY；
#      contains 空堆恒 FALSE 不抛错；
#   6. 抛错路径不改任何状态（fail before mutate）。
#
# 载体（契约 §1：堆是本库唯一契约级固定载体的结构——完全二叉树顺序
# 表示）：items_ 为 R list 向量，[[i]] 承载 0-based 位序 i-1 的元素
#（R 的 1-based 与教材位序的换算写死在 swap/parent/child 换算处，
# 见 private 段注释）。
#
# R6 引用语义（契约 §3 R 条目）：
#   Heap$new() 返回引用语义对象；赋值（b <- a）为别名，不复制；
#   深拷贝必须显式调用 $clone()（本类自实现深拷贝，见 public$clone）。
#
# 词表方法 size/empty 的暴露方式（与九类同构，见 stack_class.R 同注释）：
#   public method + SPEC_ID active binding。

#' dslib Heap: min-Heap on complete binary tree array (R6 class)
#'
#' @description R6 类实现的小根堆（min-heap，元素为整数、允许重复值），
#'   行为完全对齐三语言共享契约 `spec/containers/heap.md`
#'   （spec_version 1）。方法集：`insert / erase / contains / min / size /
#'   empty / clear`，名称与语义逐条取自契约，与 C++ / Python 实现可
#'   交叉验证。
#'
#' @details 教材对应：严蔚敏《数据结构（C 语言版）》§10.4.2、王道复习
#'   指导第 8 章 8.4.2。
#'
#'   下标约定：教材 1-based（结点 i 的孩子 2i/2i+1、双亲 floor(i/2)），
#'   本库内部一律 0-based（孩子 `2i+1`/`2i+2`、双亲 `(i-1)%/%2`）。
#'
#'   载体（契约级固定）：完全二叉树顺序（数组）表示——`insert` 尾插后
#'   上滤（sift-up）；`erase(e)` 删层序第一个 e、末位元素补位后下滤为主、
#'   必要时上滤（王道 8.4.2 删除调整）；「删除堆顶」教学场景即
#'   `erase(堆顶值)`。
#'
#'   重复值：堆为多重集语义，`insert` 不查重不抛 KEY_EXISTS（与 BST
#'   对照）；`erase`/`contains` 按层序第一个的确定口径处理。
#'
#'   R6 引用语义：`Heap$new()` 返回引用语义对象，赋值为别名，不复制；
#'   深拷贝必须显式调用 `$clone()`——clone 后两个对象互不影响。
#'
#'   错误约定（`spec/errors.json`）：空堆或不包含 e 的 `erase` 抛
#'   `simpleError` 消息含 `"dslib.NOT_FOUND"`；空堆 `min` 抛
#'   `"dslib.EMPTY"`；先检查后变更（fail before mutate）。
#'
#'   `SPEC_ID` 为类常量（active binding，只读），取值 `"dslib.heap@1"`，
#'   与矩阵文件头 `spec_version` 对账（FORMAT.md §5）。
#'
#'   复杂度（契约 §4）：insert O(树高) 上滤（完全树高恒
#'   ceiling(log2(n+1))）；erase 定位 O(n) 层序扫描 + O(log n) 调整；
#'   contains O(n)；min O(1)；size/empty O(1)；clear O(1)。
#'
#' @return 构造器 `Heap$new()` 返回一个新的 R6 `Heap` 对象（引用语义）。
#' @examples
#' h <- Heap$new()
#' h$insert(5)
#' h$insert(3)
#' h$insert(1)
#' h$min()      # 1
#' h$size()     # 3
#' h$erase(1)   # 删堆顶
#' h$min()      # 3
#' @export
Heap <- R6::R6Class(
  classname = "dslib.Heap",
  cloneable = FALSE,
  public = list(
    # 插入：e 追加到数组末尾（完全二叉树新补位），上滤至堆序恢复
    #（与祖先逐对比较，违反 parent <= child 则交换）。O(树高)。
    # 前置条件：无（允许重复值，堆序靠 <= 成立，契约 §2 不变量 1）；
    # 错误行为：无。
    insert = function(e) {
      private$items_ <- c(private$items_, list(e))
      private$sift_up_(length(private$items_))
      invisible(NULL)
    },
    # 按值删除：删层序中第一个值为 e 的元素（确定口径，契约 §2 不变量
    # 4）——数组末位元素移入该位，size 减 1；随后下滤为主、必要时上滤
    # 恢复堆序（末位元素比新祖先小时上滤——填补位在祖先链上的退化情形，
    # 王道 8.4.2 删除调整，正确实现必须覆盖）。「删堆顶」教学场景即
    # erase(堆顶值)。定位 O(n) + 调整 O(log n)。
    # 前置条件：堆非空且层序中存在 e；否则抛 simpleError 消息含
    # "dslib.NOT_FOUND"（fail before mutate：先检查后变更，抛错路径下
    # size 与数组内容不变）。
    erase = function(e) {
      n <- length(private$items_)
      if (n == 0L) {
        stop("dslib.NOT_FOUND: erase from empty heap", call. = FALSE)
      }
      target <- 0L  # R list 1-based 层序首个命中位（哨兵 0：完全树位序
      # 从 1 起，0 恒不可能是命中位）
      for (i in seq_len(n)) {
        if (identical(private$items_[[i]], e)) {
          target <- i
          break  # 层序第一个命中即定位
        }
      }
      if (target == 0L) {
        stop("dslib.NOT_FOUND: erase: value not found in heap",
             call. = FALSE)
      }
      last <- private$items_[[n]]
      private$items_ <- private$items_[-n]  # 末位摘下（size 先减 1）
      if (target < n) {
        # 末位元素移入被删位，再调整（restore_at_ 收 0-based 位序：
        # R 1-based target → 0-based target-1，换算收口在此）。
        private$items_[[target]] <- last
        private$restore_at_(target - 1L)
      }
      invisible(NULL)
    },
    # 谓词：层序中存在值为 e 的元素返回 TRUE，否则 FALSE；空堆恒 FALSE。
    # O(n) 顺序扫描（堆序无查找加速，教材口径：堆不支持高效按值查找）。
    contains = function(e) {
      for (i in seq_along(private$items_)) {
        if (identical(private$items_[[i]], e)) {
          return(TRUE)
        }
      }
      FALSE
    },
    # 只读堆顶最小元：items_[[1]]（堆序不变量 1 推论，extract_min
    # 不在词表下的极值只读观测方案，契约 §1 裁剪）。O(1)。
    # 前置条件：堆非空；空堆抛 simpleError 消息含 "dslib.EMPTY"。
    min = function() {
      if (length(private$items_) == 0L) {
        stop("dslib.EMPTY: min from empty heap", call. = FALSE)
      }
      private$items_[[1]]
    },
    # 元素个数。O(1)。只读观测（契约 §2 不变量 3 的直接对应物）。
    size = function() length(private$items_),
    # 空返回 TRUE，否则 FALSE。O(1)。只读观测（契约 §2 不变量 5）。
    empty = function() length(private$items_) == 0L,
    # 清空全部元素，size == 0。O(1)（list 载体整体重建）。
    clear = function() {
      private$items_ <- list()
      invisible(NULL)
    },
    # 深拷贝（契约 §3 R 条目）：返回逐元素独立的全新 R6 对象，clone 后
    # 两个对象互不影响。实现方式：new 一个空堆，沿层序（= items_ 数组
    # 顺序，契约 §5 规范顺序）经公开 API insert 重放——重放只触碰新对象
    # 的公开接口，天然保证与原对象无任何共享引用。
    clone = function() {
      fresh <- Heap$new()
      for (i in seq_along(private$items_)) {
        fresh$insert(private$items_[[i]])
      }
      fresh
    }
  ),
  active = list(
    # 类常量（只读 active binding，契约 §6：与矩阵 spec/tests/heap.json
    # 头部 spec_version 对账；无 setter，赋值即报错——只读语义）。
    SPEC_ID = function() private$spec_id_
  ),
  private = list(
    # 顺序载体（契约级固定）：完全二叉树数组顺序。[[i]] 承载 0-based
    # 位序 i-1 的元素——0-based 位序与 R 1-based 下标的换算统一收口在
    # 换算函数，筛滤循环内不再散算。
    items_ = list(),
    # 类常量（active binding SPEC_ID 的后备字段，只读语义由 active 保证）。
    spec_id_ = "dslib.heap@1",
    # ---- 0-based 位序换算（教材 1-based → 本库 0-based，契约 §1）----
    # 0-based 位序 i 的左孩子 2i+1、右孩子 2i+2、双亲 (i-1)%/%2
    #（整除下取）；R list 实际下标 = 位序 + 1（换算只此一处）。
    left_of_ = function(i) 2L * i + 1L,
    right_of_ = function(i) 2L * i + 2L,
    parent_of_ = function(i) (i - 1L) %/% 2L,
    # 交换 0-based 位序 a、b 两元素（R list 1-based 下标换算 +1）。
    swap_at_ = function(a, b) {
      tmp <- private$items_[[a + 1L]]
      private$items_[[a + 1L]] <- private$items_[[b + 1L]]
      private$items_[[b + 1L]] <- tmp
    },
    # 上滤（sift-up，教材「堆的插入」调整）：0-based 位序 i 起与祖先逐对
    # 比较，违反 parent <= child 则交换、直至堆序恢复。O(树高)。
    sift_up_ = function(i) {
      repeat {
        if (i == 0L) {
          break  # 已到根：无祖先
        }
        p <- private$parent_of_(i)
        if (private$items_[[p + 1L]] <= private$items_[[i + 1L]]) {
          break  # 堆序已恢复（min-heap：parent <= child）
        }
        private$swap_at_(p, i)
        i <- p
      }
    },
    # 下滤（sift-down，HeapAdjust 同构）：0-based 位序 i 起与左右孩子
    # 较小者交换下沉，直至堆序恢复。O(树高)。
    sift_down_ = function(i) {
      n <- length(private$items_)
      repeat {
        l <- private$left_of_(i)
        r <- private$right_of_(i)
        smallest <- i
        if (l < n && private$items_[[l + 1L]] < private$items_[[smallest + 1L]]) {
          smallest <- l
        }
        if (r < n && private$items_[[r + 1L]] < private$items_[[smallest + 1L]]) {
          smallest <- r
        }
        if (identical(smallest, i)) {
          break  # 不大于任何孩子：堆序已恢复
        }
        private$swap_at_(i, smallest)
        i <- smallest
      }
    },
    # erase 补位后的恢复：下滤为主、必要时上滤（王道 8.4.2 删除调整——
    # 补位元素比移位后的新祖先小时必须上滤，退化情形正确实现必须覆盖，
    # 契约 §4 #2）。0-based 位序 i 起调整：先下滤，再沿祖先链上滤
    #（两方向各至多一趟、至多一个方向真正动作——补位元素与双亲/孩子
    # 的大小关系决定唯一方向）。
    restore_at_ = function(i) {
      private$sift_down_(i)
      private$sift_up_(i)
    }
  )
)
