<?php

declare(strict_types=1);

/**
 * DsLib\LinkList — 单链表（singly linked list，带头结点），dslib 五语言实现之 PHP 版。
 *
 * 教材对应（契约 spec/containers/linklist.md §1）：
 *   - 严蔚敏《数据结构（C 语言版）》§2.3 线性表的链式表示和实现（单链表：
 *     GetElem / ListInsert / ListDelete / 头插法与尾插法建表）。
 *   - 王道《数据结构考研复习指导》第 2 章线性表，2.3 线性表的链式表示
 *     （单链表基本操作、带头结点单链表）。
 *
 * 0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
 *   教材伪码为 1-based 下标（GetElem(L, i, &e) 的 i 从 1 起；ListInsert 先定位
 *   「第 i-1 个结点」），本库公开方法一律 0-based：合法读/写/删下标为
 *   [0, size-1]，合法插入下标为 [0, size]（i==0 头插、i==size 尾插）。
 *   本实现定位统一为「找下标 i 的前驱，从哑头沿 next 走 i 步」——与教材
 *   「先找第 i-1 个结点」在 0-based 下等价。使用教材例题时下标须整体减一。
 *   载体结点内不持有 PHP 数组，无 1-based 数组下标翻译问题；公开下标即逻辑位序。
 *
 * 复杂度表（契约 §4；与 seqlist 的唯一契约级差异：定位靠遍历，改链 O(1)）：
 *   | 方法       | best | avg  | worst | space | 备注                                    |
 *   |------------|------|------|-------|-------|-----------------------------------------|
 *   | get_at     | O(1) | O(n) | O(n)  | O(1)  | 定位须沿链遍历 i 步                     |
 *   | set_at     | O(1) | O(n) | O(n)  | O(1)  | 定位遍历后原位改写                      |
 *   | insert_at  | O(1) | O(n) | O(n)  | O(1)  | i==0 头插 best O(1)；定位 O(n)+改链 O(1) |
 *   | remove_at  | O(1) | O(n) | O(n)  | O(1)  | i==0 best O(1)；定位 O(n)+改链 O(1)     |
 *   | append     | O(1) | O(1) | O(1)  | O(1)  | 本实现维护尾指针缓存（实现细节不外泄）  |
 *   | size       | O(1) | O(1) | O(1)  | O(1)  | 维护 $size 字段（契约 §4 #6 要求 O(1)） |
 *   | empty      | O(1) | O(1) | O(1)  | O(1)  |                                         |
 *   | clear      | O(n) | O(n) | O(n)  | O(1)  | 逐结点解除链接                          |
 *   | contains   | O(1) | O(n) | O(n)  | O(1)  | 沿链顺序比较                            |
 *
 * 哑头结点说明（契约 §1：带头结点是实现细节，不外泄）：
 *   head 指向一个不存数据的哑结点，第一个有效元素在哑结点之后。教材在 i==1
 *   （首位置）需特判改头指针；哑头使插入/删除永远只改「前驱的 next」，
 *   i==0 与中间位置统一处理、无特判——教学中更不易出错的写法（对齐 C++ 版）。
 *   PHP 无指针算术，结点为对象引用（赋值即别名），改链即改对象属性。
 *
 * 引用语义（契约 §3 PHP 条目）：对象赋值即别名；深拷贝须显式 clone。语言内建
 * __clone 为浅拷贝——结点对象会共享，故本类定制 __clone：逐结点深拷贝（元素
 * 序列独立，clone 后两个对象互不影响）。
 *
 * 契约：spec/containers/linklist.md @ spec_version 1（SPEC_ID 见类内常量）。
 */

namespace DsLib;

/**
 * 带头结点单链表。规范顺序为下标正序（沿 next 链，契约 §5）；错误码见 spec/errors.json（php 列）。
 */
final class LinkList implements \IteratorAggregate, \Countable
{
    /** 与测试矩阵 spec/tests/linklist.json 头部 spec_version 对账（开发文档 §3.4）。 */
    public const SPEC_ID = 'dslib.linklist@1';

