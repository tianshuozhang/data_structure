<?php

declare(strict_types=1);

/**
 * DsLib\DoublyLinkList — 双向链表（doubly linked list，带头/尾双哨兵结点），
 * dslib 五语言实现之 PHP 版。
 *
 * 教材对应（契约 spec/containers/doublylinklist.md §1）：
 *   - 严蔚敏《数据结构（C 语言版）》§2.3 线性表的链式表示和实现——双向链表
 *     小节（带头结点、prior/next 双向指针及插入/删除指针修改顺序）。
 *   - 王道《数据结构考研复习指导》第 2 章线性表——双链表小节：带头结点双链表
 *     的建立、插入（p->next->prior = s 等四步指针操作）与删除。
 *
 * 0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
 *   教材伪码为 1-based 下标（位序 i 从 1 计），本库公开下标一律 0-based：
 *   get_at(0) 即首元素，插入合法范围 0 <= i <= size()（i == size() 等价尾插）。
 *   载体结点内不持有 PHP 数组，无 1-based 数组下标翻译问题；公开下标即逻辑位序。
 *
 * 复杂度表（契约 §4：上界承诺与 linklist 契约一致；尾端利用双向性实际 O(1)）：
 *   | 方法       | best | avg  | worst | space | 备注                                  |
 *   |------------|------|------|-------|-------|---------------------------------------|
 *   | get_at     | O(1) | O(n) | O(n)  | O(1)  | 尾端 i=size()-1 实际 O(1)（回走）    |
 *   | set_at     | O(1) | O(n) | O(n)  | O(1)  | 同上                                  |
 *   | insert_at  | O(1) | O(n) | O(n)  | O(1)  | 定位 O(n)；i=0 / i=size() 实际 O(1)   |
 *   | remove_at  | O(1) | O(n) | O(n)  | O(1)  | 定位 O(n)；尾端实际 O(1)（王道：双链表找前驱 O(1) 的落点）|
 *   | append     | O(1) | O(1) | O(1)  | O(1)  | 持尾哨兵，严格 O(1)                  |
 *   | size       | O(1) | O(1) | O(1)  | O(1)  | 维护 $size 字段                       |
 *   | empty      | O(1) | O(1) | O(1)  | O(1)  |                                       |
 *   | clear      | O(1) | O(n) | O(n)  | O(1)  | 逐结点解除链接                        |
 *   | contains   | O(1) | O(n) | O(n)  | O(1)  | 沿链顺序比较                          |
 *
 * 哨兵设计（头尾双哨兵，教学重点，对齐 C++ 版）：
 *   教材的带头结点双链表只有一个头结点，尾操作与空表插入仍需特判。本实现再加
 *   一个尾哨兵，头尾两个不存数据的哨兵互指：
 *     - 任意「待操作位置」的前驱/后继恒存在——insert_at/remove_at 不再需要
 *       「p 是头结点吗」「p->next 是空吗」的边界特判（消灭了教材中的 if 分支）；
 *     - 空表即 head <-> tail 互指，天然满足双向对称性，构造即不变量成立；
 *     - append 直接在 tail 前插入，严格 O(1)（双链表持尾的契约承诺）。
 *   PHP 无指针：结点为对象引用，prev/next 属性赋值即改接指针（对齐 C++ 版
 *   unique_ptr 链 + 裸 prev 回指的教学语义）。
 *
 * 引用语义（契约 §3 PHP 条目）：对象赋值即别名；深拷贝须显式 clone。语言内建
 * __clone 为浅拷贝——结点对象会共享，故本类定制 __clone：逐结点深拷贝（元素
 * 序列独立，clone 后两个对象互不影响）。
 *
 * 契约：spec/containers/doublylinklist.md @ spec_version 1（SPEC_ID 见类内常量）。
 */

namespace DsLib;

/**
 * 带头/尾哨兵双向循环链表。规范顺序为下标正序（头→尾，契约 §5）；错误码见 spec/errors.json（php 列）。
 */
final class DoublyLinkList implements \IteratorAggregate, \Countable
{
    /** 与测试矩阵 spec/tests/doublylinklist.json 头部 spec_version 对账（开发文档 §3.4）。 */
    public const SPEC_ID = 'dslib.doublylinklist@1';

    /** 头哨兵（不存数据）：prev/next 与尾哨兵互指，空表即头尾互指。 */
    private DNode $head;

