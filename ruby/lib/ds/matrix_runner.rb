# frozen_string_literal: true

# Ds 矩阵 runner —— 读 spec/tests/*.json，对 Ds 十二结构（M1 六 + M2 三 +
# M3 首批三）实现执行操作序列，跑通「同一契约 + 同一矩阵」的 Ruby 端跨语言
# 一致性链路（开发文档 §4、FORMAT.md）。
#
# 教学定位（本文件是两部分教学素材，WP-RB-RUN 交付物；行为对齐
# cpp/tests/matrix_runner.cpp 与 r/R/matrix_runner.R——只对齐行为语义，
# 分派用词表驱动，比两版的逐方法 if-chain 天然简洁）：
#   1. 极简 JSON 解析器（MatrixJsonLexer + MatrixJsonParser）：递归下降解析
#      的经典入门范例——只覆盖矩阵白名单类型（FORMAT.md §2：整数/短字符串/
#      布尔/null/同质数组/对象），浮点在词法层直接拒绝（「解析器即规范」：
#      矩阵格式禁止项由解析器兜底）。词法层/语法层分为两类，正是编译原理
#      教材的标准分层（字符流 → token → 递归下降文法）。
#   2. ADT 注册表 + case 执行器（MatrixSessions / MatrixLoader /
#      MatrixExecutor / MatrixRunner）：数据驱动测试——新 ADT 接入 = 在
#      注册表加一行工厂 + 一个会话工厂，runner 主体零改动（开发文档 §10
#      演进规则）。
#
# 行为契约（FORMAT.md，逐条对齐 C++/R 版）：
#   - 启动对账：矩阵文件头 spec_version 必须与实现 SPEC_ID
#     （"dslib.<adt>@<version>" 的 @ 后数字）一致，不一致即失败（§5）；
#   - 逐 op 分派：方法名 + 参数个数校验（词表封闭，个数不符即矩阵缺陷）；
#     M2 结构的参数载体转换（sparsematrix 的 [r,c,v] ↔ Triple）由各会话
#     工厂承担（结构非法属矩阵缺陷 → MatrixRunnerError；语义非法属 ADT
#     错误 → error case 断言对象）；
#   - out 逐位精确比对：类型敏感（Ruby 原生 == 恰好给出白名单类型的类型
#     敏感语义：1 == true 为 false、nil == 1 为 false、[1,2] == [1,true]
#     为 false；浮点已在词法层拒绝，不存在 1 == 1.0 的坑）；
#   - error case：断言「某 op 抛出异常且消息含 "dslib.<CODE>"」，不做任何
#     out 比对（§4——以此区分「真的抛了错」与「返回值碰巧等于预期」）；
#   - assert_size / assert_items 保留词：runner 层实现，不进入实现公开 API
#     （00-naming §1.6），断言 op 的 result 恒记 null（§3）。快照按各契约
#     §5 迭代顺序：线性表/串用 get_at 正序、stack/queue/deque/树用 each/
#     to_a（树为层序）、bst 用白盒中序；
#   - 树遍历保留断言词 assert_preorder / assert_inorder / assert_postorder
#     （FORMAT.md §3，M3 树族起用）：遍历算法在 runner 层（tree_dfs_array /
#     tree_dfs_node，不进入实现公开 API），经各树会话的 traverse 入口观测；
#     线性会话无 traverse 入口——树遍历断言词打在其上即矩阵缺陷。
#
# 文件组织：文件内按层分节多次 reopen module Ds——每节 reopen 使各节的
# ModuleLength/ClassLength 度量独立（rubocop 门禁要求），非风格选择；
# MatrixSessions 本体也按 M1 核心 / M2 / M3 分三节 reopen（同因）。
#
# 本机无 Ruby 环境：语法按 DOD 人工自查（重点：frozen 字符串与错误消息
# 插值、rescue 二分捕获、Struct 访问语法、module_function 单例调用）。

# ---------------------------------------------------------------------------
# runner 层错误（矩阵文件不可读 / JSON 非法 / spec_version 对不上 / 词表外
# 方法 / 参数个数不符）。注意与 ADT 错误（"dslib.<CODE>"，spec/errors.json）
# 区分：后者是被测实现的行为（error case 的断言对象），前者是 runner 或
# 矩阵自身的缺陷（直接判失败）。
# ---------------------------------------------------------------------------
module Ds
  # runner 层错误类型（对齐 C++ 的 RunnerError / R 的 dslib_matrix_runner
  # 自定义 condition 类——error case 执行器据此二分「矩阵/词表缺陷」与
  # 「实现抛的 ADT 异常」）。
  class MatrixRunnerError < StandardError
  end
end

# ---------------------------------------------------------------------------
# 极简 JSON 解析器·词法层（MatrixJsonLexer）：只读文本 + 位置指针
# ---------------------------------------------------------------------------
module Ds
  # JSON 词法层：持有只读文本与当前位置（@pos，只前进不回退），提供
  # 前瞻/跳空白/字面量匹配/整数与字符串的 token 级解析。浮点拒绝
  # （FORMAT.md §2）：'.'/'e'/'E' 紧跟数字串即报错——非法矩阵在词法层
  # 死掉而不是带病比对。
  class MatrixJsonLexer
    # 空白字符集（JSON 规定四种；frozen 魔术注释不覆盖数组，需显式冻结）。
    WHITESPACE = [" ", "\t", "\n", "\r"].freeze

    # 转义白名单（\u 转义按白名单思维直接拒绝，对齐 C++/R 版）。
    ESCAPES = {
      "\"" => "\"", "\\" => "\\", "/" => "/", "n" => "\n",
      "t" => "\t", "r" => "\r", "b" => "\b", "f" => "\f"
    }.freeze

    # 浮点拒绝消息（FORMAT.md §2：矩阵禁止浮点——含 NaN/inf 的书写形态；
    # 魔术注释下字符串字面量本已冻结，无需再 .freeze）。
    FLOAT_FORBIDDEN = "floating-point numbers are not allowed in the matrix " \
                      "(FORMAT.md section 2)"

    def initialize(text)
      @text = text
      @pos = 0
    end

    # 统一的解析失败出口：报错位置即当前偏移（教学要点：错误消息带 offset，
    # 学生可据定位排错）。
    def fail_parse(message)
      raise MatrixRunnerError,
            "matrix json parse error at offset #{@pos}: #{message}"
    end

    # 前瞻（不消费）：越界返回 nil（供「可能到结尾」的判断用）。
    def peek
      @text[@pos]
    end

    # 前进一位（消费一个字符）。
    def drop
      @pos += 1
    end

    # 跳过空白：逐字符判断 + 每轮 @pos 前移一位（对照 C++ 的 ++pos_）。
    def skip_ws
      @pos += 1 while WHITESPACE.include?(peek)
    end

    # 一位数字的判定（字符串比较；nil 不是数字）。
    def digit?(ch)
      !ch.nil? && ch >= "0" && ch <= "9"
    end

    # 字面量匹配（null / true / false），不匹配即报错；成功则整词消费
    #（一次推进 word.length 格）。越界时子串为 nil，与字面量必然不等——
    # 不会错读，只会按格式错误报错。
    def expect_word(word)
      unless @text[@pos, word.length] == word
        fail_parse("invalid literal, expected '#{word}'")
      end
      @pos += word.length
    end

    # 整数 token：可选负号 + 数字串；数字串回收用 @text[start...@pos]
    #（左闭右开切片）。Ruby 的 Integer 任意精度，无 C++ stoll 溢出检查。
    def parse_int
      start = @pos
      @pos += 1 if peek == "-"
      fail_parse("digit expected") unless digit?(peek)
      @pos += 1 while digit?(peek)
      nxt = peek
      fail_parse(FLOAT_FORBIDDEN) if [".", "e", "E"].include?(nxt)
      @text[start...@pos].to_i
    end

    # 字符串 token：双引号包裹；缓冲用可变字符串（+"" 解除冻结），闭引号处
    # 返回。普通字符直接尾接，反斜杠走转义白名单（parse_escape）。
    def parse_string
      drop # 消费开引号
      out = +""
      loop do
        ch = peek
        fail_parse("unterminated string") if ch.nil?
        drop
        if ch == "\""
          return out
        elsif ch == "\\"
          out << parse_escape
        else
          out << ch
        end
      end
    end

    # 转义序列：白名单内映射为真实字符，白名单外（含 \u）直接报错。
    def parse_escape
      ch = peek
      fail_parse("unterminated escape") if ch.nil?
      drop
      mapped = ESCAPES[ch]
      fail_parse("unsupported escape '\\#{ch}'") if mapped.nil?
      mapped
    end
  end
