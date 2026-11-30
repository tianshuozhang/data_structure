# dslib::Str —— 串（元素类型限定为字符的线性表），dslib 五语言实现之 R 版。
#
# 契约：spec/containers/string.md @ spec_version 1（SPEC_ID 见类内 active binding）。
#
# 教材对应（契约 §1）：
#   - 严蔚敏《数据结构（C 语言版）》§4.1 串类型的定义（串的逻辑结构、基本
#     操作集）、§4.2 串的表示和实现（定长顺序/堆分配/块链——本实现即顺序
#     存储形态）。§4.3 串的模式匹配算法（BF/KMP）不属本容器契约（算法归
#     M6 算法函数库，见契约 §1 裁剪注记）。
#   - 王道《数据结构考研复习指导》（2026 版）第 4 章串：4.1 串的定义和实现
#     （4.1.1 定义、4.1.2 存储结构、4.1.3 基本操作）。
#
# 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
#   教材伪码为 1-based 下标，本库公开方法一律 0-based：合法读/写/删下标为
#   [0, size-1]，合法插入下标为 [0, size]（i==0 头插、i==size 尾插）。
#   注意：R 自身向量下标是 1-based，公开 0-based 下标 i 对应内部载体位置
#   i+1（get_at/set_at 等方法内的 +1L 即此翻译点）。使用教材例题时下标
#   须整体减一。
#
# 类名注记（R 端类名用 Str 而非 String——跨语言统一口径，契约 §1 / §3）：
#   PHP 端 String 为语言保留字，五语言统一 PHP 类名 DsLib\Str，C++ 版已采用
#   同名 Str 保持跨语言类名一致（cpp/include/ds/string.hpp 文件头注记）；
#   R 虽无保留字冲突，仍取 Str 随 C++/PHP 口径对齐，避免五语言类名分叉。
#   矩阵 adt 名与 runner 注册键仍为 "string"（spec/tests/string.json 文件
#   名 / matrix_registry 键按 adt 名，类名与 adt 名的差异在此注记）。
#
# 裁剪决策注记（契约 §1「词表缺口与裁剪决策」）：
#   - 方法集裁剪到 00-naming 词表内九方法（get_at/set_at/insert_at/remove_at/
#     append/size/empty/clear/contains），即「字符线性表」全套；
#   - 子串 substr、拼接 concat、串比较 compare、按串定位 index、空白判断等
#     教材串操作无词表对应，一律不自创，待词表扩展提案（契约 §6）；
#   - KMP 匹配（含 BF、next 数组）属 M6 算法函数库范畴（开发文档 §9），
#     本容器不定义任何匹配入口。
#   - 本版不设最大串长上限（区别于教材定长 MAXSTRLEN 截断语义，契约 §2 #5）。
#
# 状态不变量（契约 §2）在本类的对应物：
#   1. size() == size_（size_ 恒等于 length(items_)，size() 即教材「串长」）；
#   2. 对任意合法 i：get_at(i) == items_[[i+1]]（元素唯一规范顺序即下标
#      正序，契约 §5）；
#   3. empty() == (size() == 0)（空串 ∅ 即零个字符的串；空白字符与普通字符
#      同等对待——本契约不设字符集白名单）；空串 get_at/set_at/remove_at
#      必抛错，contains 恒返回 FALSE 不抛错；
#   4. 抛错路径不改任何状态（fail before mutate，各方法先检查后变更）。
#
# 载体（契约 §1「存储载体是实现细节」/ 任务单 DOD #3 自选项）：
#   选 character 向量（逐位存单字符——即「字符的顺序表」）而不用单个拼接
#   字符串标量：前者逐位 O(1) 下标寻址、get_at/set_at 直接取位（顺序存储
#   独有优势，对照 C++ std::string 的堆分配顺序存储）；后者在 R 中 substr/
#   nchar 均为 O(n) 且 set_at/insert_at 需整串 paste0 重建，教学上反而模糊
#   「串=字符序列」的直观。矩阵值域内「元素=短字符串（长度 1 特例）」与
#   本载体逐位一一对应（runner 工厂直接 json_scalar_to_r 下沉）。
#
# R6 引用语义（契约 §3 R 条目）：
#   Str$new() 返回引用语义对象；赋值为别名；深拷贝必须显式 $clone()。
#
# 词表方法 size/empty 的暴露方式（本实现的选择）：
#   采用 public method（$size() / $empty() 带括号调用），与 get_at 等其余
#   词表方法保持同构的调用形态；SPEC_ID 用 active binding（只读类常量）。