    /** 尾哨兵（不存数据）：append O(1) 与尾部定位的支点。 */
    private DNode $tail;

    /** 实际元素个数（不含哨兵，契约 §2 不变量 1 的直接对应物）。 */
    private int $size = 0;

    /** 构造空表（契约 §3：不接受参数）。空表即头/尾哨兵互指（双向对称性成立）。 */
    public function __construct()
    {
        $this->head = new DNode();
        $this->tail = new DNode();
        $this->head->next = $this->tail;
        $this->head->prev = $this->tail;
        $this->tail->next = $this->head;
        $this->tail->prev = $this->head;
    }

    /**
     * 只读返回下标 i 的元素，不改状态。O(n) 上界（尾端下标实际 O(1)，两端就近走）。
     *
     * i < 0 抛 \InvalidArgumentException（dslib.INVALID）；i > size-1 抛
     * \OutOfRangeException（dslib.BOUNDS）。fail before mutate：只读方法本无变更。
     */
    public function get_at(int $i): mixed
    {
        $this->checkReadIndex($i);

        return $this->nodeAt($i)->data;
    }

    /**
     * 下标 i 的元素被 e 替换，size 不变。O(n) 上界（尾端下标实际 O(1)）。
     *
     * 越界抛 \OutOfRangeException（dslib.BOUNDS）、负数抛
     * \InvalidArgumentException（dslib.INVALID）；先检查后改写（fail before mutate）。
     */
    public function set_at(int $i, mixed $e): void
    {
        $this->checkReadIndex($i);
        $this->nodeAt($i)->data = $e;
    }

    /**
     * 插入：e 位于下标 i，其后元素右移（改接指针），size 增 1。
     *
     * 定位 O(n) + 改链 O(1)；i==0 / i==size 实际 O(1)（哨兵消灭边界特判）。
     * i < 0 抛 \InvalidArgumentException（dslib.INVALID）；i > size 抛
     * \OutOfRangeException（dslib.BOUNDS）；先检查后变更（fail before mutate）。
     * 改链为教材四步指针操作的 PHP 对应：
     * node->prev = succ->prev; node->next = succ; succ->prev->next = node; succ->prev = node。
     */
    public function insert_at(int $i, mixed $e): void
    {
        $this->checkInsertIndex($i);
        // 定位到「新结点的后继」：因有尾哨兵，i == size 时定位到尾哨兵，尾插无特判。
        $succ = ($i === $this->size) ? $this->tail : $this->nodeAt($i);
        $node = new DNode($e, $succ->prev, $succ);
        $succ->prev->next = $node;
        $succ->prev = $node;
        ++$this->size;
    }

    /**
     * 移除下标 i 元素并返回被移除元素，size 减 1。定位 O(n) + 改链 O(1)（尾端实际 O(1)）。
     *
     * i < 0 抛 \InvalidArgumentException（dslib.INVALID），其余越界（含空表任何 i）
     * 抛 \OutOfRangeException（dslib.BOUNDS）；先检查后变更（fail before mutate）。
     * 改链两步（教材删除指针操作的 PHP 对应）：
     * node->prev->next = node->next; node->next->prev = node->prev。
     */
    public function remove_at(int $i): mixed
    {
        $this->checkReadIndex($i);
        $node = $this->nodeAt($i);
        $e = $node->data;  // 先取出元素（值在结点离开链表前被返回）
        $node->prev->next = $node->next;
        $node->next->prev = $node->prev;
        --$this->size;

        return $e;
    }

    /** 尾插：e 成为尾元素，size 增 1。持尾哨兵，严格 O(1)（契约 §4 #5）。无错误路径。 */
    public function append(mixed $e): void
    {
        $succ = $this->tail;
        $node = new DNode($e, $succ->prev, $succ);
        $succ->prev->next = $node;
        $succ->prev = $node;
        ++$this->size;
    }

    /** 元素个数（不含哨兵）。O(1)：维护 $size 字段（契约 §2 不变量 1）。 */
    public function size(): int
    {
        return $this->size;
    }

    /** 空返回真，否则假。O(1)。契约 §2 不变量 3。 */
    public function empty(): bool
    {
        return $this->size === 0;
    }

    /** 清空全部元素，size == 0。O(n)：逐结点解除链接，头尾哨兵重新互指。 */
    public function clear(): void
    {
        $this->head->next = $this->tail;
        $this->head->prev = $this->tail;
        $this->tail->next = $this->head;
        $this->tail->prev = $this->head;
        $this->size = 0;
    }

