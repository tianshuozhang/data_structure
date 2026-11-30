# dslib::LinkList —— 单链表（线性表的链式存储实现，带头结点），dslib 五语言实现之 R 版。
#
# 契约：spec/containers/linklist.md @ spec_version 1（SPEC_ID 见类内 active binding）。
#
# 教材对应（契约 §1）：
#   - 严蔚敏《数据结构（C 语言版）》§2.3 线性表的链式表示和实现
#     （单链表：GetElem / ListInsert / ListDelete / 头插法与尾插法建表）。
#   - 王道《数据结构考研复习指导》第 2 章线性表，2.3 线性表的链式表示
#     （单链表基本操作、带头结点单链表）。
#
# 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
#   教材伪码为 1-based 下标（GetElem(L, i, &e) 的 i 从 1 起；ListInsert
#   先定位「第 i-1 个结点」），本库公开方法一律 0-based：合法读/写/删
#   下标为 [0, size-1]，合法插入下标为 [0, size]（i==0 头插、i==size 尾插）。
#   本实现定位统一为「找下标 i 的前驱，从哑头沿 next 走 i 步」——与教材
#   「先找第 i-1 个结点」在 0-based 下等价。使用教材例题时下标须整体减一。
#
# 哑头结点说明（契约 §1：带头结点是实现细节，不外泄）：
#   本实现采用带头结点（dummy head）单链表：head_ 指向一个不存数据的哑结点，
#   第一个有效元素在哑结点之后。教材（严蔚敏 §2.3 ListInsert）在首位置
#   需要特判改头指针；哑头使插入/删除永远只改「前驱的 next」，i==0 与
#   中间位置统一处理、无特判——教学中更不易出错的写法。对外可观测的
#   只有下标定位的元素序列（契约 §1），结点/next/哑头均不外泄。哑结点
#   的 data 字段仅因结点结构统一而存在，永远不被读写。
#
# R 无指针，如何模拟链表（教学注释，本实现的核心选择）：
#   R 语言没有指针/引用算术，但 environment 是 R 中唯一的引用语义对象：
#   两个名字指向同一 environment 时，改其一即改其二。利用这一点，
#   每个结点用一个 environment 表达：字段 data 存元素、字段 next 存
#   「下一个结点的 environment 引用」——prev$next <- fresh 即建立
#   与 C++ prev->next = fresh 同构的链接。哑头、尾指针缓存、prev_node
#   定位遍历均与 C++ 参考实现（cpp/include/ds/linklist.hpp）逐条对应，
#   仅载体由 unique_ptr 换成 environment（被摘链的结点失去引用后由
#   R 的 GC 自动回收，无需手动 delete）。
#
# 状态不变量（契约 §2）在本类的对应物：
#   1. size() == size_（维护字段数，契约 §4 #6 要求 size() O(1)）；
#   2. 元素的逻辑下标 == 沿哑头 next 顺序枚举的次序（prev_node 定位保证）；
#   3. empty() == (size() == 0)；空表无任何有效下标；
#   4. 抛错路径不改任何状态（fail before mutate，各方法先检查后变更）。
#
# R6 引用语义（契约 §3 R 条目）：
#   LinkList$new() 返回引用语义对象；赋值为别名；深拷贝必须显式 $clone()
#   （逐结点复制，非 next 引用共享——见 public$clone）。
#
# 词表方法 size/empty 的暴露方式（本实现的选择）：
#   采用 public method（$size() / $empty() 带括号调用），与 get_at 等其余
#   词表方法保持同构的调用形态；SPEC_ID 用 active binding（只读类常量）。