end

# ---------------------------------------------------------------------------
# 极简 JSON 解析器·语法层（MatrixJsonParser）：递归下降，驱动词法层
# ---------------------------------------------------------------------------
module Ds
  # JSON 语法层：一个 MatrixJsonParser 对应一份文本；每种语法结构一个
  # parse_* 方法，与 ECMA-404 文法一一对应。为什么手写而不用标准库 JSON：
  # 教学解析器是本交付物的一部分（与 C++/R 版同构），且矩阵文法极小——
  # 这正是它的教学价值。产出 Ruby 原生值：null→nil、true/false、Integer、
  # String、Array、对象→Hash（对象仅出现在文件结构层，不进值域比较）。
  class MatrixJsonParser
    def initialize(text)
      @lexer = MatrixJsonLexer.new(text)
    end

    # 入口：解析一个完整 JSON 值，并拒绝值尾部的多余字符。
    def parse
      @lexer.skip_ws
      value = parse_value
      @lexer.skip_ws
      return value if @lexer.peek.nil?

      @lexer.fail_parse("trailing characters after JSON value")
    end

    private

    # 文法入口：<value> := null | true | false | <int> | <string> | <array>
    # | <object>（按首字符分派，与 C++/R 版同构）。
    def parse_value
      case @lexer.peek
      when "n" then parse_literal("null", nil)
      when "t" then parse_literal("true", true)
      when "f" then parse_literal("false", false)
      when '"' then @lexer.parse_string
      when "[" then parse_array
      when "{" then parse_object
      else parse_number_or_fail(@lexer.peek)
      end
    end

    # 字面量的公共骨架：匹配 + 前进，返回对应 Ruby 值。
    def parse_literal(word, value)
      @lexer.expect_word(word)
      value
    end

    # 数字入口：负号或数字起头走整数；否则按首字符（含 nil=输入结尾）报错。
    def parse_number_or_fail(ch)
      return @lexer.parse_int if ch == "-" || @lexer.digit?(ch)

      return @lexer.fail_parse("unexpected end of input") if ch.nil?

      @lexer.fail_parse("unexpected character '#{ch}'")
    end

    # 数组/对象共用的尾部分隔符处理：见到 closer 即容器闭合（返回 true），
    # 见到 ',' 即继续下一元素（返回 false），其余（含输入结尾）报错。
    def advance_separator(closer, context)
      @lexer.skip_ws
      ch = @lexer.peek
      if ch != "," && ch != closer
        @lexer.fail_parse("expected ',' or '#{closer}' inside #{context}")
      end
      @lexer.drop
      ch == closer
    end

    # 数组：'[' (<value> (',' <value>)*)? ']'；空数组与尾随逗号（后者会被
    # 下一轮 parse_value 的 unexpected character 自然拒绝）都正确处理。
    def parse_array
      @lexer.drop # 消费 '['
      elements = []
      @lexer.skip_ws
      if @lexer.peek == "]"
        @lexer.drop
        return elements
      end
      loop do
        @lexer.skip_ws
        elements << parse_value
        return elements if advance_separator("]", "array")
      end
    end

    # 对象：'{' (<string> ':' <value> (',' ...)*)? '}'。对象只出现在矩阵
    # 文件结构层（文件头 / case 头），矩阵值域不含对象（FORMAT.md §2）。
    def parse_object
      @lexer.drop # 消费 '{'
      members = {}
      @lexer.skip_ws
      if @lexer.peek == "}"
        @lexer.drop
        return members
      end
      loop do
        @lexer.skip_ws
        key = @lexer.parse_string
        @lexer.skip_ws
        unless @lexer.peek == ":"
          @lexer.fail_parse("expected ':' after object key")
        end
        @lexer.drop
        @lexer.skip_ws
        members[key] = parse_value
        return members if advance_separator("}", "object")
      end
    end
  end
end

# ---------------------------------------------------------------------------
# json 门面（MatrixJson）：parse / equal / to_text
# ---------------------------------------------------------------------------
module Ds
  # json 门面：解析入口 + 值域比较 + 诊断文本化（executor 只经此门面使用
  # 解析器，不直接触碰 Lexer/Parser 内部）。
  module MatrixJson
    module_function

    # 解析一个完整 JSON 文本，返回 Ruby 原生值（对象 → Hash）。
    def parse(text)
      MatrixJsonParser.new(text).parse
    end

    # 精确相等（FORMAT.md §2：数值一律精确 ==，矩阵不含浮点）。类型敏感：
    # Ruby 原生 == 对白名单类型恰给出类型敏感语义（1 == true → false、
    # nil == 1 → false、[1,2] == [1,true] → false）；浮点已在词法层拒绝，
    # 不存在 1 == 1.0 的坑。对象不参与矩阵值域比较（仅文件结构层）。
    def equal(a, b)
      a == b
    end

    # 诊断用文本化（仅给 minitest 失败消息定位用，不是完整 JSON 序列化）。
    def to_text(v)
      case v
      when nil then "null"
      when true then "true"
      when false then "false"
      when Integer then v.to_s
      when String then "\"#{v}\""
      when Array then "[#{v.map { |e| to_text(e) }.join(', ')}]"
      else "{...}" # 对象仅出现在文件结构层，不进失败消息
      end
    end
  end
end

