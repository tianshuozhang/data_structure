<?php

declare(strict_types=1);

/**
 * DsLib\MatrixRunner — 矩阵 runner：读 spec/tests/*.json，对六个 M1 结构的 PHP 实现
 * 执行操作序列，跑通「同一契约 + 同一矩阵」的 PHP 端跨语言一致性链路
 * （开发文档 §4、FORMAT.md；行为对齐 python/src/dslib/matrix_runner.py 与
 * cpp/tests/matrix_runner.cpp / r/R/matrix_runner.R，只参照行为语义，不搬 C++/R 结构）。
 *
 * 教学定位（本文件是两部分教学素材，PHP 车道 M1 交付物）：
 *   1. 极简 JSON 解析器（JsonParser 类）：递归下降解析的经典入门范例——只覆盖矩阵
 *      白名单类型（FORMAT.md §2：整数/短字符串/布尔/null/同质数组/对象），浮点在
 *      词法层直接拒绝（「解析器即规范」：矩阵格式禁止项由解析器兜底）。有意不使用
 *      内建 json_decode——教学解析器是交付物，与 C++/Python/R 版同构。
 *   2. ADT 注册表 + case 执行器：数据驱动测试——新 ADT 接入 = 注册表加一行工厂，
 *      runner 主体零改动（开发文档 §10 演进规则）。
 *
 * 行为契约（FORMAT.md，逐条对齐 Python 版矩阵 runner）：
 *   - 启动对账：矩阵文件头 spec_version 必须与实现 SPEC_ID（"dslib.<adt>@<version>"
 *     的 @ 后数字）一致，不一致即失败（FORMAT.md §5）；
 *   - 逐 op 分派：方法名 + 参数个数校验（词表封闭，个数不符即矩阵缺陷）；
 *   - out 逐位精确比对：类型敏感——PHP 的坑是 0 == null、"" == null、true == "x"
 *     等松散比较（PHP 8 仍对数字字符串宽松）：本 runner 的元素与比对载体是
 *     「标签 + 载荷」的 Json 值（对齐 Python 版 Json dataclass），相等必先过 kind 门
 *     （bool/int/null 是不同 kind），坑在表示层面被切断；
 *   - error case：断言「某 op 抛出异常且消息含 "dslib.<CODE>"」，不做任何 out 比对
 *     （FORMAT.md §4——以此区分「真的抛了错」与「返回值碰巧等于预期」）；
 *   - assert_size / assert_items 保留词：runner 层实现，不进入实现公开 API
 *     （00-naming §1.6）；断言 op 的 result 恒记 null（FORMAT.md §3），快照按各契约
 *     §5 的规范迭代顺序收集；
 *   - 失败累积：普通 case 内值不匹配/断言失败只记录、不中断本 case（状态仍有效，
 *     继续收集后续 op 的失败信息——对齐 C++ 的 ADD_FAILURE 非致命语义）；case 级失败
 *     不影响其他 case；矩阵级缺陷（文件不可读 / JSON 非法 / spec_version 对不上 /
 *     词表外方法 / 参数个数不符）同样走失败通道。run 汇总全部失败明细返回
 *     （空列表 = 全部通过，非空 = 失败，供 PHPUnit 定位）。
 *
 * 本机无 PHP 环境——语法人工自查（重点：strict_types、类型声明、JSON 解析器边界、
 * PHP 0 == null 松散比较坑）。矩阵路径向上试探：锚定本源文件位置（__DIR__）向上
 * 0..6 级找 spec/tests/<adt>.json（对齐 Python 版「锚定 + 向上试探」方案，对 cwd 差异免疫）。
 */

namespace DsLib;

/**
 * runner 层错误（矩阵文件不可读 / 格式非法 / 浮点词法拒绝 / 词表外方法 / 参数个数不符）。
 *
 * 注意与 ADT 错误（"dslib.<CODE>"，spec/errors.json）区分：后者是被测实现的行为
 * （error case 的断言对象），前者是 runner 或矩阵自身的缺陷（直接判失败）。
 * 自定义异常类供 error case 执行器区分「矩阵/词表缺陷」与「实现抛的 ADT 异常」
 * （对齐 Python 版 MatrixRunnerError / C++ 的 RunnerError / std::exception 二分捕获）。
 */
final class MatrixRunnerError extends \Exception
{
}

/**
 * json 值：矩阵白名单共 6 种（FORMAT.md §2）。「标签 + 载荷」的朴素表示
 * （可读性优先；矩阵规模很小，空间代价可忽略）：
 *   kind = 'null' → 无载荷
 *   kind = 'bool' → bool_v：true / false
 *   kind = 'int'  → int_v：整数（矩阵禁止浮点，FORMAT.md §2）
 *   kind = 'str'  → str_v：短字符串
 *   kind = 'arr'  → arr_v：同质数组（矩阵约定）
 *   kind = 'obj'  → obj_v：键值对序列（对象仅出现在矩阵文件结构层，不进值域比较）
 *
 * 为什么不直接复用 PHP 原生值（null/bool/int/string/array）作比对载体：
 *   (1) 矩阵的类型敏感精确比对需要 kind 门——PHP 中 0 == null、"" == null、
 *       true == "x"（松散 ==），原生 == 无法区分，标签表示把坑切断在表示层面；
 *   (2) 作元素类型进入实现（Stack/SeqList 等的 mixed 元素）时，类型敏感的
 *       equals（转发 self::same）让 contains 的比较同样类型敏感（对齐 Python 版
 *       Json.__eq__ 转发 json_equal——相等的唯一权威定义，单一事实源）。
 */
final class Json
{
    private function __construct(
        public readonly string $kind,
        public readonly mixed $bool_v = null,
        public readonly ?int $int_v = null,
        public readonly ?string $str_v = null,
        public readonly ?array $arr_v = null,
        public readonly ?array $obj_v = null,
    ) {
    }

    /** null 值（void 操作的 result 恒记 null，FORMAT.md §1）。 */
    public static function nullValue(): self
    {
        return new self('null');
    }

    /** 布尔值（empty/contains 等谓词方法的观测形态）。 */
    public static function boolean(bool $b): self
    {
        return new self('bool', bool_v: $b);
    }

    /** 整数值（size 观测与下标/整数元素的承载形态）。 */
    public static function integer(int $i): self
    {
        return new self('int', int_v: $i);
    }

    /** 短字符串值。 */
    public static function string(string $s): self
    {
        return new self('str', str_v: $s);
    }

    /** 同质数组（assert_items 快照与嵌套元素的承载形态）。@param list<self> $items */
    public static function array_(array $items): self
    {
        return new self('arr', arr_v: $items);
    }

    /** 对象（仅矩阵文件结构层：文件头 / case 头）。@param array<int, array{0:string, 1:self}> $members */
    public static function object_(array $members): self
    {
        return new self('obj', obj_v: $members);
    }

    /**
     * 元素级相等（contains 比较的依据之一，runner 内一律直调 self::same）。
     * 与非 Json 值恒不等（PHP mixed 比较：先验 is_object + 同类）。
     */
    public function equals(mixed $other): bool
    {
        return $other instanceof self && self::same($this, $other);
    }

    /**
     * 精确相等（FORMAT.md §2：数值比较一律精确，矩阵不含浮点）。
     *
     * 类型敏感：kind 不同恒不等（bool/int/null 是不同 kind——PHP 的 0 == null、
     * true == "x" 松散比较坑被 kind 门切断）；数组递归比较；对象不参与矩阵值域
     * 比较（仅文件结构层），返回 false。
     */
    public static function same(self $a, self $b): bool
    {
        if ($a->kind !== $b->kind) {
            return false;
        }
        switch ($a->kind) {
            case 'null':
                return true;
            case 'bool':
                return $a->bool_v === $b->bool_v;
            case 'int':
                return $a->int_v === $b->int_v;
            case 'str':
                return $a->str_v === $b->str_v;
            case 'arr':
                if (\count($a->arr_v) !== \count($b->arr_v)) {
                    return false;
                }
                foreach ($a->arr_v as $k => $x) {
                    if (!self::same($x, $b->arr_v[$k])) {
                        return false;
                    }
                }

                return true;
        }

        return false;  // obj 不参与矩阵值域比较
    }

