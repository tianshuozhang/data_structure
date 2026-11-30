# dslib::GList —— 广义表（递归定义的容器：元素为原子或子表），dslib 五语言
# 实现之 R 版。
#
# 契约：spec/containers/glist.md @ spec_version 1（SPEC_ID 见类内 active binding）。
#
# 教材对应（契约 §1）：
#   - 严蔚敏《数据结构（C 语言版）》§5.4 广义表的定义（LS = (a1, …, an)，
#     表头/表尾/长度/深度）、§5.5 广义表的存储表示（头尾链表/扩展线性链表）。
#   - 王道《数据结构考研复习指导》（2026 版）第 5 章数组和广义表：5.3 广义表
#     （5.3.1 广义表的类型定义、5.3.2 广义表的链式表示及操作实现）。
#
# 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
#   教材伪码为 1-based 下标（第 i 个元素记 GetTail^{i-1}(LS) 的表头），
#   本库公开方法一律 0-based：合法读/写/删下标为 [0, size-1]，合法插入下标
#   为 [0, size]（i==0 头插、i==size 尾插）。注意：R 自身向量下标是 1-based，
#   公开 0-based 下标 i 对应内部载体位置 i+1（方法内 +1L 即此翻译点）。
#   使用教材例题时下标须整体减一。
#
# 递归结构的 R 端表达（任务单 DOD #5 自选项）：
#   嵌套 list 是 R 的天然递归结构——广义表「元素 = 原子或子表」的递归定义在
#   R 中即「list 的元素 = 标量或（又一个携带 list 的容器）」。本实现把
#   「子表」具象为一个 GList 实例（R6 类，环境引用语义——与 linklist 用
#   环境模拟结点同一机制）入表，而不是裸嵌套 list：
#   - 原子 = 长度 1 的 integer 向量（标量值语义，本版值域为整数，契约 §1）；
#   - 子表 = GList 实例（R6 环境），is.list() 天然是「原子 vs 子表」的判别
#     原语（环境是递归 list 的成员时 is.list 为真；integer 标量为假）；
#   - 裸嵌套 list 方案的问题：「子表可继续调用 glist 方法」（契约 §4 #1）
#     在裸 list 上无法成立，每次 get_at 取回子表都要重新包装，且「子表自身
#     满足全部不变量」的递归闭合（契约 §2 #1）失去类型级承载。
#
# get_at 返回形态（任务单 DOD #5 注记项，按契约 §4 #1 裁定）：
#   原子返回整数值；子表返回**表内那个 GList 实例本身**（不重新包装、不拷
#   贝）——R6 引用语义下这就是「可继续调用 glist 方法」的最直接承载
#   （契约 §4 #1「子表返回该子表对象」）。对返回实例的后续修改在表内可见
#   （引用语义，契约 §2 #6「随其自身被修改而变」；对齐契约 §3 Python 条目
#   的引用语义取向，C++ 的「const 共享视图 + 值转换原语」是 C++ 值语义的
#   对应物，R 无需绕这一层）。
#
# 子表插入语义（契约 §3 R 条目只规定 clone 深拷贝，插入归属按 §2 #6 留给
# 实现）：子表实例作为元素插入为**引用**（与 get_at 返回同一实例、与
# Python/Ruby/PHP 条目同向——R6 引用语义的自然延伸）；递归深拷贝唯一保证
# 在 $clone()（契约 §3 R 条目「clone 后两个对象（含各自子表）互不影响」）。
#
# 裁剪决策注记（契约 §1「词表缺口与裁剪决策」）：
#   - 顶层按「元素类型为『原子或子表对象』的线性表」处理：get_at(i) 读
#     第 i 个顶层元素；size 即顶层长度（教材「表长」n：只数顶层元素个数，
#     不递归展开——原子计 1、子表整体计 1）；
#   - 表头 GetHead / 表尾 GetTail、深度 depth、递归遍历 traverse、结构相等
#     等方法名均不在 00-naming 词表内，一律不自创，待词表扩展提案（契约 §6）；
#   - contains 只对顶层元素且只对原子生效（子表对象不参与相等比较，
#     恒返回 FALSE——谓词只回答「顶层中是否存在该原子值」，契约 §4 #6）；
#   - 本版原子值域为整数（FORMAT.md §2 白名单；测试矩阵 ops 的元素参数
#     仅允许整数原子，契约 §4 补充约定）。
#
# 状态不变量（契约 §2）在本类的对应物：
#   1. 递归定义不变量：items_ 中每项或为原子（长度 1 的 integer），或为
#      GList 实例（子表），且该子表自身满足全部不变量（递归闭合——由
#      check_element 入口校验 + 子表本身即本类实例的构造规则保证）；
#   2. size() == size_（顶层长度：原子计 1、子表整体计 1，不递归展开——
#      教材「表长」口径）；
#   3. 对任意合法 i：get_at(i) 返回第 i 个顶层元素（规范顺序即下标正序，
#      契约 §5）；
#   4. empty() == (size() == 0)（空表 ∅；注意 (()) 的 size() == 1——顶层
#      有 1 个空子表，≠ 空表）；空表 get_at/set_at/remove_at 必抛错，
#      contains 恒 FALSE 不抛错；
#   5. 抛错路径不改任何状态（fail before mutate，各方法先检查后变更）；
#   6. 子表插入为引用（见上「子表插入语义」注记）。
#
# R6 引用语义（契约 §3 R 条目）：
#   GList$new() 返回引用语义对象；赋值为别名；深拷贝必须显式 $clone()
#   （**递归**深拷贝——含全部子表，glist 特有差异，契约 §3 PHP 条目对
#   递归深拷贝的强调同样适用于 R）。
#
# 词表方法 size/empty 的暴露方式（本实现的选择）：
#   采用 public method（$size() / $empty() 带括号调用），与 get_at 等其余
#   词表方法保持同构的调用形态；SPEC_ID 用 active binding（只读类常量）。

