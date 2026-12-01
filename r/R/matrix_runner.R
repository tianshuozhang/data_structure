# dslib R 矩阵 runner —— 读 spec/tests/*.json，对 R 六结构实现执行操作序列，
# 跑通「同一契约 + 同一矩阵」的 R 端跨语言一致性链路（开发文档 §4、FORMAT.md）。
#
# 教学定位（本文件是两部分教学素材，WP-R2 交付物；与 cpp/tests/matrix_runner.cpp
# 行为对齐——只参照行为语义，不搬 C++ 结构）：
#   1. 极简 JSON 解析器（json_parse）：递归下降解析的经典入门范例——只覆盖
#      矩阵白名单类型（FORMAT.md §2：整数/短字符串/布尔/null/同质数组/对象），
#      浮点在词法层直接拒绝（「解析器即规范」：矩阵格式禁止项由解析器兜底）。
#      R 无指针：位置推进用 cursor 环境 + substr 子串写法（详见 json_parse 注释）。
#   2. ADT 注册表 + case 执行器（matrix_* 系）：数据驱动测试——新 ADT 接入
#      = 注册表加一行工厂，runner 主体零改动（开发文档 §10 演进规则）。
#
# 行为契约（FORMAT.md，逐条对齐 C++ matrix_runner）：
#   - 启动对账：矩阵 spec_version 必须与实现 SPEC_ID（"dslib.<adt>@<version>"
#     的 @ 后数字）一致，不一致即整体失败（FORMAT.md §5）；
#   - 逐 op 分派：方法名 + 参数个数校验（词表封闭，个数不符即矩阵缺陷）；
#   - out 逐位精确比对：类型敏感（整数/字符串/布尔/null 分别判定——R 端注意
#     NULL 与 NA 的区分：矩阵 null 恒映射 R 的 NULL，解析器永远不会产生 NA，
#     identical() 对 kind 与载荷双重严格比对，天然区分 NULL 与任何 NA_*）。
#   - error case：断言「某 op 抛 stop() 且消息含 "dslib.<CODE>"」，不做任何
#     out 比对（FORMAT.md §4——区分「真的抛了错」与「返回值碰巧等于预期」）；
#   - assert_size / assert_items 保留词：runner 层实现，不进入实现公开 API
#     （00-naming §1.6），断言 op 的 result 恒记 null（FORMAT.md §3）；
#   - 失败累积：普通 case 内 out 逐位比对失败不中断本 case（状态仍有效，继续
#     收集后续失败——对齐 C++ 的 ADD_FAILURE 非致命语义）；case 级失败在矩阵
#     层累积，全部 case 跑完后一次性 stop() 汇总（一条错误消息给出全部定位）。
#
# 注册表六结构全量接入（WP-R2）：stack / seqlist / linklist / doublylinklist /
# queue / deque。
# M2 三结构接入（WP-M2-R）：string / sparsematrix / glist（注册键按矩阵 adt
# 名；string 的 R 类名是 Str——跨语言统一口径见 string_class.R 文件头注记）。
# M3 树族三结构接入（WP-M3-R）：binarytree / bst / heap + 树遍历保留断言词
# assert_preorder / assert_inorder / assert_postorder（FORMAT.md §3；遍历
# 算法在本 runner 的 tree_dfs_* 统一实现，实现类公开面不出现遍历方法名，
# 00-naming §1.6；观测走 R6 白盒通道，见 M3 工厂区头注）。
#
# 本文件只追加（演进规则 §10），不触碰六实现文件；本机无 R——语法按 DOD #5
# 人工自查（重点：R6 实例方法 $ 分派、stop() 消息、substr 循环推进边界）。

# runner 层错误（矩阵文件不可读 / 格式非法 / 词表外方法 / 参数个数不符）。
# 注意与 ADT 错误（"dslib.<CODE>"，spec/errors.json）区分：后者是被测实现的
# 行为（error case 的断言对象），前者是 runner 或矩阵自身的缺陷（直接判失败）。
# 自定义类 "dslib_matrix_runner" 供 error case 执行器区分「矩阵/词表缺陷」与
# 「实现抛的 ADT 异常」（对齐 C++ 的 RunnerError / std::exception 二分捕获）。
matrix_runner_fail <- function(...) {
  stop(
    structure(
      class = c("dslib_matrix_runner", "error", "condition"),
      list(message = paste0(..., collapse = ""), call = NULL)
    )
  )
}

# ============================================================================
# json 值构造（对照 C++ 版 json::Value 的工厂函数）——一个 R list 携带 kind
# 标签 + 各 kind 的载荷字段（「标签 + 全成员」的朴素表示，可读性优先）：
#   kind = "null" → 无载荷（v 恒 NULL）
#   kind = "bool" → v：TRUE / FALSE（R 用逻辑型承载 JSON 布尔）
#   kind = "int"  → v：R integer（JSON 整数域）
#   kind = "str"  → v：字符串
#   kind = "arr"  → a：R list（json 值的向量；list 承载异质元素）
#   kind = "obj"  → k：键的字符向量、a：对应值的 R list（键值平行，对照 C++
#                  vector<pair>；对象仅出现在矩阵文件结构层，不进值域比较）
# ============================================================================

json_value_null <- function() {
  list(kind = "null", v = NULL, a = NULL, k = NULL)
}

json_value_bool <- function(x) {
  list(kind = "bool", v = isTRUE(x), a = NULL, k = NULL)
}

json_value_int <- function(x) {
  list(kind = "int", v = as.integer(x), a = NULL, k = NULL)
}

json_value_str <- function(x) {
  list(kind = "str", v = x, a = NULL, k = NULL)
}

json_value_arr <- function(items) {
  list(kind = "arr", v = NULL, a = items, k = NULL)
}

json_value_obj <- function(keys, values) {
  list(kind = "obj", v = NULL, a = values, k = keys)
}

# R 标量 → json 值（观测实现返回值时的提升入口）。类型敏感：
#   NULL → "null"（矩阵 null 的 R 映射，FORMAT.md §2：R = NULL）；
#   逻辑型 → "bool"；数值（整值）→ "int"；字符型 → "str"。
# 词表外类型 fail closed（报矩阵级错误，不猜测转换）。
json_scalar_from_r <- function(x) {
  if (is.null(x)) {
    return(json_value_null())
  }
  if (is.logical(x)) {
    return(json_value_bool(x))
  }
  if (is.numeric(x)) {
    return(json_value_int(x))
  }
  if (is.character(x)) {
    return(json_value_str(x))
  }
  matrix_runner_fail("matrix runner: unsupported return type from ",
                     "implementation: ", typeof(x))
}

# json 值 → R 标量（op 实参的下沉入口）。六实现存储/比较的是**原始 R 标量**
# 而非 json 包装（对照 C++ 版直接以 json::Value 作元素类型——R 端不能照搬：
# list 与 list 的 == 在 R 是运行时错误，contains 会炸；且实现不认识 json
# 包装类型），故入参出参两端都需要这一层转换：
#   null → NULL；bool/int/str → v 原值。
json_scalar_to_r <- function(arg) {
  if (identical(arg$kind, "null")) {
    return(NULL)
  }
  if (identical(arg$kind, "bool") || identical(arg$kind, "int") ||
      identical(arg$kind, "str")) {
    return(arg$v)
  }
  matrix_runner_fail("matrix runner: op argument must be a scalar in the ",
                     "whitelist (FORMAT.md section 2), got kind: ", arg$kind)
}

# ============================================================================
# 极简 JSON 解析器（递归下降，矩阵白名单类型的子集）
# ============================================================================

