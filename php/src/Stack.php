<?php

declare(strict_types=1);

/**
 * DsLib\Stack — 栈（stack）：LIFO 受限线性表，dslib 五语言实现之 PHP 版。
 *
 * 教材对应（契约 spec/containers/stack.md §1）：
 *   - 严蔚敏《数据结构（C 语言版）》§3.1 抽象数据类型栈的定义、§3.2 栈的应用
 *     （数制转换 / 括号匹配）、§3.4 队列（对照阅读）。
 *   - 王道《数据结构考研复习指导》第 3 章栈和队列，3.1 栈（约 P57 起）：
 *     顺序栈与链栈基本操作。
 *
 * 0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
 *   教材伪码中栈顶指针采用 1-based 下标（top==0 表示空栈、S[top] 为栈顶），
 *   本库内部一律 0-based：PHP 数组顺序追加自动分配的键即 0-based 连续整数
 *   （无需任何下标翻译封装），栈顶恒为内部序列的最后一个元素（下标 size-1），
 *   空栈判定即「内部序列长度为 0」，不使用教材的 top==0 哨兵约定。
 *
 * 复杂度表（契约 §4；顺序载体按均摊）：
 *   | 方法  | best | avg  | worst | space | 备注                          |
 *   |-------|------|------|-------|-------|-------------------------------|
 *   | push  | O(1) | O(1) | O(1)  | O(1)  | 顺序实现按均摊（扩容摊薄）    |
 *   | pop   | O(1) | O(1) | O(1)  | O(1)  |                               |
 *   | top   | O(1) | O(1) | O(1)  | O(1)  |                               |
 *   | size  | O(1) | O(1) | O(1)  | O(1)  | count 载体长度                 |
 *   | empty | O(1) | O(1) | O(1)  | O(1)  |                               |
 *   | clear | O(1) | O(n) | O(n)  | O(1)  | 逐元素释放 O(n)               |
 *
 * 存储载体（契约 §1：载体是实现细节，本实现选顺序存储）：
 *   内部用 PHP 数组作顺序载体，栈底在数组头、栈顶在数组尾；规范顺序 =
 *   栈底→栈顶（契约 §5）。PHP 数组的其他能力（按键访问等）不外泄。
 *
 * 引用语义（契约 §3 PHP 条目）：
 *   PHP 对象赋值即引用计数别名（$b = $a 为别名，不复制）；深拷贝须显式
 *   clone（语言内建 __clone 浅拷贝语义，本版不额外定制——本实现仅含一个
 *   数组属性，clone 时数组按值复制（写时复制），元素对象仍共享引用）。
 *
 * 契约：spec/containers/stack.md @ spec_version 1（SPEC_ID 见类内常量）。
 */

namespace DsLib;

/**
 * 栈（LIFO）。规范顺序为栈底→栈顶（契约 §5）；错误码见 spec/errors.json（php 列）。
 */
final class Stack implements \IteratorAggregate, \Countable
{
    /** 与测试矩阵 spec/tests/stack.json 头部 spec_version 对账（开发文档 §3.4）。 */
    public const SPEC_ID = 'dslib.stack@1';

    /** @var list<mixed> 顺序载体：栈底在前，栈顶在尾（规范顺序 = 栈底→栈顶）。 */
    private array $items = [];

    /** 构造空栈（契约 §3：不接受参数，本版不提供容量参数）。 */
    public function __construct()
    {
    }

    /** 压栈：e 成为新栈顶，size 增 1。均摊 O(1)（数组偶发扩容摊薄）。无错误路径（契约 §4 #1）。 */
    public function push(mixed $e): void
    {
        $this->items[] = $e;
    }

    /**
     * 出栈：移除栈顶元素并返回被移除元素，size 减 1。O(1)。
     *
     * 前置条件：栈非空；空栈抛 \OutOfRangeException，消息含 "dslib.EMPTY"
     * （errors.json 的 php 列）。先检查后变更（fail before mutate，契约 §2 不变量 4）。
     */
    public function pop(): mixed
    {
        if ($this->items === []) {
            throw new \OutOfRangeException('dslib.EMPTY: pop from empty stack');
        }

        return array_pop($this->items);
    }

    /**
     * 只读返回栈顶元素，不改状态。O(1)。
     *
     * 前置条件：栈非空；空栈抛 \OutOfRangeException，消息含 "dslib.EMPTY"。
     */
    public function top(): mixed
    {
        if ($this->items === []) {
            throw new \OutOfRangeException('dslib.EMPTY: top from empty stack');
        }

        return $this->items[\count($this->items) - 1];
    }

    /** 元素个数。O(1)。契约 §2 不变量 1 的直接对应物（载体长度）。 */
    public function size(): int
    {
        return \count($this->items);
    }

    /** 空返回真，否则假。O(1)。契约 §2 不变量 3。 */
    public function empty(): bool
    {
        return $this->items === [];
    }

    /** 清空全部元素，size == 0。O(n)：逐元素释放（契约 §4 #6）。 */
    public function clear(): void
    {
        $this->items = [];
    }

    // ---- 惯用别名（00-naming §3 别名规则：不进入矩阵等价测试核心断言） ----

    /** 只读迭代：按规范顺序（栈底→栈顶）产出元素（契约 §5）。迭代器只读，不暴露可变内部状态。 */
    public function getIterator(): \Traversable
    {
        return new \ArrayIterator($this->items);
    }

    /** 惯用别名：count($s) == $s->size()（\Countable 接口，非矩阵规范方法）。 */
    public function count(): int
    {
        return $this->size();
    }
}