# ---------------------------------------------------------------------------
# ADT 会话工厂 + 方法词表（MatrixSessions）
# ---------------------------------------------------------------------------
module Ds
  # 每个 case 调用一次工厂：构造全新实例（case 之间状态独立）+ 返回携带
  # 五个观测入口的会话。方法分派为词表驱动：词表即各契约 §4 签名表的镜像
  #（方法名 → [参数个数, void 操作?]），矩阵 op 方法名不在词表内即矩阵
  # 缺陷——「词表封闭」（00-naming）的直接体现。
  module MatrixSessions
    # 一个 ADT 会话（对照 C++ 版 AdtSession 的三个 std::function）：
    #   spec_id  —— 实现声明的 SPEC_ID（启动对账用，FORMAT.md §5）；
    #   size     —— assert_size 的观测入口（当前元素个数）；
    #   items    —— assert_items 的观测入口（规范顺序快照，契约 §5 迭代序）；
    #   call     —— 方法分派入口（lambda，参数 (method, args)）；void 操作
    #               返回 nil（FORMAT.md §1），实现抛的异常原样向上传播；
    #   traverse —— 树族会话的深度优先遍历观测入口（lambda，参数 order：
    #               "preorder"/"inorder"/"postorder"，FORMAT.md §3 树遍历
    #               保留断言词的会话侧对应物；线性结构会话不提供——树遍历
    #               断言词打在无 traverse 的会话上即矩阵缺陷）。
    Session = Struct.new(:spec_id, :size, :items, :call, :traverse)

    # stack 词表（契约 stack.md §4 六方法：push/clear 为 void）。
    STACK_WORDS = {
      "push" => [1, true], "pop" => [0, false], "top" => [0, false],
      "size" => [0, false], "empty" => [0, false], "clear" => [0, true]
    }.freeze

    # 线性表三结构共用词表（seqlist/linklist/doublylinklist 的契约 §4
    # 同为九方法；set_at/insert_at/append/clear 为 void）。
    LIST_WORDS = {
      "get_at" => [1, false], "set_at" => [2, true], "insert_at" => [2, true],
      "remove_at" => [1, false], "append" => [1, true], "contains" => [1, false],
      "size" => [0, false], "empty" => [0, false], "clear" => [0, true]
    }.freeze

    # queue 词表（契约 queue.md §4 六方法；enqueue/clear 为 void）。
    QUEUE_WORDS = {
      "enqueue" => [1, true], "dequeue" => [0, false], "front" => [0, false],
      "size" => [0, false], "empty" => [0, false], "clear" => [0, true]
    }.freeze

    # deque 词表（契约 deque.md §4 七方法；两端 push 为 void，两端 pop 返回
    # 被移除元素——契约 §4「两端观测由 pop 返回值承载」）。
    DEQUE_WORDS = {
      "push_front" => [1, true], "push_back" => [1, true],
      "pop_front" => [0, false], "pop_back" => [0, false],
      "size" => [0, false], "empty" => [0, false], "clear" => [0, true]
    }.freeze

    # M2 三结构共用词表（str/sparsematrix/glist 的契约 §4 同为九方法，与
    # LIST_WORDS 同形——「字符/三元组/原子线性表」全套；参数的载体转换由
    # 各会话工厂承担，词表层只管方法名与参数个数）。
    M2_LIST_WORDS = LIST_WORDS

    # M3 三结构词表（binarytree/heap 契约 §4 同为六/七方法；bst 九方法）。
    # insert/erase/clear 为 void；min/max/find 为非 void 观测。
    TREE_WORDS = {
      "insert" => [1, true], "erase" => [1, true], "contains" => [1, false],
      "size" => [0, false], "empty" => [0, false], "clear" => [0, true]
    }.freeze

    # bst 词表（契约 bst.md §4 九方法：TREE_WORDS + find/min/max）。
    BST_WORDS = TREE_WORDS.merge(
      "find" => [1, false], "min" => [0, false], "max" => [0, false]
    ).freeze

    # heap 词表（契约 heap.md §4 七方法：TREE_WORDS + min）。
    HEAP_WORDS = TREE_WORDS.merge("min" => [0, false]).freeze

    module_function

    # 参数个数校验（词表封闭：方法签名由契约定死，个数不符即矩阵缺陷）。
    def require_args(method, args, expected)
      return if args.length == expected

      raise MatrixRunnerError,
            "op '#{method}': expected #{expected} argument(s), got #{args.length}"
    end

    # 方法分派：词表查名 → 参数个数校验 → public_send 调用；void 操作统一
    # 补 nil（FORMAT.md §1）——六实现中部分 void 方法返回值并非 nil（如
    # LinkList#append 返回新长度、LinkList#set_at 返回被写入元素），必须
    # 在此统一截断，不能依赖实现各自的返回值习惯。
    def dispatch(target, words, adt, method, args)
      pair = words[method]
      if pair.nil?
        raise MatrixRunnerError,
              "#{adt}: method '#{method}' is not in the matrix word list"
      end
      require_args(method, args, pair[0])
      result = target.public_send(method, *args)
      pair[1] ? nil : result
    end

    # 线性表三结构共用会话组装（三契约 §4 同九方法词表、§5 同规范顺序）。
    # 快照按裁定用 get_at 正序（下标 0..size-1 只读观测，快照不消耗状态）。
    def linear_session(adt, klass)
      target = klass.new
      items = -> { (0...target.size).map { |i| target.get_at(i) } }
      call = ->(method, args) { dispatch(target, LIST_WORDS, adt, method, args) }
      Session.new(klass::SPEC_ID, -> { target.size }, items, call)
    end

    # stack 会话工厂（契约 §4 六方法 / §5 规范顺序 = 栈底→栈顶）。快照：
    # Stack include Enumerable 且 each 按规范顺序——to_a 即规范快照
    #（对照 C++ 版用副本 pop 的写法：Ruby 端 each 是公开的规范顺序承诺）。
    def make_stack_session
      target = Ds::Stack.new
      items = -> { target.to_a }
      call = ->(method, args) { dispatch(target, STACK_WORDS, "stack", method, args) }
      Session.new(Ds::Stack::SPEC_ID, -> { target.size }, items, call)
    end

    # queue 会话工厂（§4 六方法 / §5 规范顺序 = 队头→队尾；to_a = each 正序）。
    def make_queue_session
      target = Ds::Queue.new
      items = -> { target.to_a }
      call = ->(method, args) { dispatch(target, QUEUE_WORDS, "queue", method, args) }
      Session.new(Ds::Queue::SPEC_ID, -> { target.size }, items, call)
    end

    # deque 会话工厂（§4 七方法 / §5 规范顺序 = 头→尾；to_a = each 正序）。
    def make_deque_session
      target = Ds::Deque.new
      items = -> { target.to_a }
      call = ->(method, args) { dispatch(target, DEQUE_WORDS, "deque", method, args) }
      Session.new(Ds::Deque::SPEC_ID, -> { target.size }, items, call)
    end

    # 线性表三结构工厂（行为对契约而非实现：三实现 get_at 均只读）。
    def make_seqlist_session
      linear_session("seqlist", Ds::SeqList)
    end

    def make_linklist_session
      linear_session("linklist", Ds::LinkList)
    end

    def make_doublylinklist_session
      linear_session("doublylinklist", Ds::DoublyLinkList)
    end
  end

  # ---------------------------------------------------------------------------
  # MatrixSessions 第二节（M2 三结构：string / sparsematrix / glist，同一文件
  # 内 reopen module——每节 reopen 使 ModuleLength 度量独立，rubocop 门禁
  # 要求的既有手法，见文件头分节注记，非风格选择）。
  # ---------------------------------------------------------------------------
  module MatrixSessions
    module_function

    # ---- M2 三结构会话工厂（WP-RB-M2；string/sparsematrix/glist 的参数与
    # 快照在矩阵形态（短字符串 / [row,col,value] 整数数组 / 整数原子）与
    # 实现载体（String 单字符 / Triple 结构体 / 整数或 GList 实例）之间
    # 互转——转换层即「同一行为契约、不同元素载体」的会话侧对应物）----

    # string 会话工厂（契约 string.md §4 九方法 / §5 规范顺序 = 字符正序）。
    # 实现类 Ds::Str 的元素载体即长度 1 的 String——与矩阵的短字符串承载
    # 逐位一一对应（str.rb 载体注记），无需形态转换：单字符校验只设在
    # 实现入口（非法属 ADT 错误 INVALID，error case 的断言对象），本工厂
    # 直接 public_send 透传。
    def make_string_session
      target = Ds::Str.new
      items = -> { (0...target.size).map { |i| target.get_at(i) } }
      call = ->(method, args) { dispatch(target, M2_LIST_WORDS, "string", method, args) }
      Session.new(Ds::Str::SPEC_ID, -> { target.size }, items, call)
    end

    # sparsematrix 会话工厂（契约 sparsematrix.md §4 九方法 / §5 规范顺序 =
    # (row, col) 字典序）。矩阵三元组用 [row, col, value] 整数数组承载而
    # 实现单项为 Ds::SparseMatrix::Triple 结构体——本工厂承担两形态互转：
    # 入参 [r,c,v] 数组 → Triple（结构非法属矩阵缺陷，校验后报
    # MatrixRunnerError；坐标/值的语义合法性由实现校验并抛 INVALID——
    # error case 的断言对象）；get_at/remove_at 返回 Triple → [r,c,v] 数组
    # （与矩阵 out / assert_items 的 [[r,c,v],...] 形态对齐）。
    def make_sparsematrix_session
      target = Ds::SparseMatrix.new
      items = -> { (0...target.size).map { |i| triple_to_array(target.get_at(i)) } }
      call = lambda { |method, args|
        pair = M2_LIST_WORDS[method]
        if pair.nil?
          raise MatrixRunnerError,
                "sparsematrix: method '#{method}' is not in the matrix word list"
        end
        require_args(method, args, pair[0])
        result = target.public_send(method, *triple_args(method, args))
        pair[1] ? nil : triple_result(method, result)
      }
      Session.new(Ds::SparseMatrix::SPEC_ID, -> { target.size }, items, call)
    end

    # glist 会话工厂（契约 glist.md §4 九方法 / §5 规范顺序 = 顶层下标
    # 正序）。矩阵值域不含对象（FORMAT.md §2），本版矩阵 ops 的元素参数仅
    # 允许整数原子（契约 §4 补充约定：子表不可作为参数出现在矩阵 ops 中）
    # ——元素参数直接透传（整数即原子）。get_at/remove_at 的子表返回值在
    # 矩阵观测侧记 nil 哨兵（契约 §5 顶层快照形态；原子返回整数）。
    def make_glist_session
      target = Ds::GList.new
      items = -> { target.to_a.map { |e| glist_to_matrix(e) } }
      call = ->(method, args) { dispatch(target, M2_LIST_WORDS, "glist", method, args) }
      Session.new(Ds::GList::SPEC_ID, -> { target.size }, items, call)
    end

    # Triple → [row, col, value] 整数数组（矩阵比对形态；get_at/remove_at
    # 的返回值转换，sparsematrix 会话共用）。
    def triple_to_array(t)
      [t.row, t.col, t.value]
    end

    # 稀疏矩阵入参的载体转换：元素位参数（set_at 第 2 位 / insert_at 第 2
    # 位 / append 第 1 位 / contains 第 1 位）由 [r,c,v] 数组转 Triple，
    # 下标位参数原样透传。结构非法（非恰三整数数组）属矩阵缺陷，报
    # MatrixRunnerError（坐标/值的语义合法性由实现校验并抛 INVALID）。
    def triple_args(method, args)
      element_at = { "set_at" => 1, "insert_at" => 1, "append" => 0, "contains" => 0 }[method]
      return args if element_at.nil?

      args.each_with_index.map do |a, k|
        k == element_at ? triple_arg(a) : a
      end
    end

    # [row, col, value] 整数数组 → Ds::SparseMatrix::Triple（结构形态校验：
    # 恰三整数）。
    def triple_arg(v)
      ok = v.is_a?(Array) && v.length == 3 && v.all? { |x| x.is_a?(Integer) }
      unless ok
        raise MatrixRunnerError,
              "sparsematrix: triple argument must be [row, col, value] integers"
      end
      Ds::SparseMatrix::Triple.new(v[0], v[1], v[2])
    end

    # 稀疏矩阵出参的载体转换：非 void 的元素返回值（get_at/remove_at 的
    # Triple）→ [r,c,v] 数组；contains 的布尔值原样返回。
    def triple_result(method, result)
      %w[get_at remove_at].include?(method) ? triple_to_array(result) : result
    end

    # glist 顶层元素 → 矩阵观测形态：原子记整数值；子表记 nil 哨兵
    # （矩阵值域不含对象，glist.md §5 顶层快照形态）。
    def glist_to_matrix(e)
      e.is_a?(Ds::GList) ? nil : e
    end
  end

  # ---------------------------------------------------------------------------
  # MatrixSessions 第三节（M3 树族三结构：binarytree / bst / heap + 树遍历
  # 断言词的会话侧入口；reopen 分节说明见第二节注记）。
  # ---------------------------------------------------------------------------
  module MatrixSessions
    module_function

    # ---- M3 树族三结构会话工厂（WP-T4a spec 就绪后接入；层序断言用
    # items、深度优先断言用 traverse——遍历算法在 runner 层实现，不进入
    # 实现公开 API，00-naming §1.6 / FORMAT.md §3）----

    # 树遍历保留断言词的会话侧入口（各树会话的 traverse lambda 共用）：
    # 在数组载体（层序快照）上按完全二叉树位序递归展开深度优先序列。
    # order = "preorder"（根左右）/ "inorder"（左根右）/ "postorder"（左右根）。
    # i 越界即空子树（完全树无洞，位序即存在性）——与 R 版 tree_dfs_array
    # 同构（binarytree/heap 共用；bst 的二叉链表载体见 bst 会话工厂）。
    def tree_dfs_array(items, i, order)
      return [] if i >= items.length

      left = tree_dfs_array(items, (2 * i) + 1, order)
      right = tree_dfs_array(items, (2 * i) + 2, order)
      root = [items[i]]
      case order
      when "preorder" then root + left + right
      when "inorder" then left + root + right
      else left + right + root # postorder
      end
    end

    # 二叉链表结点载体的深度优先遍历（bst 用）：node 为实现内部结点
    #（key/left/right，nil = 空子树），order 语义同上。
    def tree_dfs_node(node, order)
      return [] if node.nil?

      left = tree_dfs_node(node.left, order)
      right = tree_dfs_node(node.right, order)
      root = [node.key]
      case order
      when "preorder" then root + left + right
      when "inorder" then left + root + right
      else left + right + root # postorder
      end
    end

    # binarytree 会话工厂（契约 binarytree.md §4 六方法 / §5 规范顺序 =
    # 层序）。快照走实现公开面：each 即层序（Enumerable 契约）。
    def make_binarytree_session
      target = Ds::BinaryTree.new
      items = -> { target.to_a }
      traverse = ->(order) { tree_dfs_array(target.to_a, 0, order) }
      call = ->(method, args) { dispatch(target, TREE_WORDS, "binarytree", method, args) }
      Session.new(Ds::BinaryTree::SPEC_ID, -> { target.size }, items, call, traverse)
    end

    # bst 会话工厂（契约 bst.md §4 九方法 / §5 规范顺序 = 中序，即有序键
    # 序列——assert_items 与 assert_inorder 在本结构下语义一致）。bst 不
    # include Enumerable（find 避让，bst.rb 类注释）且中序观测不属公开
    # API——快照/遍历走中序递归收集（白盒只读：@root 结点链上只读收集，
    # 不改任何内部状态）。
    def make_bst_session
      target = Ds::BST.new
      items = -> { bst_inorder_snapshot(target) }
      traverse = ->(order) { tree_dfs_node(bst_root(target), order) }
      call = ->(method, args) { dispatch(target, BST_WORDS, "bst", method, args) }
      Session.new(Ds::BST::SPEC_ID, -> { target.size }, items, call, traverse)
    end

    # heap 会话工厂（契约 heap.md §4 七方法 / §5 规范顺序 = 层序 = 数组
    # 顺序本身）。快照走 each（层序，Enumerable 契约）。
    def make_heap_session
      target = Ds::Heap.new
      items = -> { target.to_a }
      traverse = ->(order) { tree_dfs_array(target.to_a, 0, order) }
      call = ->(method, args) { dispatch(target, HEAP_WORDS, "heap", method, args) }
      Session.new(Ds::Heap::SPEC_ID, -> { target.size }, items, call, traverse)
    end

    # bst 的中序快照（assert_items 口径，bst.md §5）：白盒只读——@root
    # 结点链上中序递归收集，不改任何内部状态（bst 无公开迭代面，见
    # make_bst_session 注记）。
    def bst_inorder_snapshot(target)
      tree_dfs_node(bst_root(target), "inorder")
    end

    # bst 的根结点白盒只读取口（对照 R 版 __enclos_env__ 私有通道：Ruby 的
    # 实例变量在 instance_variable_get 通道下只读取出，不触碰内部状态）。
    def bst_root(target)
      target.instance_variable_get(:@root)
    end
  end

  # ---------------------------------------------------------------------------
  # MatrixSessions 第四节（M3 次批树族三结构：avl / rbtree / huffman +
  # 二叉链表层序快照辅助；reopen 分节说明见第二节注记）。avl/rbtree 同
  # bst 为二叉链表 + 中序规范顺序；huffman 为二叉链表 + 层序规范顺序。
  # ---------------------------------------------------------------------------
  module MatrixSessions
    module_function

    # ---- M3 次批三结构会话工厂（WP-T4b spec 就绪后接入；avl/rbtree 九方法
    # 同构 bst，huffman 五方法最小集）----

    # avl 词表（契约 avl.md §4 九方法，与 BST_WORDS 同形）。
    AVL_WORDS = BST_WORDS

    # rbtree 词表（契约 rbtree.md §4 九方法，与 BST_WORDS 同形）。
    RBTREE_WORDS = BST_WORDS

    # huffman 词表（契约 huffman.md §4 五方法最小集，TREE_WORDS 子集——
    # 无 erase/find/min/max）。
    HUFFMAN_WORDS = {
      "insert" => [1, true], "contains" => [1, false],
      "size" => [0, false], "empty" => [0, false], "clear" => [0, true]
    }.freeze

    # avl 会话工厂（契约 avl.md §4 九方法 / §5 规范顺序 = 中序——与 bst
    # 同口径）。avl 不 include Enumerable（find 避让，同 bst），中序/先序
    # 快照走白盒只读（@root 结点链上 tree_dfs_node 递归收集，不改状态）。
    def make_avl_session
      target = Ds::Avl.new
      items = -> { tree_dfs_node(linked_root(target), "inorder") }
      traverse = ->(order) { tree_dfs_node(linked_root(target), order) }
      call = ->(method, args) { dispatch(target, AVL_WORDS, "avl", method, args) }
      Session.new(Ds::Avl::SPEC_ID, -> { target.size }, items, call, traverse)
    end

    # rbtree 会话工厂（契约 rbtree.md §4 九方法 / §5 规范顺序 = 中序——与
    # bst/avl 同口径）。rbtree 不 include Enumerable（find 避让，同 bst），
    # 中序/先序快照走白盒只读（@root 结点链上 tree_dfs_node 递归收集）。
    def make_rbtree_session
      target = Ds::RbTree.new
      items = -> { tree_dfs_node(linked_root(target), "inorder") }
      traverse = ->(order) { tree_dfs_node(linked_root(target), order) }
      call = ->(method, args) { dispatch(target, RBTREE_WORDS, "rbtree", method, args) }
      Session.new(Ds::RbTree::SPEC_ID, -> { target.size }, items, call, traverse)
    end

    # huffman 会话工厂（契约 huffman.md §4 五方法 / §5 规范顺序 = 层序——
    # 与 binarytree/heap 同口径但载体为二叉链表而非数组）。层序快照走 BFS
    #（linked_level_order，白盒只读 @root 结点链）；先序/中序/后序走
    # tree_dfs_node（同 bst/avl/rbtree 的二叉链表深度优先遍历）。
    def make_huffman_session
      target = Ds::Huffman.new
      items = -> { linked_level_order(huffman_root(target)) }
      traverse = ->(order) { tree_dfs_node(huffman_root(target), order) }
      call = ->(method, args) { dispatch(target, HUFFMAN_WORDS, "huffman", method, args) }
      Session.new(Ds::Huffman::SPEC_ID, -> { target.size }, items, call, traverse)
    end

    # 二叉链表结点的层序快照（BFS，huffman.md §5 规范顺序 = 层序）：
    # 用队列从 root 逐层从左到右收集 node.key（nil = 空子树，跳过）。
    # 对照 binarytree/heap 的数组载体层序（= 数组顺序本身），二叉链表需
    # 显式 BFS——白盒只读，不改任何内部状态。
    def linked_level_order(root)
      return [] if root.nil?

      result = []
      queue = [root]
      until queue.empty?
        node = queue.shift
        result << node.key
        queue << node.left unless node.left.nil?
        queue << node.right unless node.right.nil?
      end
      result
    end

    # avl/rbtree 的根结点白盒只读取口（@root 实例变量，同 bst_root 口径）。
    def linked_root(target)
      target.instance_variable_get(:@root)
    end

    # huffman 的根结点白盒只读取口：归一后森林至多 1 棵，经 _root 方法取出
    #（实现提供的白盒通道，返回 @forest[0] 或 nil）。
    def huffman_root(target)
      target._root
    end
  end

  # ---------------------------------------------------------------------------
  # MatrixSessions 第五节（M3 尾批 + M4 + M5 六结构：unionfind / trie / hash /
  # skiplist / bloomfilter / graph；reopen 分节说明见第二节注记）。这些结构
  # 共用 TREE_WORDS 子集或自定义词表，规范顺序各异（升序/插入序/字典序）。
  # sorting 为 M6 算法函数库，非容器——会话形态特殊（第六节）。
  # ---------------------------------------------------------------------------
  module MatrixSessions
    module_function

    # ---- M3 尾批 / M4 / M5 六结构会话工厂 ----

    # unionfind 词表（契约 unionfind.md §4 六方法最小集，TREE_WORDS 子集——
    # 无 erase，find 非树族语义）。
    UNIONFIND_WORDS = {
      "insert" => [1, true], "find" => [1, false], "contains" => [1, false],
      "size" => [0, false], "empty" => [0, false], "clear" => [0, true]
    }.freeze

    # trie 词表（契约 trie.md §4 六方法最小集）。
    TRIE_WORDS = {
      "insert" => [1, true], "find" => [1, false], "contains" => [1, false],
      "size" => [0, false], "empty" => [0, false], "clear" => [0, true]
    }.freeze

    # hash 词表（契约 hash.md §4 七方法）。
    HASH_WORDS = {
      "insert" => [1, true], "erase" => [1, true], "find" => [1, false],
      "contains" => [1, false], "size" => [0, false], "empty" => [0, false],
      "clear" => [0, true]
    }.freeze

    # skiplist 词表（契约 skiplist.md §4 九方法，与 BST_WORDS 同形）。
    SKIPLIST_WORDS = BST_WORDS

    # bloomfilter 词表（契约 bloomfilter.md §4 五方法最小集）。
    BLOOMFILTER_WORDS = {
      "insert" => [1, true], "contains" => [1, false],
      "size" => [0, false], "empty" => [0, false], "clear" => [0, true]
    }.freeze

    # graph 词表（契约 graph.md §4 五方法最小集）。
    GRAPH_WORDS = {
      "insert" => [1, true], "contains" => [1, false],
      "size" => [0, false], "empty" => [0, false], "clear" => [0, true]
    }.freeze

    # unionfind 会话工厂（契约 §4 六方法 / §5 规范顺序 = 元素值升序，每元素
    # 对应其 find 根代表元）。include Enumerable，快照走 to_a（each 按升序
    # yield find(e)）。
    def make_unionfind_session
      target = Ds::UnionFind.new
      items = -> { target.to_a }
      call = ->(method, args) { dispatch(target, UNIONFIND_WORDS, "unionfind", method, args) }
      Session.new(Ds::UnionFind::SPEC_ID, -> { target.size }, items, call)
    end

    # trie 会话工厂（契约 §4 六方法 / §5 规范顺序 = 字典序）。trie 不 include
    # Enumerable（find 避让），字典序快照走白盒只读（@root 结点树深度优先
    # 收集——字符序 a-z 升序天然产生字典序）。
    def make_trie_session
      target = Ds::Trie.new
      items = -> { trie_lexicographic_snapshot(target) }
      call = ->(method, args) { dispatch(target, TRIE_WORDS, "trie", method, args) }
      Session.new(Ds::Trie::SPEC_ID, -> { target.size }, items, call)
    end

    # hash 会话工厂（契约 §4 七方法 / §5 规范顺序 = 插入序）。include Enumerable，
    # 快照走 to_a（each 按插入序 yield）。
    def make_hash_session
      target = Ds::Hash.new
      items = -> { target.to_a }
      call = ->(method, args) { dispatch(target, HASH_WORDS, "hash", method, args) }
      Session.new(Ds::Hash::SPEC_ID, -> { target.size }, items, call)
    end

    # skiplist 会话工厂（契约 §4 九方法 / §5 规范顺序 = 升序）。include
    # Enumerable，快照走 to_a（each 按升序 yield）。跳表非树结构，无 traverse
    # 入口（assert_preorder 等对跳表不适用，契约 §5 注记）。
    def make_skiplist_session
      target = Ds::SkipList.new
      items = -> { target.to_a }
      call = ->(method, args) { dispatch(target, SKIPLIST_WORDS, "skiplist", method, args) }
      Session.new(Ds::SkipList::SPEC_ID, -> { target.size }, items, call)
    end

    # bloomfilter 会话工厂（契约 §4 五方法 / §5 规范顺序不适用，assert_items
    # 恒为 []）。不 include Enumerable，快照恒为空数组。
    def make_bloomfilter_session
      target = Ds::BloomFilter.new
      items = -> { [] } # 布隆过滤器不存储元素，assert_items 恒为 []（契约 §5）
      call = ->(method, args) { dispatch(target, BLOOMFILTER_WORDS, "bloomfilter", method, args) }
      Session.new(Ds::BloomFilter::SPEC_ID, -> { target.size }, items, call)
    end

    # graph 会话工厂（契约 §4 五方法 / §5 规范顺序 = 顶点编号升序）。
    # include Enumerable，快照走 to_a（each 按顶点编号升序 yield）。
    def make_graph_session
      target = Ds::Graph.new
      items = -> { target.to_a }
      call = ->(method, args) { dispatch(target, GRAPH_WORDS, "graph", method, args) }
      Session.new(Ds::Graph::SPEC_ID, -> { target.size }, items, call)
    end

    # trie 的字典序快照（assert_items 口径，trie.md §5）：白盒只读——@root
    # 结点树深度优先收集（按子结点字符序 a-z 升序访问），天然产生字典序。
    # 不改任何内部状态。
    def trie_lexicographic_snapshot(target)
      root = target.instance_variable_get(:@root)
      trie_collect(root, +"")
    end

    # 递归收集字典序字符串序列：node 当前结点，prefix 已积累的前缀。
    def trie_collect(node, prefix)
      result = []
      result << prefix.dup if node.terminal
      # 子结点按字符序 a-z 升序访问（Hash 保插入序，排序保证确定性）。
      node.children.keys.sort.each do |ch|
        prefix << ch
        result.concat(trie_collect(node.children[ch], prefix))
        prefix.chop! # 回溯
      end
      result
    end
  end

  # ---------------------------------------------------------------------------
  # MatrixSessions 第六节（M6 算法函数库：sorting；reopen 分节说明见第二节
  # 注记）。sorting 为非容器——无实例化对象，sort 为模块方法（纯函数），会话
  # 形态特殊：每 op 独立调用 Ds::Sorting.sort(arr)，无跨 op 状态。
  # ---------------------------------------------------------------------------
  module MatrixSessions
    module_function

    # sorting 词表（契约 sorting.md §4：仅 sort 一个函数，参数 = 整数数组，
    # 非 void——返回有序数组）。
    SORTING_WORDS = {
      "sort" => [1, false]
    }.freeze

    # sorting 会话工厂（契约 §4 / 矩阵格式适配 §4）：sorting 为纯函数库，
    # 无实例化对象——每 op 独立调用 Ds::Sorting.sort(arr)。spec_id 取
    # Ds::Sorting::SPEC_ID（函数库层声明，非对象常量）。size/items 为占位
    #（sorting 无 size/items 概念，矩阵不用 assert_size/assert_items）。
    def make_sorting_session
      target = Ds::Sorting # 模块本身作为 target（sort 为 module_function）
      items = -> { [] } # sorting 无 assert_items（矩阵不用）
      call = lambda do |method, args|
        pair = SORTING_WORDS[method]
        if pair.nil?
          raise MatrixRunnerError,
                "sorting: method '#{method}' is not in the matrix word list"
        end
        require_args(method, args, pair[0])
        result = target.sort(args[0])
        pair[1] ? nil : result
      end
      Session.new(Ds::Sorting::SPEC_ID, -> { 0 }, items, call)
    end
  end
