# dslib::Trie —— 字典树（Trie / 前缀树 / 字符树），dslib 五语言实现之 R 版。
#
# 契约：spec/containers/trie.md @ spec_version 1（SPEC_ID 见类内 active binding）。
#
# 教材对应（契约 §1）：
#   - 严蔚敏《数据结构（C 语言版）》未深入覆盖字典树（严著树章 §6 以二叉树
#     为主）——本结构以王道为主要核准口径，实现文件头注明严著不覆盖此结构。
#   - 王道《数据结构考研复习指导》（2026 版）第 5 章树的应用拓展（前缀树/
#     字典树）。408 考纲对字典树的要求较浅，本结构属 M3 尾批的教材外补充定位。
#
# 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
#   教材伪码为 1-based 下标（如有），本库内部一律 0-based；存储载体（子结点
#   映射等）为实现细节，契约只约束行为。
#
# 裁剪决策注记（契约 §1，任务单方案复核论证后定稿）：
#   - erase 本版不定义不实现（涉及词终标记清除 + 共享前缀路径回收的语义复杂性）。
#   - 前缀匹配查询（prefix_query / starts_with / longest_prefix）不在词表 → 裁剪。
#   - insert(e) = 沿字符序列从根下降，逐字符创建/复用子结点，在末字符标记词终。
#   - find(e) 返回找到的字符串本身（key-only 语义，返回值恒等于 e）。
#   - contains(e) 对空字符串/非 a-z 返回 false（谓词路径不报参数错）。
#
# 状态不变量（契约 §2）：
#   1. 字典树性质：从根到任意词终结点的路径字符序列拼接 = 该结点对应的完整
#      字符串；深度优先遍历（按字符序 a-z 升序）产生全部已插入字符串的字典序序列。
#   2. 字符串唯一性：insert 对已存在字符串抛 KEY_EXISTS；find/contains 至多
#      命中一个词终结点。
#   3. 子结点字符序不变量：每个结点的子结点按字符 a-z 升序排列（确定性保证）。
#   4. size() == 词终结点个数 == 已插入字符串个数。
#   5. empty() == (size() == 0)；空 Trie find 抛 NOT_FOUND、contains 恒 false。
#   6. fail before mutate：insert（KEY_EXISTS / INVALID）抛错路径下树不变。
#
# 载体（多叉树 environment 结点，契约 §1：实现细节）：每结点为 environment，
# 含 children（子结点映射，environment，键 = 单字符）+ is_end（词终标记，逻辑）。
# 根结点对应空串，无词终标记。
#
# R6 引用语义（契约 §3 R 条目）：
#   Trie$new() 返回引用语义对象；赋值（b <- a）为别名，不复制；
#   深拷贝必须显式调用 $clone()（本类自实现递归深拷贝）。
#
# 复杂度（契约 §4）：
#   insert/find/contains O(|e|)（|e| = 字符串长度，下降深度支配）；
#   size/empty O(1)；clear O(1)。