    /** 哑头结点（不存数据；next 指向首元结点，空表时 next 为 null）。 */
    private Node $head;

    /** 尾指针缓存（实现细节，不外泄）：指向最后一个有效结点；空表时指向哑头。 */
    private Node $tail;

    /** 实际元素个数（契约 §2 不变量 1 的 size 字段对应物）。 */
    private int $size = 0;

    /** 构造空表（契约 §3：不接受参数；链表无容量概念）。 */
    public function __construct()
    {
        $this->head = new Node(null);
        $this->tail = $this->head;
    }

    /**
     * 只读返回下标 i 的元素，不改状态。定位遍历 O(n)。
     *
     * i < 0 抛 \InvalidArgumentException（dslib.INVALID）；i > size-1 抛
     * \OutOfRangeException（dslib.BOUNDS）。fail before mutate：只读方法本无变更。
     */
    public function get_at(int $i): mixed
    {
        $this->checkReadIndex($i);

        return $this->nodeBefore($i)->next->data;
    }

    /**
     * 下标 i 的元素被 e 替换，size 不变。定位 O(n) + 改链 O(1)。
     *
     * 越界抛 \OutOfRangeException（dslib.BOUNDS）、负数抛
     * \InvalidArgumentException（dslib.INVALID）；先检查后改写（fail before mutate）。
     */
    public function set_at(int $i, mixed $e): void
    {
        $this->checkReadIndex($i);
        $this->nodeBefore($i)->next->data = $e;
    }

    /**
     * 插入：e 成为新下标 i 的元素，原 i 及其后元素右移（链上即改接指针），size 增 1。
     *
     * 定位 O(n) + 改链 O(1)；i == 0 头插 best O(1)（前驱 = 哑头，无需遍历）。
     * i < 0 抛 \InvalidArgumentException（dslib.INVALID）；i > size 抛
     * \OutOfRangeException（dslib.BOUNDS）；先检查后变更（fail before mutate）。
     */
    public function insert_at(int $i, mixed $e): void
    {
        $this->checkInsertIndex($i);
        $prev = $this->nodeBefore($i);
        $node = new Node($e, $prev->next);
        $prev->next = $node;
        if ($prev === $this->tail) {
            $this->tail = $node;  // 尾插（i == size）：尾指针缓存后移
        }
        ++$this->size;
    }

    /**
     * 删除：移除下标 i 的元素并返回被移除元素，其后元素左移（改接指针），size 减 1。
     *
     * 定位 O(n) + 改链 O(1)；哑头保证 i==0 无需特判。i < 0 抛
     * \InvalidArgumentException（dslib.INVALID），其余越界（含空表任何 i，空表
     * 非独立错误码场景，errors.json：EMPTY 仅用于「对空结构执行需要元素的
     * 操作」）抛 \OutOfRangeException（dslib.BOUNDS）；先检查后变更。
     */
    public function remove_at(int $i): mixed
    {
        $this->checkReadIndex($i);
        $prev = $this->nodeBefore($i);
        $node = $prev->next;  // 待删结点（check 已保证存在）
        $e = $node->data;     // 先取出元素（元素在结点离开链表前被返回）
        if ($node === $this->tail) {
            $this->tail = $prev;  // 删的是尾结点：尾指针缓存回退（删空时 prev==哑头，自愈）
        }
        $prev->next = $node->next;
        --$this->size;

        return $e;
    }

    /**
     * 追加：e 成为新的尾部元素，size 增 1。本实现维护尾指针缓存，严格 O(1)。
     *
     * 尾指针缓存是实现细节不外泄（契约 §1/§4 #5 注）。无错误路径。
     */
    public function append(mixed $e): void
    {
        // 空表时 tail == 哑头（构造/clear 保证），空/非空统一为「插在 tail 之后」。
        $node = new Node($e, null);
        $this->tail->next = $node;
        $this->tail = $node;
        ++$this->size;
    }

    /** 元素个数。O(1)：维护 $size 字段（契约 §4 #6 要求 O(1)）。 */
    public function size(): int
    {
        return $this->size;
    }

