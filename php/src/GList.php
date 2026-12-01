<?php

declare(strict_types=1);

/**
 * DsLib\GList — 广义表（递归定义的容器：元素为原子或子表），dslib 五语言
 * 实现之 PHP 版。
 *
 * 教材对应（契约 spec/containers/glist.md §1）：
 *   - 严蔚敏《数据结构（C 语言版）》§5.4 广义表的定义、§5.5 广义表的存储表示。
 *   - 王道《数据结构考研复习指导》第 5 章数组和广义表：5.3 广义表。
 *
 * 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
 *   教材伪码为 1-based 下标，本库公开方法一律 0-based：合法读/写/删下标为
 *   [0, size-1]，合法插入下标为 [0, size]（i==0 头插、i==size 尾插）。
 *
 * 递归结构的表示（任务单 DOD：glist 子表以 GList 实例入表）：
 *   每个顶层元素或为原子（一个整数），或为子表（又一个 GList 实例）——
 *   PHP 对象即引用，「子表可继续调用 glist 方法」由返回/传入同一实例承载：
 *     - get_at(i)：原子返回整数；子表返回表内那个 GList 实例本身；
 *     - insert_at/append/set_at：子表以引用入表（契约 §3 PHP 条目）；
 *     - contains 只对顶层原子生效：e 为 GList 实例时恒返回 false。
 *
 * 裁剪决策注记（契约 §1）：顶层按「元素类型为『原子或子表对象』的线性表」
 *   处理；表头/表尾、深度、递归遍历、结构相等等方法名均不在 00-naming 词表内。
 *   本版原子值域为整数；矩阵 ops 的元素参数仅允许整数原子（契约 §4 补充约定）。
 *
 * 复杂度表（契约 §4；n = 顶层长度）：
 *   | 方法       | best | avg  | worst | space | 备注                          |
 *   |------------|------|------|-------|-------|-------------------------------|
 *   | get_at     | O(1) | O(1) | O(1)  | O(1)  | 子表分支返回表内实例          |
 *   | set_at     | O(1) | O(1) | O(1)  | O(1)  |                               |
 *   | insert_at  | O(1) | O(n) | O(n)  | O(1)  | 移动 size-i 个元素            |
 *   | remove_at  | O(1) | O(n) | O(n)  | O(1)  | 移动 size-1-i 个元素          |
 *   | append     | O(1) | O(1) | O(n)  | O(1)  | best/avg 按均摊                |
 *   | contains   | O(1) | O(n) | O(n)  | O(1)  | 顺序扫描（只比较原子）        |
 *   | size       | O(1) | O(1) | O(1)  | O(1)  | 顶层长度（不递归展开）        |
 *   | empty      | O(1) | O(1) | O(1)  | O(1)  |                               |
 *   | clear      | O(1) | O(n) | O(n)  | O(1)  |                               |
 *
 * 引用语义（契约 §3 PHP 条目）：PHP 对象赋值即引用计数别名；深拷贝须显式 clone
 *   （实现须重写 __clone 为递归深拷贝以覆盖子表嵌套——glist 特有差异，契约 §3）。
 *
 * 契约：spec/containers/glist.md @ spec_version 1（SPEC_ID 见类内常量）。
 */

namespace DsLib;

/**
 * 广义表。规范顺序为顶层下标正序（契约 §5）；错误码见 spec/errors.json。
 */
final class GList implements \IteratorAggregate, \Countable
{
    /** 与测试矩阵 spec/tests/glist.json 头部 spec_version 对账。 */
    public const SPEC_ID = 'dslib.glist@1';

    /** @var list<int|GList> 顶层元素序列：每项为整数原子或 GList 实例（子表）。 */
    private array $items = [];

    /** 构造空表（契约 §3：不接受参数）。 */
    public function __construct()
    {
    }