# 解析一个完整 JSON 文本，返回根 json 值。
#
# R 无指针的位置推进写法（本解析器的教学要点）：
#   C++ 版用 pos_（size_t 下标）前移；R 的 <- 赋值在嵌套函数内只会创建**局部
#   副本**（外层位置纹丝不动——经典陷阱），而 <<- 又容易误伤。本库已有的教学
#   惯例是 environment 引用语义（linklist 用环境模拟结点），这里同理：cursor
#   是一个只含字段 pos 的环境，所有嵌套函数对 cursor$pos 的 <- 赋值都是**改
#   写同一份共享状态**（环境的字段赋值没有副本问题），恰好等价于 C++ 的指针
#   前移 pos_++。
#   「读 n 个字符」用 substr(text, pos, pos + n - 1L) 的子串写法；文本
#   text 与长度 n 全程只读。
json_parse <- function(text) {
  cursor <- new.env(parent = emptyenv())
  cursor$pos <- 1L  # 当前读取位置（1-based；越过 n 即到末尾，只前进不回退）

  n <- nchar(text)  # 文本长度缓存（推进边界判断用）

  fail <- function(...) {
    stop(
      sprintf("matrix json parse error at offset %d: %s", cursor$pos,
              paste0(..., collapse = "")),
      call. = FALSE
    )
  }

  # 安全前瞻（不消费）：已到末尾返回 ""（供「可能到结尾」的判断用）。
  peek_ch <- function() {
    if (cursor$pos > n) {
      return("")
    }
    substr(text, cursor$pos, cursor$pos)
  }

  # 严格前瞻（不消费）：已到末尾仍想要字符 = 格式错误。
  peek_or_fail <- function() {
    if (cursor$pos > n) {
      fail("unexpected end of input")
    }
    substr(text, cursor$pos, cursor$pos)
  }

  # 一位数字的判定（ASCII；矩阵文件全部为 ASCII——FORMAT.md 值编码表，
  # 字节级 substr 判定安全）。
  is_digit <- function(ch) {
    ch == "0" || ch == "1" || ch == "2" || ch == "3" || ch == "4" ||
      ch == "5" || ch == "6" || ch == "7" || ch == "8" || ch == "9"
  }

  # 空白跳过：逐字符判断 + 每轮 cursor$pos 前移一位（对照 C++ 的 ++pos_）。
  skip_ws <- function() {
    while (cursor$pos <= n) {
      ch <- substr(text, cursor$pos, cursor$pos)
      if (ch == " " || ch == "\t" || ch == "\n" || ch == "\r") {
        cursor$pos <- cursor$pos + 1L
      } else {
        break  # 非空白：定位成功即停（break 只跳出一层循环，恰是所需）
      }
    }
  }

  # 字面量匹配（null / true / false），不匹配即报错。substr 越过末尾自动
  # 截短成短串，与字面量必然不等——不会错读，只会按格式错误报错。
  expect_word <- function(word) {
    m <- nchar(word)
    if (substr(text, cursor$pos, cursor$pos + m - 1L) != word) {
      fail("invalid literal, expected '", word, "'")
    }
    cursor$pos <- cursor$pos + m  # 整词消费（一次推进 n 格）
  }

  # 文法入口：<value> := null | true | false | <int> | <string> | <array>
  #            | <object>（ECMA-404 的最小子集，按首字符分派）。
  parse_value <- function() {
    ch <- peek_or_fail()
    if (ch == "n") {
      expect_word("null")
      return(json_value_null())
    }
    if (ch == "t") {
      expect_word("true")
      return(json_value_bool(TRUE))
    }
    if (ch == "f") {
      expect_word("false")
      return(json_value_bool(FALSE))
    }
    if (ch == "\"") {
      return(json_value_str(parse_str()))
    }
    if (ch == "[") {
      return(parse_arr())
    }
    if (ch == "{") {
      return(parse_obj())
    }
    if (ch == "-" || is_digit(ch)) {
      return(parse_int())
    }
    fail("unexpected character '", ch, "'")
  }

  # 整数：可选负号 + 数字串。矩阵禁止浮点（FORMAT.md §2），故在词法层直接
  # 拒绝 '.'/'e'/'E'——「解析器即规范」，非法矩阵在这里就死掉而不是带病比对。
  # 数字串的回收：substr(text, start, pos - 1L)（左闭右开转 R 的双闭区间）。
  # as.integer 溢出返回 NA（矩阵整数域远小于 2^31）——按词法错误报告。
  parse_int <- function() {
    start <- cursor$pos
    if (peek_ch() == "-") {
      cursor$pos <- cursor$pos + 1L  # 消费负号
    }
    if (!is_digit(peek_ch())) {
      fail("digit expected")
    }
    while (is_digit(peek_ch())) {
      cursor$pos <- cursor$pos + 1L  # 消费一位数字
    }
    nxt <- peek_ch()
    if (nxt == "." || nxt == "e" || nxt == "E") {
      fail("floating-point numbers are not allowed in the matrix ",
           "(FORMAT.md section 2)")
    }
    digits <- substr(text, start, cursor$pos - 1L)
    value <- suppressWarnings(as.integer(digits))
    if (is.na(value)) {
      fail("integer '", digits, "' out of range")
    }
    json_value_int(value)
  }

  # 字符串：双引号包裹；仅支持 JSON 常见转义，\u 转义按白名单思维直接拒绝
  # （对照 C++ 版的 switch 白名单）。缓冲用字符向量逐个 c() 尾接，闭引号处
  # paste0 拼接返回。
  parse_str <- function() {
    cursor$pos <- cursor$pos + 1L  # 消费开引号
    out <- character(0)
    repeat {
      if (cursor$pos > n) {
        fail("unterminated string")
      }
      ch <- substr(text, cursor$pos, cursor$pos)
      cursor$pos <- cursor$pos + 1L
      if (ch == "\"") {
        return(paste0(out, collapse = ""))  # 闭引号：字符串结束
      }
      if (ch != "\\") {
        out <- c(out, ch)  # 普通字符直接收集
        next
      }
      if (cursor$pos > n) {
        fail("unterminated escape")
      }
      esc <- substr(text, cursor$pos, cursor$pos)
      cursor$pos <- cursor$pos + 1L
      if (esc == "\"") {
        out <- c(out, "\"")
      } else if (esc == "\\") {
        out <- c(out, "\\")
      } else if (esc == "/") {
        out <- c(out, "/")
      } else if (esc == "n") {
        out <- c(out, "\n")
      } else if (esc == "t") {
        out <- c(out, "\t")
      } else if (esc == "r") {
        out <- c(out, "\r")
      } else if (esc == "b") {
        out <- c(out, "\b")
      } else if (esc == "f") {
        out <- c(out, "\f")
      } else {
        fail("unsupported escape '\\", esc, "'")
      }
    }
  }

  # 数组：'[' (<value> (',' <value>)*)? ']'；空数组与尾随逗号（后者会被下一轮
  # parse_value 的 'unexpected character' 自然拒绝）都正确处理。
  parse_arr <- function() {
    cursor$pos <- cursor$pos + 1L  # 消费 '['
    elems <- list()
    skip_ws()
    if (peek_ch() == "]") {
      cursor$pos <- cursor$pos + 1L  # 空数组
      return(json_value_arr(elems))
    }
    repeat {
      skip_ws()
      elems <- c(elems, list(parse_value()))
      skip_ws()
      ch <- peek_or_fail()
      if (ch == "]") {
        cursor$pos <- cursor$pos + 1L
        return(json_value_arr(elems))
      }
      if (ch != ",") {
        fail("expected ',' or ']' inside array")
      }
      cursor$pos <- cursor$pos + 1L  # 消费 ','，进入下一元素
    }
  }

  # 对象：'{' (<string> ':' <value> (',' <string> ':' <value>)*)? '}'。
  # 对象只出现在矩阵文件结构层（文件头 / case 头），矩阵值域不含对象。
  # 键值平行存放（keys 字符向量 + values list），json_find 按名线性查。
  parse_obj <- function() {
    cursor$pos <- cursor$pos + 1L  # 消费 '{'
    keys <- character(0)
    values <- list()
    skip_ws()
    if (peek_ch() == "}") {
      cursor$pos <- cursor$pos + 1L  # 空对象
      return(json_value_obj(keys, values))
    }
    repeat {
      skip_ws()
      key <- parse_str()
      skip_ws()
      if (peek_or_fail() != ":") {
        fail("expected ':' after object key")
      }
      cursor$pos <- cursor$pos + 1L  # 消费 ':'
      skip_ws()
      values <- c(values, list(parse_value()))
      keys <- c(keys, key)
      skip_ws()
      ch <- peek_or_fail()
      if (ch == "}") {
        cursor$pos <- cursor$pos + 1L
        return(json_value_obj(keys, values))
      }
      if (ch != ",") {
        fail("expected ',' or '}' inside object")
      }
      cursor$pos <- cursor$pos + 1L  # 消费 ','，进入下一键值对
    }
  }

  # 入口：解析一个完整 JSON 值，并拒绝值尾部的多余字符。
  skip_ws()
  root <- parse_value()
  skip_ws()
  if (cursor$pos <= n) {
    fail("trailing characters after JSON value")
  }
  root
}

# 在对象里按键查找，找不到返回 NULL（调用方 is.null 判定给错误消息）。
# 键值平行数组：第一次命中即返回（矩阵文件键不重复）。
json_find <- function(object_value, key) {
  if (!identical(object_value$kind, "obj")) {
    return(NULL)
  }
  for (i in seq_along(object_value$k)) {
    if (identical(object_value$k[[i]], key)) {
      return(object_value$a[[i]])
    }
  }
  NULL
}

# 精确相等（FORMAT.md §2：数值一律精确 ==，矩阵不含浮点）。类型敏感：
# kind 不同即不等；标量用 identical（类型 + 值双重严格——integer 与 double、
# NULL 与 NA 天然区分）；数组递归比较。对象不参与矩阵值域比较（仅文件结构层）。
json_equal <- function(a, b) {
  if (!identical(a$kind, b$kind)) {
    return(FALSE)
  }
  if (identical(a$kind, "null")) {
    return(TRUE)
  }
  if (identical(a$kind, "bool") || identical(a$kind, "int") ||
      identical(a$kind, "str")) {
    return(identical(a$v, b$v))
  }
  if (identical(a$kind, "arr")) {
    if (length(a$a) != length(b$a)) {
      return(FALSE)
    }
    for (i in seq_along(a$a)) {
      if (!json_equal(a$a[[i]], b$a[[i]])) {
        return(FALSE)
      }
    }
    return(TRUE)
  }
  FALSE
}

# 诊断用文本化（仅给 testthat 失败消息定位用，不是完整 JSON 序列化）。
json_to_text <- function(v) {
  if (identical(v$kind, "null")) {
    return("null")
  }
  if (identical(v$kind, "bool")) {
    return(if (isTRUE(v$v)) "true" else "false")
  }
  if (identical(v$kind, "int")) {
    return(format(v$v))
  }
  if (identical(v$kind, "str")) {
    return(paste0("\"", v$v, "\""))
  }
  if (identical(v$kind, "arr")) {
    parts <- character(0)
    for (i in seq_along(v$a)) {
      parts <- c(parts, json_to_text(v$a[[i]]))
    }
    return(paste0("[", paste0(parts, collapse = ", "), "]"))
  }
  "{...}"  # 对象仅出现在文件结构层，不进失败消息
}

# ============================================================================
# matrix 层 —— ADT 注册表 + case 执行器（行为对齐 cpp matrix_runner）
# ============================================================================

# 参数个数校验（词表封闭：方法签名由契约定死，个数不符即矩阵缺陷）。
matrix_require_args <- function(method, args, m) {
  if (length(args) != m) {
    matrix_runner_fail("op '", method, "': expected ", m,
                       " argument(s), got ", length(args))
  }
}

# —— 六结构的会话工厂 ——
# 每个 case 调用一次工厂：构造全新实例（case 之间状态独立）+ 返回观测入口。
# session 是普通 R list，闭包持有 R6 实例的引用（environment 引用语义——
# 与 linklist 用环境模拟结点同一机制，实例状态在闭包间共享）：
#   spec_id：实现声明的 SPEC_ID（"$SPEC_ID" active binding，**无括号**——
#            R6 的 active binding 是属性不是方法，这是 R 端分派差异点）；
#   size()：assert_size 的观测入口；
#   items()：assert_items 的观测入口（规范顺序快照，各契约 §5 的迭代顺序），
#            返回「json 值的 list」（已逐元素包装，比对走 json_equal）；
#   call(method, args)：方法分派入口（R6 实例方法 $ 分派；void 操作返回
#            json null——FORMAT.md §1；实现抛的 stop() 原样向上传播，由
#            case 执行器断言）。
# 实参转换：矩阵 op 实参是 json 值，六实现吃原始 R 标量——入端
# json_scalar_to_r 下沉，出端 json_scalar_from_r 提升（见两函数注释）。
# 下标参数直接取 $v（对齐 C++ 版裸取 int_v：词表保证实参为整数；畸形矩阵
# 由实现自身的 INVALID 前置检查兜底）。

# stack 会话工厂（契约 stack.md §4 六方法 / §5 规范顺序 = 栈底→栈顶）。
# 快照：clone 深拷贝副本逐次 pop 得到 栈顶→栈底，逆序装填即规范顺序
# （R6 引用语义下必须显式 clone——副本消耗不影响原栈，契约 §3 R 条目）。
make_stack_session <- function() {
  s <- Stack$new()
  list(
    spec_id = s$SPEC_ID,
    size = function() s$size(),
    items = function() {
      tmp <- s$clone()
      n <- tmp$size()
      out <- vector("list", length = n)
      if (n > 0) {
        for (k in seq_len(n)) {
          out[[n - k + 1L]] <- json_scalar_from_r(tmp$pop())
        }
      }
      out
    },
    call = function(method, args) {
      if (identical(method, "push")) {
        matrix_require_args(method, args, 1L)
        s$push(json_scalar_to_r(args[[1]]))
        return(json_value_null())  # void 操作 result 恒 null（FORMAT.md §1）
      }
      if (identical(method, "pop")) {
        matrix_require_args(method, args, 0L)
        return(json_scalar_from_r(s$pop()))  # 返回被移除元素（FORMAT.md §1）
      }
      if (identical(method, "top")) {
        matrix_require_args(method, args, 0L)
        return(json_scalar_from_r(s$top()))
      }
      if (identical(method, "size")) {
        matrix_require_args(method, args, 0L)
        return(json_value_int(s$size()))
      }
      if (identical(method, "empty")) {
        matrix_require_args(method, args, 0L)
        return(json_value_bool(s$empty()))
      }
      if (identical(method, "clear")) {
        matrix_require_args(method, args, 0L)
        s$clear()
        return(json_value_null())
      }
      matrix_runner_fail("stack: method '", method,
                         "' is not in the matrix word list")
    }
  )
}

