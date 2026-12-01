<?php

declare(strict_types=1);

/**
 * DsLib\SeqList — 顺序表（sequentially stored list），dslib 五语言实现之 PHP 版。
 *
 * 教材对应（契约 spec/containers/seqlist.md §1）：
 *   - 严蔚敏《数据结构（C 语言版）》§2.2 线性表的顺序表示和实现（顺序表定义、
 *     InsertList/DeleteList 伪码、移动元素代价分析）。
 *   - 王道《数据结构考研复习指导》第 2 章线性表，2.2 顺序表（约 P38 起）：
 *     按位插入/删除、按值查找（LocateElem，即本契约 contains 的谓词化版本）。
 *
 * 0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
 *   教材伪码为 1-based 下标（第 i 个元素记 L.elem[i-1]，ListInsert 合法 i 为
 *   [1, n+1]），本库公开方法一律 0-based：合法读/写/删下标为 [0, size-1]，
 *   合法插入下标为 [0, size]（i==0 头插、i==size 尾插）。使用教材例题时下标
 *   须整体减一。
 *   1-based PHP 数组的下标翻译封装：内部 list<mixed> 载体用 $this->items[] =
 *   顺序追加，载体键即 0..size-1 的 0-based 连续整数，与公开下标语义同构，
 *   无需教材 1-based → 内部 0-based 的显式翻译层。
 *
 * 复杂度表（契约 §4；「移动元素次数」即教材的代价分析对象）：
 *   | 方法       | best | avg  | worst | space | 备注                                     |
 *   |------------|------|------|-------|-------|------------------------------------------|
 *   | get_at     | O(1) | O(1) | O(1)  | O(1)  | 下标直接寻址（顺序存储独有优势）         |
 *   | set_at     | O(1) | O(1) | O(1)  | O(1)  |                                          |
 *   | insert_at  | O(1) | O(n) | O(n)  | O(1)  | 移动 size-i 个元素；i==size 时 0 次移动   |
 *   | remove_at  | O(1) | O(n) | O(n)  | O(1)  | 移动 size-1-i 个元素                     |
 *   | append     | O(1) | O(1) | O(n)  | O(1)  | best/avg 按均摊（数组倍增扩容摊薄）      |
 *   | contains   | O(1) | O(n) | O(n)  | O(1)  | 顺序扫描（LocateElem 谓词化）            |
 *   | size       | O(1) | O(1) | O(1)  | O(1)  |                                          |
 *   | empty      | O(1) | O(1) | O(1)  | O(1)  |                                          |
 *   | clear      | O(1) | O(n) | O(n)  | O(1)  | 逐元素释放 O(n)                          |
 *
 * 存储载体（契约 §1：载体是实现细节，扩容策略为实现自由度）：
 *   内部用 PHP 数组（list 形态，键 0..size-1 连续）作连续存储载体：PHP 数组
 *   的顺序追加恰满足「append 均摊 O(1)」的承诺。array_splice 的搬移由引擎
 *   实现，本模块只依赖「insert 搬移 size-i 个元素、remove 搬移 size-1-i 个
 *   元素」的复杂度上界（契约 §4 #3/#4）。
 *
 * 引用语义（契约 §3 PHP 条目）：对象赋值即别名；深拷贝须显式 clone。
 *
 * 契约：spec/containers/seqlist.md @ spec_version 1（SPEC_ID 见类内常量）。
 */

namespace DsLib;

/**
 * 顺序表。规范顺序为下标正序 0..size-1（契约 §5）；错误码见 spec/errors.json（php 列）。
 */
final class SeqList implements \IteratorAggregate, \Countable
{
    /** 与测试矩阵 spec/tests/seqlist.json 头部 spec_version 对账（开发文档 §3.4）。 */
    public const SPEC_ID = 'dslib.seqlist@1';

    /** @var list<mixed> 顺序载体：键 0..size-1 连续，与公开 0-based 下标同构。 */
    private array $items = [];

    /** 构造空表（契约 §3：不接受参数，本版不提供容量参数）。 */
    public function __construct()
    {
    }

    /**
     * 只读返回下标 i 的元素，不改状态。O(1)。
     *
     * i > size-1 抛 \OutOfRangeException（dslib.BOUNDS）；i < 0 抛
     * \InvalidArgumentException（dslib.INVALID），消息含对应错误码字符串
     * （errors.json 的 php 列）。fail before mutate：只读方法本无变更。
     */
    public function get_at(int $i): mixed
    {
        $this->checkReadIndex($i);

        return $this->items[$i];
    }

