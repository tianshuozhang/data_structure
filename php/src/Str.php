<?php

declare(strict_types=1);

/**
 * DsLib\Str — 串（元素类型限定为字符的线性表），dslib 五语言实现之 PHP 版。
 *
 * 教材对应（契约 spec/containers/string.md §1）：
 *   - 严蔚敏《数据结构（C 语言版）》§4.1 串类型的定义、§4.2 串的表示和实现
 *     （定长顺序/堆分配/块链——本实现即顺序存储形态）。§4.3 串的模式匹配
 *     算法（BF/KMP）不属本容器契约（算法归 M6 算法函数库）。
 *   - 王道《数据结构考研复习指导》第 4 章串：4.1 串的定义和实现、4.2 模式匹配。
 *
 * 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
 *   教材伪码为 1-based 下标，本库公开方法一律 0-based：合法读/写/删下标为
 *   [0, size-1]，合法插入下标为 [0, size]（i==0 头插、i==size 尾插）。
 *
 * 类名说明（契约 §3 PHP 条目）：类名 Str 而非 String——String 在 PHP 是保留字
 *   （Stringable 亦受语言保留限制），PHP 端类名固定用 DsLib\Str。
 *
 * 裁剪决策注记（契约 §1）：方法集裁剪到 00-naming 词表内九方法（get_at/
 *   set_at/insert_at/remove_at/append/size/empty/clear/contains），即「字符线性
 *   表」全套。子串 substr、拼接 concat、串比较 compare、按串定位 index、KMP
 *   匹配等无词表对应，一律不自创，待词表扩展提案（§6）。
 *
 * 载体（契约 §1：存储载体是实现细节）：元素载体为 PHP array（动态数组），
 *   每元素为长度 1 的 string（单字符），对应教材 §4.2 堆分配顺序存储。
 *
 * 复杂度表（契约 §4）：
 *   | 方法       | best | avg  | worst | space | 备注                                  |
 *   |------------|------|------|-------|-------|---------------------------------------|
 *   | get_at     | O(1) | O(1) | O(1)  | O(1)  | 下标直接寻址                          |
 *   | set_at     | O(1) | O(1) | O(1)  | O(1)  |                                       |
 *   | insert_at  | O(1) | O(n) | O(n)  | O(1)  | 移动 size-i 个字符                    |
 *   | remove_at  | O(1) | O(n) | O(n)  | O(1)  | 移动 size-1-i 个字符                  |
 *   | append     | O(1) | O(1) | O(n)  | O(1)  | best/avg 按均摊                        |
 *   | contains   | O(1) | O(n) | O(n)  | O(1)  | 顺序扫描                              |
 *   | size       | O(1) | O(1) | O(1)  | O(1)  |                                       |
 *   | empty      | O(1) | O(1) | O(1)  | O(1)  |                                       |
 *   | clear      | O(1) | O(n) | O(n)  | O(1)  |                                       |
 *
 * 引用语义（契约 §3 PHP 条目）：PHP 对象赋值即引用计数别名；深拷贝须显式 clone
 *   （语言内建 __clone 浅拷贝语义，本版不额外定制——本实现仅含一个数组属性，
 *   clone 时数组按值复制）。
 *
 * 契约：spec/containers/string.md @ spec_version 1（SPEC_ID 见类内常量）。
 */

namespace DsLib;

/**
 * 串（字符线性表）。规范顺序为下标正序（契约 §5）；错误码见 spec/errors.json。
 */
final class Str implements \IteratorAggregate, \Countable
{
    /** 与测试矩阵 spec/tests/string.json 头部 spec_version 对账（开发文档 §3.4）。 */
    public const SPEC_ID = 'dslib.string@1';

    /** @var list<string> 顺序载体：每元素为长度 1 的 string（单字符）。 */
    private array $items = [];

    /** 构造空串（契约 §3：不接受参数，本版不提供带初始串面值的构造重载）。 */
    public function __construct()
    {
    }

    /**
     * 只读返回下标 i 的字符。O(1)。
     *
     * 前置条件：i ∈ [0, size-1]；i < 0 抛 \InvalidArgumentException（dslib.INVALID），
     * i > size-1 抛 \OutOfRangeException（dslib.BOUNDS）。先检查后返回。
     */
    public function get_at(int $i): string
    {
        $this->checkIndex($i);

        return $this->items[$i];
    }