# ---- 线性表三结构共用分派说明（写一次，三个工厂共用）----
# 方法集与各契约 §4 一一对应（get_at/set_at/insert_at/remove_at 带下标参数；
# contains 带元素参数；其余无参）。R 三实现的下标前置检查一致：负数抛
# INVALID、越界抛 BOUNDS——与 doublylinklist.json 仅在 insert_at 出现负下标
# error case 的分布一致（对照 C++ 版三结构签名差异说明，R 端签名统一无回绕）。
# 快照：get_at 只读观测（快照不消耗状态，对照 stack 的 clone+pop 写法）。

# seqlist 会话工厂（契约 seqlist.md §4 九方法 / §5 规范顺序 = 下标正序）。
make_seqlist_session <- function() {
  s <- SeqList$new()
  list(
    spec_id = s$SPEC_ID,
    size = function() s$size(),
    items = function() {
      n <- s$size()
      out <- vector("list", length = n)
      for (i in seq_len(n)) {
        out[[i]] <- json_scalar_from_r(s$get_at(i - 1L))
      }
      out
    },
    call = function(method, args) {
      if (identical(method, "get_at")) {
        matrix_require_args(method, args, 1L)
        return(json_scalar_from_r(s$get_at(args[[1]]$v)))
      }
      if (identical(method, "set_at")) {
        matrix_require_args(method, args, 2L)
        s$set_at(args[[1]]$v, json_scalar_to_r(args[[2]]))
        return(json_value_null())
      }
      if (identical(method, "insert_at")) {
        matrix_require_args(method, args, 2L)
        s$insert_at(args[[1]]$v, json_scalar_to_r(args[[2]]))
        return(json_value_null())
      }
      if (identical(method, "remove_at")) {
        matrix_require_args(method, args, 1L)
        return(json_scalar_from_r(s$remove_at(args[[1]]$v)))
      }
      if (identical(method, "append")) {
        matrix_require_args(method, args, 1L)
        s$append(json_scalar_to_r(args[[1]]))
        return(json_value_null())
      }
      if (identical(method, "contains")) {
        matrix_require_args(method, args, 1L)
        return(json_value_bool(s$contains(json_scalar_to_r(args[[1]]))))
      }
      if (identical(method, "size")) {
        matrix_require_args(method, args, 0L)
        return(json_value_int(s$size()))
      }
      if (identical(method, "empty")) {
        matrix_require_args(method, args, 0L)
        return(json_value_bool(s$empty()))
      }
      if (identical(method, "clear")) {
        matrix_require_args(method, args, 0L)
        s$clear()
        return(json_value_null())
      }
      matrix_runner_fail("seqlist: method '", method,
                         "' is not in the matrix word list")
    }
  )
}

# linklist 会话工厂（契约 linklist.md §4 九方法 / §5 规范顺序 = 下标正序）。
# 快照与分派结构与 seqlist 同（行为对契约而非实现：两实现 get_at 均只读）。
make_linklist_session <- function() {
  s <- LinkList$new()
  list(
    spec_id = s$SPEC_ID,
    size = function() s$size(),
    items = function() {
      n <- s$size()
      out <- vector("list", length = n)
      for (i in seq_len(n)) {
        out[[i]] <- json_scalar_from_r(s$get_at(i - 1L))
      }
      out
    },
    call = function(method, args) {
      if (identical(method, "get_at")) {
        matrix_require_args(method, args, 1L)
        return(json_scalar_from_r(s$get_at(args[[1]]$v)))
      }
      if (identical(method, "set_at")) {
        matrix_require_args(method, args, 2L)
        s$set_at(args[[1]]$v, json_scalar_to_r(args[[2]]))
        return(json_value_null())
      }
      if (identical(method, "insert_at")) {
        matrix_require_args(method, args, 2L)
        s$insert_at(args[[1]]$v, json_scalar_to_r(args[[2]]))
        return(json_value_null())
      }
      if (identical(method, "remove_at")) {
        matrix_require_args(method, args, 1L)
        return(json_scalar_from_r(s$remove_at(args[[1]]$v)))
      }
      if (identical(method, "append")) {
        matrix_require_args(method, args, 1L)
        s$append(json_scalar_to_r(args[[1]]))
        return(json_value_null())
      }
      if (identical(method, "contains")) {
        matrix_require_args(method, args, 1L)
        return(json_value_bool(s$contains(json_scalar_to_r(args[[1]]))))
      }
      if (identical(method, "size")) {
        matrix_require_args(method, args, 0L)
        return(json_value_int(s$size()))
      }
      if (identical(method, "empty")) {
        matrix_require_args(method, args, 0L)
        return(json_value_bool(s$empty()))
      }
      if (identical(method, "clear")) {
        matrix_require_args(method, args, 0L)
        s$clear()
        return(json_value_null())
      }
      matrix_runner_fail("linklist: method '", method,
                         "' is not in the matrix word list")
    }
  )
}

# doublylinklist 会话工厂（契约 doublylinklist.md §4 九方法 / §5 头→尾正序）。
make_doublylinklist_session <- function() {
  s <- DoublyLinkList$new()
  list(
    spec_id = s$SPEC_ID,
    size = function() s$size(),
    items = function() {
      n <- s$size()
      out <- vector("list", length = n)
      for (i in seq_len(n)) {
        out[[i]] <- json_scalar_from_r(s$get_at(i - 1L))
      }
      out
    },
    call = function(method, args) {
      if (identical(method, "get_at")) {
        matrix_require_args(method, args, 1L)
        return(json_scalar_from_r(s$get_at(args[[1]]$v)))
      }
      if (identical(method, "set_at")) {
        matrix_require_args(method, args, 2L)
        s$set_at(args[[1]]$v, json_scalar_to_r(args[[2]]))
        return(json_value_null())
      }
      if (identical(method, "insert_at")) {
        matrix_require_args(method, args, 2L)
        s$insert_at(args[[1]]$v, json_scalar_to_r(args[[2]]))
        return(json_value_null())
      }
      if (identical(method, "remove_at")) {
        matrix_require_args(method, args, 1L)
        return(json_scalar_from_r(s$remove_at(args[[1]]$v)))
      }
      if (identical(method, "append")) {
        matrix_require_args(method, args, 1L)
        s$append(json_scalar_to_r(args[[1]]))
        return(json_value_null())
      }
      if (identical(method, "contains")) {
        matrix_require_args(method, args, 1L)
        return(json_value_bool(s$contains(json_scalar_to_r(args[[1]]))))
      }
      if (identical(method, "size")) {
        matrix_require_args(method, args, 0L)
        return(json_value_int(s$size()))
      }
      if (identical(method, "empty")) {
        matrix_require_args(method, args, 0L)
        return(json_value_bool(s$empty()))
      }
      if (identical(method, "clear")) {
        matrix_require_args(method, args, 0L)
        s$clear()
        return(json_value_null())
      }
      matrix_runner_fail("doublylinklist: method '", method,
                         "' is not in the matrix word list")
    }
  )
}

# queue 会话工厂（契约 queue.md §4 六方法 / §5 规范顺序 = 队头→队尾）。
# 快照：clone 副本逐次 dequeue，出队序恰是队头→队尾（消耗型结构无只读
# 遍历，深拷贝副本上出队不影响原队列——对照 stack 工厂）。
make_queue_session <- function() {
  s <- Queue$new()
  list(
    spec_id = s$SPEC_ID,
    size = function() s$size(),
    items = function() {
      tmp <- s$clone()
      out <- list()
      repeat {
        if (tmp$size() == 0L) {
          break
        }
        out <- c(out, list(json_scalar_from_r(tmp$dequeue())))
      }
      out
    },
    call = function(method, args) {
      if (identical(method, "enqueue")) {
        matrix_require_args(method, args, 1L)
        s$enqueue(json_scalar_to_r(args[[1]]))
        return(json_value_null())
      }
      if (identical(method, "dequeue")) {
        matrix_require_args(method, args, 0L)
        return(json_scalar_from_r(s$dequeue()))  # 返回被移除元素
      }
      if (identical(method, "front")) {
        matrix_require_args(method, args, 0L)
        return(json_scalar_from_r(s$front()))
      }
      if (identical(method, "size")) {
        matrix_require_args(method, args, 0L)
        return(json_value_int(s$size()))
      }
      if (identical(method, "empty")) {
        matrix_require_args(method, args, 0L)
        return(json_value_bool(s$empty()))
      }
      if (identical(method, "clear")) {
        matrix_require_args(method, args, 0L)
        s$clear()
        return(json_value_null())
      }
      matrix_runner_fail("queue: method '", method,
                         "' is not in the matrix word list")
    }
  )
}

# deque 会话工厂（契约 deque.md §4 七方法：无 front/back 只读观测，两端
# 观测由 pop 返回值承载 / §5 规范顺序 = 头→尾）。快照：clone 副本逐次
# pop_front，头出序恰是头→尾。
make_deque_session <- function() {
  s <- Deque$new()
  list(
    spec_id = s$SPEC_ID,
    size = function() s$size(),
    items = function() {
      tmp <- s$clone()
      out <- list()
      repeat {
        if (tmp$size() == 0L) {
          break
        }
        out <- c(out, list(json_scalar_from_r(tmp$pop_front())))
      }
      out
    },
    call = function(method, args) {
      if (identical(method, "push_front")) {
        matrix_require_args(method, args, 1L)
        s$push_front(json_scalar_to_r(args[[1]]))
        return(json_value_null())
      }
      if (identical(method, "push_back")) {
        matrix_require_args(method, args, 1L)
        s$push_back(json_scalar_to_r(args[[1]]))
        return(json_value_null())
      }
      if (identical(method, "pop_front")) {
        matrix_require_args(method, args, 0L)
        return(json_scalar_from_r(s$pop_front()))  # 返回被移除元素
      }
      if (identical(method, "pop_back")) {
        matrix_require_args(method, args, 0L)
        return(json_scalar_from_r(s$pop_back()))  # 返回被移除元素
      }
      if (identical(method, "size")) {
        matrix_require_args(method, args, 0L)
        return(json_value_int(s$size()))
      }
      if (identical(method, "empty")) {
        matrix_require_args(method, args, 0L)
        return(json_value_bool(s$empty()))
      }
      if (identical(method, "clear")) {
        matrix_require_args(method, args, 0L)
        s$clear()
        return(json_value_null())
      }
      matrix_runner_fail("deque: method '", method,
                         "' is not in the matrix word list")
    }
  )
}

# ---- M2 三结构会话工厂（WP-M2-R，插入 deque 工厂之后 / 注册表之前）----