    /** 在对象里按键查找，找不到返回 null（调用方判 null 给错误消息）。键值对序列线性查。 */
    public static function find(self $obj, string $key): ?self
    {
        foreach ($obj->obj_v ?? [] as [$k, $v]) {
            if ($k === $key) {
                return $v;
            }
        }

        return null;
    }

    /** 诊断用文本化（仅给失败消息定位用，不是完整 JSON 序列化）。 */
    public static function toText(self $v): string
    {
        switch ($v->kind) {
            case 'null':
                return 'null';
            case 'bool':
                return $v->bool_v ? 'true' : 'false';
            case 'int':
                return (string) $v->int_v;
            case 'str':
                return '"' . $v->str_v . '"';
            case 'arr':
                return '[' . \implode(', ', \array_map(static fn (self $e): string => self::toText($e), $v->arr_v)) . ']';
        }

        return '{...}';  // 对象仅出现在文件结构层，不进失败消息
    }
}

/**
 * 极简 JSON 解析器：一个位置下标 + 每种语法结构一个 parse* 方法，与 ECMA-404
 * 文法子集一一对应。为什么手写而不用内建 json_decode：教学解析器是交付物
 * （与 C++/Python/R 版同构），且矩阵文法极小——这正是它的教学价值；同时浮点在
 * 词法层死掉（「解析器即规范」）。
 *
 * 位置推进用整数下标 $pos（0-based，只前进，不回溯）。
 */
final class JsonParser
{
    /** 字符串转义白名单（JSON 常见转义；\u 转义按白名单思维直接拒绝）。 */
    private const ESCAPES = ['"' => '"', '\\' => '\\', '/' => '/', 'n' => "\n",
        't' => "\t", 'r' => "\r", 'b' => "\b", 'f' => "\f", ];

    private string $text;
    private int $pos = 0;  // 当前读取位置（0-based；越过文本末尾即到尽头，只前进不回退）

    public function __construct(string $text)
    {
        $this->text = $text;
    }

    /** 入口：解析一个完整 JSON 值，并拒绝值尾部的多余字符。 */
    public function parse(): Json
    {
        $this->skipWs();
        $value = $this->parseValue();
        $this->skipWs();
        if ($this->pos !== \strlen($this->text)) {
            $this->fail('trailing characters after JSON value');
        }

        return $value;
    }

    /** 词法/语法错误统一出口：携带偏移量抛 runner 层错误。 */
    private function fail(string $message): never
    {
        throw new MatrixRunnerError("matrix json parse error at offset {$this->pos}: {$message}");
    }

    /** 严格前瞻（不消费）：已到末尾仍想要字符 = 格式错误。 */
    private function peek(): string
    {
        if ($this->pos >= \strlen($this->text)) {
            $this->fail('unexpected end of input');
        }

        return $this->text[$this->pos];
    }

    /** 安全前瞻（不消费）：已到末尾返回空串，供「可能到结尾」的判断用。 */
    private function peekOrEnd(): string
    {
        return $this->text[$this->pos] ?? '';
    }

    /** 一位十进制数字判定（比较形而非 ctype_digit：ctype 会接受高位字节；
     * 矩阵文件全部为 ASCII——FORMAT.md 值编码表，码点比较安全）。 */
    private static function isDigit(string $ch): bool
    {
        return $ch >= '0' && $ch <= '9';
    }

    /** 空白跳过：逐字符判断 + 每轮前移一位（空白集 " \t\n\r"，对照 C++/Python 版）。 */
    private function skipWs(): void
    {
        while ($this->pos < \strlen($this->text)
            && \strpos(" \t\n\r", $this->text[$this->pos]) !== false) {
            ++$this->pos;
        }
    }

    /** 字面量匹配（null / true / false），不匹配即报错。子串越过末尾自动截短，
     * 与字面量必然不等——不会错读，只会按格式错误报错。 */
    private function expectWord(string $word): void
    {
        if (\substr($this->text, $this->pos, \strlen($word)) !== $word) {
            $this->fail("invalid literal, expected '{$word}'");
        }
        $this->pos += \strlen($word);  // 整词消费（一次推进 n 格）
    }

    /** 文法入口：<value> := null | true | false | <int> | <string> | <array> | <object>。 */
    private function parseValue(): Json
    {
        $ch = $this->peek();
        if ($ch === 'n') {
            $this->expectWord('null');

            return Json::nullValue();
        }
        if ($ch === 't') {
            $this->expectWord('true');

            return Json::boolean(true);
        }
        if ($ch === 'f') {
            $this->expectWord('false');

            return Json::boolean(false);
        }
        if ($ch === '"') {
            return Json::string($this->parseString());
        }
        if ($ch === '[') {
            return $this->parseArray();
        }
        if ($ch === '{') {
            return $this->parseObject();
        }
        if ($ch === '-' || self::isDigit($ch)) {
            return $this->parseInt();
        }
        $this->fail("unexpected character '{$ch}'");
    }

    /**
     * 整数：可选负号 + 数字串。矩阵禁止浮点（FORMAT.md §2），故在词法层直接
     * 拒绝 '.'/'e'/'E'——「解析器即规范」，非法矩阵在这里就死掉而不是带病比对。
     */
    private function parseInt(): Json
    {
        $start = $this->pos;
        if ($this->peekOrEnd() === '-') {
            ++$this->pos;  // 消费负号
        }
        if (!self::isDigit($this->peekOrEnd())) {
            $this->fail('digit expected');
        }
        while (self::isDigit($this->peekOrEnd())) {
            ++$this->pos;  // 消费一位数字
        }
        $nxt = $this->peekOrEnd();
        if ($nxt === '.' || $nxt === 'e' || $nxt === 'E') {
            $this->fail('floating-point numbers are not allowed in the matrix (FORMAT.md section 2)');
        }

        return Json::integer((int) \substr($this->text, $start, $this->pos - $start));
    }

    /**
     * 字符串：双引号包裹；仅支持 JSON 常见转义，\u 转义按白名单思维直接拒绝
     * （转义白名单表 ESCAPES）。缓冲用字符串拼接，闭引号处返回。
     */
    private function parseString(): string
    {
        if ($this->peek() !== '"') {
            $this->fail("string must start with '\"'");
        }
        ++$this->pos;  // 消费开引号
        $out = '';
        while (true) {
            if ($this->pos >= \strlen($this->text)) {
                $this->fail('unterminated string');
            }
            $ch = $this->text[$this->pos];
            ++$this->pos;
            if ($ch === '"') {
                return $out;  // 闭引号：字符串结束
            }
            if ($ch !== '\\') {
                $out .= $ch;  // 普通字符直接收集
                continue;
            }
            if ($this->pos >= \strlen($this->text)) {
                $this->fail('unterminated escape');
            }
            $esc = $this->text[$this->pos];
            ++$this->pos;
            if (!\array_key_exists($esc, self::ESCAPES)) {
                $this->fail("unsupported escape '\\{$esc}'");
            }
            $out .= self::ESCAPES[$esc];
        }
    }

    /** 数组：'[' (<value> (',' <value>)*)? ']'；空数组与尾随逗号（后者会被
     * 下一轮 parseValue 的 'unexpected character' 自然拒绝）都正确处理。 */
    private function parseArray(): Json
    {
        ++$this->pos;  // 消费 '['
        /** @var list<Json> $elements */
        $elements = [];
        $this->skipWs();
        if ($this->peekOrEnd() === ']') {
            ++$this->pos;  // 空数组

            return Json::array_($elements);
        }
        while (true) {
            $this->skipWs();
            $elements[] = $this->parseValue();
            $this->skipWs();
            $ch = $this->peek();
            if ($ch === ']') {
                ++$this->pos;

                return Json::array_($elements);
            }
            if ($ch !== ',') {
                $this->fail("expected ',' or ']' inside array");
            }
            ++$this->pos;  // 消费 ','，进入下一元素
        }
    }