    /**
     * 只读返回第 i 个顶层元素：原子返回整数；子表返回表内那个 GList 实例。
     * O(1)。i < 0 抛 INVALID；i > size-1 抛 BOUNDS。
     *
     * @return int|GList
     */
    public function get_at(int $i): int|GList
    {
        $this->checkIndex($i);

        return $this->items[$i];
    }

    /**
     * 下标 i 的顶层元素被 e 替换，size 不变。O(1)。
     * e 必须为整数原子或 GList 实例（非法抛 INVALID）；下标错误同 get_at。
     *
     * @param int|GList $e
     */
    public function set_at(int $i, int|GList $e): void
    {
        $this->checkIndex($i);
        $this->items[$i] = $e;
    }

    /**
     * e 成为新下标 i 的顶层元素，右移原 [i, size-1]，size 增 1。
     * i 合法 [0, size]（i==size 即尾插）；e 为原子或 GList 实例。
     * i > size 抛 BOUNDS；i < 0 抛 INVALID。
     *
     * @param int|GList $e
     */
    public function insert_at(int $i, int|GList $e): void
    {
        $this->checkInsertIndex($i);
        \array_splice($this->items, $i, 0, [$e]);
    }

    /**
     * 移除下标 i 的顶层元素并返回被移除元素（原子即整数；子表即该 GList 实例），
     * size 减 1。i 合法 [0, size-1]；负数 INVALID、其余越界 BOUNDS。
     *
     * @return int|GList
     */
    public function remove_at(int $i): int|GList
    {
        $this->checkIndex($i);
        $removed = \array_splice($this->items, $i, 1);

        return $removed[0];
    }

    /**
     * e 成为新末尾顶层元素，size 增 1。均摊 O(1)。
     * e 必须为整数原子或 GList 实例（PHP 类型声明已保证）。
     *
     * @param int|GList $e
     */
    public function append(int|GList $e): void
    {
        $this->items[] = $e;
    }

    /**
     * 按值查找（只对顶层原子生效）：顶层元素中存在与 e 相等的原子返回真，
     * 否则假；子表项不参与比较、直接跳过；空表恒假，不抛错（契约 §2 #4）。
     */
    public function contains(int $e): bool
    {
        foreach ($this->items as $x) {
            if ($x instanceof GList) {
                continue;  // 子表项不参与比较
            }
            if ($x === $e) {
                return true;
            }
        }

        return false;
    }

    /**
     * 顶层长度（教材「表长」n 口径：原子与子表各计 1，不递归展开——契约 §4 #7）。
     * O(1)。
     */
    public function size(): int
    {
        return \count($this->items);
    }

    /** 空表返回真，否则假（(()) 不空：顶层有 1 个空子表，契约 §4 #8）。O(1)。 */
    public function empty(): bool
    {
        return $this->items === [];
    }

    /**
     * 清空：size == 0，顶层元素全部移除（子表元素整体移除，不递归清空子表
     * 内部——契约 §4 #9）。O(n)。
     */
    public function clear(): void
    {
        $this->items = [];
    }

    /**
     * 递归深拷贝（契约 §3 PHP 条目——glist 特有差异）：
     * clone 时数组按值复制，但元素中的 GList 实例仍共享引用——须递归 clone
     * 子表以覆盖嵌套。
     */
    public function __clone(): void
    {
        $copied = [];
        foreach ($this->items as $x) {
            $copied[] = $x instanceof GList ? clone $x : $x;
        }
        $this->items = $copied;
    }

    // ---- 惯用别名（00-naming §3：不进入矩阵等价测试核心断言） ----

    /** 只读迭代：按规范顺序（顶层下标正序，契约 §5）逐顶层元素产出。 */
    public function getIterator(): \Traversable
    {
        return new \ArrayIterator($this->items);
    }

    /** 惯用别名：count == size（\Countable 接口，非矩阵规范方法）。 */
    public function count(): int
    {
        return $this->size();
    }

    // ---- 内部校验 ----

    /** 读/写/删的下标前置检查（合法 [0, size-1]）：负数 INVALID、越界 BOUNDS。 */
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