# string 会话工厂（契约 string.md §4 九方法 / §5 规范顺序 = 字符正序）。
# 实现类是 Str（R 端类名跨语言统一口径，见 string_class.R 文件头注记；
# 注册键仍按矩阵 adt 名 "string"）。字符元素：矩阵值域内即长度 1 的短字符串
# ——与 Str 的 character 向量载体逐位一一对应，出端 json_scalar_from_r
# 直接包装为 "str"（天然单字符），入端 json_scalar_to_r 下沉为 R 标量后由
# 实现自身的 check_char（一元一字符）兜底校验。
# 快照：get_at 只读观测（对照 seqlist 工厂的只读快照写法）。
make_string_session <- function() {
  s <- Str$new()
  list(
    spec_id = s$SPEC_ID,
    size = function() s$size(),
    items = function() {
      n <- s$size()
      out <- vector("list", length = n)
      for (i in seq_len(n)) {
        out[[i]] <- json_scalar_from_r(s$get_at(i - 1L))
      }
      out
    },
    call = function(method, args) {
      if (identical(method, "get_at")) {
        matrix_require_args(method, args, 1L)
        return(json_scalar_from_r(s$get_at(args[[1]]$v)))
      }
      if (identical(method, "set_at")) {
        matrix_require_args(method, args, 2L)
        s$set_at(args[[1]]$v, json_scalar_to_r(args[[2]]))
        return(json_value_null())
      }
      if (identical(method, "insert_at")) {
        matrix_require_args(method, args, 2L)
        s$insert_at(args[[1]]$v, json_scalar_to_r(args[[2]]))
        return(json_value_null())
      }
      if (identical(method, "remove_at")) {
        matrix_require_args(method, args, 1L)
        return(json_scalar_from_r(s$remove_at(args[[1]]$v)))
      }
      if (identical(method, "append")) {
        matrix_require_args(method, args, 1L)
        s$append(json_scalar_to_r(args[[1]]))
        return(json_value_null())
      }
      if (identical(method, "contains")) {
        matrix_require_args(method, args, 1L)
        return(json_value_bool(s$contains(json_scalar_to_r(args[[1]]))))
      }
      if (identical(method, "size")) {
        matrix_require_args(method, args, 0L)
        return(json_value_int(s$size()))
      }
      if (identical(method, "empty")) {
        matrix_require_args(method, args, 0L)
        return(json_value_bool(s$empty()))
      }
      if (identical(method, "clear")) {
        matrix_require_args(method, args, 0L)
        s$clear()
        return(json_value_null())
      }
      matrix_runner_fail("string: method '", method,
                         "' is not in the matrix word list")
    }
  )
}

# sparsematrix 会话工厂（契约 sparsematrix.md §4 九方法（一维展开下标）/
# §5 规范顺序 = 三元组 (row, col) 字典序严格递增）。
# 三元组的 json 形态转换（本工厂的核心差异点，任务单 DOD #4）：
#   入端——矩阵 op 实参是 [row, col, value] 同质整数数组（kind = "arr"），
#   实现 SparseMatrix 吃长度 3 的 integer 向量 c(row, col, value)，故入端
#   转换 arr → integer 向量（元素取 $v、as.integer 提升、长度校验 3——
#   长度非 3 的畸形实参交由实现 check_triple 的 INVALID 兜底，词表与
#   矩阵缺陷的边界由实现层统一）；
#   出端——get_at/remove_at 返回 c(row, col, value)，矩阵比对形态是
#   [[r, c, v], ...] 的 json arr，故出端转换 integer 向量 → json arr
#   （逐元素 json_value_int 包装，三元组_to_json）；
#   items() 快照——assert_items 比对 [[row,col,value],...] 数组形态：
#   每项三元组经三元组_to_json 包装后装填（json_value_arr 嵌套）。
# contains 的实参同入端转换（三元组谓词查找）。
make_sparsematrix_session <- function() {
  s <- SparseMatrix$new()
  triple_from_json <- function(arg) {
    if (!identical(arg$kind, "arr") || length(arg$a) != 3L) {
      matrix_runner_fail("sparsematrix: triple argument must be a ",
                         "3-element integer array [row, col, value]")
    }
    c(as.integer(arg$a[[1]]$v), as.integer(arg$a[[2]]$v),
      as.integer(arg$a[[3]]$v))
  }
  triple_to_json <- function(t) {
    json_value_arr(list(
      json_value_int(t[1L]),
      json_value_int(t[2L]),
      json_value_int(t[3L])
    ))
  }
  list(
    spec_id = s$SPEC_ID,
    size = function() s$size(),
    items = function() {
      n <- s$size()
      out <- vector("list", length = n)
      for (i in seq_len(n)) {
        out[[i]] <- triple_to_json(s$get_at(i - 1L))
      }
      out
    },
    call = function(method, args) {
      if (identical(method, "get_at")) {
        matrix_require_args(method, args, 1L)
        return(triple_to_json(s$get_at(args[[1]]$v)))
      }
      if (identical(method, "set_at")) {
        matrix_require_args(method, args, 2L)
        s$set_at(args[[1]]$v, triple_from_json(args[[2]]))
        return(json_value_null())
      }
      if (identical(method, "insert_at")) {
        matrix_require_args(method, args, 2L)
        s$insert_at(args[[1]]$v, triple_from_json(args[[2]]))
        return(json_value_null())
      }
      if (identical(method, "remove_at")) {
        matrix_require_args(method, args, 1L)
        return(triple_to_json(s$remove_at(args[[1]]$v)))
      }
      if (identical(method, "append")) {
        matrix_require_args(method, args, 1L)
        s$append(triple_from_json(args[[1]]))
        return(json_value_null())
      }
      if (identical(method, "contains")) {
        matrix_require_args(method, args, 1L)
        return(json_value_bool(s$contains(triple_from_json(args[[1]]))))
      }
      if (identical(method, "size")) {
        matrix_require_args(method, args, 0L)
        return(json_value_int(s$size()))
      }
      if (identical(method, "empty")) {
        matrix_require_args(method, args, 0L)
        return(json_value_bool(s$empty()))
      }
      if (identical(method, "clear")) {
        matrix_require_args(method, args, 0L)
        s$clear()
        return(json_value_null())
      }
      matrix_runner_fail("sparsematrix: method '", method,
                         "' is not in the matrix word list")
    }
  )
}

# glist 会话工厂（契约 glist.md §4 九方法（顶层）+ §4 补充约定：矩阵 ops 的
# 元素参数仅允许整数原子 / §5 规范顺序 = 顶层下标正序）。
# 矩阵值域不含对象（FORMAT.md §2）——本版矩阵只覆盖纯原子顶层（契约 §7：
# 嵌套 case 属 runner 深度观测扩展后的增强项），故：
#   入端——append/set_at/insert_at/contains 的元素实参只可能是整数标量
#   （json_scalar_to_r 下沉，与六结构同构；实现 check_element 兜底拒绝
#   任何非法形态）；
#   出端——get_at/remove_at 顶层纯原子场景下返回整数标量（json_scalar_from_r
#   提升即够；若返回子表（矩阵外的用例）则 json_scalar_from_r 按词表外
#   类型 fail closed 报矩阵级错误——对齐「子表不进入矩阵值域」的裁剪）。
# 快照：assert_items 只比对纯原子顶层（json int 数组）；含子表的混合快照
# 不进入矩阵比对（契约 §5），items() 在矩阵场景下恒为纯原子。
make_glist_session <- function() {
  s <- GList$new()
  list(
    spec_id = s$SPEC_ID,
    size = function() s$size(),
    items = function() {
      n <- s$size()
      out <- vector("list", length = n)
      for (i in seq_len(n)) {
        out[[i]] <- json_scalar_from_r(s$get_at(i - 1L))
      }
      out
    },
    call = function(method, args) {
      if (identical(method, "get_at")) {
        matrix_require_args(method, args, 1L)
        return(json_scalar_from_r(s$get_at(args[[1]]$v)))
      }
      if (identical(method, "set_at")) {
        matrix_require_args(method, args, 2L)
        s$set_at(args[[1]]$v, json_scalar_to_r(args[[2]]))
        return(json_value_null())
      }
      if (identical(method, "insert_at")) {
        matrix_require_args(method, args, 2L)
        s$insert_at(args[[1]]$v, json_scalar_to_r(args[[2]]))
        return(json_value_null())
      }
      if (identical(method, "remove_at")) {
        matrix_require_args(method, args, 1L)
        return(json_scalar_from_r(s$remove_at(args[[1]]$v)))
      }
      if (identical(method, "append")) {
        matrix_require_args(method, args, 1L)
        s$append(json_scalar_to_r(args[[1]]))
        return(json_value_null())
      }
      if (identical(method, "contains")) {
        matrix_require_args(method, args, 1L)
        return(json_value_bool(s$contains(json_scalar_to_r(args[[1]]))))
      }
      if (identical(method, "size")) {
        matrix_require_args(method, args, 0L)
        return(json_value_int(s$size()))
      }
      if (identical(method, "empty")) {
        matrix_require_args(method, args, 0L)
        return(json_value_bool(s$empty()))
      }
      if (identical(method, "clear")) {
        matrix_require_args(method, args, 0L)
        s$clear()
        return(json_value_null())
      }
      matrix_runner_fail("glist: method '", method,
                         "' is not in the matrix word list")
    }
  )
}

# ---- M3 树族三结构会话工厂（WP-M3-R，插入 glist 工厂之后 / 注册表之前）----
#
# 树遍历保留断言词（FORMAT.md §3：assert_preorder / assert_inorder /
# assert_postorder 由**各 runner 统一实现**，不进入实现公开 API——
# 00-naming §1.6）。R 端的两个通道问题与解法：
#   1. 遍历算法放 runner（本区两个 tree_dfs_* 函数，全部树结构共享），
#      实现类不写任何遍历方法（契约 §5：遍历观测不走公开 API）；
#   2. 观测入口：树形态在实现实例的 private 载体里（binarytree/heap 的
#      items_ / bst 的 root_），R6 的 private 仅类内可见——白盒观测走
#      R6 官方记载的 `obj$.__enclos_env__$private` 通道（R6 FAQ
#      "Accessing private members"；testthat 白盒测试的常规做法），
#      会话工厂闭包经此取**只读快照**后交 tree_dfs_* 递归，不改任何
#      内部状态（FORMAT.md §3：断言 op 只读观测）。

# 完全二叉树数组载体的深度优先遍历（binarytree / heap 共用）：
# items 为层序（数组顺序）快照，i 为 0-based 位序（孩子 2i+1/2i+2——
# 教材 1-based 的 0-based 换算，各契约 §1；R 的 [[i+1]] 承载换算收口在此）。
# order = "preorder"（根左右）/ "inorder"（左根右）/ "postorder"（左右根）。
tree_dfs_array <- function(items, i, order) {
  n <- length(items)
  if (i >= n) {
    return(list())  # 越界即空子树（完全树无洞，位序即存在性）
  }
  left <- tree_dfs_array(items, 2L * i + 1L, order)
  right <- tree_dfs_array(items, 2L * i + 2L, order)
  root <- list(items[[i + 1L]])
  if (identical(order, "preorder")) {
    return(c(root, left, right))
  }
  if (identical(order, "inorder")) {
    return(c(left, root, right))
  }
  c(left, right, root)  # postorder
}

# 二叉链表结点载体的深度优先遍历（bst 用）：node 为实现内部的环境结点
#（key / left / right，NULL = 空子树），order 语义同上。
tree_dfs_node <- function(node, order) {
  if (is.null(node)) {
    return(list())
  }
  left <- tree_dfs_node(node$left, order)
  right <- tree_dfs_node(node$right, order)
  root <- list(node$key)
  if (identical(order, "preorder")) {
    return(c(root, left, right))
  }
  if (identical(order, "inorder")) {
    return(c(left, root, right))
  }
  c(left, right, root)  # postorder
}