    /**
     * 下标 i 的元素被 e 替换，size 不变。O(1)。
     *
     * 越界抛 \OutOfRangeException（dslib.BOUNDS）、负数抛
     * \InvalidArgumentException（dslib.INVALID）；先检查后改写（fail before mutate）。
     */
    public function set_at(int $i, mixed $e): void
    {
        $this->checkReadIndex($i);
        $this->items[$i] = $e;
    }

    /**
     * 插入：e 成为新下标 i 的元素，原 [i, size-1] 各右移一位，size 增 1。
     *
     * avg/worst O(n)（移动 size-i 个元素，教材按位插入的移动代价分析）；
     * i == size 时 0 次移动（与 append 语义等价，契约 §4 补充约定）。
     * i > size 抛 \OutOfRangeException（dslib.BOUNDS）；i < 0 抛
     * \InvalidArgumentException（dslib.INVALID）；先检查后变更（fail before mutate）。
     */
    public function insert_at(int $i, mixed $e): void
    {
        $this->checkInsertIndex($i);
        \array_splice($this->items, $i, 0, [$e]);
    }

    /**
     * 删除：移除下标 i 的元素并返回被移除元素，其右元素各左移一位，size 减 1。
     *
     * avg/worst O(n)（移动 size-1-i 个元素，教材按位删除的移动代价分析）。
     * 越界（含空表任何 i）抛 \OutOfRangeException（dslib.BOUNDS）、负数抛
     * \InvalidArgumentException（dslib.INVALID）；先检查后变更（fail before mutate）。
     */
    public function remove_at(int $i): mixed
    {
        $this->checkReadIndex($i);
        $removed = \array_splice($this->items, $i, 1);

        return $removed[0];
    }

    /** 追加：e 成为新末尾元素，size 增 1。均摊 O(1)（数组扩容摊薄，契约 §4 #5）。无错误路径。 */
    public function append(mixed $e): void
    {
        $this->items[] = $e;
    }

    /**
     * 按值查找（LocateElem 谓词化）：存在与 e 相等（==）的元素返回真，空表恒假。O(n)。
     *
     * 等值判定的单一事实源：PHP 对对象的 == 走逐属性比较——矩阵场景的 Json 元素
     * 其 kind 属性即类型门（'int' vs 'bool' 属性字符串必不等），故 == 对 Json 恰好
     * 类型敏感（对齐 C++ 版 operator== 转发 json::equal / Python 版 Json.__eq__
     * 转发 json_equal）；标量元素按 PHP == 语义（用户侧责任，契约「与 e 相等」）。
     */
    public function contains(mixed $e): bool
    {
        return \in_array($e, $this->items);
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

    /** 清空全部元素，size == 0。O(n)：逐元素释放（契约 §4 #9）。 */
    public function clear(): void
    {
        $this->items = [];
    }

    // ---- 惯用别名（00-naming §3 别名规则：不进入矩阵等价测试核心断言） ----

    /** 只读迭代：按规范顺序（下标 0..size-1）产出元素（契约 §5）。不暴露可变内部状态。 */
    public function getIterator(): \Traversable
    {
        return new \ArrayIterator($this->items);
    }

    /** 惯用别名：count($l) == $l->size()（\Countable 接口，非矩阵规范方法）。 */
    public function count(): int
    {
        return $this->size();
    }

    // ---- 内部辅助 ----

    /**
     * 读/写/删类合法下标 [0, size-1] 的统一前置检查（fail before mutate 的入口）。
     *
     * 越界（i > size-1，含空表任何 i）→ BOUNDS（\OutOfRangeException）；
     * 负参数 → INVALID（\InvalidArgumentException）；消息含 "dslib.<CODE>"（errors.json）。
     */
    private function checkReadIndex(int $i): void
    {
        if ($i < 0) {
            throw new \InvalidArgumentException('dslib.INVALID: negative index in SeqList');
        }
        if ($i >= \count($this->items)) {
            throw new \OutOfRangeException('dslib.BOUNDS: index out of range in SeqList');
        }
    }

    /** 插入类合法下标 [0, size] 的统一前置检查（i == size 合法：尾插，与 append 等价）。 */
    private function checkInsertIndex(int $i): void
    {
        if ($i < 0) {
            throw new \InvalidArgumentException('dslib.INVALID: negative index in SeqList');
        }
        if ($i > \count($this->items)) {
            throw new \OutOfRangeException('dslib.BOUNDS: index out of range in SeqList');
        }
    }
}