end

# ---------------------------------------------------------------------------
# 矩阵加载与启动对账（MatrixLoader）
# ---------------------------------------------------------------------------
module Ds
  # 矩阵文件定位/读取/文件头校验 + spec_version 对账（FORMAT.md §5）。
  module MatrixLoader
    # 向上试探的最大层级数（对齐 R 版 matrix_read_text 的 0..6 方案）。
    MAX_UP_LEVELS = 6

    module_function

    # 从测试工作目录逐级向上定位并读取 spec/tests/<adt>.json。为什么向上
    # 试探而不是锚死路径：rake test 的工作目录是 ruby/（向上 1 级即仓库
    # 根），但对从仓库根 / 其他子目录起跑的形态同样成立。
    def read_matrix_text(adt)
      (0..MAX_UP_LEVELS).each do |depth|
        parts = Array.new(depth, "..") + ["spec", "tests", "#{adt}.json"]
        path = File.join(*parts)
        return File.read(path) if File.exist?(path)
      end
      raise MatrixRunnerError,
            "cannot find spec/tests/#{adt}.json " \
            "(searched upward from the test working directory)"
    end

    # 读文件 + 解析 + 文件头校验（adt 字段与文件名一致，FORMAT.md §6）。
    def load_matrix(adt)
      root = MatrixJson.parse(read_matrix_text(adt))
      raise MatrixRunnerError, "matrix root must be an object" unless root.is_a?(Hash)

      adt_field = root["adt"]
      unless adt_field.is_a?(String)
        raise MatrixRunnerError,
              'matrix must have a string "adt" field (FORMAT.md section 3)'
      end
      unless adt_field == adt
        raise MatrixRunnerError,
              "matrix adt '#{adt_field}' does not match file name '#{adt}.json' " \
              "(FORMAT.md section 6)"
      end
      root
    end

    # SPEC_ID（"dslib.<adt>@<version>"）的 @ 后数字提取；畸形（缺 @ 或非数字
    # 尾巴）按对账失败报告。Integer() 对非数字串抛 ArgumentError——转译为
    # MatrixRunnerError，与对账失败同型。
    def spec_id_version(spec_id, adt)
      at = spec_id.index("@")
      if at.nil?
        raise MatrixRunnerError,
              "[adt #{adt}] malformed SPEC_ID '#{spec_id}' " \
              "(expected dslib.<adt>@<version>)"
      end
      Integer(spec_id[(at + 1)..])
    rescue ArgumentError
      raise MatrixRunnerError,
            "[adt #{adt}] malformed SPEC_ID version '#{spec_id}'"
    end

    # 启动对账（FORMAT.md §5、开发文档 §3.4）：矩阵 spec_version 必须等于
    # 实现 SPEC_ID 中 @ 后的版本号。对账失败即 CI 失败，不执行任何 case
    #（契约 bump 要求五语言矩阵同步——防漂移机制）。
    def check_spec_version(root, session, adt)
      sv = root["spec_version"]
      unless sv.is_a?(Integer)
        raise MatrixRunnerError,
              'matrix must have an integer "spec_version" field (FORMAT.md section 3)'
      end
      impl_version = spec_id_version(session.spec_id, adt)
      return true if impl_version == sv

      raise MatrixRunnerError,
            "[adt #{adt}] matrix spec_version=#{sv} does not match implementation " \
            "SPEC_ID '#{session.spec_id}' (dev doc section 3.4: " \
            "bump requires five-language sync)"
    end
  end
