<?php

declare(strict_types=1);

/**
 * DsLib\Queue — 队列（queue）：FIFO 受限线性表，dslib 五语言实现之 PHP 版。
 *
 * 教材对应（契约 spec/containers/queue.md §1）：
 *   - 严蔚敏《数据结构（C 语言版）》§3.4 队列（抽象数据类型队列的定义、
 *     链队列与循环队列）。
 *   - 王道《数据结构考研复习指导》第 3 章栈和队列，3.2 队列（约 P64 起）：
 *     队列的基本操作、循环队列与链式存储。
 *
 * 0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
 *   教材伪码（循环队列）为 1-based 下标（front/rear 的 1-based 环绕取模），
 *   本库队列无下标类公开方法，此差异仅体现在内部载体；本实现为链式载体，
 *   结点内不持有 PHP 数组，无 1-based 数组下标翻译问题。
 *
 * 复杂度表（契约 §4；链式载体严格 O(1)）：
 *   | 方法     | best | avg  | worst | space | 备注                       |
 *   |----------|------|------|-------|-------|----------------------------|
 *   | enqueue  | O(1) | O(1) | O(1)  | O(1)  | 链式尾入严格 O(1)          |
 *   | dequeue  | O(1) | O(1) | O(1)  | O(1)  | 链式头出严格 O(1)          |
 *   | front    | O(1) | O(1) | O(1)  | O(1)  |                            |
 *   | size     | O(1) | O(1) | O(1)  | O(1)  | 维护 $size 字段            |
 *   | empty    | O(1) | O(1) | O(1)  | O(1)  |                            |
 *   | clear    | O(1) | O(n) | O(n)  | O(1)  | 逐结点解除链接 O(n)        |
 *
 * 存储载体（契约 §1：载体是实现细节，本实现选链式——带尾指针的单链）：
 *   教材「链队列」形制：头出尾入各 O(1)；不使用循环队列的顺序载体与判满/
 *   判空哨兵技巧（契约 §1：内部技巧不进入行为契约）。对外可观测的只有
 *   「队头→队尾」的元素序列。
 *
 * 引用语义（契约 §3 PHP 条目）：对象赋值即别名；深拷贝须显式 clone。语言内建
 * __clone 为浅拷贝——结点对象会共享，故本类定制 __clone：逐结点深拷贝（元素
 * 序列独立，clone 后两个对象互不影响）。
 *
 * 契约：spec/containers/queue.md @ spec_version 1（SPEC_ID 见类内常量）。
 */

namespace DsLib;

/**
 * 队列（FIFO）。规范顺序为队头→队尾（入队次序，契约 §5）；错误码见 spec/errors.json（php 列）。
 */
final class Queue implements \IteratorAggregate, \Countable
{
    /** 与测试矩阵 spec/tests/queue.json 头部 spec_version 对账（开发文档 §3.4）。 */
    public const SPEC_ID = 'dslib.queue@1';

    /** 队头（首结点）；空队列时为 null。 */
    private ?QNode $head = null;

    /** 队尾（尾结点缓存，enqueue O(1)）；空队列时为 null。 */
    private ?QNode $tail = null;

    /** 实际元素个数（契约 §2 不变量 1 的 size 字段对应物）。 */
    private int $size = 0;

    /** 构造空队列（契约 §3：不接受参数，不提供定容循环队列容量参数）。 */
    public function __construct()
    {
    }

    /** 入队：e 成为新队尾，size 增 1。链式尾入严格 O(1)。无错误路径（契约 §4 #1）。 */
    public function enqueue(mixed $e): void
    {
        $node = new QNode($e);
        if ($this->tail === null) {  // 空队列：头尾同时指向新结点
            $this->head = $node;
        } else {
            $this->tail->next = $node;
        }
        $this->tail = $node;
        ++$this->size;
    }

    /**
     * 出队：移除队头元素并返回被移除元素，size 减 1。链式头出严格 O(1)。
     *
     * 前置条件：队列非空；空队列抛 \OutOfRangeException，消息含 "dslib.EMPTY"
     * （errors.json 的 php 列）。先检查后变更（fail before mutate，契约 §2 不变量 4）。
     */
    public function dequeue(): mixed
    {
        if ($this->head === null) {
            throw new \OutOfRangeException('dslib.EMPTY: dequeue from empty queue');
        }
        $node = $this->head;
        $this->head = $node->next;
        if ($this->head === null) {  // 队列已取空：尾指针一并复位，避免悬挂
            $this->tail = null;
        }
        --$this->size;

        return $node->data;
    }

    /**
     * 只读返回队头元素，不改状态。O(1)。
     *
     * 前置条件：队列非空；空队列抛 \OutOfRangeException，消息含 "dslib.EMPTY"。
     */
    public function front(): mixed
    {
        if ($this->head === null) {
            throw new \OutOfRangeException('dslib.EMPTY: front from empty queue');
        }

        return $this->head->data;
    }

    /** 元素个数。O(1)：维护 $size 字段（契约 §2 不变量 1 的直接对应物）。 */
    public function size(): int
    {
        return $this->size;
    }

    /** 空返回真，否则假。O(1)。契约 §2 不变量 3。 */
    public function empty(): bool
    {
        return $this->size === 0;
    }

    /** 清空全部元素，size == 0。O(n)：逐结点解除链接（契约 §4 #6）。 */
    public function clear(): void
    {
        $this->head = null;
        $this->tail = null;
        $this->size = 0;
    }

    // ---- 惯用别名（00-naming §3 别名规则：不进入矩阵等价测试核心断言） ----

    /** 只读迭代：按规范顺序（队头→队尾）产出元素（契约 §5）。不暴露结点。 */
    public function getIterator(): \Traversable
    {
        $items = [];
        for ($p = $this->head; $p !== null; $p = $p->next) {
            $items[] = $p->data;
        }

        return new \ArrayIterator($items);
    }

    /** 惯用别名：count($q) == $q->size()（\Countable 接口，非矩阵规范方法）。 */
    public function count(): int
    {
        return $this->size();
    }

    /**
     * 定制深拷贝（契约 §3 PHP 条目：clone 后互不影响）：逐结点复制元素序列。
     * 语言内建 __clone 为浅拷贝（head/tail 引用共享——clone 后改动其一会串扰），
     * 故按结点深拷贝重建整链。O(n)。
     */
    public function __clone()
    {
        $head = $this->head;
        $this->head = null;
        $this->tail = null;
        $this->size = 0;
        for ($p = $head; $p !== null; $p = $p->next) {
            $this->enqueue($p->data);
        }
    }
}

/**
 * 内部结点（data + next）：链队列存储载体，非公开 API（契约 §1）。
 */
final class QNode
{
    /** @param mixed $data 元素载荷 */
    public function __construct(
        public mixed $data,
        public ?QNode $next = null,
    ) {
    }
}