    /**
     * 对象：'{' (<string> ':' <value> (',' <string> ':' <value>)*)? '}'。
     *
     * 对象只出现在矩阵文件结构层（文件头 / case 头），矩阵值域不含对象；成员以
     * [键, 值] 对的 list 存放（对齐 Python 版 list[tuple[str, Json]]），find 按名线性查。
     */
    private function parseObject(): Json
    {
        ++$this->pos;  // 消费 '{'
        /** @var array<int, array{0:string, 1:Json}> $members */
        $members = [];
        $this->skipWs();
        if ($this->peekOrEnd() === '}') {
            ++$this->pos;  // 空对象

            return Json::object_($members);
        }
        while (true) {
            $this->skipWs();
            $key = $this->parseString();
            $this->skipWs();
            if ($this->peek() !== ':') {
                $this->fail("expected ':' after object key");
            }
            ++$this->pos;  // 消费 ':'
            $this->skipWs();
            $members[] = [$key, $this->parseValue()];
            $this->skipWs();
            $ch = $this->peek();
            if ($ch === '}') {
                ++$this->pos;

                return Json::object_($members);
            }
            if ($ch !== ',') {
                $this->fail("expected ',' or '}' inside object");
            }
            ++$this->pos;  // 消费 ','，进入下一键值对
        }
    }
}

/**
 * 一个 ADT 会话：一个 case 构造一个新实例（case 之间状态独立），runner 通过
 * 三个观测入口驱动它。元素类型统一为 Json——矩阵元素白名单是整数/短字符串/
 * 布尔/null（FORMAT.md §2），对齐 Python 版：同一 runner 支持任意 ADT 的任意
 * 标量元素，无需为每种元素类型实例化不同的类。
 */
final class AdtSession
{
    /**
     * @param \Closure(): int $size assert_size 的观测入口（当前元素个数）
     * @param \Closure(): list<Json> $items assert_items 的观测入口（规范顺序元素快照，按各契约 §5 迭代顺序）
     * @param \Closure(string, list<Json>): Json $call 方法分派入口（void 操作返回 Json null——FORMAT.md §1；实现抛出的异常原样向上传播，由 case 执行器断言）
     */
    public function __construct(
        public readonly string $spec_id,
        public readonly \Closure $size,
        public readonly \Closure $items,
        public readonly \Closure $call,
    ) {
    }
}

/**
 * 矩阵 runner 主类（静态方法集；PSR-4 DsLib\MatrixRunner.php 单文件教学交付物）。
 *
 * 注册表 + case 执行器：读 spec/tests/<adt>.json → 启动对账 → 逐 case 执行
 * （普通 out 比对 / error 断言 / assert_* 保留词）。失败明细按
 * 「[matrix <adt>] [case i] op j (method): ...」格式逐行收集，空列表 = 全部通过。
 */
final class MatrixRunner
{
    /**
     * 十六结构会话工厂注册表（开发文档 §10：新 ADT = 加一行注册，runner 主体零改动）。
     * M1 六结构（stack/seqlist/linklist/doublylinklist/queue/deque）+
     * M2 三结构（string/sparsematrix/glist）+
     * M3 尾批（unionfind/trie）+
     * M4（graph）+
     * M5（hash/skiplist/bloomfilter）+
     * M6（sorting）——十六结构全注册。
     *
     * @return array<string, \Closure(): AdtSession>
     */
    private static function registry(): array
    {
        return [
            'stack' => static fn (): AdtSession => self::makeStackSession(),
            'seqlist' => static fn (): AdtSession => self::makeSeqListSession(),
            'linklist' => static fn (): AdtSession => self::makeLinkListSession(),
            'doublylinklist' => static fn (): AdtSession => self::makeDoublyLinkListSession(),
            'queue' => static fn (): AdtSession => self::makeQueueSession(),
            'deque' => static fn (): AdtSession => self::makeDequeSession(),
            'string' => static fn (): AdtSession => self::makeStrSession(),
            'sparsematrix' => static fn (): AdtSession => self::makeSparseMatrixSession(),
            'glist' => static fn (): AdtSession => self::makeGListSession(),
            'unionfind' => static fn (): AdtSession => self::makeUnionFindSession(),
            'trie' => static fn (): AdtSession => self::makeTrieSession(),
            'graph' => static fn (): AdtSession => self::makeGraphSession(),
            'hash' => static fn (): AdtSession => self::makeHashSession(),
            'skiplist' => static fn (): AdtSession => self::makeSkipListSession(),
            'bloomfilter' => static fn (): AdtSession => self::makeBloomFilterSession(),
            'sorting' => static fn (): AdtSession => self::makeSortingSession(),
        ];
    }

    /**
     * 工厂辅助：从注册表按 adt 名取会话工厂（注册表的统一入口）。
     *
     * 公开（对齐 Python 版 REGISTRY 公开访问）：单元测试与外部调用方按
     * adt 名取工厂自建会话；未注册的 adt 抛 runner 层错误。
     */
    public static function sessionFactory(string $adt): \Closure
    {
        $registry = self::registry();
        $factory = $registry[$adt] ?? null;
        if ($factory === null) {
            throw new MatrixRunnerError("no registered PHP implementation for adt '{$adt}'");
        }

        return $factory;
    }

    /** @return list<string> 已注册的 ADT 名（= spec/tests/<adt>.json 主名）。 */
    public static function registeredAdts(): array
    {
        return \array_keys(self::registry());
    }

    // ------------------------------------------------------------------
    // 六结构的会话工厂
    // ------------------------------------------------------------------

    /**
     * stack 会话工厂（契约 stack.md §4 六方法 / §5 规范顺序 = 栈底→栈顶）。
     *
     * 快照（消耗型结构无只读遍历）：在 clone 副本上逐次 pop，得 栈顶→栈底，
     * 反转即规范顺序（栈底→栈顶）。
     */
    private static function makeStackSession(): AdtSession
    {
        $s = new Stack();
        $items = static function () use ($s): array {
            $tmp = clone $s;  // PHP 显式 clone（副本操作不影响原实例）
            $topToBottom = [];
            while (!$tmp->empty()) {
                $topToBottom[] = $tmp->pop();
            }

            return \array_reverse($topToBottom);  // 栈顶→栈底 反转为 栈底→栈顶
        };
        $call = static function (string $method, array $args) use ($s): Json {
            switch ($method) {
                case 'push':
                    self::requireArgs($method, $args, 1);
                    $s->push($args[0]);

                    return Json::nullValue();  // void 操作 result 恒 null（FORMAT.md §1）
                case 'pop':
                    self::requireArgs($method, $args, 0);

                    return $s->pop();  // 返回被移除元素（FORMAT.md §1）
                case 'top':
                    self::requireArgs($method, $args, 0);

                    return $s->top();
                case 'size':
                    self::requireArgs($method, $args, 0);

                    return Json::integer($s->size());
                case 'empty':
                    self::requireArgs($method, $args, 0);

                    return Json::boolean($s->empty());
                case 'clear':
                    self::requireArgs($method, $args, 0);
                    $s->clear();

                    return Json::nullValue();
            }
            throw new MatrixRunnerError("stack: method '{$method}' is not in the matrix word list");
        };

        return new AdtSession(Stack::SPEC_ID, $s->size(...), $items, $call);
    }

    /**
     * seqlist 会话工厂（契约 seqlist.md §4 九方法 / §5 规范顺序 = 下标正序）。
     *
     * 快照：get_at 只读观测（快照不消耗状态，对照 stack 工厂的 clone+pop 写法）。
     */
    private static function makeSeqListSession(): AdtSession
    {
        $lst = new SeqList();
        $items = static function () use ($lst): array {
            $snapshot = [];
            for ($i = 0; $i < $lst->size(); ++$i) {
                $snapshot[] = $lst->get_at($i);
            }

            return $snapshot;
        };

        return new AdtSession(SeqList::SPEC_ID, $lst->size(...), $items, self::listDispatch('seqlist', $lst));
    }

    /**
     * linklist 会话工厂（契约 linklist.md §4 九方法 / §5 规范顺序 = 下标正序）。
     *
     * 快照与分派结构与 seqlist 同（行为对契约而非实现：两实现 get_at 均只读）。
     */
    private static function makeLinkListSession(): AdtSession
    {
        $lst = new LinkList();
        $items = static function () use ($lst): array {
            $snapshot = [];
            for ($i = 0; $i < $lst->size(); ++$i) {
                $snapshot[] = $lst->get_at($i);
            }

            return $snapshot;
        };

        return new AdtSession(LinkList::SPEC_ID, $lst->size(...), $items, self::listDispatch('linklist', $lst));
    }

