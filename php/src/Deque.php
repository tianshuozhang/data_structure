<?php

declare(strict_types=1);

/**
 * DsLib\Deque — 双端队列（double-ended queue），dslib 五语言实现之 PHP 版。
 *
 * 教材对应（契约 spec/containers/deque.md §1）：
 *   - 严蔚敏《数据结构（C 语言版）》§3.4 队列（双端队列为队列的拓展形态，
 *     对照阅读其队列定义与受限讨论）。
 *   - 王道《数据结构考研复习指导》第 3 章栈和队列，3.2 队列（双端队列/受限
 *     双端队列考点，约 P64 起）。
 *
 * 0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
 *   教材伪码为 1-based 下标（如循环数组版 Q[1..m]），本库一律 0-based：
 *   双端队列无下标类公开操作，本条体现为内部载体下标本就 0-based（规范顺序
 *   即载体首→末）。
 *
 * 复杂度表（契约 §4；两端操作均摊/严格 O(1)）：
 *   | 方法        | best | avg  | worst | space | 备注                        |
 *   |-------------|------|------|-------|-------|-----------------------------|
 *   | push_front  | O(1) | O(1) | O(1)  | O(1)  | 双链载体两端严格 O(1)       |
 *   | push_back   | O(1) | O(1) | O(1)  | O(1)  | 同上                        |
 *   | pop_front   | O(1) | O(1) | O(1)  | O(1)  |                             |
 *   | pop_back    | O(1) | O(1) | O(1)  | O(1)  |                             |
 *   | size        | O(1) | O(1) | O(1)  | O(1)  | 载体计数                    |
 *   | empty       | O(1) | O(1) | O(1)  | O(1)  |                             |
 *   | clear       | O(1) | O(n) | O(n)  | O(1)  | 逐元素释放 O(n)             |
 *
 * 存储载体（契约 §1：载体是实现细节，本实现选双端顺序载体 SplDoublyLinkedList）：
 *   教材讨论的双端队列常用循环数组。PHP 数组的 array_unshift/array_shift 首端
 *   操作需整体搬移键（实际 O(n)），与契约「两端 O(1)」冲突——故本实现选 SPL 内建
 *   双端链表 \SplDoublyLinkedList 作载体（std::deque 的 PHP 对应物，对齐 C++ 参考
 *   实现的载体选择）：两端 push/pop 严格 O(1)，恰是双端队列两个端点。载体的其他
 *   能力（随机访问/迭代模式切换等）不外泄，公开 API 严格限于契约 §4 方法集。
 *
 * 两端只读观测的边界裁定（契约 §4：本版不提供 front/back 只读观测方法）：
 *   头端语义通过 pop_front 返回值承载，尾端语义通过 pop_back 返回值承载；
 *   测试矩阵中观测两端元素一律用「push 后立即 pop」观测法（实现不得擅自补齐）。
 *
 * 引用语义（契约 §3 PHP 条目）：对象赋值即别名；深拷贝须显式 clone。
 *
 * 契约：spec/containers/deque.md @ spec_version 1（SPEC_ID 见类内常量）。
 */

namespace DsLib;

/**
 * 双端队列。规范顺序为头→尾（push_back 次序视角，契约 §5）；错误码见 spec/errors.json（php 列）。
 */
final class Deque implements \IteratorAggregate, \Countable
{
    /** 与测试矩阵 spec/tests/deque.json 头部 spec_version 对账（开发文档 §3.4）。 */
    public const SPEC_ID = 'dslib.deque@1';

    /** 双端顺序载体（SPL 内建双链表，两端严格 O(1)）：规范顺序（头→尾）= 载体首→末。 */
    private \SplDoublyLinkedList $items;

    /** 构造空队列（契约 §3：不接受参数，本版不提供容量参数）。 */
    public function __construct()
    {
        $this->items = new \SplDoublyLinkedList();
    }

    /** 头端压入：e 成为规范顺序第一个元素，size 增 1。严格 O(1)。无错误路径（契约 §4 #1）。 */
    public function push_front(mixed $e): void
    {
        $this->items->unshift($e);
    }

    /** 尾端压入：e 成为规范顺序最后一个元素，size 增 1。严格 O(1)。无错误路径（契约 §4 #2）。 */
    public function push_back(mixed $e): void
    {
        $this->items->push($e);
    }

    /**
     * 头端弹出：移除规范顺序第一个元素并返回被移除元素，size 减 1。O(1)。
     *
     * 前置条件：队列非空；空队列抛 \OutOfRangeException，消息含 "dslib.EMPTY"
     * （errors.json 的 php 列）。先检查后变更（fail before mutate，契约 §2 不变量 4）。
     * 头端观测语义由本返回值承载（契约 §4 裁定：不提供 front 只读观测）。
     */
    public function pop_front(): mixed
    {
        if ($this->items->isEmpty()) {
            throw new \OutOfRangeException('dslib.EMPTY: pop_front from empty deque');
        }

        return $this->items->shift();
    }

    /**
     * 尾端弹出：移除规范顺序最后一个元素并返回被移除元素，size 减 1。O(1)。
     *
     * 前置条件：队列非空；空队列抛 \OutOfRangeException，消息含 "dslib.EMPTY"。
     * 先检查后变更（fail before mutate）。
     * 尾端观测语义由本返回值承载（契约 §4 裁定：不提供 back 只读观测）。
     */
    public function pop_back(): mixed
    {
        if ($this->items->isEmpty()) {
            throw new \OutOfRangeException('dslib.EMPTY: pop_back from empty deque');
        }

        return $this->items->pop();
    }

    /** 元素个数。O(1)。契约 §2 不变量 1 的直接对应物（载体计数）。 */
    public function size(): int
    {
        return $this->items->count();
    }

    /** 空返回真，否则假。O(1)。契约 §2 不变量 3。 */
    public function empty(): bool
    {
        return $this->items->isEmpty();
    }

    /** 清空全部元素，size == 0。O(n)：逐元素释放（契约 §4 #7）。 */
    public function clear(): void
    {
        // SPL 载体无 clear：逐个弹出释放（教学写法：对齐逐元素析构遍历的契约口径）。
        while (!$this->items->isEmpty()) {
            $this->items->pop();
        }
    }

    // ---- 惯用别名（00-naming §3 别名规则：不进入矩阵等价测试核心断言） ----

    /** 只读迭代：按规范顺序（头→尾）产出元素（契约 §5）。不暴露可变内部状态。 */
    public function getIterator(): \Traversable
    {
        $items = [];
        foreach ($this->items as $e) {
            $items[] = $e;
        }

        return new \ArrayIterator($items);
    }

    /** 惯用别名：count($d) == $d->size()（\Countable 接口，非矩阵规范方法）。 */
    public function count(): int
    {
        return $this->size();
    }

    /**
     * 定制深拷贝（契约 §3 PHP 条目：clone 后互不影响）：逐元素复制序列。
     * 语言内建 __clone 为浅拷贝（SplDoublyLinkedList 引用共享），故重建载体
     * 后逐元素复制。O(n)。
     */
    public function __clone()
    {
        $old = $this->items;
        $this->items = new \SplDoublyLinkedList();
        foreach ($old as $e) {
            $this->items->push($e);
        }
    }
}