    /**
     * 下标 i 的字符被 e 替换，size 不变。O(1)。
     *
     * 前置条件：i ∈ [0, size-1]；e 必须为单个字符（长度 1 的 string）。
     * 下标错误同 get_at；e 非法抛 \InvalidArgumentException（dslib.INVALID）。
     * fail before mutate（契约 §2 不变量 4）。
     */
    public function set_at(int $i, string $e): void
    {
        $this->checkIndex($i);
        $this->checkChar($e);
        $this->items[$i] = $e;
    }

    /**
     * e 成为新下标 i 的字符，右移原 [i, size-1]，size 增 1。
     *
     * 前置条件：i ∈ [0, size]（i==size 即尾插，与 append 等价）；e 为单个字符。
     * i > size 抛 BOUNDS；i < 0 或 e 非法抛 INVALID。fail before mutate。
     */
    public function insert_at(int $i, string $e): void
    {
        $this->checkInsertIndex($i);
        $this->checkChar($e);
        \array_splice($this->items, $i, 0, [$e]);
    }

    /**
     * 移除下标 i 的字符并返回被移除字符，size 减 1。
     *
     * 前置条件：i ∈ [0, size-1]。i < 0 抛 INVALID，其余越界（含空串任何 i）抛 BOUNDS。
     */
    public function remove_at(int $i): string
    {
        $this->checkIndex($i);
        $removed = \array_splice($this->items, $i, 1);

        return $removed[0];
    }

    /**
     * e 成为新末尾字符，size 增 1。均摊 O(1)。
     *
     * 前置条件：e 为单个字符；非法抛 \InvalidArgumentException（dslib.INVALID）。
     */
    public function append(string $e): void
    {
        $this->checkChar($e);
        $this->items[] = $e;
    }

    /**
     * 按值查找（Index 谓词化）：存在等值字符返回真，空串恒假。O(n)。
     *
     * 无错误路径（契约 §4 #6）。
     */
    public function contains(string $e): bool
    {
        return \in_array($e, $this->items, true);
    }

    /** 字符个数（即教材「串长」）。O(1)。契约 §2 不变量 1 的直接对应物。 */
    public function size(): int
    {
        return \count($this->items);
    }

    /** 空串返回真，否则假。O(1)。契约 §2 不变量 3。 */
    public function empty(): bool
    {
        return $this->items === [];
    }

    /** 清空全部字符，size == 0。O(n)。 */
    public function clear(): void
    {
        $this->items = [];
    }

    // ---- 惯用别名（00-naming §3：不进入矩阵等价测试核心断言） ----

    /** 只读迭代：按规范顺序（字符正序，契约 §5）产出元素。迭代器只读。 */
    public function getIterator(): \Traversable
    {
        return new \ArrayIterator($this->items);
    }

    /** 惯用别名：count($s) == $s->size()（\Countable 接口，非矩阵规范方法）。 */
    public function count(): int
    {
        return $this->size();
    }

    // ---- 内部校验 ----

    /**
     * 「一元一字符」的入口校验（契约 §4：字符载体为长度 1 的 string）。
     * 只设在变更路径（set_at/insert_at/append）；contains 无错误路径。
     */
    private function checkChar(string $e): void
    {
        if (\strlen($e) !== 1) {
            throw new \InvalidArgumentException('dslib.INVALID: element must be a single-character string in Str');
        }
    }

    /**
     * 读/写/删的下标前置检查（合法 [0, size-1]）：负数 INVALID、越界 BOUNDS。
     * fail before mutate：先检查后变更（契约 §2 不变量 4）。
     */
    private function checkIndex(int $i): void
    {
        if ($i < 0) {
            throw new \InvalidArgumentException("dslib.INVALID: negative index {$i}");
        }
        if ($i >= \count($this->items)) {
            throw new \OutOfRangeException("dslib.BOUNDS: index {$i} out of range (size " . \count($this->items) . ')');
        }
    }

    /** 插入的下标前置检查（合法 [0, size]，i==size 即尾插）。 */
    private function checkInsertIndex(int $i): void
    {
        if ($i < 0) {
            throw new \InvalidArgumentException("dslib.INVALID: negative index {$i}");
        }
        if ($i > \count($this->items)) {
            throw new \OutOfRangeException("dslib.BOUNDS: index {$i} out of range (size " . \count($this->items) . ')');
        }
    }
}
