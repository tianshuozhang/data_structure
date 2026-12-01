<?php

declare(strict_types=1);

/**
 * DsLib\SparseMatrix — 稀疏矩阵（三元组顺序表），dslib 五语言实现之 PHP 版。
 *
 * 教材对应（契约 spec/containers/sparsematrix.md §1）：
 *   - 严蔚敏《数据结构（C 语言版）》§5.3.2 稀疏矩阵（TSMatrix 三元组顺序表：
 *     行号/列号/值按行序为主序存放非零元）。
 *   - 王道《数据结构考研复习指导》第 5 章数组和广义表：5.2.2 稀疏矩阵的压缩
 *     存储（三元组表）。
 *
 * 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
 *   教材 TSMatrix 三元组的行号/列号为 1-based，本库一律 0-based：row/col 只
 *   要求非负（本版无形状上界，契约 §2 #3）。使用教材例题时行号/列号须整体减一。
 *
 * 裁剪决策注记（契约 §1）：
 *   - 按位观测按「一维展开下标」处理：get_at(i) 读三元组顺序表第 i 个非零元；
 *   - 不设形状参数（rows/cols）：一律无参构造，行/列号只要求非负；
 *   - 导入靠 append/insert_at 逐三元组构建，读出靠 size/get_at 只读观测；
 *   - 转置等矩阵算法待 M6 词表提案，本版不提供；
 *   - 值域：三元组值为非零整数（零元隐含不存）。
 *
 * 三元组的承载（契约 §1：实现细节）：内部用数组存 [row, col, value] 三整数，
 *   runner 侧 Json 值经会话工厂的 triple 转换互转。
 *
 * 复杂度表（契约 §4）：
 *   | 方法       | best | avg  | worst | space | 备注                                |
 *   |------------|------|------|-------|-------|-------------------------------------|
 *   | get_at     | O(1) | O(1) | O(1)  | O(1)  | 下标直接寻址                        |
 *   | set_at     | O(1) | O(1) | O(n)  | O(1)  | 邻居比较方案                        |
 *   | insert_at  | O(1) | O(n) | O(n)  | O(1)  | 移动 size-i 项                      |
 *   | remove_at  | O(1) | O(n) | O(n)  | O(1)  | 移动 size-1-i 项                    |
 *   | append     | O(1) | O(1) | O(1)  | O(1)  | 表尾 O(1) 校验                      |
 *   | contains   | O(1) | O(n) | O(n)  | O(1)  | 顺序扫描                            |
 *   | size       | O(1) | O(1) | O(1)  | O(1)  | 返回 nnz                            |
 *   | empty      | O(1) | O(1) | O(1)  | O(1)  |                                     |
 *   | clear      | O(1) | O(n) | O(n)  | O(1)  |                                     |
 *
 * 引用语义（契约 §3 PHP 条目）：PHP 对象赋值即引用计数别名；深拷贝须显式 clone。
 *
 * 契约：spec/containers/sparsematrix.md @ spec_version 1（SPEC_ID 见类内常量）。
 */

namespace DsLib;

/**
 * 稀疏矩阵（三元组顺序表）。规范顺序为 (row, col) 字典序严格递增
 * （行序为主序，契约 §5）；错误码见 spec/errors.json。
 */
final class SparseMatrix implements \IteratorAggregate, \Countable
{
    /** 与测试矩阵 spec/tests/sparsematrix.json 头部 spec_version 对账。 */
    public const SPEC_ID = 'dslib.sparsematrix@1';

    /** @var list<array{0:int,1:int,2:int}> 三元组顺序表：每项 [row, col, value]。 */
    private array $items = [];

    /** 构造全零矩阵（空三元组表，契约 §3：一律无参构造）。 */
    public function __construct()
    {
    }

    /**
     * 只读返回三元组顺序表第 i 项（一维展开下标）。返回 [row, col, value] 数组。
     * O(1)。i < 0 抛 INVALID；i > size-1 抛 BOUNDS。
     */
    public function get_at(int $i): array
    {
        $this->checkIndex($i);

        return $this->items[$i];
    }

    /**
     * 第 i 项三元组被 e 替换，size 不变。O(1)（邻居比较方案）。
     * 下标非法同 get_at；e 非法（非三元组/负坐标/零值/破坏字典序）抛 INVALID。
     * fail before mutate（契约 §2 不变量 5）。
     *
     * @param array{0:int,1:int,2:int} $e
     */
    public function set_at(int $i, array $e): void
    {
        $this->checkIndex($i);
        $this->checkTriple($e);
        if ($i > 0 && !$this->lessRc($this->items[$i - 1], $e)) {
            throw new \InvalidArgumentException('dslib.INVALID: triple out of lexicographic order in SparseMatrix');
        }
        if ($i < \count($this->items) - 1 && !$this->lessRc($e, $this->items[$i + 1])) {
            throw new \InvalidArgumentException('dslib.INVALID: triple out of lexicographic order in SparseMatrix');
        }
        $this->items[$i] = $e;
    }