end

# ---------------------------------------------------------------------------
# case 执行器（MatrixExecutor）：逐 case / 逐 op 分派 + out 比对 + error 断言
# ---------------------------------------------------------------------------
module Ds
  # case 执行器：普通 case 逐 op 取被观测返回值与 "out" 逐位精确比对；
  # error case 断言「某 op 抛出携带 "dslib.<CODE>" 的异常」且不做 out 比对。
  # 失败语义（对齐 C++ ADD_FAILURE 的累积 / R 版的收集汇总）：case 级失败
  # 消息收集，全部 case 跑完后一次性 raise 汇总（一条消息给出全部定位）。
  module MatrixExecutor
    # error case 的 record：断言失败即中止（error case 内失败不累积，
    # fail fast——对齐 R 版 error case 的 record 直抛写法）。
    FAIL_FAST = ->(message) { raise MatrixRunnerError, message }

    module_function

    # 跑全部 case：对账（失败即上抛，不执行 case）→ 逐 case 执行 → 失败
    # 汇总。全部通过返回 true；任一失败 raise（消息含全部失败定位）。
    # case 非对象 / 缺 "cases" 数组属矩阵级缺陷，直接上抛（中断全部）。
    def run(adt, factory)
      root = MatrixLoader.load_matrix(adt)
      MatrixLoader.check_spec_version(root, factory.call, adt)
      cases = root["cases"]
      raise MatrixRunnerError, 'matrix must have a "cases" array' unless cases.is_a?(Array)

      failures = []
      cases.each_with_index do |case_obj, i|
        raise MatrixRunnerError, "case #{i} must be an object" unless case_obj.is_a?(Hash)

        failures << run_case(case_obj, factory, i)
      end
      raise MatrixRunnerError, failures.join("\n") unless failures.compact.empty?

      true
    end

    # 单个 case 分派：有 "error" 字段走错误断言路径，否则走 out 比对路径。
    # 返回失败消息或 nil（矩阵级结构缺陷同样按本 case 失败记录，其余 case
    # 继续——对齐 C++ 的逐 case 非致命断言）。
    def run_case(case_obj, factory, index)
      ops = case_obj["ops"]
      raise MatrixRunnerError, 'missing "ops" array' unless ops.is_a?(Array)

      if case_obj.key?("error")
        run_error_case(case_obj["error"], ops, factory.call, index)
      else
        run_normal_case(ops, case_obj["out"], factory.call, index)
      end
      nil
    rescue MatrixRunnerError => e
      "[case #{index}] #{e.message}"
    end

    # error case 执行：断言「某 op 抛出携带 "dslib.<CODE>" 的异常」，且
    # 不做任何 out 比对（FORMAT.md §4）。捕获即 case 语义结束（后续 op 的
    # 前置状态已不成立）。二分捕获（对齐 C++ 的 RunnerError / std::exception
    # 与 R 版的自定义 condition 类）：MatrixRunnerError（矩阵/词表/断言
    # 缺陷）原样上抛，不当作被测异常；其余异常才做 "dslib.<CODE>" 消息
    # 断言。整程未抛错 → 报「no exception was thrown」（方向性兜底）。
    def run_error_case(code, ops, session, index)
      raise MatrixRunnerError, '"error" must be a string' unless code.is_a?(String)

      ops.each_with_index do |op, j|
        method, args = split_op(op, j)
        begin
          run_op(session, method, args, FAIL_FAST)
        rescue StandardError => e
          raise if e.is_a?(MatrixRunnerError)

          check_error_code(e, code, j, method)
          return # 异常抛出即 case 语义结束
        end
      end
      raise MatrixRunnerError,
            "expected error \"dslib.#{code}\" but no exception was thrown"
    end

    # error case 的消息断言：异常消息必须含 "dslib.<CODE>"（含即可——
    # 六实现的错误消息均为 "dslib.<CODE>: <细节>" 形态）。
    def check_error_code(err, code, op_index, method)
      return if err.message.include?("dslib.#{code}")

      raise MatrixRunnerError,
            "op #{op_index} (#{method}): expected exception carrying " \
            "\"dslib.#{code}\", got: #{err.message}"
    end

    # 普通 case 的 out 结构校验（FORMAT.md §1：out 与 ops 等长、一一对应）。
    def check_out_shape(out, ops)
      raise MatrixRunnerError, 'missing "out" array' unless out.is_a?(Array)
      return if out.length == ops.length

      raise MatrixRunnerError,
            "\"out\" length #{out.length} != \"ops\" length #{ops.length} " \
            "(FORMAT.md section 1)"
    end

    # 普通 case 执行：逐 op 取被观测返回值，与 "out" 逐位精确比对。值不
    # 匹配 / 断言失败只记录不中断（状态仍有效，继续收集后续失败——对齐
    # C++ ADD_FAILURE 的累积语义）；未预期的异常（case 无 "error" 字段）
    # 状态不明——中止本 case（observe_op 内转译后上抛，由 run_case 记录）。
    def run_normal_case(ops, out, session, index)
      check_out_shape(out, ops)
      failures = []
      record = ->(message) { failures << message }
      ops.each_with_index do |op, j|
        method, args = split_op(op, j)
        result = observe_op(session, method, args, record, j)
        expected = out[j]
        unless MatrixJson.equal(result, expected)
          record.call("op #{j} (#{method}): expected #{MatrixJson.to_text(expected)}, " +
                      "got #{MatrixJson.to_text(result)}")
        end
      end
      raise MatrixRunnerError, failures.join("; ") unless failures.empty?

      nil
    end

    # 普通 case 的单 op 执行 + 未预期异常的中止性报告。二分捕获：矩阵/词表
    # 缺陷（MatrixRunnerError）原样上抛（对齐 C++ 的 RunnerError 分支，由
    # run_case 按矩阵缺陷记录）；其余异常转译「未预期异常」后中止本 case。
    def observe_op(session, method, args, record, op_index)
      run_op(session, method, args, record)
    rescue StandardError => e
      raise if e.is_a?(MatrixRunnerError)

      raise MatrixRunnerError,
            "op #{op_index} (#{method}): unexpected exception " \
            "(case has no \"error\" field): #{e.message}"
    end

    # 执行一条 op（保留断言 op 或普通方法），返回被观测的 result。
    def run_op(session, method, args, record)
      if method == "assert_size"
        assert_size_op(session, args, record)
      elsif method == "assert_items"
        assert_items_op(session, args, record)
      elsif TREE_ASSERT_WORDS.key?(method)
        assert_traversal_op(session, method, args, record)
      else
        session.call.call(method, args) # 普通方法（异常原样向上传播）
      end
    end

    # 树遍历保留断言词（FORMAT.md §3，M3 树族起用）：assert_preorder /
    # assert_inorder / assert_postorder → 会话 traverse 入口的 order 参数。
    TREE_ASSERT_WORDS = {
      "assert_preorder" => "preorder",
      "assert_inorder" => "inorder",
      "assert_postorder" => "postorder"
    }.freeze

    # 树遍历断言 op：断言「深度优先遍历（先序/中序/后序）所得结点值序列与
    # 预期数组逐位相等」。遍历算法由各树会话的 traverse 入口承载（runner
    # 层实现，不调用实现公开 API——00-naming §1.6）；未提供 traverse 的
    # 会话（线性结构）用此断言词即矩阵缺陷。result 恒记 null（FORMAT.md §3）；
    # 断言失败经 record 上报后继续（不中断本 case）。
    def assert_traversal_op(session, method, args, record)
      unless args.length == 1 && args[0].is_a?(Array)
        raise MatrixRunnerError, "#{method} expects exactly one array argument"
      end
      if session.traverse.nil?
        raise MatrixRunnerError,
              "#{method}: target session has no traversal observation"
      end
      order = TREE_ASSERT_WORDS[method]
      actual = session.traverse.call(order)
      unless MatrixJson.equal(actual, args[0])
        record.call("#{method}: expected #{MatrixJson.to_text(args[0])}, " \
                    "actual #{MatrixJson.to_text(actual)}")
      end
      nil
    end

    # assert_size 保留词：runner 层实现，不调用实现公开 API。result 恒记
    # null（FORMAT.md §3）；断言失败经 record 上报后继续（不中断本 case）。
    def assert_size_op(session, args, record)
      unless args.length == 1 && args[0].is_a?(Integer)
        raise MatrixRunnerError, "assert_size expects exactly one integer argument"
      end
      actual = session.size.call
      unless actual == args[0]
        record.call("assert_size: expected #{args[0]}, actual #{actual}")
      end
      nil
    end

    # assert_items 保留词：与 assert_size 同构，比对「结构内部元素的规范
    # 顺序快照」（session.items 按各契约 §5 迭代顺序产出）。
    def assert_items_op(session, args, record)
      unless args.length == 1 && args[0].is_a?(Array)
        raise MatrixRunnerError, "assert_items expects exactly one array argument"
      end
      actual = session.items.call
      unless MatrixJson.equal(actual, args[0])
        record.call("assert_items: expected #{MatrixJson.to_text(args[0])}, " +
                    "actual #{MatrixJson.to_text(actual)}")
      end
      nil
    end

    # 把一条 op（JSON 数组形态 [方法名, 参数...]）拆成 method + args；
    # 结构非法（非数组 / 空数组 / 首元素非字符串）报矩阵级失败。
    def split_op(op_value, op_index)
      ok = op_value.is_a?(Array) && !op_value.empty? && op_value[0].is_a?(String)
      unless ok
        raise MatrixRunnerError, "op #{op_index}: expected [method, args...] array"
      end
      [op_value[0], op_value[1..]]
    end
  end