# binarytree 会话工厂（契约 binarytree.md §4 六方法 / §5 规范顺序 = 层序，
# 即数组顺序本身）。insert = 层序补位、erase = 层序首命中 + 末结点填补，
# 全部由实现内部载体语义承载；快照 = items_ 正序（只读）。
make_binarytree_session <- function() {
  s <- BinaryTree$new()
  raw_items <- function() s$.__enclos_env__$private$items_
  wrap <- function(raw) {
    out <- vector("list", length = length(raw))
    for (i in seq_along(raw)) {
      out[[i]] <- json_scalar_from_r(raw[[i]])
    }
    out
  }
  list(
    spec_id = s$SPEC_ID,
    size = function() s$size(),
    items = function() wrap(raw_items()),
    traverse = function(order) wrap(tree_dfs_array(raw_items(), 0L, order)),
    call = function(method, args) {
      if (identical(method, "insert")) {
        matrix_require_args(method, args, 1L)
        s$insert(json_scalar_to_r(args[[1]]))
        return(json_value_null())
      }
      if (identical(method, "erase")) {
        matrix_require_args(method, args, 1L)
        s$erase(json_scalar_to_r(args[[1]]))
        return(json_value_null())
      }
      if (identical(method, "contains")) {
        matrix_require_args(method, args, 1L)
        return(json_value_bool(s$contains(json_scalar_to_r(args[[1]]))))
      }
      if (identical(method, "size")) {
        matrix_require_args(method, args, 0L)
        return(json_value_int(s$size()))
      }
      if (identical(method, "empty")) {
        matrix_require_args(method, args, 0L)
        return(json_value_bool(s$empty()))
      }
      if (identical(method, "clear")) {
        matrix_require_args(method, args, 0L)
        s$clear()
        return(json_value_null())
      }
      matrix_runner_fail("binarytree: method '", method,
                         "' is not in the matrix word list")
    }
  )
}

# bst 会话工厂（契约 bst.md §4 九方法 / §5 规范顺序 = 中序，即有序键序列
# ——assert_items 与 assert_inorder 在本结构下语义一致）。
# 快照/遍历 = root_ 结点递归（tree_dfs_node，白盒只读通道见本区头注）。
make_bst_session <- function() {
  s <- BST$new()
  raw_dfs <- function(order) {
    tree_dfs_node(s$.__enclos_env__$private$root_, order)
  }
  wrap <- function(raw) {
    out <- vector("list", length = length(raw))
    for (i in seq_along(raw)) {
      out[[i]] <- json_scalar_from_r(raw[[i]])
    }
    out
  }
  list(
    spec_id = s$SPEC_ID,
    size = function() s$size(),
    items = function() wrap(raw_dfs("inorder")),
    traverse = function(order) wrap(raw_dfs(order)),
    call = function(method, args) {
      if (identical(method, "insert")) {
        matrix_require_args(method, args, 1L)
        s$insert(json_scalar_to_r(args[[1]]))
        return(json_value_null())
      }
      if (identical(method, "erase")) {
        matrix_require_args(method, args, 1L)
        s$erase(json_scalar_to_r(args[[1]]))
        return(json_value_null())
      }
      if (identical(method, "find")) {
        matrix_require_args(method, args, 1L)
        return(json_scalar_from_r(s$find(json_scalar_to_r(args[[1]]))))
      }
      if (identical(method, "contains")) {
        matrix_require_args(method, args, 1L)
        return(json_value_bool(s$contains(json_scalar_to_r(args[[1]]))))
      }
      if (identical(method, "min")) {
        matrix_require_args(method, args, 0L)
        return(json_scalar_from_r(s$min()))
      }
      if (identical(method, "max")) {
        matrix_require_args(method, args, 0L)
        return(json_scalar_from_r(s$max()))
      }
      if (identical(method, "size")) {
        matrix_require_args(method, args, 0L)
        return(json_value_int(s$size()))
      }
      if (identical(method, "empty")) {
        matrix_require_args(method, args, 0L)
        return(json_value_bool(s$empty()))
      }
      if (identical(method, "clear")) {
        matrix_require_args(method, args, 0L)
        s$clear()
        return(json_value_null())
      }
      matrix_runner_fail("bst: method '", method,
                         "' is not in the matrix word list")
    }
  )
}

# heap 会话工厂（契约 heap.md §4 七方法 / §5 规范顺序 = 层序 = 数组顺序，
# 快照即内部数组本身）。min = 堆顶只读观测（erase(堆顶值) 即删堆顶场景）。
make_heap_session <- function() {
  s <- Heap$new()
  raw_items <- function() s$.__enclos_env__$private$items_
  wrap <- function(raw) {
    out <- vector("list", length = length(raw))
    for (i in seq_along(raw)) {
      out[[i]] <- json_scalar_from_r(raw[[i]])
    }
    out
  }
  list(
    spec_id = s$SPEC_ID,
    size = function() s$size(),
    items = function() wrap(raw_items()),
    traverse = function(order) wrap(tree_dfs_array(raw_items(), 0L, order)),
    call = function(method, args) {
      if (identical(method, "insert")) {
        matrix_require_args(method, args, 1L)
        s$insert(json_scalar_to_r(args[[1]]))
        return(json_value_null())
      }
      if (identical(method, "erase")) {
        matrix_require_args(method, args, 1L)
        s$erase(json_scalar_to_r(args[[1]]))
        return(json_value_null())
      }
      if (identical(method, "contains")) {
        matrix_require_args(method, args, 1L)
        return(json_value_bool(s$contains(json_scalar_to_r(args[[1]]))))
      }
      if (identical(method, "min")) {
        matrix_require_args(method, args, 0L)
        return(json_scalar_from_r(s$min()))
      }
      if (identical(method, "size")) {
        matrix_require_args(method, args, 0L)
        return(json_value_int(s$size()))
      }
      if (identical(method, "empty")) {
        matrix_require_args(method, args, 0L)
        return(json_value_bool(s$empty()))
      }
      if (identical(method, "clear")) {
        matrix_require_args(method, args, 0L)
        s$clear()
        return(json_value_null())
      }
      matrix_runner_fail("heap: method '", method,
                         "' is not in the matrix word list")
    }
  )
}

# ---- M3 次批三结构会话工厂（WP-LANE-R-M3b）----
# avl / rbtree / huffman 三结构会话工厂。三结构均为二叉链表结点载体
#（avl/rbtree 的 root_ 含 key/left/right[/color/parent/height]；
# huffman 的 forest_[[1]] 含 key/left/right/is_leaf/seq），遍历观测走
# tree_dfs_node（结点环境递归，bst 工厂已用——字段名 key/left/right 一致，
# duck-typed 适用）。huffman 的规范顺序为层序（契约 §5），本结构非完全
# 二叉树、层序须 BFS——本 runner 的 tree_dfs_node 不适用层序；huffman
# 会话的 items() 走独立的 BFS 实现（tree_bfs_node，本区新增）。

# 二叉链表结点的广度优先遍历（huffman 层序快照用）：node 为实现内部的
# 环境结点（key/left/right，NULL = 空子树）。R 的 BFS：队列用 list 尾进
# 头出（R 无 deque，朴素 list 即可——huffman 规模小，O(n) 出队可接受）。
tree_bfs_node <- function(root) {
  if (is.null(root)) {
    return(list())
  }
  out <- list()
  queue <- list(root)
  while (length(queue) > 0L) {
    node <- queue[[1L]]
    queue <- queue[-1L]
    out <- c(out, list(node$key))
    if (!is.null(node$left)) {
      queue <- c(queue, list(node$left))
    }
    if (!is.null(node$right)) {
      queue <- c(queue, list(node$right))
    }
  }
  out
}

# avl 会话工厂（契约 avl.md §4 九方法 / §5 规范顺序 = 中序，即有序键序列
# ——assert_items 与 assert_inorder 在本结构下语义一致）。
# 快照/遍历 = root_ 结点递归（tree_dfs_node，白盒只读通道同 bst）。
make_avl_session <- function() {
  s <- Avl$new()
  raw_dfs <- function(order) {
    tree_dfs_node(s$.__enclos_env__$private$root_, order)
  }
  wrap <- function(raw) {
    out <- vector("list", length = length(raw))
    for (i in seq_along(raw)) {
      out[[i]] <- json_scalar_from_r(raw[[i]])
    }
    out
  }
  list(
    spec_id = s$SPEC_ID,
    size = function() s$size(),
    items = function() wrap(raw_dfs("inorder")),
    traverse = function(order) wrap(raw_dfs(order)),
    call = function(method, args) {
      if (identical(method, "insert")) {
        matrix_require_args(method, args, 1L)
        s$insert(json_scalar_to_r(args[[1]]))
        return(json_value_null())
      }
      if (identical(method, "erase")) {
        matrix_require_args(method, args, 1L)
        s$erase(json_scalar_to_r(args[[1]]))
        return(json_value_null())
      }
      if (identical(method, "find")) {
        matrix_require_args(method, args, 1L)
        return(json_scalar_from_r(s$find(json_scalar_to_r(args[[1]]))))
      }
      if (identical(method, "contains")) {
        matrix_require_args(method, args, 1L)
        return(json_value_bool(s$contains(json_scalar_to_r(args[[1]]))))
      }
      if (identical(method, "min")) {
        matrix_require_args(method, args, 0L)
        return(json_scalar_from_r(s$min()))
      }
      if (identical(method, "max")) {
        matrix_require_args(method, args, 0L)
        return(json_scalar_from_r(s$max()))
      }
      if (identical(method, "size")) {
        matrix_require_args(method, args, 0L)
        return(json_value_int(s$size()))
      }
      if (identical(method, "empty")) {
        matrix_require_args(method, args, 0L)
        return(json_value_bool(s$empty()))
      }
      if (identical(method, "clear")) {
        matrix_require_args(method, args, 0L)
        s$clear()
        return(json_value_null())
      }
      matrix_runner_fail("avl: method '", method,
                         "' is not in the matrix word list")
    }
  )
}

# rbtree 会话工厂（契约 rbtree.md §4 九方法 / §5 规范顺序 = 中序）。
# 快照/遍历 = root_ 结点递归（tree_dfs_node，字段名 key/left/right 与
# bst 一致，duck-typed 适用）。
make_rbtree_session <- function() {
  s <- RbTree$new()
  raw_dfs <- function(order) {
    tree_dfs_node(s$.__enclos_env__$private$root_, order)
  }
  wrap <- function(raw) {
    out <- vector("list", length = length(raw))
    for (i in seq_along(raw)) {
      out[[i]] <- json_scalar_from_r(raw[[i]])
    }
    out
  }
  list(
    spec_id = s$SPEC_ID,
    size = function() s$size(),
    items = function() wrap(raw_dfs("inorder")),
    traverse = function(order) wrap(raw_dfs(order)),
    call = function(method, args) {
      if (identical(method, "insert")) {
        matrix_require_args(method, args, 1L)
        s$insert(json_scalar_to_r(args[[1]]))
        return(json_value_null())
      }
      if (identical(method, "erase")) {
        matrix_require_args(method, args, 1L)
        s$erase(json_scalar_to_r(args[[1]]))
        return(json_value_null())
      }
      if (identical(method, "find")) {
        matrix_require_args(method, args, 1L)
        return(json_scalar_from_r(s$find(json_scalar_to_r(args[[1]]))))
      }
      if (identical(method, "contains")) {
        matrix_require_args(method, args, 1L)
        return(json_value_bool(s$contains(json_scalar_to_r(args[[1]]))))
      }
      if (identical(method, "min")) {
        matrix_require_args(method, args, 0L)
        return(json_scalar_from_r(s$min()))
      }
      if (identical(method, "max")) {
        matrix_require_args(method, args, 0L)
        return(json_scalar_from_r(s$max()))
      }
      if (identical(method, "size")) {
        matrix_require_args(method, args, 0L)
        return(json_value_int(s$size()))
      }
      if (identical(method, "empty")) {
        matrix_require_args(method, args, 0L)
        return(json_value_bool(s$empty()))
      }
      if (identical(method, "clear")) {
        matrix_require_args(method, args, 0L)
        s$clear()
        return(json_value_null())
      }
      matrix_runner_fail("rbtree: method '", method,
                         "' is not in the matrix word list")
    }
  )
}