    /**
     * e 成为三元组表第 i 项，原 [i, size-1] 各右移一位，size 增 1。
     * i > size 抛 BOUNDS；i < 0 或 e 非法（负坐标/零值/乱序或重复）抛 INVALID。
     *
     * @param array{0:int,1:int,2:int} $e
     */
    public function insert_at(int $i, array $e): void
    {
        $this->checkInsertIndex($i);
        $this->checkTriple($e);
        if ($i > 0 && !$this->lessRc($this->items[$i - 1], $e)) {
            throw new \InvalidArgumentException('dslib.INVALID: triple out of lexicographic order in SparseMatrix');
        }
        if ($i < \count($this->items) && !$this->lessRc($e, $this->items[$i])) {
            throw new \InvalidArgumentException('dslib.INVALID: triple out of lexicographic order in SparseMatrix');
        }
        \array_splice($this->items, $i, 0, [$e]);
    }

    /**
     * 移除第 i 项三元组并返回被移除三元组 [row, col, value]，size 减 1。
     * i 合法 [0, size-1]；负数 INVALID、其余越界（含空表任何 i）BOUNDS。
     */
    public function remove_at(int $i): array
    {
        $this->checkIndex($i);
        $removed = \array_splice($this->items, $i, 1);

        return $removed[0];
    }

    /**
     * 表尾追加：e 成为新表尾，size 增 1。O(1)（表尾 O(1) 校验）。
     * e 非法（坐标为负/零值/不严格大于表尾即乱序或重复）抛 INVALID。
     *
     * @param array{0:int,1:int,2:int} $e
     */
    public function append(array $e): void
    {
        $this->checkTriple($e);
        if ($this->items !== [] && !$this->lessRc($this->items[\count($this->items) - 1], $e)) {
            throw new \InvalidArgumentException('dslib.INVALID: triple not strictly after the last one in SparseMatrix');
        }
        $this->items[] = $e;
    }

    /**
     * 表中存在与 e 完全相等（row、col、value 三者皆等）的三元组返回真，
     * 否则假；空表恒假。O(n) 顺序扫描。
     *
     * @param array{0:int,1:int,2:int} $e
     */
    public function contains(array $e): bool
    {
        foreach ($this->items as $t) {
            if ($t === $e) {
                return true;
            }
        }

        return false;
    }

    /**
     * 非零元个数 nnz。O(1)。注意：返回的是三元组表长（非 rows*cols，
     * 契约 §4 #7）。
     */
    public function size(): int
    {
        return \count($this->items);
    }

    /** 全零矩阵（非零元个数为 0）返回真，否则假。O(1)。 */
    public function empty(): bool
    {
        return $this->items === [];
    }

    /** 清空全部三元组，size == 0（本版无形状状态，无形状可清）。O(n)。 */
    public function clear(): void
    {
        $this->items = [];
    }

    // ---- 惯用别名（00-naming §3：不进入矩阵等价测试核心断言） ----

    /** 只读迭代：按规范顺序（(row, col) 字典序严格递增，契约 §5）逐三元组产出。 */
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

    /**
     * (row, col) 字典序比较（契约 §2 不变量 2 的排列依据）：先比行号、
     * 同行再比列号。a < b 返回 true。
     *
     * @param array{0:int,1:int,2:int} $a
     * @param array{0:int,1:int,2:int} $b
     */
    private function lessRc(array $a, array $b): bool
    {
        return $a[0] !== $b[0] ? $a[0] < $b[0] : $a[1] < $b[1];
    }

    /**
     * 读/写/删的下标前置检查（合法 [0, size-1]）：负数 INVALID、越界 BOUNDS。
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

    /** 插入的下标前置检查（合法 [0, size]，i==size 即表尾追加）。 */
    private function checkInsertIndex(int $i): void
    {
        if ($i < 0) {
            throw new \InvalidArgumentException("dslib.INVALID: negative index {$i}");
        }
        if ($i > \count($this->items)) {
            throw new \OutOfRangeException("dslib.BOUNDS: index {$i} out of range (size " . \count($this->items) . ')');
        }
    }

    /**
     * 三元组内容合法性的前置检查（契约 §2 不变量 3）：必须为恰三整数数组且
     * 坐标非负、value != 0（零元隐含不存）。
     *
     * @param mixed $e
     */
    private function checkTriple($e): void
    {
        if (!\is_array($e) || \count($e) !== 3) {
            throw new \InvalidArgumentException('dslib.INVALID: triple must be [row, col, value] with non-negative coordinates and non-zero value in SparseMatrix');
        }
        /** @var array{0:mixed,1:mixed,2:mixed} $e */
        if (!\is_int($e[0]) || !\is_int($e[1]) || !\is_int($e[2])
            || $e[0] < 0 || $e[1] < 0 || $e[2] === 0) {
            throw new \InvalidArgumentException('dslib.INVALID: triple must be [row, col, value] with non-negative coordinates and non-zero value in SparseMatrix');
        }
    }
}
