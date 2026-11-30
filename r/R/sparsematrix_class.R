# dslib::SparseMatrix —— 稀疏矩阵（三元组顺序表），dslib 五语言实现之 R 版。
#
# 契约：spec/containers/sparsematrix.md @ spec_version 1（SPEC_ID 见类内 active binding）。
#
# 教材对应（契约 §1）：
#   - 严蔚敏《数据结构（C 语言版）》§5.3 矩阵的压缩存储——§5.3.2 稀疏矩阵
#     （TSMatrix 三元组顺序表：行号/列号/值按行序为主序存放非零元）。
#     §5.2 数组的顺序表示（地址计算基础）；§5.3.1 特殊矩阵不在本契约范围。
#   - 王道《数据结构考研复习指导》（2026 版）第 5 章数组和广义表：5.2 矩阵的
#     压缩存储——5.2.2 稀疏矩阵的压缩存储（三元组表）。
#
# 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
#   教材 TSMatrix 三元组的行号/列号为 1-based（1 ≤ i ≤ mu、1 ≤ j ≤ nu），
#   本库一律 0-based：row/col 只要求非负（本版无形状上界，契约 §2 #3）。
#   使用教材例题时行号/列号须整体减一。注意：公开的「三元组表下标」i 同样
#   0-based，对应 R 载体 1-based 位置的翻译点在各方法内（+1L）。
#
# 裁剪决策注记（契约 §1「词表缺口与裁剪决策」）：
#   - 按位观测按「一维展开下标」处理：get_at(i) 读三元组顺序表第 i 个非零元
#     （i ∈ [0, nnz-1]）；二维封装 get_at(i, j) 双下标语义待词表扩展提案；
#   - 不设形状参数（rows/cols）：一律无参构造，行/列号只要求非负，矩阵形状
#     由内容隐含（教学口径：行数 = 最大行号+1、列数 = 最大列号+1）；
#   - 导入靠 append/insert_at 逐三元组构建，读出靠 size/get_at 只读观测
#     （不用任何导入导出方法名——词表无对应）；
#   - 转置等矩阵算法待 M6 算法函数库词表提案，本版不提供；
#   - 值域：三元组值为非零整数（零元隐含不存——稀疏矩阵表示法的根本约定）。
#
# 状态不变量（契约 §2）在本类的对应物：
#   1. size() == size_（size_ 恒等于 length(items_) == 非零元个数 nnz）；
#   2. 三元组按 (row, col) 字典序严格递增（行序为主序，教材 TSMatrix 约定）：
#      对任意相邻 k、k+1 项严格递增 ⇒ 无重复坐标（check_order 的邻居比较）；
#   3. 每个三元组 row ≥ 0、col ≥ 0、value != 0（check_triple 入口校验）；
#   4. empty() == (size() == 0)（全零矩阵即空三元组表）；空表上
#      get_at/set_at/remove_at 必抛错，contains 恒 FALSE 不抛错；
#   5. 抛错路径不改任何状态（fail before mutate，各方法先检查后变更）。
#
# 载体取舍（任务单 DOD #4 自选项）：
#   三元组用 list 载体，每项为长度 3 的 integer 向量 c(row, col, value)
#  （教材 Triple 结构体的直接对应物——「一个三元组 = 三个整数的聚合」），
#   而不用三列平行 vector（rows_/cols_/vals_）也不用 data.frame：
#   - 单向量三元组与 C++ Triple 结构体 / Python tuple 一一对应，get_at(i)
#     直接返回 items_[[i+1]]（O(1) 寻址、与 seqlist 载体同构、教学可读性最高）；
#   - 三列平行向量把「一个三元组」拆到三个载体，set_at/insert_at/remove_at
#     都要三处同步写，人为制造不变量的分裂风险；
#   - data.frame 是「列主序 + 行名 + 属性」的表格语义，对三元组顺序表这种
#     「按行搬移」的序列操作反而是干扰（教材 TSMatrix 的 data[] 数组即
#     「三元组的数组」，单 list 恰是其直接对应物）。
#   注意：R 的 c(row, col, value) 恒为 integer 向量（原子向量，值语义——
#   赋值即复制，无共享引用问题），get_at 返回它即返回值拷贝，天然只读。
#
# R6 引用语义（契约 §3 R 条目）：
#   SparseMatrix$new() 返回引用语义对象；赋值为别名；深拷贝必须显式 $clone()。
#
# 词表方法 size/empty 的暴露方式（本实现的选择）：
#   采用 public method（$size() / $empty() 带括号调用），与 get_at 等其余
#   词表方法保持同构的调用形态；SPEC_ID 用 active binding（只读类常量）。