#' @title dslib LinkList: Singly Linked List
#' @description R6 类实现的单链表（带头结点的链式存储线性表），行为完全对齐
#'   五语言共享契约 `spec/containers/linklist.md`（spec_version 1）。方法集：
#'   `get_at / set_at / insert_at / remove_at / append / size / empty /
#'   clear / contains`，名称与语义逐条取自契约；行为条款与 seqlist 契约
#'   逐条同义（差异仅在复杂度：链式定位靠遍历）。
#'
#' @details 教材对应：严蔚敏《数据结构（C 语言版）》§2.3、王道复习指导
#'   第 2 章 2.3。
#'
#'   下标约定：公开方法一律 0-based（教材伪码为 1-based；合法读/写/删下标
#'   `[0, size-1]`，合法插入下标 `[0, size]`，`i == size` 即尾插、与
#'   `append` 等价）。
#'
#'   载体说明：R 无指针，本实现用 environment 的引用语义模拟结点与 next
#'   链（每个结点是一个含 `data` / `next` 两字段的 environment），
#'   哑头结点使 i==0 的插入/删除无需特判。结点结构不外泄，对外可观测的
#'   只有下标定位的元素序列。
#'
#'   R6 引用语义：`LinkList$new()` 返回引用语义对象，赋值（`b <- a`）为
#'   别名，不复制；深拷贝必须显式调用 `$clone()`——逐结点复制、
#'   非引用共享（经公开 API 重放实现），clone 后两个对象互不影响。
#'
#'   错误约定（`spec/errors.json`）：越界（`i > size-1`，含空表任何 i）
#'   抛 `simpleError` 消息含 `"dslib.BOUNDS"`；负下标抛 `simpleError`
#'   消息含 `"dslib.INVALID"`。先检查后变更（fail before mutate）。
#'
#'   `SPEC_ID` 为类常量（active binding，只读），取值 `"dslib.linklist@1"`，
#'   与矩阵文件头 `spec_version` 对账（防漂移，FORMAT.md §5）。
#'
#'   复杂度（契约 §4，链式）：get_at/set_at 定位 O(n)；insert_at/remove_at
#'   定位 O(n) + 改链 O(1)；append O(1)（尾指针缓存）；size/empty O(1)；
#'   clear O(n)；contains O(n)。
#'
#' @return 构造器 `LinkList$new()` 返回一个新的 R6 `LinkList` 对象（引用语义）。
#' @examples
#' l <- LinkList$new()
#' l$append(1)
#' l$append(2)
#' l$insert_at(0, 0)   # [0, 1, 2]
#' l$get_at(1)         # 1
#' l$remove_at(0)      # 返回 0
#' l$contains(2)      # TRUE
#' @export
LinkList <- R6::R6Class(
  classname = "dslib.LinkList",
  # cloneable = FALSE：不注入 R6 内置 clone（浅拷贝），深拷贝由
  # public$clone 自实现（契约 §3 R 条目）。
  cloneable = FALSE,
  public = list(
    # 构造：哑头结点就位，尾指针指向哑头（契约 §3：new 构造空表）。
    initialize = function() {
      private$head_ <- private$new_node(NULL)
      private$tail_ <- private$head_
      private$size_ <- 0L
      invisible(NULL)
    },
    # 只读返回下标 i 的元素，不改状态。定位 O(n)（沿 next 遍历）。
    # 前置条件：i ∈ [0, size-1]；i > size-1 抛 BOUNDS、i < 0 抛 INVALID。
    get_at = function(i) {
      private$check_read_index(i)
      private$prev_node(i)$next$data
    },
    # 下标 i 的元素替换为 e，size 不变。定位 O(n) 后原位改写。
    # 前置条件与错误行为同 get_at；先检查后改写（fail before mutate）。
    set_at = function(i, e) {
      private$check_read_index(i)
      private$prev_node(i)$next$data <- e
      invisible(NULL)
    },
    # 插入：e 成为新下标 i 的元素，原 i 及其后元素右移（改接 next 链），size 增 1。
    # 定位 O(n) + 改链 O(1)；i == 0 头插为 best（前驱=哑头，无需遍历）。
    # 前置条件：i ∈ [0, size]（含两端：i==0 头插、i==size 尾插，与 append 等价）；
    # i > size 抛 BOUNDS、i < 0 抛 INVALID；先检查后变更。
    insert_at = function(i, e) {
      private$check_insert_index(i)
      prev <- private$prev_node(i)
      # 改接链两步（与 C++ 版 unique_ptr 两步 move 同构，教学要点）：
      #   1) 新结点的 next 接管 prev 原后继的引用；
      #   2) prev 的 next 再接管新结点。两步后链闭合，无断链。
      fresh <- private$new_node(e)
      fresh$next <- prev$next
      prev$next <- fresh
      if (identical(prev, private$tail_)) {
        private$tail_ <- fresh  # 插在尾部（i==size）：尾指针缓存后移
      }
      private$size_ <- private$size_ + 1L
      invisible(NULL)
    },
    # 删除：移除下标 i 的元素并「返回被移除元素」，其后元素左移（改接指针），size 减 1。
    # 定位 O(n) + 改链 O(1)；哑头保证 i==0 无需特判。
    # 前置条件：i ∈ [0, size-1]；越界（含空表任何 i）抛 BOUNDS、负数抛 INVALID；
    # 先检查后变更（fail before mutate）。
    remove_at = function(i) {
      private$check_read_index(i)
      prev <- private$prev_node(i)  # 待删结点的前驱
      target <- prev$next           # 待删结点（check 已保证存在）
      e <- target$data              # 先取出元素（元素在结点摘链前离开链表）
      # 摘链：前驱的 next 跨过待删结点直连其后继；被摘结点失去引用后由
      # R 的 GC 自动回收（对照 C++ 版 unique_ptr 的 RAII 自动析构）。
      prev$next <- target$next
      if (identical(private$tail_, target)) {
        # 删的是尾元素（按结点引用比较，不比较元素值）。
        private$tail_ <- prev  # 尾指针缓存回退到前驱（删空时 prev==哑头，自愈）
      }
      private$size_ <- private$size_ - 1L
      e
    },
    # 追加：e 成为新的尾部元素，size 增 1。O(1)：尾指针缓存直达尾结点
    # （尾指针缓存是实现细节不外泄，契约 §4 #5 注）。
    # 前置条件：无；错误行为：无（链式无容量概念，契约 §3）。
    # 与 insert_at(size(), e) 语义等价（契约 §4 补充约定）。
    append = function(e) {
      # 空表时 tail_ == 哑头（构造/clear 保证），空/非空统一为「插在 tail_ 之后」。
      fresh <- private$new_node(e)
      private$tail_$next <- fresh
      private$tail_ <- fresh
      private$size_ <- private$size_ + 1L
      invisible(NULL)
    },
    # 按值查找（LocateElem 的谓词化）：序列中存在等于 e 的元素返回 TRUE，否则 FALSE。
    # O(n)：沿链顺序比较；空表恒 FALSE，不抛错。显式循环（教学库惯例，避免 sapply）。
    # 相等判定按值（isTRUE(x == e)）：与 seqlist 一致，对齐契约「按值相等」。
    contains = function(e) {
      cur <- private$head_$next
      while (!is.null(cur)) {
        if (isTRUE(cur$data == e)) {
          return(TRUE)
        }
        cur <- cur$next
      }
      FALSE
    },
    # 元素个数。O(1)（维护 size_ 字段，契约 §4 #6 要求）。只读观测。
    size = function() private$size_,
    # 空返回 TRUE，否则 FALSE。O(1)。只读观测（契约 §2 不变量 3）。
    empty = function() private$size_ == 0L,
    # 清空全部元素，size == 0。O(n)：哑头断链，旧链结点全部失去引用，
    # 由 R 的 GC 整体回收（对照 C++ 版 unique_ptr 断链析构）；
    # 尾指针缓存同步回退到哑头（不变量：空表时 tail_ 指哑头）。
    clear = function() {
      private$head_$next <- NULL  # 断链：哑头之后的整条链交由 GC
      private$tail_ <- private$head_
      private$size_ <- 0L
      invisible(NULL)
    },
    # 深拷贝（契约 §3 R 条目）：逐结点复制，非 next 引用共享；clone 后
    # 两个对象互不影响。实现方式：new 一个空链表，沿规范顺序经公开 API
    # append 重放——重放为每个元素新建结点（environment），与原链无任何
    # 共享结点引用（对照 C++ 拷贝构造的逐结点复制）。
    clone = function() {
      fresh <- LinkList$new()
      cur <- private$head_$next
      while (!is.null(cur)) {
        fresh$append(cur$data)
        cur <- cur$next
      }
      fresh
    }
  ),
  active = list(
    # 类常量（只读 active binding，契约 §6：与矩阵 spec/tests/linklist.json
    # 头部 spec_version 对账；无 setter，只读语义）。
    SPEC_ID = function() private$spec_id_
  ),
  private = list(
    # 读/写/删类合法下标 [0, size-1] 的统一前置检查（fail before mutate 入口）。
    # 越界（i > size-1，含空表任何 i）→ BOUNDS；负下标 → INVALID；
    # 消息含 "dslib.<CODE>"（errors.json：R 端均 simpleError）。
    check_read_index = function(i) {
      if (!is.numeric(i) || length(i) != 1L || is.na(i) || i != trunc(i)) {
        stop("dslib.INVALID: non-integer index in LinkList", call. = FALSE)
      }
      if (i < 0) {
        stop("dslib.INVALID: negative index in LinkList", call. = FALSE)
      }
      if (i >= private$size_) {
        stop("dslib.BOUNDS: index out of range in LinkList", call. = FALSE)
      }
    },
    # 插入类合法下标 [0, size] 的统一前置检查（i == size 合法：尾插）。
    check_insert_index = function(i) {
      if (!is.numeric(i) || length(i) != 1L || is.na(i) || i != trunc(i)) {
        stop("dslib.INVALID: non-integer index in LinkList", call. = FALSE)
      }
      if (i < 0) {
        stop("dslib.INVALID: negative index in LinkList", call. = FALSE)
      }
      if (i > private$size_) {
        stop("dslib.BOUNDS: index out of range in LinkList", call. = FALSE)
      }
    },
    # 定位辅助：返回「下标 i 元素的前驱结点」（哑头吸收 i==0 特判的关键）。
    # 循环不变量：走 k 步后 prev 指向下标 k-1 的结点（k==0 时即哑头），
    # 故走 i 步后 prev$next 即下标 i 的结点。仅供内部定位使用
    # （合法性已由调用方的 check_* 保证）。
    prev_node = function(i) {
      prev <- private$head_
      steps <- i
      while (steps > 0) {
        prev <- prev$next
        steps <- steps - 1L
      }
      prev
    },
    # 新建结点：data 存元素，next 存后继结点的 environment 引用（初始 NULL）。
    # 结点用普通 environment 而非 R6——两字段的结构体，environment 的引用
    # 语义恰好充当「指针」（文件头教学注释详述此模拟）；哑头结点亦复用
    # 本构造（其 data 永不被读写）。
    new_node = function(e) {
      node <- new.env(parent = emptyenv())
      node$data <- e
      node$next <- NULL
      node
    },
    # 哑头结点：不存数据（data 永不被读写），next 持有首元结点引用；空表时 next 为 NULL。
    head_ = NULL,
    # 尾指针缓存（实现细节，不外泄）：指向最后一个有效结点；空表时指向哑头。
    tail_ = NULL,
    # 实际元素个数（契约 §2 不变量 1 的 size_ 字段对应物）。
    size_ = 0L,
    # 类常量（active binding SPEC_ID 的后备字段）。
    spec_id_ = "dslib.linklist@1"
  )
)