#' dslib GList: Generalized List (recursive atoms-or-sublists, R6 class)
#'
#' @description R6 类实现的广义表（递归定义的容器：每个顶层元素或是原子
#'   （整数标量），或是子表（又一个 GList 实例）），行为完全对齐五语言共享
#'   契约 `spec/containers/glist.md`（spec_version 1）。方法集：
#'   `get_at / set_at / insert_at / remove_at / append / size / empty /
#'   clear / contains`（顶层线性表全套）。
#'
#' @details 教材对应：严蔚敏《数据结构（C 语言版）》§5.4/§5.5、王道复习
#'   指导第 5 章 5.3。表头/表尾分解（head/tail）、深度（depth）、递归遍历
#'   不在本版方法集（词表无对应操作词，待词表扩展提案）。
#'
#'   递归结构：子表即 GList 实例（R6 环境引用语义，`is.list()` 即「原子
#'   vs 子表」判别原语）；`size()` 是**顶层长度**（原子与子表各计 1，不
#'   递归展开——教材「表长」口径）；`(())` 不空（`size() == 1`）。
#'
#'   返回形态：`get_at(i)` 原子返回整数值；子表返回表内那个 GList 实例
#'   本身（引用，可继续调用 glist 方法）。子表作为元素插入亦为引用（与
#'   Python/Ruby/PHP 条目同向）；递归深拷贝唯一保证在 `$clone()`（含全部
#'   子表，clone 后互不影响）。
#'
#'   `contains` 只对顶层原子生效：`e` 为子表对象（GList 实例）时恒
#'   `FALSE`（本版不定义结构相等）。
#'
#'   下标约定：公开方法一律 0-based（教材伪码 1-based；合法读/写/删下标
#'   `[0, size-1]`，合法插入下标 `[0, size]`，`i == size` 即尾插、与
#'   `append` 等价）。
#'
#'   错误约定（`spec/errors.json`）：越界抛 `simpleError` 消息含
#'   `"dslib.BOUNDS"`；负下标 / 非法元素（非整数原子且非 GList 实例）抛
#'   `simpleError` 消息含 `"dslib.INVALID"`。先检查后变更（fail before mutate）。
#'
#'   `SPEC_ID` 为类常量（active binding，只读），取值 `"dslib.glist@1"`，
#'   与矩阵文件头 `spec_version` 对账（防漂移，FORMAT.md §5）。
#'
#'   复杂度（契约 §4）：get_at/set_at/size/empty O(1)；insert_at/remove_at
#'   O(n)（搬移 size-i / size-1-i 个元素；子表深拷贝的代价按引用语义不发生，
#'   clone 的递归深拷贝 O(m) 另计）；append 均摊 O(1)；contains O(n)；
#'   clear O(1)~O(n)。
#'
#' @return 构造器 `GList$new()` 返回一个新的 R6 `GList` 对象（引用语义），
#'   构造空表（顶层元素用 `append`/`insert_at` 逐个构建；子表元素先构造
#'   子表对象再插入）。
#' @examples
#' g <- GList$new()
#' g$append(1)
#' sub <- GList$new()   # 子表对象
#' sub$append(2)
#' g$append(sub)        # 子表整体计 1：g$size() == 2
#' g$get_at(0)           # 1（原子）
#' g$get_at(1)$size()    # 1（子表对象可继续调用 glist 方法）
#' g$contains(2)         # FALSE（contains 只看顶层原子）
#' @export
GList <- R6::R6Class(
  classname = "dslib.GList",
  # cloneable = FALSE：不注入 R6 内置 clone（浅拷贝），递归深拷贝由
  # public$clone 自实现（契约 §3 R 条目——glist 特有的「含子表」深拷贝）。
  cloneable = FALSE,
  public = list(
    # 只读返回第 i 个顶层元素：原子返回整数值；子表返回表内那个 GList
    # 实例本身（引用语义，「可继续调用 glist 方法」的直接承载，契约 §4 #1；
    # 返回形态裁定见文件头注记）。O(1)。不改状态。
    # 前置条件：i ∈ [0, size-1]；i > size-1 抛 BOUNDS、i < 0 抛 INVALID。
    get_at = function(i) {
      private$check_read_index(i)
      private$items_[[i + 1L]]  # 公开 0-based → R 载体 1-based 的翻译点
    },
    # 下标 i 的顶层元素被 e 替换，size 不变。O(1)。
    # 前置条件：i ∈ [0, size-1]；e 为原子（长度 1 的 integer）或 GList 实例。
    # 下标非法同 get_at（越界 BOUNDS、负数 INVALID）；e 非法抛 INVALID；
    # 先检查后变更（fail before mutate）。
    set_at = function(i, e) {
      private$check_read_index(i)
      private$check_element(e)
      private$items_[[i + 1L]] <- e
      invisible(NULL)
    },
    # 插入：e 成为新下标 i 的顶层元素，原 [i, size-1] 各右移一位，size 增 1。
    # O(n)：搬移 size-i 个元素（教材按位插入的移动代价分析）。
    # 前置条件：i ∈ [0, size]（含两端：i==0 头插、i==size 尾插与 append
    # 等价）；e 为原子或 GList 实例（插入为引用，见文件头注记）。
    # i > size 抛 BOUNDS、i < 0 抛 INVALID；e 非法抛 INVALID；
    # 先检查后变更（fail before mutate）。
    insert_at = function(i, e) {
      private$check_insert_index(i)
      private$check_element(e)
      # R 惯例：append(x, values, after) 在 after 之后插入；公开下标 i 的
      # 插入位即载体位置 i（1-based 的「第 i 个之后」），故 after = i。
      # i == size 时 after == size，恰为尾插（与 append 等价，契约 §4 #3）。
      private$items_ <- append(private$items_, list(e), after = i)
      private$size_ <- private$size_ + 1L
      invisible(NULL)
    },
    # 删除：移除第 i 个顶层元素并「返回被移除元素」（原子即整数值；子表即
    # 该 GList 实例——引用语义下与表内曾持有的同一实例），size 减 1。
    # O(n)：搬移 size-1-i 个元素（教材按位删除的移动代价分析）。
    # 前置条件：i ∈ [0, size-1]；越界（含空表任何 i）抛 BOUNDS、负数抛
    # INVALID；先检查后变更（fail before mutate）。
    remove_at = function(i) {
      private$check_read_index(i)
      # 先取出被移除元素（元素在变更载体前离开广义表），再左移搬移。
      e <- private$items_[[i + 1L]]
      private$items_ <- private$items_[-(i + 1L)]
      private$size_ <- private$size_ - 1L
      e
    },
    # 追加：e 成为新末尾顶层元素，size 增 1。均摊 O(1)（向量按需增长摊薄）。
    # 前置条件：e 为原子或 GList 实例（非法抛 INVALID，见 check_element）；
    # 错误行为：无（本版不定义容量上限）。与 insert_at(size, e) 语义等价
    # （契约 §4 补充约定）。
    append = function(e) {
      private$check_element(e)
      private$size_ <- private$size_ + 1L
      private$items_[[private$size_]] <- e
      invisible(NULL)
    },
    # 按值查找（只对顶层原子生效）：顶层元素中存在与 e 相等的原子返回
    # TRUE，否则 FALSE。O(n)：顺序扫描，子表项不参与比较、直接跳过；
    # 空表恒 FALSE，不抛错（契约 §2 #4）。
    # e 为 GList 实例（子表形态）时恒返回 FALSE——子表对象不参与相等比较
    # （本版不定义结构相等，§1 裁剪；契约 §4 #6 的子表入参分支）。
    # 相等判定按值（isTRUE(x == e)，integer 标量上的 ==）：只对原子项比较。
    contains = function(e) {
      if (private$is_sublist(e)) {
        return(FALSE)  # 子表不参与相等比较（契约 §4 #6）
      }
      for (k in seq_along(private$items_)) {
        x <- private$items_[[k]]
        if (!is.list(x) && isTRUE(x == e)) {  # 跳过子表项（is.list 判别）
          return(TRUE)
        }
      }
      FALSE
    },
    # 顶层长度（教材「表长」n 口径：原子与子表各计 1，不递归展开——这是
    # 本契约的明确口径，契约 §4 #7）。O(1)。只读观测（契约 §2 #2）。
    size = function() private$size_,
    # 空表返回 TRUE，否则 FALSE（(()) 不空：顶层有 1 个空子表，契约 §4 #8）。
    # O(1)。只读观测（契约 §2 #4）。
    empty = function() private$size_ == 0L,
    # 清空：size == 0，顶层元素全部移除（子表元素整体移除，不递归清空子表
    # 内部——被移除的子表对象按引用语义随外部持有者生死，契约 §4 #9）。
    # O(1)~O(n)：载体整体重建。
    clear = function() {
      private$items_ <- list()
      private$size_ <- 0L
      invisible(NULL)
    },
    # 递归深拷贝（契约 §3 R 条目——glist 特有的「含各自子表」深拷贝）：
    # 返回全新 G6 对象树，clone 后两个对象（含各自子表）互不影响。
    # 实现方式：new 一个空表，沿规范顺序（下标正序）经公开 API append 重放；
    # 元素级拷贝由 copy_element 承担——原子为值语义天然独立（integer 标量
    # 赋值即复制），子表递归调用其自身的 $clone()（递归闭合：子表也是
    # GList，其 $clone 同样深拷贝它的子表——契约 §2 #1 的复制侧对应物）。
    # 只触碰公开接口，天然保证与原对象树无任何共享引用。
    clone = function() {
      fresh <- GList$new()
      for (k in seq_along(private$items_)) {
        fresh$append(private$copy_element(private$items_[[k]]))
      }
      fresh
    }
  ),
  active = list(
    # 类常量（只读 active binding，契约 §6：与矩阵 spec/tests/glist.json
    # 头部 spec_version 对账；无 setter，只读语义）。
    SPEC_ID = function() private$spec_id_
  ),
  private = list(
    # 读/写/删类合法下标 [0, size-1] 的统一前置检查（fail before mutate 入口）。
    # 越界（i > size-1，含空表任何 i）→ BOUNDS；负下标 → INVALID；
    # 消息含 "dslib.<CODE>"（errors.json：R 端均 simpleError）。
    check_read_index = function(i) {
      if (!is.numeric(i) || length(i) != 1L || is.na(i) || i != trunc(i)) {
        stop("dslib.INVALID: non-integer index in GList", call. = FALSE)
      }
      if (i < 0) {
        stop("dslib.INVALID: negative index in GList", call. = FALSE)
      }
      if (i >= private$size_) {
        stop("dslib.BOUNDS: index out of range in GList", call. = FALSE)
      }
    },
    # 插入类合法下标 [0, size] 的统一前置检查（i == size 合法：尾插）。
    check_insert_index = function(i) {
      if (!is.numeric(i) || length(i) != 1L || is.na(i) || i != trunc(i)) {
        stop("dslib.INVALID: non-integer index in GList", call. = FALSE)
      }
      if (i < 0) {
        stop("dslib.INVALID: negative index in GList", call. = FALSE)
      }
      if (i > private$size_) {
        stop("dslib.BOUNDS: index out of range in GList", call. = FALSE)
      }
    },
    # 子表判定（原子 vs 子表的判别原语，任务单 DOD #5）：GList 实例即
    # 环境（R6 对象 = environment + class 属性），is.list() 对环境成员与
    # 裸 list 均为真——但 check_element 已把入表元素限定为「integer 标量
    # 或 GList 实例」二择，is.list 在表内元素上即「子表」的可靠判别
    # （integer 标量恒为假）。判「是否本类实例」用 inherits（R6 classname
    # "dslib.GList" 落在 class 属性上）。
    is_sublist = function(e) {
      inherits(e, "dslib.GList")
    },
    # 元素合法性的统一前置检查（契约 §2 #1「不存在第三种形态」在 R 弱类型
    # 上的防御性落地）：e 必须为长度 1 的 integer（原子）或 GList 实例
    # （子表）。非法（第三种形态：字符串/双精度/多元素向量/裸 list 等）抛
    # INVALID——fail before mutate：非法元素在入口即被拒，表状态不受影响。
    check_element = function(e) {
      if (private$is_sublist(e)) {
        return(invisible(NULL))  # 子表形态：合法（递归闭合由本类构造保证）
      }
      if (is.integer(e) && length(e) == 1L && !is.na(e)) {
        return(invisible(NULL))  # 原子形态：合法（本版值域为整数，契约 §1）
      }
      stop("dslib.INVALID: element must be an integer atom or a GList in GList",
           call. = FALSE)
    },
    # clone 的元素级深拷贝：原子为 integer 标量（值语义，返回即独立副本，
    # 无需处理）；子表递归调用其自身 $clone()（递归闭合——见 public$clone
    # 注释；契约 §3 R 条目「含各自子表」的深拷贝保证）。
    copy_element = function(e) {
      if (private$is_sublist(e)) {
        return(e$clone())
      }
      e  # 原子：integer 标量值语义天然独立
    },
    # 顶层载体：R list（递归结构的天然载体，见文件头注记）。每项或为
    # 长度 1 的 integer（原子），或为 GList 实例（子表）。规范顺序即下标
    # 正序（契约 §5）。
    items_ = list(),
    # 顶层元素个数（恒等于 length(items_)，契约 §2 #2 的字段对应物；
    # 子表整体计 1，不递归展开）。
    size_ = 0L,
    # 类常量（active binding SPEC_ID 的后备字段）。
    spec_id_ = "dslib.glist@1"
  )
)