#' dslib Str: String (character linear list, R6 class)
#'
#' @description R6 类实现的串（元素类型限定为字符的线性表），行为完全对齐五语言
#'   共享契约 `spec/containers/string.md`（spec_version 1）。方法集：
#'   `get_at / set_at / insert_at / remove_at / append / size / empty /
#'   clear / contains`（字符线性表全套），名称与语义逐条取自契约，与本库
#'   其他语言实现可交叉验证。
#'
#' @details 教材对应：严蔚敏《数据结构（C 语言版）》§4.1/§4.2、王道复习指导
#'   第 4 章串。子串/拼接/串比较/按串定位（KMP）不在本版方法集（词表无对应
#'   操作词，待词表扩展提案）。
#'
#'   类名：R 端类名 `Str`（与 C++/PHP 跨语言统一——PHP 的 `String` 为保留字，
#'   五语言统一取 `Str`；矩阵 adt 名仍为 `"string"`）。
#'
#'   下标约定：公开方法一律 0-based（教材伪码为 1-based；合法读/写/删下标
#'   `[0, size-1]`，合法插入下标 `[0, size]`，`i == size` 即尾插、与
#'   `append` 等价）。R 向量内部是 1-based，翻译封装在各方法内（`+1L`）。
#'
#'   元素载体：内部用 character 向量逐位存单字符（矩阵值域内元素即长度 1
#'   的短字符串）；`set_at/insert_at/append` 入口校验「一元一字符」（长度 1
#'   的 character），非法元素抛 `simpleError` 消息含 `"dslib.INVALID"`——
#'   契约 §4「对外行为承诺一元一字符」在 R 弱类型上的防御性落地。
#'
#'   R6 引用语义：`Str$new()` 返回引用语义对象，赋值（`b <- a`）为别名，
#'   不复制；深拷贝必须显式调用 `$clone()`——返回逐字符独立的全新对象
#'   （经公开 API 重放的深拷贝，clone 后两个对象互不影响）。
#'
#'   错误约定（`spec/errors.json`）：越界（`i > size-1`）抛 `simpleError`
#'   消息含 `"dslib.BOUNDS"`；负下标抛 `simpleError` 消息含
#'   `"dslib.INVALID"`。先检查后变更（fail before mutate）。
#'
#'   `SPEC_ID` 为类常量（active binding，只读），取值 `"dslib.string@1"`，
#'   与矩阵文件头 `spec_version` 对账（防漂移，FORMAT.md §5）。
#'
#'   复杂度（契约 §4）：get_at/set_at/size/empty O(1)；insert_at/remove_at
#'   O(n)（搬移 size-i / size-1-i 个字符）；append 均摊 O(1)；contains O(n)；
#'   clear O(1)~O(n)。
#'
#' @return 构造器 `Str$new()` 返回一个新的 R6 `Str` 对象（引用语义），构造
#'   空串（初始内容用 `append` 逐字符构建）。
#' @examples
#' s <- Str$new()
#' s$append("a")
#' s$append("b")
#' s$get_at(0)        # "a"
#' s$insert_at(1, "c") # 变为 "a", "c", "b"
#' s$contains("c")    # TRUE
#' @export
Str <- R6::R6Class(
  classname = "dslib.Str",
  # cloneable = FALSE：不注入 R6 内置 clone（浅拷贝），深拷贝由
  # public$clone 自实现（契约 §3 R 条目）。
  cloneable = FALSE,
  public = list(
    # 只读返回下标 i 的字符（长度 1 的 character），不改状态。O(1)。
    # 前置条件：i ∈ [0, size-1]；i > size-1 抛 BOUNDS、i < 0 抛 INVALID。
    get_at = function(i) {
      private$check_read_index(i)
      private$items_[[i + 1L]]  # 公开 0-based → R 载体 1-based 的翻译点
    },
    # 下标 i 的字符替换为 e，size 不变。O(1)。
    # 前置条件：i ∈ [0, size-1]；e 为单个字符（长度 1 的 character）；
    # 错误行为同 get_at（BOUNDS/INVALID 按下标过界方向区分）+ e 非单字符
    # 抛 INVALID；先检查后改写（fail before mutate）。
    set_at = function(i, e) {
      private$check_read_index(i)
      private$check_char(e)
      private$items_[[i + 1L]] <- e
      invisible(NULL)
    },
    # 插入：e 成为新下标 i 的字符，原 [i, size-1] 各右移一位，size 增 1。
    # O(n)：搬移 size-i 个字符（教材按位插入的移动代价分析）。
    # 前置条件：i ∈ [0, size]（i==0 头插、i==size 尾插与 append 等价）；
    # e 为单个字符；i > size 抛 BOUNDS、i < 0 抛 INVALID；先检查后变更。
    insert_at = function(i, e) {
      private$check_insert_index(i)
      private$check_char(e)
      # R 惯例：append(x, values, after) 在 after 之后插入；公开下标 i 的
      # 插入位即载体位置 i（1-based 的「第 i 个之后」），故 after = i。
      # i == size 时 after == size，恰为尾插（与 append 等价，契约 §4 #3）。
      private$items_ <- append(private$items_, e, after = i)
      private$size_ <- private$size_ + 1L
      invisible(NULL)
    },
    # 删除：移除下标 i 的字符并「返回被移除字符」，其右字符各左移一位，
    # size 减 1。O(n)：搬移 size-1-i 个字符（教材按位删除的移动代价分析）。
    # 前置条件：i ∈ [0, size-1]；越界（含空串任何 i）抛 BOUNDS、负数抛
    # INVALID；先检查后变更（fail before mutate）。
    remove_at = function(i) {
      private$check_read_index(i)
      # 先取出被移除字符（字符在变更载体前离开串），再左移搬移。
      e <- private$items_[[i + 1L]]
      private$items_ <- private$items_[-(i + 1L)]
      private$size_ <- private$size_ - 1L
      e
    },
    # 追加：e 成为新末尾字符，size 增 1。均摊 O(1)（向量按需增长摊薄）。
    # 前置条件：e 为单个字符（非法抛 INVALID，见 check_char）；无容量上限
    # 错误（契约 §4 #5）。与 insert_at(size, e) 语义等价（契约 §4 补充约定）。
    append = function(e) {
      private$check_char(e)
      private$size_ <- private$size_ + 1L
      private$items_[[private$size_]] <- e
      invisible(NULL)
    },
    # 按值查找（教材按值定位的谓词化）：串中存在与 e 相等的字符返回 TRUE，
    # 否则 FALSE。O(n)：顺序扫描；空串恒 FALSE，不抛错（契约 §2 #3）。
    # 相等判定按值（isTRUE(x == e)）：character 向量上的 == 逐位比较，
    # e 已由 check_char 保证为单字符。
    contains = function(e) {
      for (k in seq_along(private$items_)) {
        if (isTRUE(private$items_[[k]] == e)) {
          return(TRUE)
        }
      }
      FALSE
    },
    # 字符个数（即串长，教材「串长」）。O(1)。只读观测（契约 §2 #1）。
    size = function() private$size_,
    # 空串返回 TRUE，否则 FALSE。O(1)。只读观测（契约 §2 #3）。
    empty = function() private$size_ == 0L,
    # 清空全部字符，size == 0。O(1)~O(n)：载体整体重建（析构遍历）。
    clear = function() {
      private$items_ <- character(0)
      private$size_ <- 0L
      invisible(NULL)
    },
    # 深拷贝（契约 §3 R 条目）：返回逐字符独立的全新 R6 对象，clone 后
    # 两个对象互不影响。实现方式：new 一个空串，沿规范顺序（下标正序）
    # 经公开 API append 重放——只触碰新对象的公开接口，天然保证与原
    # 对象无任何共享引用（对照 C++ 逐字符值拷贝）。
    clone = function() {
      fresh <- Str$new()
      for (k in seq_along(private$items_)) {
        fresh$append(private$items_[[k]])
      }
      fresh
    }
  ),
  active = list(
    # 类常量（只读 active binding，契约 §6：与矩阵 spec/tests/string.json
    # 头部 spec_version 对账；无 setter，只读语义）。
    SPEC_ID = function() private$spec_id_
  ),
  private = list(
    # 读/写/删类合法下标 [0, size-1] 的统一前置检查（fail before mutate 入口）。
    # 越界（i > size-1，含空串任何 i）→ BOUNDS；负下标 → INVALID；
    # 消息含 "dslib.<CODE>"（errors.json：R 端均 simpleError）。
    check_read_index = function(i) {
      if (!is.numeric(i) || length(i) != 1L || is.na(i) || i != trunc(i)) {
        stop("dslib.INVALID: non-integer index in Str", call. = FALSE)
      }
      if (i < 0) {
        stop("dslib.INVALID: negative index in Str", call. = FALSE)
      }
      if (i >= private$size_) {
        stop("dslib.BOUNDS: index out of range in Str", call. = FALSE)
      }
    },
    # 插入类合法下标 [0, size] 的统一前置检查（i == size 合法：尾插）。
    check_insert_index = function(i) {
      if (!is.numeric(i) || length(i) != 1L || is.na(i) || i != trunc(i)) {
        stop("dslib.INVALID: non-integer index in Str", call. = FALSE)
      }
      if (i < 0) {
        stop("dslib.INVALID: negative index in Str", call. = FALSE)
      }
      if (i > private$size_) {
        stop("dslib.BOUNDS: index out of range in Str", call. = FALSE)
      }
    },
    # 元素合法性的统一前置检查（契约 §4「对外行为承诺一元一字符」在 R 弱
    # 类型上的防御性落地）：e 必须为长度 1 的 character 且恰含一个字符。
    # 非法（多字符 / 空字符串 / 非 character / NA）抛 INVALID——fail
    # before mutate：非法元素在入口即被拒，串状态不受影响。
    check_char = function(e) {
      if (!is.character(e) || length(e) != 1L || is.na(e) ||
          nchar(e) != 1L) {
        stop("dslib.INVALID: element must be a single character in Str",
             call. = FALSE)
      }
    },
    # 顺序载体：character 向量逐位存单字符（「字符的顺序表」，见文件头
    # 载体取舍注记）。规范顺序即下标正序（契约 §5）。
    items_ = character(0),
    # 实际字符个数（恒等于 length(items_)，契约 §2 不变量 1 的字段对应物）。
    size_ = 0L,
    # 类常量（active binding SPEC_ID 的后备字段）。
    spec_id_ = "dslib.string@1"
  )
)