    /** doublylinklist 会话工厂（契约 doublylinklist.md §4 九方法 / §5 头→尾正序）。 */
    private static function makeDoublyLinkListSession(): AdtSession
    {
        $lst = new DoublyLinkList();
        $items = static function () use ($lst): array {
            $snapshot = [];
            for ($i = 0; $i < $lst->size(); ++$i) {
                $snapshot[] = $lst->get_at($i);
            }

            return $snapshot;
        };

        return new AdtSession(DoublyLinkList::SPEC_ID, $lst->size(...), $items, self::listDispatch('doublylinklist', $lst));
    }

    /**
     * 线性表三结构（seqlist/linklist/doublylinklist）共用分派闭包。
     *
     * 方法集与各契约 §4 一一对应（get_at/set_at/insert_at/remove_at 带下标参数；
     * contains 带元素参数；其余无参）。三实现的公开方法集同构，分派闭包按契约
     * 词表统一转发；下标参数直接取 ->int_v（词表保证实参为整数；畸形矩阵由实现
     * 自身的 INVALID/BOUNDS 前置检查兜底）。contains 的实参是 Json：三实现的
     * 相等判定均为 ==（PHP 对象 == 走逐属性比较，Json 的 kind 属性即类型门——
     * 'int' vs 'bool' 属性字符串必不等，恰好类型敏感；对齐 Python 版 Json.__eq__
     * 转发 json_equal 的单一事实源设计）。
     *
     * @param SeqList|LinkList|DoublyLinkList $lst
     */
    private static function listDispatch(string $adt, SeqList|LinkList|DoublyLinkList $lst): \Closure
    {
        return static function (string $method, array $args) use ($adt, $lst): Json {
            switch ($method) {
                case 'get_at':
                    MatrixRunner::requireArgs($method, $args, 1);

                    return $lst->get_at($args[0]->int_v);
                case 'set_at':
                    MatrixRunner::requireArgs($method, $args, 2);
                    $lst->set_at($args[0]->int_v, $args[1]);

                    return Json::nullValue();
                case 'insert_at':
                    MatrixRunner::requireArgs($method, $args, 2);
                    $lst->insert_at($args[0]->int_v, $args[1]);

                    return Json::nullValue();
                case 'remove_at':
                    MatrixRunner::requireArgs($method, $args, 1);

                    return $lst->remove_at($args[0]->int_v);  // 返回被移除元素
                case 'append':
                    MatrixRunner::requireArgs($method, $args, 1);
                    $lst->append($args[0]);

                    return Json::nullValue();
                case 'contains':
                    MatrixRunner::requireArgs($method, $args, 1);

                    return Json::boolean($lst->contains($args[0]));
                case 'size':
                    MatrixRunner::requireArgs($method, $args, 0);

                    return Json::integer($lst->size());
                case 'empty':
                    MatrixRunner::requireArgs($method, $args, 0);

                    return Json::boolean($lst->empty());
                case 'clear':
                    MatrixRunner::requireArgs($method, $args, 0);
                    $lst->clear();

                    return Json::nullValue();
            }
            throw new MatrixRunnerError("{$adt}: method '{$method}' is not in the matrix word list");
        };
    }

    /**
     * queue 会话工厂（契约 queue.md §4 六方法 / §5 规范顺序 = 队头→队尾）。
     *
     * 快照：clone 副本逐次 dequeue，出队序恰是队头→队尾（消耗型结构无只读遍历，
     * 副本上出队不影响原队列——对照 stack 工厂）。
     */
    private static function makeQueueSession(): AdtSession
    {
        $q = new Queue();
        $items = static function () use ($q): array {
            $tmp = clone $q;
            $headToTail = [];
            while (!$tmp->empty()) {
                $headToTail[] = $tmp->dequeue();  // 出队序恰是队头→队尾
            }

            return $headToTail;
        };
        $call = static function (string $method, array $args) use ($q): Json {
            switch ($method) {
                case 'enqueue':
                    self::requireArgs($method, $args, 1);
                    $q->enqueue($args[0]);

                    return Json::nullValue();
                case 'dequeue':
                    self::requireArgs($method, $args, 0);

                    return $q->dequeue();  // 返回被移除元素
                case 'front':
                    self::requireArgs($method, $args, 0);

                    return $q->front();
                case 'size':
                    self::requireArgs($method, $args, 0);

                    return Json::integer($q->size());
                case 'empty':
                    self::requireArgs($method, $args, 0);

                    return Json::boolean($q->empty());
                case 'clear':
                    self::requireArgs($method, $args, 0);
                    $q->clear();

                    return Json::nullValue();
            }
            throw new MatrixRunnerError("queue: method '{$method}' is not in the matrix word list");
        };

        return new AdtSession(Queue::SPEC_ID, $q->size(...), $items, $call);
    }

    /**
     * deque 会话工厂（契约 deque.md §4 七方法：无 front/back 只读观测，两端观测
     * 由 pop 返回值承载 / §5 规范顺序 = 头→尾）。
     *
     * 快照：clone 副本逐次 pop_front，头出序恰是头→尾。
     */
    private static function makeDequeSession(): AdtSession
    {
        $dq = new Deque();
        $items = static function () use ($dq): array {
            $tmp = clone $dq;
            $headToTail = [];
            while (!$tmp->empty()) {
                $headToTail[] = $tmp->pop_front();  // 头出序恰是头→尾
            }

            return $headToTail;
        };
        $call = static function (string $method, array $args) use ($dq): Json {
            switch ($method) {
                case 'push_front':
                    self::requireArgs($method, $args, 1);
                    $dq->push_front($args[0]);

                    return Json::nullValue();
                case 'push_back':
                    self::requireArgs($method, $args, 1);
                    $dq->push_back($args[0]);

                    return Json::nullValue();
                case 'pop_front':
                    self::requireArgs($method, $args, 0);

                    return $dq->pop_front();  // 返回被移除元素
                case 'pop_back':
                    self::requireArgs($method, $args, 0);

                    return $dq->pop_back();  // 返回被移除元素
                case 'size':
                    self::requireArgs($method, $args, 0);

                    return Json::integer($dq->size());
                case 'empty':
                    self::requireArgs($method, $args, 0);

                    return Json::boolean($dq->empty());
                case 'clear':
                    self::requireArgs($method, $args, 0);
                    $dq->clear();

                    return Json::nullValue();
            }
            throw new MatrixRunnerError("deque: method '{$method}' is not in the matrix word list");
        };

        return new AdtSession(Deque::SPEC_ID, $dq->size(...), $items, $call);
    }

    // ------------------------------------------------------------------
    // M2 三结构 + M3 尾批 + M4 + M5 + M6 共十结构会话工厂
    // ------------------------------------------------------------------

    /**
     * string 会话工厂（契约 string.md §4 九方法 / §5 规范顺序 = 字符正序）。
     * 实现类 DsLib\Str 的元素载体即长度 1 的 string——与矩阵的短字符串承载
     * 逐位一一对应，无需形态转换。Str 的方法签名为 string 类型（非 mixed），
     * 故不共用 listDispatch（后者签名接收 mixed 元素）。
     */
    private static function makeStrSession(): AdtSession
    {
        $s = new Str();
        $items = static function () use ($s): array {
            $snapshot = [];
            for ($i = 0; $i < $s->size(); ++$i) {
                $snapshot[] = Json::string($s->get_at($i));
            }

            return $snapshot;
        };
        $call = static function (string $method, array $args) use ($s): Json {
            switch ($method) {
                case 'get_at':
                    MatrixRunner::requireArgs($method, $args, 1);

                    return Json::string($s->get_at($args[0]->int_v));
                case 'set_at':
                    MatrixRunner::requireArgs($method, $args, 2);
                    $s->set_at($args[0]->int_v, $args[1]->str_v);

                    return Json::nullValue();
                case 'insert_at':
                    MatrixRunner::requireArgs($method, $args, 2);
                    $s->insert_at($args[0]->int_v, $args[1]->str_v);

                    return Json::nullValue();
                case 'remove_at':
                    MatrixRunner::requireArgs($method, $args, 1);

                    return Json::string($s->remove_at($args[0]->int_v));
                case 'append':
                    MatrixRunner::requireArgs($method, $args, 1);
                    $s->append($args[0]->str_v);

                    return Json::nullValue();
                case 'contains':
                    MatrixRunner::requireArgs($method, $args, 1);

                    return Json::boolean($s->contains($args[0]->str_v));
                case 'size':
                    MatrixRunner::requireArgs($method, $args, 0);

                    return Json::integer($s->size());
                case 'empty':
                    MatrixRunner::requireArgs($method, $args, 0);

                    return Json::boolean($s->empty());
                case 'clear':
                    MatrixRunner::requireArgs($method, $args, 0);
                    $s->clear();

                    return Json::nullValue();
            }
            throw new MatrixRunnerError("string: method '{$method}' is not in the matrix word list");
        };

        return new AdtSession(Str::SPEC_ID, $s->size(...), $items, $call);
    }