    /** 空返回真，否则假。O(1)。契约 §2 不变量 3。 */
    public function empty(): bool
    {
        return $this->size === 0;
    }

    /** 清空全部元素，size == 0。O(n)：逐结点解除链接（哑头断链，PHP GC 回收）。 */
    public function clear(): void
    {
        $this->head->next = null;
        $this->tail = $this->head;
        $this->size = 0;
    }

    /** 沿链顺序比较：存在等值（==）元素返回真，否则假；空表恒假。O(n)（契约 §4 #9）。 */
    public function contains(mixed $e): bool
    {
        for ($p = $this->head->next; $p !== null; $p = $p->next) {
            if ($p->data == $e) {
                return true;
            }
        }

        return false;
    }

    // ---- 惯用别名（00-naming §3 别名规则：不进入矩阵等价测试核心断言） ----

    /** 只读迭代：按规范顺序（沿 next 链，下标 0..size-1）产出元素（契约 §5）。不暴露结点。 */
    public function getIterator(): \Traversable
    {
        $items = [];
        for ($p = $this->head->next; $p !== null; $p = $p->next) {
            $items[] = $p->data;
        }

        return new \ArrayIterator($items);
    }

    /** 惯用别名：count($l) == $l->size()（\Countable 接口，非矩阵规范方法）。 */
    public function count(): int
    {
        return $this->size();
    }

    /**
     * 定制深拷贝（契约 §3 PHP 条目：clone 后互不影响）：逐结点复制元素序列。
     * 语言内建 __clone 为浅拷贝（head/tail 引用共享——clone 后改动其一会串扰），
     * 故按结点深拷贝重建整链：哑头重建、逐元素 append、尾指针随之就位。O(n)。
     */
    public function __clone()
    {
        $head = $this->head;
        $this->head = new Node(null);
        $this->tail = $this->head;
        $this->size = 0;
        for ($p = $head->next; $p !== null; $p = $p->next) {
            $this->append($p->data);
        }
    }

    // ---- 内部辅助（不外泄结点） ----

    /**
     * 定位辅助：返回「下标 i 元素的前驱」（哑头吸收 i==0 特判的关键）。
     *
     * 循环不变量：走 k 步后 $prev 指向下标 k-1 的结点（k==0 时即哑头），
     * 故走 i 步后 $prev->next 即下标 i 的结点。仅供内部定位使用
     * （合法性已由调用方的 check* 保证）。
     */
    private function nodeBefore(int $i): Node
    {
        $prev = $this->head;
        for ($k = 0; $k < $i; ++$k) {
            $prev = $prev->next;
        }

        return $prev;
    }

    /** 读/写/删类合法下标 [0, size-1] 的统一前置检查（fail before mutate 的入口）。 */
    private function checkReadIndex(int $i): void
    {
        if ($i < 0) {
            throw new \InvalidArgumentException('dslib.INVALID: negative index in LinkList');
        }
        if ($i >= $this->size) {
            throw new \OutOfRangeException('dslib.BOUNDS: index out of range in LinkList');
        }
    }

    /** 插入类合法下标 [0, size] 的统一前置检查（i == size 合法：尾插，与 append 等价）。 */
    private function checkInsertIndex(int $i): void
    {
        if ($i < 0) {
            throw new \InvalidArgumentException('dslib.INVALID: negative index in LinkList');
        }
        if ($i > $this->size) {
            throw new \OutOfRangeException('dslib.BOUNDS: index out of range in LinkList');
        }
    }
}

/**
 * 内部结点（data + next）：单链表存储载体，非公开 API（契约 §1）。
 *
 * PHP 无指针：结点为对象，属性赋值即引用改接（对齐 C++ 版 unique_ptr 改链
 * 的教学语义——改 prev->next 即改接指针）。PHP 8.2 支持 readonly 属性与
 * public Node|null 类型，但结点须可变（next 改接），故不用 readonly。
 */
final class Node
{
    /** @param mixed $data 元素载荷（哑头不存数据，恒 null 且永不读取） */
    public function __construct(
        public mixed $data,
        public ?Node $next = null,
    ) {
    }
}