    /** 沿链顺序比较：存在等值（==）元素返回真，否则假；空表恒假。O(n)（契约 §4 #9）。 */
    public function contains(mixed $e): bool
    {
        for ($p = $this->head->next; $p !== $this->tail; $p = $p->next) {
            if ($p->data == $e) {
                return true;
            }
        }

        return false;
    }

    // ---- 惯用别名（00-naming §3 别名规则：不进入矩阵等价测试核心断言） ----

    /** 只读迭代：按规范顺序（头→尾，下标 0..size-1）产出元素（契约 §5）。不暴露结点。 */
    public function getIterator(): \Traversable
    {
        $items = [];
        for ($p = $this->head->next; $p !== $this->tail; $p = $p->next) {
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
     * 语言内建 __clone 为浅拷贝（哨兵/结点引用共享——clone 后改动其一会串扰），
     * 故重建空表（哨兵重新互指）后沿旧链逐元素 append。O(n)。
     * 注意：旧尾哨兵须在重建前留存——重建后 $this->tail 已指向新哨兵，旧链的
     * 终止条件必须用旧尾哨兵（循环双链：旧 head->prev 即旧尾哨兵）。
     */
    public function __clone()
    {
        $oldHead = $this->head;
        $oldTail = $this->tail;
        $this->head = new DNode();
        $this->tail = new DNode();
        $this->head->next = $this->tail;
        $this->head->prev = $this->tail;
        $this->tail->next = $this->head;
        $this->tail->prev = $this->head;
        $this->size = 0;
        for ($p = $oldHead->next; $p !== $oldTail; $p = $p->next) {
            $this->append($p->data);
        }
    }

    // ---- 内部辅助（不外泄结点） ----

    /**
     * 定位：返回「下标 i 的元素结点」（内部约定 0 <= i < size）。
     *
     * 双向性优化（契约 §4 补充约定）：i 在后半段时从尾哨兵沿 prev 回走，
     * 使尾端定位实际 O(1)——王道「双链表找前驱 O(1)」的落点；上界仍 O(n)。
     */
    private function nodeAt(int $i): DNode
    {
        if ($i < intdiv($this->size, 2)) {
            // 前半段：从头哨兵沿 next 正走（跳过头哨兵本身）。
            $p = $this->head->next;
            for ($k = 0; $k < $i; ++$k) {
                $p = $p->next;
            }

            return $p;
        }
        // 后半段：从尾哨兵沿 prev 回走（i == size-1 时一步即达）。
        $p = $this->tail;
        for ($k = $this->size; $k > $i; --$k) {
            $p = $p->prev;
        }

        return $p;
    }

    /** 读/写/删类合法下标 [0, size-1] 的统一前置检查（fail before mutate 的入口）。 */
    private function checkReadIndex(int $i): void
    {
        if ($i < 0) {
            throw new \InvalidArgumentException('dslib.INVALID: negative index in DoublyLinkList');
        }
        if ($i >= $this->size) {
            throw new \OutOfRangeException('dslib.BOUNDS: index out of range in DoublyLinkList');
        }
    }

    /** 插入类合法下标 [0, size] 的统一前置检查（i == size 合法：尾插，与 append 等价）。 */
    private function checkInsertIndex(int $i): void
    {
        if ($i < 0) {
            throw new \InvalidArgumentException('dslib.INVALID: negative index in DoublyLinkList');
        }
        if ($i > $this->size) {
            throw new \OutOfRangeException('dslib.BOUNDS: index out of range in DoublyLinkList');
        }
    }
}

/**
 * 内部结点（data + prev + next）：双向链表存储载体，非公开 API（契约 §1）。
 *
 * PHP 无指针：结点为对象引用，prev/next 属性赋值即改接指针。构造即双指就位
 *（对齐 C++ 版「先接新结点双指，再两侧回接」的四步教学顺序）。
 */
final class DNode
{
    public mixed $data;
    public DNode $prev;
    public DNode $next;

    /** 哨兵构造：data 恒 null 且永不读取；prev/next 由构造后互指回填（先占位）。 */
    public function __construct(mixed $data = null)
    {
        $this->data = $data;
        $this->prev = $this;  // 占位：构造后立即被真实互指覆盖
        $this->next = $this;
    }
}