    /**
     * sparsematrix 会话工厂（契约 sparsematrix.md §4 九方法 / §5 规范顺序 =
     * (row, col) 字典序）。矩阵三元组用 [row, col, value] 整数数组承载而
     * 实现单项为 PHP array——两形态一致（实现载体即三整数数组），但需要
     * 校验结构合法性（非恰三整数数组属矩阵缺陷）；get_at/remove_at 返回值
     * 即 [r,c,v] 数组（与矩阵 out / assert_items 形态对齐）。
     */
    private static function makeSparseMatrixSession(): AdtSession
    {
        $sm = new SparseMatrix();
        $items = static function () use ($sm): array {
            $snapshot = [];
            for ($i = 0; $i < $sm->size(); ++$i) {
                $triple = $sm->get_at($i);
                $snapshot[] = Json::array_([
                    Json::integer($triple[0]),
                    Json::integer($triple[1]),
                    Json::integer($triple[2]),
                ]);
            }

            return $snapshot;
        };
        $call = static function (string $method, array $args) use ($sm): Json {
            switch ($method) {
                case 'get_at':
                    MatrixRunner::requireArgs($method, $args, 1);
                    $t = $sm->get_at($args[0]->int_v);

                    return Json::array_([Json::integer($t[0]), Json::integer($t[1]), Json::integer($t[2])]);
                case 'set_at':
                    MatrixRunner::requireArgs($method, $args, 2);
                    $sm->set_at($args[0]->int_v, MatrixRunner::tripleArg($args[1], 'sparsematrix'));

                    return Json::nullValue();
                case 'insert_at':
                    MatrixRunner::requireArgs($method, $args, 2);
                    $sm->insert_at($args[0]->int_v, MatrixRunner::tripleArg($args[1], 'sparsematrix'));

                    return Json::nullValue();
                case 'remove_at':
                    MatrixRunner::requireArgs($method, $args, 1);
                    $t = $sm->remove_at($args[0]->int_v);

                    return Json::array_([Json::integer($t[0]), Json::integer($t[1]), Json::integer($t[2])]);
                case 'append':
                    MatrixRunner::requireArgs($method, $args, 1);
                    $sm->append(MatrixRunner::tripleArg($args[0], 'sparsematrix'));

                    return Json::nullValue();
                case 'contains':
                    MatrixRunner::requireArgs($method, $args, 1);

                    return Json::boolean($sm->contains(MatrixRunner::tripleArg($args[0], 'sparsematrix')));
                case 'size':
                    MatrixRunner::requireArgs($method, $args, 0);

                    return Json::integer($sm->size());
                case 'empty':
                    MatrixRunner::requireArgs($method, $args, 0);

                    return Json::boolean($sm->empty());
                case 'clear':
                    MatrixRunner::requireArgs($method, $args, 0);
                    $sm->clear();

                    return Json::nullValue();
            }
            throw new MatrixRunnerError("sparsematrix: method '{$method}' is not in the matrix word list");
        };

        return new AdtSession(SparseMatrix::SPEC_ID, $sm->size(...), $items, $call);
    }

    /**
     * glist 会话工厂（契约 glist.md §4 九方法 / §5 规范顺序 = 顶层下标
     * 正序）。矩阵值域不含对象（FORMAT.md §2），本版矩阵 ops 的元素参数仅
     * 允许整数原子（契约 §4 补充约定：子表不可作为参数出现在矩阵 ops 中）
     * ——元素参数直接透传（整数即原子）。get_at/remove_at 的子表返回值在
     * 矩阵观测侧记 null 哨兵（契约 §5 顶层快照形态；原子返回整数）。
     */
    private static function makeGListSession(): AdtSession
    {
        $g = new GList();
        $items = static function () use ($g): array {
            $snapshot = [];
            for ($i = 0; $i < $g->size(); ++$i) {
                $e = $g->get_at($i);
                // 原子记整数值；子表记 null 哨兵（契约 §5 顶层快照形态）
                $snapshot[] = $e instanceof GList ? Json::nullValue() : Json::integer($e);
            }

            return $snapshot;
        };
        $call = static function (string $method, array $args) use ($g): Json {
            switch ($method) {
                case 'get_at':
                    MatrixRunner::requireArgs($method, $args, 1);
                    $e = $g->get_at($args[0]->int_v);

                    return $e instanceof GList ? Json::nullValue() : Json::integer($e);
                case 'set_at':
                    MatrixRunner::requireArgs($method, $args, 2);
                    // 矩阵 ops 元素参数仅允许整数原子（契约 §4 补充约定）
                    if ($args[1]->kind !== 'int') {
                        throw new MatrixRunnerError('glist: element argument must be an integer atom in matrix ops');
                    }
                    $g->set_at($args[0]->int_v, $args[1]->int_v);

                    return Json::nullValue();
                case 'insert_at':
                    MatrixRunner::requireArgs($method, $args, 2);
                    if ($args[1]->kind !== 'int') {
                        throw new MatrixRunnerError('glist: element argument must be an integer atom in matrix ops');
                    }
                    $g->insert_at($args[0]->int_v, $args[1]->int_v);

                    return Json::nullValue();
                case 'remove_at':
                    MatrixRunner::requireArgs($method, $args, 1);
                    $e = $g->remove_at($args[0]->int_v);

                    return $e instanceof GList ? Json::nullValue() : Json::integer($e);
                case 'append':
                    MatrixRunner::requireArgs($method, $args, 1);
                    if ($args[0]->kind !== 'int') {
                        throw new MatrixRunnerError('glist: element argument must be an integer atom in matrix ops');
                    }
                    $g->append($args[0]->int_v);

                    return Json::nullValue();
                case 'contains':
                    MatrixRunner::requireArgs($method, $args, 1);
                    if ($args[0]->kind !== 'int') {
                        // contains 只对顶层原子生效；非原子入参恒 false
                        return Json::boolean(false);
                    }

                    return Json::boolean($g->contains($args[0]->int_v));
                case 'size':
                    MatrixRunner::requireArgs($method, $args, 0);

                    return Json::integer($g->size());
                case 'empty':
                    MatrixRunner::requireArgs($method, $args, 0);

                    return Json::boolean($g->empty());
                case 'clear':
                    MatrixRunner::requireArgs($method, $args, 0);
                    $g->clear();

                    return Json::nullValue();
            }
            throw new MatrixRunnerError("glist: method '{$method}' is not in the matrix word list");
        };

        return new AdtSession(GList::SPEC_ID, $g->size(...), $items, $call);
    }

    /**
     * unionfind 会话工厂（契约 §4 六方法 / §5 规范顺序 = 元素值升序，每元素
     * 对应其 find 根代表元）。快照走 items() 方法（按升序产出根代表元）。
     */
    private static function makeUnionFindSession(): AdtSession
    {
        $uf = new UnionFind();
        $items = static fn (): array => \array_map(
            static fn (int $e): Json => Json::integer($e),
            $uf->items()
        );
        $call = static function (string $method, array $args) use ($uf): Json {
            switch ($method) {
                case 'insert':
                    MatrixRunner::requireArgs($method, $args, 1);
                    $uf->insert($args[0]->int_v);

                    return Json::nullValue();
                case 'find':
                    MatrixRunner::requireArgs($method, $args, 1);

                    return Json::integer($uf->find($args[0]->int_v));
                case 'contains':
                    MatrixRunner::requireArgs($method, $args, 1);

                    return Json::boolean($uf->contains($args[0]->int_v));
                case 'size':
                    MatrixRunner::requireArgs($method, $args, 0);

                    return Json::integer($uf->size());
                case 'empty':
                    MatrixRunner::requireArgs($method, $args, 0);

                    return Json::boolean($uf->empty());
                case 'clear':
                    MatrixRunner::requireArgs($method, $args, 0);
                    $uf->clear();

                    return Json::nullValue();
            }
            throw new MatrixRunnerError("unionfind: method '{$method}' is not in the matrix word list");
        };

        return new AdtSession(UnionFind::SPEC_ID, $uf->size(...), $items, $call);
    }