#' dslib Trie: Trie / prefix tree (R6 class)
#'
#' @description R6 类实现的字典树（Trie / 前缀树），行为完全对齐三语言共享
#'   契约 `spec/containers/trie.md`（spec_version 1）。方法集：
#'   `insert / find / contains / size / empty / clear`，名称与语义逐条取自契约。
#'
#' @details 教材对应：王道第 5 章树的应用拓展（前缀树/字典树），严著不覆盖。
#'
#'   载体：多叉树 environment 结点（children 映射 + is_end 词终标记）。
#'
#'   值域：短字符串，字符集 a-z（小写英文字母）；空字符串 insert/find 抛
#'   INVALID，contains 对空/非 a-z 返回 false。
#'
#'   R6 引用语义：`Trie$new()` 返回引用语义对象，赋值为别名，不复制；
#'   深拷贝必须显式调用 `$clone()`——递归复制子树，clone 后两个对象互不影响。
#'
#'   错误约定（`spec/errors.json`）：空字符串/非 a-z insert/find 抛
#'   `"dslib.INVALID"`；已存在字符串 insert 抛 `"dslib.KEY_EXISTS"`；空 Trie
#'   或字符串不存在 find 抛 `"dslib.NOT_FOUND"`；先检查后变更（fail before mutate）。
#'
#'   `SPEC_ID` 为类常量（active binding，只读），取值 `"dslib.trie@1"`。
#'
#' @return 构造器 `Trie$new()` 返回一个新的 R6 `Trie` 对象（引用语义）。
#' @examples
#' t <- Trie$new()
#' t$insert("cat")
#' t$insert("car")
#' t$size()           # 2
#' t$find("cat")      # "cat"
#' t$contains("ca")   # FALSE
#' @export
Trie <- R6::R6Class(
  classname = "dslib.Trie",
  cloneable = FALSE,
  public = list(
    # 构造：初始化根结点（对应空串，无词终标记）。契约 §3：new 构造空 Trie
    #（仅根结点），不接受参数。
    initialize = function() {
      private$root_ <- private$new_node_()
      private$count_ <- 0L
      invisible(NULL)
    },
    # 插入字符串 e：沿字符序列从根下降，逐字符创建/复用子结点，在末字符
    # 标记词终。O(|e|)。空字符串或含非 a-z 字符抛 simpleError 消息含
    # "dslib.INVALID"；已存在字符串抛 "dslib.KEY_EXISTS"
    #（fail before mutate——先校验参数 + 检查存在性，再下降建路径）。
    insert = function(e) {
      private$check_valid_str_(e)
      node <- private$root_
      chars <- strsplit(e, "")[[1L]]
      for (ch in chars) {
        child_env <- node$children
        if (!child_env$exists(ch, inherits = FALSE)) {
          new_child <- private$new_node_()
          child_env$set(ch, new_child)
        }
        node <- child_env$get(ch)
      }
      if (isTRUE(node$is_end)) {
        stop("dslib.KEY_EXISTS: insert: string already exists in Trie",
             call. = FALSE)
      }
      node$is_end <- TRUE
      private$count_ <- private$count_ + 1L
      invisible(NULL)
    },
    # 只读返回找到的字符串本身（key-only，返回值恒等于 e）。O(|e|)。
    # 空字符串或非 a-z 抛 "dslib.INVALID"；空 Trie 或字符串不存在抛
    # "dslib.NOT_FOUND"。不改状态。
    find = function(e) {
      private$check_valid_str_(e)
      node <- private$descend_(e)
      if (is.null(node) || !isTRUE(node$is_end)) {
        stop("dslib.NOT_FOUND: find: string not found in Trie",
             call. = FALSE)
      }
      e
    },
    # 谓词：存在完整字符串 e（词终标记存在）返回 TRUE，否则 FALSE；空 Trie
    # 恒假；空字符串/非 a-z 返回 FALSE（不抛错——谓词路径不报参数错）。
    contains = function(e) {
      if (!private$is_valid_str_(e)) {
        return(FALSE)
      }
      node <- private$descend_(e)
      !is.null(node) && isTRUE(node$is_end)
    },
    # 已插入字符串个数。O(1)。只读观测（契约 §2 不变量 4）。
    size = function() private$count_,
    # 空返回 TRUE，否则 FALSE。O(1)。只读观测（契约 §2 不变量 5）。
    empty = function() private$count_ == 0L,
    # 清空全部结点，size == 0。O(1)（root 置新空结点 + 计数清零；
    # 旧子树由 GC 回收）。
    clear = function() {
      private$root_ <- private$new_node_()
      private$count_ <- 0L
      invisible(NULL)
    },
    # 深拷贝（契约 §3 R 条目）：递归深拷贝——返回全新 R6 对象，clone 后
    # 两个对象（含子树）无共享结点、互不影响。实现方式：深度优先遍历原树
    # 收集全部字符串（按字典序），对 fresh 逐个 insert 重放——重放只触碰
    # 新对象的公开接口，天然保证与原树无任何共享结点。
    clone = function() {
      fresh <- Trie$new()
      strings <- private$collect_strings_(private$root_, "")
      for (s in strings) {
        fresh$insert(s)
      }
      fresh
    }
  ),
  active = list(
    # 类常量（只读 active binding，契约 §6：与矩阵 spec/tests/trie.json
    # 头部 spec_version 对账；无 setter，赋值即报错——只读语义）。
    SPEC_ID = function() private$spec_id_
  ),
  private = list(
    # 根结点（对应空串，无词终标记）。
    root_ = NULL,
    # 实际字符串个数（O(1) 观测的计数，契约 §2 不变量 4）。
    count_ = 0L,
    # 类常量（active binding SPEC_ID 的后备字段，只读语义由 active 保证）。
    spec_id_ = "dslib.trie@1",
    # 结点构造：environment 含 children（子结点映射 environment）+ is_end。
    new_node_ = function() {
      node <- new.env(parent = emptyenv())
      node$children <- new.env(parent = emptyenv())
      node$is_end <- FALSE
      node
    },
    # 校验字符串：非空且字符均在 a-z 范围。不满足抛 INVALID。
    check_valid_str_ = function(e) {
      if (!private$is_valid_str_(e)) {
        stop("dslib.INVALID: string must be non-empty and contain only ",
             "lowercase letters a-z", call. = FALSE)
      }
      invisible(NULL)
    },
    # 判定字符串是否合法（非空且字符均在 a-z）。返回 TRUE/FALSE。
    is_valid_str_ = function(e) {
      if (!is.character(e) || length(e) != 1L || nchar(e) == 0L) {
        return(FALSE)
      }
      chars <- strsplit(e, "")[[1L]]
      for (ch in chars) {
        if (!private$is_lower_alpha_(ch)) {
          return(FALSE)
        }
      }
      TRUE
    },
    # 判定单字符是否为 a-z 小写字母（ASCII 比较）。
    is_lower_alpha_ = function(ch) {
      code <- utf8ToInt(ch)
      if (length(code) == 0L) {
        return(FALSE)
      }
      all(code >= 97L) && all(code <= 122L)
    },
    # 沿字符串 e 的字符序列从根下降，返回末字符对应结点；不存在返回 NULL。
    descend_ = function(e) {
      node <- private$root_
      chars <- strsplit(e, "")[[1L]]
      for (ch in chars) {
        child_env <- node$children
        if (!child_env$exists(ch, inherits = FALSE)) {
          return(NULL)
        }
        node <- child_env$get(ch)
      }
      node
    },
    # 深度优先收集全部字符串（按字符序 a-z 升序 → 字典序）。prefix 为当前
    # 路径累积的字符串。用于 clone 的重放素材。
    collect_strings_ = function(node, prefix) {
      out <- character(0)
      if (isTRUE(node$is_end)) {
        out <- c(out, prefix)
      }
      # 子结点按字符序升序访问（ls 默认按字典序排列——a-z 天然升序）
      children_keys <- ls(node$children, sorted = TRUE)
      for (ch in children_keys) {
        child <- node$children$get(ch)
        out <- c(out, private$collect_strings_(child, paste0(prefix, ch)))
      }
      out
    }
  )
)