#' dslib SparseMatrix: Sparse Matrix (triplet sequential list, R6 class)
#'
#' @description R6 类实现的稀疏矩阵（三元组顺序表表示：行号/列号/值按行序
#'   为主序存放非零元），行为完全对齐五语言共享契约
#'   `spec/containers/sparsematrix.md`（spec_version 1）。方法集：
#'   `get_at / set_at / insert_at / remove_at / append / size / empty /
#'   clear / contains`（一维展开下标观测，二维封装待词表扩展提案）。
#'
#' @details 教材对应：严蔚敏《数据结构（C 语言版）》§5.3.2（TSMatrix）、
#'   王道复习指导第 5 章 5.2.2。三元组 = `c(row, col, value)`（长度 3 的
#'   integer 向量，`get_at(i)` 返回 `[row, col, value]`）。
#'
#'   不变量：三元组按 `(row, col)` 字典序**严格递增**（行序为主序），
#'   无重复坐标；坐标非负、`value != 0`（零元隐含不存）。`append` 要求新
#'   三元组严格大于表尾（重复坐标 / 零值 / 乱序三类非法均抛
#'   `"dslib.INVALID"`，fail before mutate）。
#'
#'   `size()` 返回非零元个数 `nnz`（三元组表长——**不是** `rows*cols`，
#'   教材矩阵「元素个数」与三元组表「表长」的区分）。本版无形状状态
#'   （无参构造，形状由内容隐含）。
#'
#'   R6 引用语义：`SparseMatrix$new()` 返回引用语义对象，赋值为别名；
#'   深拷贝必须显式调用 `$clone()`（经公开 API 重放，clone 后互不影响）。
#'
#'   错误约定（`spec/errors.json`）：下标越界抛 `simpleError` 消息含
#'   `"dslib.BOUNDS"`；负下标 / 非法三元组（负坐标 / 零值 / 乱序 / 重复）
#     抛 `simpleError` 消息含 `"dslib.INVALID"`。先检查后变更。
#'
#'   `SPEC_ID` 为类常量（active binding，只读），取值
#'   `"dslib.sparsematrix@1"`，与矩阵文件头 `spec_version` 对账（FORMAT.md §5）。
#'
#'   复杂度（契约 §4）：get_at O(1)；set_at O(1)（邻居比较方案）；
#'   insert_at/remove_at O(n)；append O(1)（表尾校验）；contains O(n)；
#'   size/empty O(1)；clear O(1)~O(n)。
#'
#' @return 构造器 `SparseMatrix$new()` 返回一个新的 R6 `SparseMatrix` 对象
#'   （引用语义），构造全零矩阵（空三元组表；初始三元组用 `append` 逐个构建）。
#' @examples
#' m <- SparseMatrix$new()
#' m$append(c(0, 1, 5))     # (0,1) 处的非零元 5
#' m$append(c(2, 0, 3))     # (2,0) 处的非零元 3
#' m$size()                 # 2（非零元个数 nnz）
#' m$get_at(0)               # c(0, 1, 5)
#' m$contains(c(2, 0, 3))   # TRUE
#' @export
SparseMatrix <- R6::R6Class(
  classname = "dslib.SparseMatrix",
  # cloneable = FALSE：不注入 R6 内置 clone（浅拷贝），深拷贝由
  # public$clone 自实现（契约 §3 R 条目）。
  cloneable = FALSE,
  public = list(
    # 只读返回三元组顺序表第 i 项（一维展开下标，契约 §1 裁剪口径）。
    # 返回值为长度 3 的 integer 向量 c(row, col, value)（原子向量值语义，
    # 返回即值拷贝——「只读返回，不改状态」在 R 端由值语义天然保证）。
    # O(1)。前置条件：i ∈ [0, size-1]；i > size-1 抛 BOUNDS、i < 0 抛 INVALID。
    get_at = function(i) {
      private$check_read_index(i)
      private$items_[[i + 1L]]  # 公开 0-based → R 载体 1-based 的翻译点
    },
    # 第 i 项三元组被 e 替换，size 不变。O(1)（邻居比较方案：与前后邻居各
    # 比较一次；契约 §4 #2 实现取邻居比较并如实注明）。
    # 前置条件：i ∈ [0, size-1] 且替换后仍满足 §2 全部不变量（坐标非负、
    # value != 0、与前后邻居字典序严格递增 ⇒ 无重复）。
    # 下标非法同 get_at；e 非法（非三元组 / 负坐标 / 零值 / 乱序或重复）抛
    # INVALID；先检查后变更（fail before mutate）。
    set_at = function(i, e) {
      private$check_read_index(i)
      private$check_triple(e)
      # 替换项的字典序邻域：前驱（items_[i-1] < e）与后继（e < items_[i+1]）。
      # 严格不等 ⇒ 无重复坐标；整体严格递增由不变量 2 传递保证。
      if (i > 0 && !private$less_rc(private$items_[[i]], e)) {
        stop("dslib.INVALID: triple out of lexicographic order in SparseMatrix",
             call. = FALSE)
      }
      if (i < private$size_ - 1L &&
          !private$less_rc(e, private$items_[[i + 2L]])) {
        stop("dslib.INVALID: triple out of lexicographic order in SparseMatrix",
             call. = FALSE)
      }
      private$items_[[i + 1L]] <- e
      invisible(NULL)
    },
    # 插入：e 成为三元组表第 i 项，原 [i, size-1] 各右移一位，size 增 1。
    # O(n)：搬移 size-i 项（教材按位插入的移动代价分析）。
    # 前置条件：i ∈ [0, size]（含两端：i==0 头插、i==size 表尾追加与 append
    # 等价）；e 合法且插入后仍满足 §2 全部不变量（e 与前后邻居字典序严格
    # 递增 ⇒ 无重复）。
    # i > size 抛 BOUNDS；i < 0 或 e 非法（负坐标 / 零值 / 乱序或重复）抛
    # INVALID；先检查后变更（fail before mutate）。
    insert_at = function(i, e) {
      private$check_insert_index(i)
      private$check_triple(e)
      # e 的字典序邻域：严格大于前驱（items_[i-1] < e）、严格小于后继
      # （e < items_[i]，i == size 时无后继）。严格不等 ⇒ 无重复坐标。
      if (i > 0 && !private$less_rc(private$items_[[i]], e)) {
        stop("dslib.INVALID: triple out of lexicographic order in SparseMatrix",
             call. = FALSE)
      }
      if (i < private$size_ && !private$less_rc(e, private$items_[[i + 1L]])) {
        stop("dslib.INVALID: triple out of lexicographic order in SparseMatrix",
             call. = FALSE)
      }
      # R 惯例：append(x, values, after) 在 after 之后插入；公开下标 i 的
      # 插入位即载体位置 i（1-based 的「第 i 个之后」），故 after = i。
      # i == size 时 after == size，恰为表尾追加（与 append 等价，契约 §4 #3）。
      private$items_ <- append(private$items_, list(e), after = i)
      private$size_ <- private$size_ + 1L
      invisible(NULL)
    },
    # 删除：移除第 i 项三元组并「返回被移除三元组」（长度 3 的 integer
    # 向量），其右各项左移一位，size 减 1。
    # O(n)：搬移 size-1-i 项。前置条件：i ∈ [0, size-1]；越界（含空表任何
    # i）抛 BOUNDS、负数抛 INVALID；先检查后变更（fail before mutate）。
    remove_at = function(i) {
      private$check_read_index(i)
      # 先取出被移除三元组（原子向量值拷贝，三元组在变更载体前离开顺序表），
      # 再左移搬移。
      e <- private$items_[[i + 1L]]
      private$items_ <- private$items_[-(i + 1L)]
      private$size_ <- private$size_ - 1L
      e
    },
    # 表尾追加：e 成为新表尾，size 增 1。O(1)（表尾 O(1) 校验；契约 §4 #5）。
    # 前置条件：e 合法（坐标非负、value != 0）且 (row, col) 严格大于现有
    # 表尾（不大于即乱序或重复）。
    # e 非法抛 INVALID——重复坐标 / 零值 / 乱序三类（契约 §7 INVALID 须
    # 覆盖的矩阵特有类型）；先检查后变更（fail before mutate）。
    # 与 insert_at(size, e) 在 e 合法时语义等价（契约 §4 补充约定）。
    append = function(e) {
      private$check_triple(e)
      if (private$size_ > 0L &&
          !private$less_rc(private$items_[[private$size_]], e)) {
        # 不严格大于表尾：或与表尾重复坐标，或字典序乱序——统一 INVALID。
        stop("dslib.INVALID: triple not strictly after the last one in SparseMatrix",
             call. = FALSE)
      }
      private$size_ <- private$size_ + 1L
      private$items_[[private$size_]] <- e
      invisible(NULL)
    },
    # 按值查找：表中存在与 e 完全相等（row、col、value 三者皆等）的三元组
    # 返回 TRUE，否则 FALSE。O(n)：顺序扫描；空表恒 FALSE，不抛错（§2 #4）。
    # e 非法（非三元组形态）也返回 FALSE——contains 是谓词不是校验器，
    # 「表里有没有这个东西」对任何输入都有良定义答案（对齐 C++ 版：
    # check_triple 只设在变更路径，contains 无前置条件）。
    contains = function(e) {
      if (!private$is_triple(e)) {
        return(FALSE)
      }
      for (k in seq_along(private$items_)) {
        if (identical(private$items_[[k]], e)) {
          return(TRUE)
        }
      }
      FALSE
    },
    # 非零元个数 nnz。O(1)。只读观测（契约 §2 #1 的直接对应物）。
    # 注意：返回的是三元组表长（教材矩阵「元素个数」= rows*cols 不在此——
    # 本版无形状状态，两个「个数」的区分即三元组表的根本约定，契约 §4 #7）。
    size = function() private$size_,
    # 全零矩阵（非零元个数为 0）返回 TRUE，否则 FALSE。O(1)。
    empty = function() private$size_ == 0L,
    # 清空全部三元组，size == 0（全零矩阵）。O(1)~O(n)：载体整体重建
    #（契约 §4 #9；本版无形状状态，无形状可清）。
    clear = function() {
      private$items_ <- list()
      private$size_ <- 0L
      invisible(NULL)
    },
    # 深拷贝（契约 §3 R 条目）：返回逐三元组独立的全新 R6 对象，clone 后
    # 两个对象互不影响。实现方式：new 一个空表，沿规范顺序（字典序严格
    # 递增 = 表内既有顺序）经公开 API append 重放——只触碰新对象的公开
    # 接口，且每项 integer 向量为值拷贝，天然保证与原对象无任何共享引用
    #（对照 C++ 逐三元组值拷贝）。
    clone = function() {
      fresh <- SparseMatrix$new()
      for (k in seq_along(private$items_)) {
        fresh$append(private$items_[[k]])
      }
      fresh
    }
  ),
  active = list(
    # 类常量（只读 active binding，契约 §6：与矩阵
    # spec/tests/sparsematrix.json 头部 spec_version 对账；无 setter）。
    SPEC_ID = function() private$spec_id_
  ),
  private = list(
    # 读/写/删类合法下标 [0, size-1] 的统一前置检查（fail before mutate 入口）。
    # 越界（i > size-1，含空表任何 i）→ BOUNDS；负下标 → INVALID；
    # 消息含 "dslib.<CODE>"（errors.json：R 端均 simpleError）。
    check_read_index = function(i) {
      if (!is.numeric(i) || length(i) != 1L || is.na(i) || i != trunc(i)) {
        stop("dslib.INVALID: non-integer index in SparseMatrix", call. = FALSE)
      }
      if (i < 0) {
        stop("dslib.INVALID: negative index in SparseMatrix", call. = FALSE)
      }
      if (i >= private$size_) {
        stop("dslib.BOUNDS: index out of range in SparseMatrix", call. = FALSE)
      }
    },
    # 插入类合法下标 [0, size] 的统一前置检查（i == size 合法：表尾追加）。
    check_insert_index = function(i) {
      if (!is.numeric(i) || length(i) != 1L || is.na(i) || i != trunc(i)) {
        stop("dslib.INVALID: non-integer index in SparseMatrix", call. = FALSE)
      }
      if (i < 0) {
        stop("dslib.INVALID: negative index in SparseMatrix", call. = FALSE)
      }
      if (i > private$size_) {
        stop("dslib.BOUNDS: index out of range in SparseMatrix", call. = FALSE)
      }
    },
    # 三元组形态判定（长度 3 的 integer 向量）：供 contains 的谓词分支与
    # check_triple 共用（单一事实源）。
    is_triple = function(e) {
      is.integer(e) && length(e) == 3L && !is.na(e[1L]) && !is.na(e[2L]) &&
        !is.na(e[3L])
    },
    # 三元组内容合法性的统一前置检查（§2 不变量 3）：形态（长度 3 integer
    # 向量）+ 坐标非负 + value != 0。（字典序与无重复的位置相关性由各调用
    # 点对邻居比较，无法在此静态判定。）
    # 非法形态也统一抛 INVALID（矩阵值域内三元组恒为同质整数数组，非此
    # 形态即调用方契约违规，fail before mutate：入口即拒，状态不变）。
    check_triple = function(e) {
      if (!private$is_triple(e)) {
        stop("dslib.INVALID: triple must be c(row, col, value) integers in SparseMatrix",
             call. = FALSE)
      }
      if (e[1L] < 0 || e[2L] < 0) {
        stop("dslib.INVALID: negative coordinate in SparseMatrix", call. = FALSE)
      }
      if (e[3L] == 0) {
        stop("dslib.INVALID: zero value is not stored in SparseMatrix",
             call. = FALSE)
      }
    },
    # (row, col) 字典序严格比较（契约 §2 不变量 2 的「行序为主序」排列
    # 依据）：先比行号、同行再比列号。供 set_at/insert_at/append 的邻域
    # 校验共用（单一事实源；对照 C++ 版 less_rc）。
    less_rc = function(a, b) {
      if (a[1L] != b[1L]) {
        return(a[1L] < b[1L])
      }
      a[2L] < b[2L]
    },
    # 三元组顺序表载体（教材 TSMatrix 的 data[] 数组 + tu 表长对应物）：
    # list 载体，每项为长度 3 的 integer 向量 c(row, col, value)（取舍见
    # 文件头载体注记）。规范顺序即 (row, col) 字典序严格递增（契约 §5，
    # 行序为主序），由 append/insert_at/set_at 的邻居校验共同维持。
    items_ = list(),
    # 实际三元组个数（恒等于 length(items_) == 非零元个数 nnz，契约 §2
    # 不变量 1 的字段对应物）。
    size_ = 0L,
    # 类常量（active binding SPEC_ID 的后备字段）。
    spec_id_ = "dslib.sparsematrix@1"
  )
)