    /**
     * trie 会话工厂（契约 §4 六方法 / §5 规范顺序 = 字典序）。快照走
     * items() 方法（深度优先按子结点字符序 a-z 升序，天然产生字典序）。
     */
    private static function makeTrieSession(): AdtSession
    {
        $t = new Trie();
        $items = static fn (): array => \array_map(
            static fn (string $s): Json => Json::string($s),
            $t->items()
        );
        $call = static function (string $method, array $args) use ($t): Json {
            switch ($method) {
                case 'insert':
                    MatrixRunner::requireArgs($method, $args, 1);
                    $t->insert($args[0]->str_v);

                    return Json::nullValue();
                case 'find':
                    MatrixRunner::requireArgs($method, $args, 1);

                    return Json::string($t->find($args[0]->str_v));
                case 'contains':
                    MatrixRunner::requireArgs($method, $args, 1);

                    return Json::boolean($t->contains($args[0]->str_v));
                case 'size':
                    MatrixRunner::requireArgs($method, $args, 0);

                    return Json::integer($t->size());
                case 'empty':
                    MatrixRunner::requireArgs($method, $args, 0);

                    return Json::boolean($t->empty());
                case 'clear':
                    MatrixRunner::requireArgs($method, $args, 0);
                    $t->clear();

                    return Json::nullValue();
            }
            throw new MatrixRunnerError("trie: method '{$method}' is not in the matrix word list");
        };

        return new AdtSession(Trie::SPEC_ID, $t->size(...), $items, $call);
    }

    /**
     * graph 会话工厂（契约 §4 五方法 / §5 规范顺序 = 顶点编号升序）。
     * 快照走 items() 方法（按顶点编号升序产出）。
     */
    private static function makeGraphSession(): AdtSession
    {
        $g = new Graph();
        $items = static fn (): array => \array_map(
            static fn (int $e): Json => Json::integer($e),
            $g->items()
        );
        $call = static function (string $method, array $args) use ($g): Json {
            switch ($method) {
                case 'insert':
                    MatrixRunner::requireArgs($method, $args, 1);
                    $g->insert($args[0]->int_v);

                    return Json::nullValue();
                case 'contains':
                    MatrixRunner::requireArgs($method, $args, 1);

                    return Json::boolean($g->contains($args[0]->int_v));
                case 'size':
                    MatrixRunner::requireArgs($method, $args, 0);

                    return Json::integer($g->size());
                case 'empty':
                    MatrixRunner::requireArgs($method, $args, 0);

                    return Json::boolean($g->empty());
                case 'clear':
                    MatrixRunner::requireArgs($method, $args, 0);
                    $g->clear();

                    return Json::nullValue();
            }
            throw new MatrixRunnerError("graph: method '{$method}' is not in the matrix word list");
        };

        return new AdtSession(Graph::SPEC_ID, $g->size(...), $items, $call);
    }

    /**
     * hash 会话工厂（契约 §4 七方法 / §5 规范顺序 = 插入序）。快照走
     * items() 方法（按 insert 调用次序产出键序列）。
     */
    private static function makeHashSession(): AdtSession
    {
        $h = new Hash();
        $items = static fn (): array => \array_map(
            static fn (int $e): Json => Json::integer($e),
            $h->items()
        );
        $call = static function (string $method, array $args) use ($h): Json {
            switch ($method) {
                case 'insert':
                    MatrixRunner::requireArgs($method, $args, 1);
                    $h->insert($args[0]->int_v);

                    return Json::nullValue();
                case 'erase':
                    MatrixRunner::requireArgs($method, $args, 1);
                    $h->erase($args[0]->int_v);

                    return Json::nullValue();
                case 'find':
                    MatrixRunner::requireArgs($method, $args, 1);

                    return Json::integer($h->find($args[0]->int_v));
                case 'contains':
                    MatrixRunner::requireArgs($method, $args, 1);

                    return Json::boolean($h->contains($args[0]->int_v));
                case 'size':
                    MatrixRunner::requireArgs($method, $args, 0);

                    return Json::integer($h->size());
                case 'empty':
                    MatrixRunner::requireArgs($method, $args, 0);

                    return Json::boolean($h->empty());
                case 'clear':
                    MatrixRunner::requireArgs($method, $args, 0);
                    $h->clear();

                    return Json::nullValue();
            }
            throw new MatrixRunnerError("hash: method '{$method}' is not in the matrix word list");
        };

        return new AdtSession(Hash::SPEC_ID, $h->size(...), $items, $call);
    }

    /**
     * skiplist 会话工厂（契约 §4 九方法 / §5 规范顺序 = 升序）。快照走
     * items() 方法（底层有序链表顺序，即键值升序）。跳表非树结构，无
     * assert_preorder 等（契约 §5 注记）。
     */
    private static function makeSkipListSession(): AdtSession
    {
        $sl = new SkipList();
        $items = static fn (): array => \array_map(
            static fn (int $e): Json => Json::integer($e),
            $sl->items()
        );
        $call = static function (string $method, array $args) use ($sl): Json {
            switch ($method) {
                case 'insert':
                    MatrixRunner::requireArgs($method, $args, 1);
                    $sl->insert($args[0]->int_v);

                    return Json::nullValue();
                case 'erase':
                    MatrixRunner::requireArgs($method, $args, 1);
                    $sl->erase($args[0]->int_v);

                    return Json::nullValue();
                case 'find':
                    MatrixRunner::requireArgs($method, $args, 1);

                    return Json::integer($sl->find($args[0]->int_v));
                case 'contains':
                    MatrixRunner::requireArgs($method, $args, 1);

                    return Json::boolean($sl->contains($args[0]->int_v));
                case 'min':
                    MatrixRunner::requireArgs($method, $args, 0);

                    return Json::integer($sl->min());
                case 'max':
                    MatrixRunner::requireArgs($method, $args, 0);

                    return Json::integer($sl->max());
                case 'size':
                    MatrixRunner::requireArgs($method, $args, 0);

                    return Json::integer($sl->size());
                case 'empty':
                    MatrixRunner::requireArgs($method, $args, 0);

                    return Json::boolean($sl->empty());
                case 'clear':
                    MatrixRunner::requireArgs($method, $args, 0);
                    $sl->clear();

                    return Json::nullValue();
            }
            throw new MatrixRunnerError("skiplist: method '{$method}' is not in the matrix word list");
        };

        return new AdtSession(SkipList::SPEC_ID, $sl->size(...), $items, $call);
    }

    /**
     * bloomfilter 会话工厂（契约 §4 五方法 / §5 规范顺序不适用，assert_items
     * 恒为 []）。快照恒为空数组（布隆过滤器不存储元素，契约 §5）。
     */
    private static function makeBloomFilterSession(): AdtSession
    {
        $bf = new BloomFilter();
        $items = static fn (): array => [];  // assert_items 恒为 []（契约 §5）
        $call = static function (string $method, array $args) use ($bf): Json {
            switch ($method) {
                case 'insert':
                    MatrixRunner::requireArgs($method, $args, 1);
                    $bf->insert($args[0]->int_v);

                    return Json::nullValue();
                case 'contains':
                    MatrixRunner::requireArgs($method, $args, 1);

                    return Json::boolean($bf->contains($args[0]->int_v));
                case 'size':
                    MatrixRunner::requireArgs($method, $args, 0);

                    return Json::integer($bf->size());
                case 'empty':
                    MatrixRunner::requireArgs($method, $args, 0);

                    return Json::boolean($bf->empty());
                case 'clear':
                    MatrixRunner::requireArgs($method, $args, 0);
                    $bf->clear();

                    return Json::nullValue();
            }
            throw new MatrixRunnerError("bloomfilter: method '{$method}' is not in the matrix word list");
        };

        return new AdtSession(BloomFilter::SPEC_ID, $bf->size(...), $items, $call);
    }