# huffman 会话工厂（契约 huffman.md §4 五方法（最小集）/ §5 规范顺序 =
# 层序，BFS——非完全二叉树，非 tree_dfs_array 口径）。快照/遍历：
#   items() = tree_bfs_node（层序，本区新增）；
#   traverse(order) = tree_dfs_node（先/中/后序，断言词用——字段名
#   key/left/right 一致，duck-typed 适用）。
# huffman 无 error case（无抛错方法，§4），工厂的 call 不捕获异常。
make_huffman_session <- function() {
  s <- Huffman$new()
  raw_root <- function() {
    forest <- s$.__enclos_env__$private$forest_
    if (length(forest) == 0L) {
      return(NULL)
    }
    forest[[1L]]
  }
  wrap <- function(raw) {
    out <- vector("list", length = length(raw))
    for (i in seq_along(raw)) {
      out[[i]] <- json_scalar_from_r(raw[[i]])
    }
    out
  }
  list(
    spec_id = s$SPEC_ID,
    size = function() s$size(),
    items = function() wrap(tree_bfs_node(raw_root())),
    traverse = function(order) wrap(tree_dfs_node(raw_root(), order)),
    call = function(method, args) {
      if (identical(method, "insert")) {
        matrix_require_args(method, args, 1L)
        s$insert(json_scalar_to_r(args[[1]]))
        return(json_value_null())
      }
      if (identical(method, "contains")) {
        matrix_require_args(method, args, 1L)
        return(json_value_bool(s$contains(json_scalar_to_r(args[[1]]))))
      }
      if (identical(method, "size")) {
        matrix_require_args(method, args, 0L)
        return(json_value_int(s$size()))
      }
      if (identical(method, "empty")) {
        matrix_require_args(method, args, 0L)
        return(json_value_bool(s$empty()))
      }
      if (identical(method, "clear")) {
        matrix_require_args(method, args, 0L)
        s$clear()
        return(json_value_null())
      }
      matrix_runner_fail("huffman: method '", method,
                         "' is not in the matrix word list")
    }
  )
}

# ---- M3 尾批 + M5 + M6 七结构会话工厂（WP-LANE-R-REMAINING）----
# unionfind / trie / hash / skiplist / bloomfilter / graph（六容器 R6 结构）+
# sorting（算法函数库，纯函数——非 R6 类，会话工厂特殊处理）。
# 六容器结构均无树遍历断言词（非树结构），不提供 session$traverse；
# assert_items 快照口径按各契约 §5（unionfind 升序 / trie 字典序 / hash 插入序 /
# skiplist 升序 / bloomfilter 恒空 [] / graph 顶点编号升序）。

# unionfind 会话工厂（契约 unionfind.md §4 六方法 / §5 规范顺序 = 元素值升序，
# 每元素对应其 find 根代表元——本版无 union，恒为元素值升序）。
# 快照：contains 只读观测，逐元素 find 返回根代表元。实现白盒通道取 parent_
# 映射的键集，按元素值升序排列，每元素取 find 返回值（本版 = 元素自身）。
make_unionfind_session <- function() {
  s <- UnionFind$new()
  list(
    spec_id = s$SPEC_ID,
    size = function() s$size(),
    items = function() {
      parent <- s$.__enclos_env__$private$parent_
      keys <- ls(parent, sorted = FALSE)
      if (length(keys) == 0L) {
        return(list())
      }
      vals <- integer(length(keys))
      for (i in seq_along(keys)) {
        vals[[i]] <- parent$get(keys[[i]])
      }
      vals_sorted <- sort(vals)
      out <- vector("list", length = length(vals_sorted))
      for (i in seq_along(vals_sorted)) {
        out[[i]] <- json_scalar_from_r(s$find(vals_sorted[[i]]))
      }
      out
    },
    call = function(method, args) {
      if (identical(method, "insert")) {
        matrix_require_args(method, args, 1L)
        s$insert(json_scalar_to_r(args[[1]]))
        return(json_value_null())
      }
      if (identical(method, "find")) {
        matrix_require_args(method, args, 1L)
        return(json_scalar_from_r(s$find(json_scalar_to_r(args[[1]]))))
      }
      if (identical(method, "contains")) {
        matrix_require_args(method, args, 1L)
        return(json_value_bool(s$contains(json_scalar_to_r(args[[1]]))))
      }
      if (identical(method, "size")) {
        matrix_require_args(method, args, 0L)
        return(json_value_int(s$size()))
      }
      if (identical(method, "empty")) {
        matrix_require_args(method, args, 0L)
        return(json_value_bool(s$empty()))
      }
      if (identical(method, "clear")) {
        matrix_require_args(method, args, 0L)
        s$clear()
        return(json_value_null())
      }
      matrix_runner_fail("unionfind: method '", method,
                         "' is not in the matrix word list")
    }
  )
}

# trie 会话工厂（契约 trie.md §4 六方法 / §5 规范顺序 = 字典序，深度优先
# 按子结点字符序 a-z 升序）。快照：调用实现的私有 collect_strings_ 收集
# 全部字符串（字典序），包装为 json str 数组。
make_trie_session <- function() {
  s <- Trie$new()
  list(
    spec_id = s$SPEC_ID,
    size = function() s$size(),
    items = function() {
      strings <- s$.__enclos_env__$private$collect_strings_(
        s$.__enclos_env__$private$root_, ""
      )
      out <- vector("list", length = length(strings))
      for (i in seq_along(strings)) {
        out[[i]] <- json_scalar_from_r(strings[[i]])
      }
      out
    },
    call = function(method, args) {
      if (identical(method, "insert")) {
        matrix_require_args(method, args, 1L)
        s$insert(json_scalar_to_r(args[[1]]))
        return(json_value_null())
      }
      if (identical(method, "find")) {
        matrix_require_args(method, args, 1L)
        return(json_scalar_from_r(s$find(json_scalar_to_r(args[[1]]))))
      }
      if (identical(method, "contains")) {
        matrix_require_args(method, args, 1L)
        return(json_value_bool(s$contains(json_scalar_to_r(args[[1]]))))
      }
      if (identical(method, "size")) {
        matrix_require_args(method, args, 0L)
        return(json_value_int(s$size()))
      }
      if (identical(method, "empty")) {
        matrix_require_args(method, args, 0L)
        return(json_value_bool(s$empty()))
      }
      if (identical(method, "clear")) {
        matrix_require_args(method, args, 0L)
        s$clear()
        return(json_value_null())
      }
      matrix_runner_fail("trie: method '", method,
                         "' is not in the matrix word list")
    }
  )
}

# hash 会话工厂（契约 hash.md §4 七方法 / §5 规范顺序 = 插入序）。
# 快照：实现白盒通道取 order_（插入序链表），逐键包装为 json int。
make_hash_session <- function() {
  s <- Hash$new()
  list(
    spec_id = s$SPEC_ID,
    size = function() s$size(),
    items = function() {
      order_list <- s$.__enclos_env__$private$order_
      out <- vector("list", length = length(order_list))
      for (i in seq_along(order_list)) {
        out[[i]] <- json_scalar_from_r(order_list[[i]])
      }
      out
    },
    call = function(method, args) {
      if (identical(method, "insert")) {
        matrix_require_args(method, args, 1L)
        s$insert(json_scalar_to_r(args[[1]]))
        return(json_value_null())
      }
      if (identical(method, "erase")) {
        matrix_require_args(method, args, 1L)
        s$erase(json_scalar_to_r(args[[1]]))
        return(json_value_null())
      }
      if (identical(method, "find")) {
        matrix_require_args(method, args, 1L)
        return(json_scalar_from_r(s$find(json_scalar_to_r(args[[1]]))))
      }
      if (identical(method, "contains")) {
        matrix_require_args(method, args, 1L)
        return(json_value_bool(s$contains(json_scalar_to_r(args[[1]]))))
      }
      if (identical(method, "size")) {
        matrix_require_args(method, args, 0L)
        return(json_value_int(s$size()))
      }
      if (identical(method, "empty")) {
        matrix_require_args(method, args, 0L)
        return(json_value_bool(s$empty()))
      }
      if (identical(method, "clear")) {
        matrix_require_args(method, args, 0L)
        s$clear()
        return(json_value_null())
      }
      matrix_runner_fail("hash: method '", method,
                         "' is not in the matrix word list")
    }
  )
}

# skiplist 会话工厂（契约 skiplist.md §4 九方法 / §5 规范顺序 = 升序，
# 底层有序链表顺序——不依赖概率索引层）。
# 快照：实现白盒通道取 collect_sorted_（底层链表升序键序列）。
make_skiplist_session <- function() {
  s <- SkipList$new()
  list(
    spec_id = s$SPEC_ID,
    size = function() s$size(),
    items = function() {
      keys <- s$.__enclos_env__$private$collect_sorted_()
      out <- vector("list", length = length(keys))
      for (i in seq_along(keys)) {
        out[[i]] <- json_scalar_from_r(keys[[i]])
      }
      out
    },
    call = function(method, args) {
      if (identical(method, "insert")) {
        matrix_require_args(method, args, 1L)
        s$insert(json_scalar_to_r(args[[1]]))
        return(json_value_null())
      }
      if (identical(method, "erase")) {
        matrix_require_args(method, args, 1L)
        s$erase(json_scalar_to_r(args[[1]]))
        return(json_value_null())
      }
      if (identical(method, "find")) {
        matrix_require_args(method, args, 1L)
        return(json_scalar_from_r(s$find(json_scalar_to_r(args[[1]]))))
      }
      if (identical(method, "contains")) {
        matrix_require_args(method, args, 1L)
        return(json_value_bool(s$contains(json_scalar_to_r(args[[1]]))))
      }
      if (identical(method, "min")) {
        matrix_require_args(method, args, 0L)
        return(json_scalar_from_r(s$min()))
      }
      if (identical(method, "max")) {
        matrix_require_args(method, args, 0L)
        return(json_scalar_from_r(s$max()))
      }
      if (identical(method, "size")) {
        matrix_require_args(method, args, 0L)
        return(json_value_int(s$size()))
      }
      if (identical(method, "empty")) {
        matrix_require_args(method, args, 0L)
        return(json_value_bool(s$empty()))
      }
      if (identical(method, "clear")) {
        matrix_require_args(method, args, 0L)
        s$clear()
        return(json_value_null())
      }
      matrix_runner_fail("skiplist: method '", method,
                         "' is not in the matrix word list")
    }
  )
}