end

# ---------------------------------------------------------------------------
# 聚合入口 + ADT 注册表（MatrixRunner）
# ---------------------------------------------------------------------------
module Ds
  # 聚合入口：注册表 + run（对账 + 逐 case 执行）。
  module MatrixRunner
    # ADT 注册表（开发文档 §10 演进规则：新 ADT = 加一行注册，runner 主体
    # 零改动）。六结构全量接入（WP-RB-RUN）：stack / seqlist / linklist /
    # doublylinklist / queue / deque；M2 三结构接入（WP-RB-M2）：string /
    # sparsematrix / glist；M3 首批三结构接入：binarytree / bst / heap；
    # M3 次批三结构接入（LANE-RB-M3b）：avl / rbtree / huffman；M3 尾批 +
    # M4 + M5 + M6 七结构接入（LANE-RB-REMAINING）：unionfind / trie / hash
    # / skiplist / bloomfilter / graph / sorting——二十二结构全注册。
    REGISTRY = {
      "stack" => MatrixSessions.method(:make_stack_session),
      "seqlist" => MatrixSessions.method(:make_seqlist_session),
      "linklist" => MatrixSessions.method(:make_linklist_session),
      "doublylinklist" => MatrixSessions.method(:make_doublylinklist_session),
      "queue" => MatrixSessions.method(:make_queue_session),
      "deque" => MatrixSessions.method(:make_deque_session),
      "string" => MatrixSessions.method(:make_string_session),
      "sparsematrix" => MatrixSessions.method(:make_sparsematrix_session),
      "glist" => MatrixSessions.method(:make_glist_session),
      "binarytree" => MatrixSessions.method(:make_binarytree_session),
      "bst" => MatrixSessions.method(:make_bst_session),
      "heap" => MatrixSessions.method(:make_heap_session),
      "avl" => MatrixSessions.method(:make_avl_session),
      "rbtree" => MatrixSessions.method(:make_rbtree_session),
      "huffman" => MatrixSessions.method(:make_huffman_session),
      "unionfind" => MatrixSessions.method(:make_unionfind_session),
      "trie" => MatrixSessions.method(:make_trie_session),
      "hash" => MatrixSessions.method(:make_hash_session),
      "skiplist" => MatrixSessions.method(:make_skiplist_session),
      "bloomfilter" => MatrixSessions.method(:make_bloomfilter_session),
      "graph" => MatrixSessions.method(:make_graph_session),
      "sorting" => MatrixSessions.method(:make_sorting_session)
    }.freeze

    class << self
      # 跑一个矩阵文件：注册表查工厂 → 对账 + 逐 case 执行（Executor.run）。
      # 全部通过返回 true；任一失败 raise MatrixRunnerError（汇总消息）。
      def run(adt)
        factory = REGISTRY[adt]
        if factory.nil?
          raise MatrixRunnerError,
                "no registered Ruby implementation for adt '#{adt}'"
        end
        MatrixExecutor.run(adt, factory)
      end
    end
  end
end

# ---------------------------------------------------------------------------
# 模块函数入口：Ds.matrix_run(adt)
# ---------------------------------------------------------------------------
module Ds
  module_function

  # 矩阵 runner 模块函数入口：读 spec/tests/<adt>.json，对该 ADT 的 Ruby
  # 实现执行全部 case——启动对账 + 逐 op 分派 + out 逐位精确比对 + error
  # 断言 + assert_size/assert_items 保留词。行为对齐
  # cpp/tests/matrix_runner.cpp 与 r/R/matrix_runner.R（同一契约、同一
  # 矩阵的跨语言一致性）。
  #
  # 失败语义：全部 case 通过返回 true；任一失败 raise MatrixRunnerError，
  # 消息汇总全部失败定位（"[case i] op j (method): expected ... got ..."）。
  #
  # 例：Ds.matrix_run("stack")
  def matrix_run(adt)
    MatrixRunner.run(adt)
  end
end