    /**
     * sorting 会话工厂（契约 §4 / 矩阵格式适配 §4）：sorting 为纯函数库，
     * 无实例化对象——每 op 独立调用 Sorting::sort(arr)。spec_id 取
     * Sorting::SPEC_ID（函数库层声明，非对象常量）。size/items 为占位
     *（sorting 无 size/items 概念，矩阵不用 assert_size/assert_items）。
     */
    private static function makeSortingSession(): AdtSession
    {
        $call = static function (string $method, array $args): Json {
            switch ($method) {
                case 'sort':
                    MatrixRunner::requireArgs($method, $args, 1);
                    if ($args[0]->kind !== 'arr') {
                        throw new MatrixRunnerError('sort: argument must be an array of integers');
                    }
                    // 将 Json 数组转为 PHP int 数组
                    $arr = [];
                    foreach ($args[0]->arr_v as $elem) {
                        if ($elem->kind !== 'int') {
                            throw new MatrixRunnerError('sort: array elements must be integers');
                        }
                        $arr[] = $elem->int_v;
                    }
                    $sorted = Sorting::sort($arr);

                    return Json::array_(\array_map(
                        static fn (int $e): Json => Json::integer($e),
                        $sorted
                    ));
            }
            throw new MatrixRunnerError("sorting: method '{$method}' is not in the matrix word list");
        };

        return new AdtSession(Sorting::SPEC_ID, static fn (): int => 0, static fn (): array => [], $call);
    }

    /**
     * sparsematrix 会话工厂的辅助：Json array（三整数）→ PHP array [row, col, value]。
     * 结构非法（非恰三整数数组）属矩阵缺陷，报 MatrixRunnerError。
     */
    private static function tripleArg(Json $v, string $adt): array
    {
        if ($v->kind !== 'arr' || \count($v->arr_v) !== 3
            || $v->arr_v[0]->kind !== 'int' || $v->arr_v[1]->kind !== 'int' || $v->arr_v[2]->kind !== 'int') {
            throw new MatrixRunnerError("{$adt}: triple argument must be [row, col, value] integers");
        }

        return [$v->arr_v[0]->int_v, $v->arr_v[1]->int_v, $v->arr_v[2]->int_v];
    }

    // ------------------------------------------------------------------
    // case 执行器（行为对齐 Python 版矩阵 runner）
    // ------------------------------------------------------------------

    /**
     * 参数个数校验（词表封闭：方法签名由契约定死，个数不符即矩阵缺陷）。
     *
     * @param list<Json> $args
     */
    private static function requireArgs(string $method, array $args, int $n): void
    {
        if (\count($args) !== $n) {
            throw new MatrixRunnerError("op '{$method}': expected {$n} argument(s), got " . \count($args));
        }
    }

    /**
     * 每条 op 的解析视图：op 即 [方法名, 参数...]（FORMAT.md §3；无参则仅方法名）。
     * 结构非法（非数组/空数组/首元素非字符串）抛 runner 层错误（由 case 执行器捕获记录）。
     *
     * @return array{0: string, 1: list<Json>} [方法名, 参数序列]
     */
    private static function splitOp(Json $opValue, int $caseIndex, int $opIndex): array
    {
        if ($opValue->kind !== 'arr' || $opValue->arr_v === [] || $opValue->arr_v[0]->kind !== 'str') {
            throw new MatrixRunnerError(
                "[case {$caseIndex}] op {$opIndex}: expected [method, args...] array"
            );
        }

        return [$opValue->arr_v[0]->str_v, \array_slice($opValue->arr_v, 1)];
    }

    /**
     * 执行一条 op（保留断言 op 或普通方法），返回被观测的 result。
     *
     * 断言 op 的 result 恒 null（FORMAT.md §3）；断言失败经 failures 记录后继续
     * （对齐 C++ 的 ADD_FAILURE 非致命语义——矩阵与实现的漂移应一次报全）。
     * 普通 op 走 session->call；实现抛出的 ADT 异常原样向上传播，由 case 执行器断言。
     * context 为失败消息的定位前缀（由调用方拼好）。
     *
     * @param list<Json> $args
     * @param list<string> $failures
     */
    private static function runOp(AdtSession $session, string $method, array $args, array &$failures, string $context): Json
    {
        if ($method === 'assert_size') {
            if (\count($args) !== 1 || $args[0]->kind !== 'int') {
                throw new MatrixRunnerError('assert_size expects exactly one integer argument');
            }
            $actual = ($session->size)();
            if ($actual !== $args[0]->int_v) {
                $failures[] = "{$context}assert_size: expected {$args[0]->int_v}, actual {$actual}";
            }

            return Json::nullValue();
        }
        if ($method === 'assert_items') {
            if (\count($args) !== 1 || $args[0]->kind !== 'arr') {
                throw new MatrixRunnerError('assert_items expects exactly one array argument');
            }
            $actual = Json::array_(($session->items)());
            if (!Json::same($actual, $args[0])) {
                $failures[] = "{$context}assert_items: expected " . Json::toText($args[0])
                    . ', actual ' . Json::toText($actual);
            }

            return Json::nullValue();
        }

        return ($session->call)($method, $args);  // 普通方法
    }

    /**
     * error case 执行：断言「某 op 抛出异常且消息含 "dslib.<CODE>"」，且不做任何
     * out 比对（FORMAT.md §4——以此区分「真的抛了错」与「返回值碰巧等于预期」；
     * result 有意丢弃）。
     *
     * 二分捕获（对齐 Python 版 MatrixRunnerError / Exception 二分）：先捕
     * MatrixRunnerError（矩阵/词表缺陷——记录后本 case 即败，后续 op 语义已不可
     * 信，返回）；其余异常才做 "dslib.<CODE>" 消息断言。捕到异常即 case 语义结束
     * （后续 op 的前置状态已不成立，break）。全程无异常 = case 失败
     * （方向性：error case 必须真的抛错）。
     *
     * @param list<Json> $ops
     * @param list<string> $failures
     */
    private static function runErrorCase(Json $ops, AdtSession $session, string $code, int $caseIndex, array &$failures): void
    {
        $thrown = false;
        foreach ($ops->arr_v as $j => $opValue) {
            [$method, $args] = self::splitOp($opValue, $caseIndex, $j);
            $context = "[case {$caseIndex}] op {$j} ({$method}): ";
            try {
                self::runOp($session, $method, $args, $failures, $context);  // result 有意不比对（FORMAT.md §4）
            } catch (MatrixRunnerError $e) {
                $failures[] = $e->getMessage();

                return;  // 矩阵/词表缺陷：case 即败（对齐 Python 版 MatrixRunnerError 分支）
            } catch (\Exception $ex) {
                $message = $ex->getMessage();
                if (!\str_contains($message, "dslib.{$code}")) {
                    $failures[] = "{$context}expected exception carrying \"dslib.{$code}\", got: {$message}";
                }
                $thrown = true;
                break;  // 异常抛出即 case 语义结束
            }
        }
        if (!$thrown) {
            $failures[] = "[case {$caseIndex}]: expected error \"dslib.{$code}\" but no exception was thrown";
        }
    }

    /**
     * 普通 case 执行：逐 op 取被观测返回值，与 out 数组逐位精确比对（FORMAT.md §1：
     * out 与 ops 等长、一一对应；比较走 Json::same——kind 门 + 精确载荷）。
     *
     * 失败收集语义（对齐 C++ 的 ADD_FAILURE + 继续）：值不匹配/断言失败只记录、不中断
     * （状态仍有效，继续收集后续 op 的失败信息）；未预期的异常（case 无 "error" 字段）
     * 状态不明——记录后中止本 case。
     *
     * @param list<Json> $ops
     * @param list<Json> $out
     * @param list<string> $failures
     */
    private static function runNormalCase(Json $ops, Json $out, AdtSession $session, int $caseIndex, array &$failures): void
    {
        foreach ($ops->arr_v as $j => $opValue) {
            [$method, $args] = self::splitOp($opValue, $caseIndex, $j);
            $context = "[case {$caseIndex}] op {$j} ({$method}): ";
            try {
                $result = self::runOp($session, $method, $args, $failures, $context);
            } catch (MatrixRunnerError $e) {
                $failures[] = $e->getMessage();

                return;  // 矩阵/词表缺陷：后续 op 语义已不可信
            } catch (\Exception $ex) {
                $failures[] = "{$context}unexpected exception (case has no \"error\" field): " . $ex->getMessage();

                return;  // 未预期的异常：状态不明，中止本 case
            }
            $expected = $out->arr_v[$j];
            if (!Json::same($result, $expected)) {
                $failures[] = "{$context}expected " . Json::toText($expected) . ', got ' . Json::toText($result);
            }
            // 值不匹配不中断：状态仍有效，继续收集后续 op 的失败信息
        }
    }