# bloomfilter 会话工厂（契约 bloomfilter.md §4 五方法 / §5 规范顺序 = 恒空 []
# ——布隆过滤器不存储元素本身，assert_items 恒为空数组）。
# 快照：恒返回空 list（无论 size 多少）。
make_bloomfilter_session <- function() {
  s <- BloomFilter$new()
  list(
    spec_id = s$SPEC_ID,
    size = function() s$size(),
    items = function() list(),
    call = function(method, args) {
      if (identical(method, "insert")) {
        matrix_require_args(method, args, 1L)
        s$insert(json_scalar_to_r(args[[1]]))
        return(json_value_null())
      }
      if (identical(method, "contains")) {
        matrix_require_args(method, args, 1L)
        return(json_value_bool(s$contains(json_scalar_to_r(args[[1]]))))
      }
      if (identical(method, "size")) {
        matrix_require_args(method, args, 0L)
        return(json_value_int(s$size()))
      }
      if (identical(method, "empty")) {
        matrix_require_args(method, args, 0L)
        return(json_value_bool(s$empty()))
      }
      if (identical(method, "clear")) {
        matrix_require_args(method, args, 0L)
        s$clear()
        return(json_value_null())
      }
      matrix_runner_fail("bloomfilter: method '", method,
                         "' is not in the matrix word list")
    }
  )
}

# graph 会话工厂（契约 graph.md §4 五方法 / §5 规范顺序 = 顶点编号升序）。
# 快照：实现白盒通道取 vertices_ 映射的键集，按顶点编号升序排列。
make_graph_session <- function() {
  s <- Graph$new()
  list(
    spec_id = s$SPEC_ID,
    size = function() s$size(),
    items = function() {
      vertices <- s$.__enclos_env__$private$vertices_
      keys <- ls(vertices, sorted = FALSE)
      if (length(keys) == 0L) {
        return(list())
      }
      vals <- integer(length(keys))
      for (i in seq_along(keys)) {
        vals[[i]] <- vertices$get(keys[[i]])
      }
      vals_sorted <- sort(vals)
      out <- vector("list", length = length(vals_sorted))
      for (i in seq_along(vals_sorted)) {
        out[[i]] <- json_scalar_from_r(vals_sorted[[i]])
      }
      out
    },
    call = function(method, args) {
      if (identical(method, "insert")) {
        matrix_require_args(method, args, 1L)
        s$insert(json_scalar_to_r(args[[1]]))
        return(json_value_null())
      }
      if (identical(method, "contains")) {
        matrix_require_args(method, args, 1L)
        return(json_value_bool(s$contains(json_scalar_to_r(args[[1]]))))
      }
      if (identical(method, "size")) {
        matrix_require_args(method, args, 0L)
        return(json_value_int(s$size()))
      }
      if (identical(method, "empty")) {
        matrix_require_args(method, args, 0L)
        return(json_value_bool(s$empty()))
      }
      if (identical(method, "clear")) {
        matrix_require_args(method, args, 0L)
        s$clear()
        return(json_value_null())
      }
      matrix_runner_fail("graph: method '", method,
                         "' is not in the matrix word list")
    }
  )
}

# sorting 会话工厂（契约 sorting.md §4 唯一函数 sort / §5 不适用——算法
# 函数库，无 assert_items/assert_size）。sort 是纯函数（非 R6 类），会话工厂
# 特殊处理：无实例化对象，sort op 直接调用 dslib_sort 纯函数。
# SPEC_ID 取函数库层声明常量 dslib_sorting_spec_id（非对象 active binding）。
# 矩阵格式适配（契约 §4 补充约定）：sort 的 op 参数是整数数组（json arr），
# out 是有序整数数组（json arr）——直接在 op 参数和 out 中记录数组，不需要
# assert_items/assert_size 断言。
# sort 的 op 实参是 json arr（整数数组），出端是 json arr（有序整数数组）。
make_sorting_session <- function() {
  list(
    spec_id = dslib_sorting_spec_id,
    size = function() 0L,  # 不适用（算法函数库无 size 概念）
    items = function() list(),  # 不适用（算法函数库无 assert_items）
    call = function(method, args) {
      if (identical(method, "sort")) {
        matrix_require_args(method, args, 1L)
        # op 实参是 json arr（整数数组）——逐元素取 $v 转 R integer 向量
        arr_arg <- args[[1L]]
        if (!identical(arr_arg$kind, "arr")) {
          matrix_runner_fail("sort: argument must be an integer array")
        }
        r_arr <- integer(length(arr_arg$a))
        for (i in seq_along(arr_arg$a)) {
          if (!identical(arr_arg$a[[i]]$kind, "int")) {
            matrix_runner_fail("sort: array elements must be integers")
          }
          r_arr[[i]] <- arr_arg$a[[i]]$v
        }
        # 调用纯函数 sort
        result <- dslib_sort(r_arr)
        # 出端：integer 向量 → json arr（逐元素 json_value_int 包装）
        items <- vector("list", length = length(result))
        for (i in seq_along(result)) {
          items[[i]] <- json_value_int(result[[i]])
        }
        return(json_value_arr(items))
      }
      matrix_runner_fail("sorting: method '", method,
                         "' is not in the matrix word list")
    }
  )
}

# ADT 注册表（开发文档 §10 演进规则：新 ADT = 注册表加一行，runner 主体零
# 改动）。list 的名字向量即 R 的 map 惯例（按名索引取工厂，缺名返回 NULL）。
matrix_registry <- function() {
  list(
    stack = make_stack_session,
    seqlist = make_seqlist_session,
    linklist = make_linklist_session,
    doublylinklist = make_doublylinklist_session,
    queue = make_queue_session,
    deque = make_deque_session,
    string = make_string_session,
    sparsematrix = make_sparsematrix_session,
    glist = make_glist_session,
    binarytree = make_binarytree_session,
    bst = make_bst_session,
    heap = make_heap_session,
    avl = make_avl_session,
    rbtree = make_rbtree_session,
    huffman = make_huffman_session,
    unionfind = make_unionfind_session,
    trie = make_trie_session,
    hash = make_hash_session,
    skiplist = make_skiplist_session,
    bloomfilter = make_bloomfilter_session,
    graph = make_graph_session,
    sorting = make_sorting_session
  )
}

# 从测试工作目录逐级向上定位并读取 spec/tests/<adt>.json。
# 为什么「向上试探读取」而不是锚死一个相对路径（与 C++ read_matrix_text 同
# 思路）：testthat（3e）运行测试时工作目录常规为 r/tests/testthat（nominal
# 路径 file.path("..", "..", "..", "spec", "tests", "<adt>.json")——testthat
# → r/tests → r → 仓库根），但 R CMD check / 各 IDE / 各 testthat 小版本的
# wd 行为有过差异；向上试探（0..6 级）从 testthat 目录、包根、仓库根任一
# 起点都能命中，免于锚死具体运行环境。
# 读取用 readLines + ASCII 安全说明：矩阵文件全部为 ASCII（FORMAT.md 值编码
# 表），任意本机 locale 下读入均无编码歧义。
matrix_read_text <- function(adt) {
  for (depth in 0:6) {
    path <- paste0(
      paste0(rep("../", depth), collapse = ""),
      "spec/tests/", adt, ".json"
    )
    if (file.exists(path)) {
      lines <- readLines(path, warn = FALSE)
      return(paste0(lines, collapse = "\n"))
    }
  }
  matrix_runner_fail("cannot find spec/tests/", adt,
                     ".json (searched upward from the test working directory)")
}

# 读文件 + 解析 + 文件头校验（adt 字段与文件名一致，FORMAT.md §6）。
matrix_load <- function(adt) {
  root <- json_parse(matrix_read_text(adt))
  if (!identical(root$kind, "obj")) {
    matrix_runner_fail("matrix root must be an object")
  }
  adt_field <- json_find(root, "adt")
  if (is.null(adt_field) || !identical(adt_field$kind, "str")) {
    matrix_runner_fail("matrix must have a string \"adt\" field ",
                       "(FORMAT.md section 3)")
  }
  if (!identical(adt_field$v, adt)) {
    matrix_runner_fail("matrix adt '", adt_field$v,
                       "' does not match file name '", adt,
                       ".json' (FORMAT.md section 6)")
  }
  root
}

# 启动对账（FORMAT.md §5、开发文档 §3.4）：矩阵 spec_version 必须等于实现
# SPEC_ID（"dslib.<adt>@<version>"）中 @ 后的版本号。不一致直接 matrix_runner_fail
# （对账失败即 CI 失败，FORMAT.md §5——调用方不再执行 case）。
# 版本号提取：regexpr 定位 "@"（fixed 字面匹配），substr 取 @ 后到串尾，
# as.integer 解析（非数字 → NA → malformed 报错）。
matrix_check_spec_version <- function(root, session, adt) {
  sv <- json_find(root, "spec_version")
  if (is.null(sv) || !identical(sv$kind, "int")) {
    matrix_runner_fail("matrix must have an integer \"spec_version\" field ",
                       "(FORMAT.md section 3)")
  }
  spec_id <- session$spec_id
  at <- regexpr("@", spec_id, fixed = TRUE)
  if (at < 0) {
    matrix_runner_fail("[adt ", adt, "] malformed SPEC_ID '", spec_id,
                       "' (expected dslib.<adt>@<version>)")
  }
  impl_version <- suppressWarnings(as.integer(substr(spec_id, at + 1L,
                                                     nchar(spec_id))))
  if (is.na(impl_version)) {
    matrix_runner_fail("[adt ", adt, "] malformed SPEC_ID version '",
                       spec_id, "'")
  }
  if (impl_version != sv$v) {
    matrix_runner_fail("[adt ", adt, "] matrix spec_version=", sv$v,
                       " does not match implementation SPEC_ID '", spec_id,
                       "' (dev doc section 3.4: bump requires five-language ",
                       "sync)")
  }
  invisible(TRUE)
}

# 把一条 op（JSON 数组形态 [方法名, 参数...]）拆成 method + args。
# 结构非法（非数组 / 空数组 / 首元素非字符串）报矩阵级失败。
# 参数剥离：list 的负下标（a[-1L]）天然给出「跳过方法名的参数序列」。
matrix_split_op <- function(op_value, case_index, op_index) {
  if (!identical(op_value$kind, "arr") || length(op_value$a) == 0L ||
      !identical(op_value$a[[1]]$kind, "str")) {
    matrix_runner_fail("[case ", case_index, "] op ", op_index,
                       ": expected [method, args...] array")
  }
  list(
    method = op_value$a[[1]]$v,
    args = op_value$a[-1L]
  )
}