    /**
     * 单个 case 分派：有 "error" 字段走错误断言路径，否则走 out 比对路径。
     *
     * 结构性缺陷（缺 ops/out、error 非字符串、out 与 ops 不等长）抛 runner 层错误
     * （由 run 逐 case 捕获记录后继续下一个 case——对齐 C++ 的 ADD_FAILURE +
     * return）。每 case 新实例（case 之间状态独立）。
     *
     * 公开（对齐 Python 版 run_case 公开函数）：单元测试对单 case 做方向性自检。
     *
     * @param list<string> $failures
     */
    public static function runCase(Json $caseObj, \Closure $factory, int $caseIndex, array &$failures): void
    {
        $ops = Json::find($caseObj, 'ops');
        if ($ops === null || $ops->kind !== 'arr') {
            throw new MatrixRunnerError("[case {$caseIndex}]: missing \"ops\" array");
        }
        $errorCode = Json::find($caseObj, 'error');
        if ($errorCode !== null) {
            if ($errorCode->kind !== 'str') {
                throw new MatrixRunnerError("[case {$caseIndex}]: \"error\" must be a string");
            }
            self::runErrorCase($ops, $factory(), $errorCode->str_v, $caseIndex, $failures);

            return;
        }
        $out = Json::find($caseObj, 'out');
        if ($out === null || $out->kind !== 'arr') {
            throw new MatrixRunnerError("[case {$caseIndex}]: missing \"out\" array");
        }
        if (\count($out->arr_v) !== \count($ops->arr_v)) {
            throw new MatrixRunnerError(
                "[case {$caseIndex}]: \"out\" length " . \count($out->arr_v) . ' != "ops" length '
                . \count($ops->arr_v) . ' (FORMAT.md section 1)'
            );
        }
        self::runNormalCase($ops, $out, $factory(), $caseIndex, $failures);
    }

    /**
     * 定位并读取 spec/tests/<adt>.json。
     *
     * 为什么锚定本源文件位置（__DIR__）而非当前工作目录：PHPUnit 的 cwd 在不同
     * 调用方式下行为有差异，而 runner 模块在仓库树中的位置固定（php/src/ → 上溯
     * 1 级即仓库根 spec/tests）。「锚定 + 向上试探 0..6 级」既对齐 C++/Python 版的
     * 分级试探方案（覆盖任意深度的子目录起点），又对 cwd 差异免疫——最稳方案。
     */
    private static function readMatrixText(string $adt): string
    {
        $here = \dirname(__DIR__);  // php/src → php（0 级基点）
        for ($up = 0; $up <= 6; ++$up) {
            // $up 级上级目录：0 级 = php/，1 级 = 仓库根，…（/.. 逐级上溯）
            $base = $here . \str_repeat(\DIRECTORY_SEPARATOR . '..', $up);
            $path = $base . \DIRECTORY_SEPARATOR . 'spec' . \DIRECTORY_SEPARATOR . 'tests'
                . \DIRECTORY_SEPARATOR . $adt . '.json';
            if (\is_file($path)) {
                // 矩阵文件全部为 ASCII（FORMAT.md 值编码表），utf-8 对 ASCII 字节透明。
                $text = \file_get_contents($path);
                if ($text === false) {
                    throw new MatrixRunnerError("cannot read spec/tests/{$adt}.json");
                }

                return $text;
            }
        }
        throw new MatrixRunnerError(
            "cannot find spec/tests/{$adt}.json (searched upward from {$here}, up to 6 levels)"
        );
    }

    /**
     * 读文件 + 解析 + 文件头校验（adt 字段与文件名一致，FORMAT.md §6）。
     *
     * 解析错误（含浮点词法拒绝）抛 MatrixRunnerError，由 run 失败通道统一汇报。
     * 返回矩阵根对象（含 adt / spec_version / cases）。
     */
    public static function loadMatrix(string $adt): Json
    {
        $root = (new JsonParser(self::readMatrixText($adt)))->parse();
        if ($root->kind !== 'obj') {
            throw new MatrixRunnerError('matrix root must be an object');
        }
        $adtField = Json::find($root, 'adt');
        if ($adtField === null || $adtField->kind !== 'str') {
            throw new MatrixRunnerError('matrix must have a string "adt" field (FORMAT.md section 3)');
        }
        if ($adtField->str_v !== $adt) {
            throw new MatrixRunnerError(
                "matrix adt '{$adtField->str_v}' does not match file name '{$adt}.json' (FORMAT.md section 6)"
            );
        }

        return $root;
    }

    /**
     * 启动对账（FORMAT.md §5、开发文档 §3.4）：矩阵 spec_version 必须等于实现
     * SPEC_ID（"dslib.<adt>@<version>"）中 @ 后的版本号。
     *
     * 不一致直接抛 MatrixRunnerError（对账失败即 CI 失败，FORMAT.md §5——调用方
     * 不再执行 case）。版本号提取：从后往前找 '@' 取后缀，全数字校验。
     */
    public static function checkSpecVersion(Json $root, AdtSession $session, string $adt): void
    {
        $sv = Json::find($root, 'spec_version');
        if ($sv === null || $sv->kind !== 'int') {
            throw new MatrixRunnerError('matrix must have an integer "spec_version" field (FORMAT.md section 3)');
        }
        $specId = $session->spec_id;
        $at = \strrpos($specId, '@');
        if ($at === false) {
            throw new MatrixRunnerError("[adt {$adt}] malformed SPEC_ID '{$specId}' (expected dslib.<adt>@<version>)");
        }
        $versionPart = \substr($specId, $at + 1);
        if ($versionPart === '' || !\ctype_digit($versionPart)) {
            throw new MatrixRunnerError("[adt {$adt}] malformed SPEC_ID version '{$specId}'");
        }
        if ((int) $versionPart !== $sv->int_v) {
            throw new MatrixRunnerError(
                "[adt {$adt}] matrix spec_version={$sv->int_v} does not match implementation "
                . "SPEC_ID '{$specId}' (dev doc section 3.4: bump requires cross-language sync)"
            );
        }
    }

    /**
     * 跑一个矩阵文件（PHP 矩阵 runner 入口，行为对齐 C++/Python/R 版矩阵 runner）：
     * 对账 + 逐 case 执行。
     *
     * 读 spec/tests/<adt>.json，对该 ADT 的 PHP 实现执行全部 case：启动对账
     * （spec_version 与实现 SPEC_ID）+ 逐 op 分派（方法名与参数个数校验）+ out
     * 逐位精确比对（类型敏感：kind 门切断 0 == null / true == "x" 的坑）+
     * error case 断言（捕获异常且消息含 dslib.<CODE>，不比对返回值）+ 保留断言
     * op（assert_size / assert_items）。
     *
     * @param string $adt 矩阵名（= spec/tests/<adt>.json 主名，如 'stack'；须已注册）
     * @return list<string> 失败明细（空列表 = 全部通过；一条失败一行，格式
     *                     [matrix <adt>] [case i] op j (method): ...，供 PHPUnit 定位）
     */
    public static function run(string $adt): array
    {
        $failures = [];
        try {
            $factory = self::sessionFactory($adt);
            $root = self::loadMatrix($adt);
            // 对账失败即 CI 失败（FORMAT.md §5）：不再执行 case（异常走下方失败通道）。
            self::checkSpecVersion($root, $factory(), $adt);
            $cases = Json::find($root, 'cases');
            if ($cases === null || $cases->kind !== 'arr') {
                throw new MatrixRunnerError('matrix must have a "cases" array');
            }
            foreach ($cases->arr_v as $i => $caseJson) {
                if ($caseJson->kind !== 'obj') {
                    $failures[] = "case {$i} must be an object";
                    continue;
                }
                try {
                    self::runCase($caseJson, $factory, $i, $failures);
                } catch (MatrixRunnerError $e) {
                    // case 级缺陷（缺 ops/out、词表外方法等）记录后继续下一个 case
                    // （对齐 C++ 的 ADD_FAILURE + return）。
                    $failures[] = $e->getMessage();
                }
            }
        } catch (MatrixRunnerError $e) {
            $failures[] = $e->getMessage();
        }

        return $failures;
    }
}