# 执行一条 op（保留断言 op 或普通方法），返回被观测的 result。
# 断言 op 的 result 恒 null（FORMAT.md §3）；断言失败经 record 上报后**继续**
# （对齐 C++ 的 ADD_FAILURE 非致命语义——矩阵与实现的漂移应一次报全）。
# 普通 op 走 session$call；实现抛的 stop()（ADT 异常）原样向上传播，由
# case 执行器断言。
matrix_run_op <- function(session, op, record) {
  if (identical(op$method, "assert_size")) {
    if (length(op$args) != 1L || !identical(op$args[[1]]$kind, "int")) {
      matrix_runner_fail("assert_size expects exactly one integer argument")
    }
    actual <- session$size()
    if (actual != op$args[[1]]$v) {
      record("assert_size: expected ", op$args[[1]]$v, ", actual ", actual)
    }
    return(json_value_null())
  }
  if (identical(op$method, "assert_items")) {
    if (length(op$args) != 1L || !identical(op$args[[1]]$kind, "arr")) {
      matrix_runner_fail("assert_items expects exactly one array argument")
    }
    actual <- json_value_arr(session$items())
    if (!json_equal(actual, op$args[[1]])) {
      record("assert_items: expected ", json_to_text(op$args[[1]]),
             ", actual ", json_to_text(actual))
    }
    return(json_value_null())
  }
  # 树遍历保留断言词（FORMAT.md §3，M3 树族起用；实现公开面不出现遍历
  # 方法名——00-naming §1.6；session$traverse(order) 为各树会话的遍历
  # 观测入口，未提供 traverse 的结构（线性结构）用此断言词即矩阵缺陷）。
  if (identical(op$method, "assert_preorder") ||
      identical(op$method, "assert_inorder") ||
      identical(op$method, "assert_postorder")) {
    if (length(op$args) != 1L || !identical(op$args[[1]]$kind, "arr")) {
      matrix_runner_fail(op$method, " expects exactly one array argument")
    }
    if (is.null(session$traverse)) {
      matrix_runner_fail(op$method, ": adt '", op$method,
                         "' target session has no traversal observation")
    }
    order <- substr(op$method, nchar("assert_") + 1L, nchar(op$method))
    actual <- json_value_arr(session$traverse(order))
    if (!json_equal(actual, op$args[[1]])) {
      record(op$method, ": expected ", json_to_text(op$args[[1]]),
             ", actual ", json_to_text(actual))
    }
    return(json_value_null())
  }
  session$call(op$method, op$args)  # 普通方法
}

# error case 执行：断言「某 op 抛 stop() 且消息含 "dslib.<CODE>"」，且不做
# 任何 out 比对（FORMAT.md §4——以此区分「真的抛了错」与「返回值碰巧等于
# 预期」；result 有意丢弃）。这是 expect_error(...) 的 runner 内版本：
# tryCatch 捕获 + grepl 消息（fixed 字面匹配 "dslib.<CODE>"）。
# 捕到异常即 case 语义结束（后续 op 的前置状态已不成立，break）。
# 二分捕获（对齐 C++ 的 RunnerError / std::exception）：先判自定义类
# "dslib_matrix_runner"（矩阵/词表缺陷——原样上抛，不当作被测异常）；其余
# 异常才做 "dslib.<CODE>" 消息断言。
matrix_run_error_case <- function(ops, session, code, case_index) {
  record <- function(...) {
    matrix_runner_fail(...)  # 断言失败即中止（fail fast）
  }
  thrown <- FALSE
  for (j in seq_along(ops$a)) {
    op <- matrix_split_op(ops$a[[j]], case_index, j)
    occurred <- NULL
    tryCatch(
      matrix_run_op(session, op, record),
      error = function(e) occurred <<- e
    )
    if (!is.null(occurred)) {
      if (inherits(occurred, "dslib_matrix_runner")) {
        stop(occurred)  # 矩阵/词表缺陷：case 即败（对齐 C++ RunnerError 分支）
      }
      message <- conditionMessage(occurred)
      if (!grepl(paste0("dslib.", code), message, fixed = TRUE)) {
        matrix_runner_fail("[case ", case_index, "] op ", j, " (", op$method,
                           "): expected exception carrying \"dslib.", code,
                           "\", got: ", message)
      }
      thrown <- TRUE
      break  # 异常抛出即 case 语义结束
    }
  }
  if (!thrown) {
    matrix_runner_fail("[case ", case_index, "]: expected error \"dslib.",
                       code, "\" but no exception was thrown")
  }
  invisible(NULL)
}

# 普通 case 执行：逐 op 取被观测返回值，与 out 数组逐位精确比对
#（FORMAT.md §1：out 与 ops 等长、一一对应）。
# 失败收集语义（对齐 C++ ADD_FAILURE + 继续）：值不匹配 / 断言失败只记录、
# 不中断（状态仍有效，继续收集后续 op 的失败信息）；未预期的异常（case 无
# "error" 字段）状态不明——中止本 case（matrix_runner_fail 上抛，由矩阵层
# 捕获记录后继续下一个 case）。case 结束时若有失败，一次性汇总上抛。
matrix_run_normal_case <- function(ops, out, session, case_index) {
  failures <- character(0)
  record <- function(...) {
    failures <<- c(failures, paste0(..., collapse = ""))
  }
  for (j in seq_along(ops$a)) {
    op <- matrix_split_op(ops$a[[j]], case_index, j)
    value <- tryCatch(
      matrix_run_op(session, op, record),
      error = function(e) {
        matrix_runner_fail("[case ", case_index, "] op ", j, " (", op$method,
                           "): unexpected exception (case has no \"error\" ",
                           "field): ", conditionMessage(e))
      }
    )
    expected <- out$a[[j]]
    if (!json_equal(value, expected)) {
      record("[case ", case_index, "] op ", j, " (", op$method,
             "): expected ", json_to_text(expected), ", got ",
             json_to_text(value))
    }
  }
  if (length(failures) > 0L) {
    matrix_runner_fail(paste0(failures, collapse = "; "))
  }
  invisible(NULL)
}

# 单个 case 分派：有 "error" 字段走错误断言路径，否则走 out 比对路径。
# 结构性缺陷（缺 ops/out、error 非字符串、out 与 ops 不等长）报矩阵级失败
# （由矩阵层捕获记录，继续下一个 case——对齐 C++ 的 ADD_FAILURE + return）。
matrix_run_case <- function(case_obj, factory, case_index) {
  ops <- json_find(case_obj, "ops")
  if (is.null(ops) || !identical(ops$kind, "arr")) {
    matrix_runner_fail("[case ", case_index, "]: missing \"ops\" array")
  }
  error_code <- json_find(case_obj, "error")
  if (!is.null(error_code)) {
    if (!identical(error_code$kind, "str")) {
      matrix_runner_fail("[case ", case_index,
                         "]: \"error\" must be a string")
    }
    session <- factory()  # 每 case 新实例：case 之间状态独立
    matrix_run_error_case(ops, session, error_code$v, case_index)
    return(invisible(NULL))
  }
  out <- json_find(case_obj, "out")
  if (is.null(out) || !identical(out$kind, "arr")) {
    matrix_runner_fail("[case ", case_index, "]: missing \"out\" array")
  }
  if (length(out$a) != length(ops$a)) {
    matrix_runner_fail("[case ", case_index, "]: \"out\" length ",
                       length(out$a), " != \"ops\" length ", length(ops$a),
                       " (FORMAT.md section 1)")
  }
  session <- factory()
  matrix_run_normal_case(ops, out, session, case_index)
  invisible(NULL)
}

#' Run one JSON test matrix end-to-end (R matrix runner entry)
#'
#' @description 读 `spec/tests/<adt>.json`，对该 ADT 的 R 实现执行全部
#'   case：启动对账（spec_version 与实现 SPEC_ID）+ 逐 op 分派（方法名与
#'   参数个数校验）+ out 逐位精确比对（类型敏感：整数/字符串/布尔/null）
#'   + error case 断言（捕获 `stop()` 且消息含 `dslib.<CODE>`）+ 保留断言
#'   op（`assert_size` / `assert_items`）。行为对齐
#'   `cpp/tests/matrix_runner.cpp`（同一契约、同一矩阵的跨语言一致性）。
#'
#' @details 失败语义：全部 case 通过时静默返回 `invisible(NULL)`；任一
#'   case 失败时 `stop()`，消息汇总全部失败定位（`[case i] op j
#'   (method): expected ... got ...` 等）。case 级失败不中断其余 case
#'   （对齐 C++ 版 gtest 非致命断言的累积语义）；矩阵级缺陷（文件不可读 /
#'   JSON 非法 / spec_version 对不上 / 词表外方法 / 参数个数不符）同样经
#'   `stop()` 抛出。
#'
#'   路径定位：从当前工作目录向上逐级（最多 6 级）搜索
#'   `spec/tests/<adt>.json`——testthat 的 nominal 路径为
#'   `file.path("..", "..", "..", "spec", "tests")`（工作目录
#'   `r/tests/testthat` 出发），向上试探使其对包根 / 仓库根起跑同样成立。
#'
#'   注册表：stack / seqlist / linklist / doublylinklist / queue / deque
#'   （六结构全量，WP-R2）+ string / sparsematrix / glist（M2 三结构，
#'   WP-M2-R）+ binarytree / bst / heap（M3 树族首批三结构，WP-M3-R；树
#'   遍历断言词 assert_preorder / assert_inorder / assert_postorder 一并
#'   由本 runner 统一实现）+ avl / rbtree / huffman（M3 次批三结构，
#'   WP-LANE-R-M3b；huffman 层序快照由本 runner 的 tree_bfs_node 实现）
#'   + unionfind / trie / hash / skiplist / bloomfilter / graph（M3 尾批 +
#'   M5 六容器结构，WP-LANE-R-REMAINING）+ sorting（M6 算法函数库纯函数，
#'   WP-LANE-R-REMAINING）。
#'
#' @param adt 矩阵名（= 文件名 `spec/tests/<adt>.json` 的主名，如
#'   `"stack"`；必须已在 runner 注册表内）。
#' @return 全部 case 通过时 `invisible(NULL)`；任一失败时 `stop()`（消息
#'   含全部失败定位）。
#' @examples
#' \dontrun{
#' matrix_run("stack")
#' }
#' @export
matrix_run <- function(adt) {
  registry <- matrix_registry()
  factory <- registry[[adt]]
  if (is.null(factory)) {
    matrix_runner_fail("no registered R implementation for adt '", adt, "'")
  }
  root <- matrix_load(adt)
  # 对账失败即 CI 失败（FORMAT.md §5）：内部 matrix_runner_fail 直接上抛
  # （对账在 case 循环之外），不再执行 case。
  matrix_check_spec_version(root, factory(), adt)
  cases <- json_find(root, "cases")
  if (is.null(cases) || !identical(cases$kind, "arr")) {
    matrix_runner_fail("matrix must have a \"cases\" array")
  }
  failures <- character(0)
  for (i in seq_along(cases$a)) {
    if (!identical(cases$a[[i]]$kind, "obj")) {
      matrix_runner_fail("case ", i, " must be an object")
    }
    # case 级失败：捕获记录、继续下一个 case（对齐 C++ 的逐 case 非致命
    # 断言；矩阵级结构缺陷在此同样按 case 失败记录）。
    tryCatch(
      matrix_run_case(cases$a[[i]], factory, i),
      error = function(e) {
        failures <<- c(failures, conditionMessage(e))
      }
    )
  }
  if (length(failures) > 0L) {
    matrix_runner_fail(paste0(failures, collapse = "\n"))
  }
  invisible(NULL)
}
