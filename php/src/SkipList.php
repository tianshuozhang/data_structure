<?php

declare(strict_types=1);

/**
 * DsLib\SkipList — 跳表（Skip List），dslib 五语言实现之 PHP 版。
 *
 * 教材对应（契约 spec/containers/skiplist.md §1）：
 *   - 严蔚敏《数据结构（C 语言版）》不覆盖跳表——以王道/教材外补充为核准口径。
 *   - 王道《数据结构考研复习指导》跳表属教材外补充（概率有序结构）。
 *     408 考纲无要求，本结构属 M5 教材外补充定位。
 *
 * 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
 *   教材伪码为 1-based（如有），本库内部 0-based；存储载体为实现细节。
 *
 * insert / find / min / max 语义设计决策（契约 §1）：
 *   - insert(e) = 在底层有序链表正确位置插入 e + 概率多层索引提升；
 *   - find(e) = 从最高层下降查找，命中返回 e（key-only）；
 *   - min/max = 底层链表头/尾结点（最左/最右键）。
 *
 * 概率层数的跨语言一致性（契约 §1 关键决策）：
 *   索引层数由随机数决定，跨语言不一致 → assert_items 快照口径为底层有序
 *   链表升序（不依赖索引层），跨语言一致。矩阵只用 assert_items + assert_size。
 *
 * 载体（多层链表 + 前进指针数组，契约 §1：实现细节）：结点为 PHP 对象
 *   （SkipNode：key + forward 数组，forward[k] 指向第 k 层下一结点对象或 null）；
 *   头结点为哨兵。底层 L0 为完整有序链表。随机层数用抛硬币（p=1/2）。
 *   注意：PHP 数组为值类型，跳表结点必须用对象（引用语义）才能正确维护
 *   多层指针链——这是 PHP 与 Ruby/Python（对象天然引用语义）的实现差异。
 *
 * 复杂度表（契约 §4）：
 *   | 方法     | best | avg      | worst | space  | 备注                          |
 *   |----------|------|----------|-------|--------|-------------------------------|
 *   | insert   | O(1) | O(log n) | O(n)  | O(log n)| 概率平衡                    |
 *   | erase    | O(1) | O(log n) | O(n)  | O(1)   |                               |
 *   | find     | O(1) | O(log n) | O(n)  | O(1)   |                               |
 *   | contains | O(1) | O(log n) | O(n)  | O(1)   |                               |
 *   | min      | O(1) | O(1)     | O(1)  | O(1)   | 头结点后继                   |
 *   | max      | O(1) | O(log n) | O(n)  | O(1)   |                               |
 *   | size     | O(1) | O(1)     | O(1)  | O(1)   |                               |
 *   | empty    | O(1) | O(1)     | O(1)  | O(1)   |                               |
 *   | clear    | O(1) | O(n)     | O(n)  | O(1)   |                               |
 *
 * 引用语义（契约 §3 PHP 条目）：PHP 对象赋值即引用计数别名；深拷贝须显式 clone。
 *
 * 契约：spec/containers/skiplist.md @ spec_version 1（SPEC_ID 见类内常量）。
 */

namespace DsLib;

/**
 * 跳表结点（对象——PHP 数组为值类型，跳表多层指针须用对象引用语义）。
 *
 * @internal 不进入实现公开 API（runner 不直接触碰）
 */
final class SkipNode
{
    /**
     * @param ?int $key 键值（头结点为 null）
     * @param array<int, ?SkipNode> $forward 前进指针数组：forward[k] 指向第 k 层下一结点
     */
    public function __construct(
        public ?int $key,
        public array $forward,
    ) {
    }
}

/**
 * 跳表（概率有序结构）。规范顺序为升序（底层有序链表顺序，契约 §5）；
 * 错误码见 spec/errors.json。
 */
final class SkipList implements \Countable
{
    /** 与测试矩阵 spec/tests/skiplist.json 头部 spec_version 对账。 */
    public const SPEC_ID = 'dslib.skiplist@1';

    /** 最大层数上限（实现选择常数，不影响 assert_items 升序快照）。 */
    private const MAX_LEVEL = 32;

    /** 头结点（哨兵，key 为 null，forward 数组全 null）。 */
    private SkipNode $head;

    /** 当前最高索引层（0 = 仅底层 L0）。 */
    private int $level = 0;

    /** 键个数。 */
    private int $size = 0;

    /** 构造空跳表（仅头结点）。契约 §3：不接受参数。 */
    public function __construct()
    {
        $this->head = new SkipNode(null, \array_fill(0, self::MAX_LEVEL, null));
    }

    /**
     * 插入键 e：在底层有序链表正确位置插入 + 概率多层索引提升。size 增 1。
     * 键已存在抛 \InvalidArgumentException（dslib.KEY_EXISTS，fail before mutate）。O(log n) avg。
     */
    public function insert(int $e): void
    {
        $update = \array_fill(0, self::MAX_LEVEL, null);
        $cur = $this->head;

        for ($i = $this->level; $i >= 0; --$i) {
            while ($cur->forward[$i] !== null && $cur->forward[$i]->key < $e) {
                $cur = $cur->forward[$i];
            }
            $update[$i] = $cur;
        }

        $nxt = $cur->forward[0];
        if ($nxt !== null && $nxt->key === $e) {
            throw new \InvalidArgumentException("dslib.KEY_EXISTS: key {$e} already exists in SkipList");
        }

        $lvl = $this->randomLevel();
        if ($lvl > $this->level) {
            $this->level = $lvl;
        }

        $node = new SkipNode($e, \array_fill(0, self::MAX_LEVEL, null));
        for ($i = 0; $i <= $lvl; ++$i) {
            $node->forward[$i] = $update[$i]->forward[$i];
            $update[$i]->forward[$i] = $node;
        }
        ++$this->size;
    }

    /**
     * 按键删除：从最高层下降定位，逐层摘除键为 e 的结点。size 减 1。
     * 空或键不存在抛 \OutOfRangeException（dslib.NOT_FOUND，fail before mutate）。O(log n) avg。
     */
    public function erase(int $e): void
    {
        $update = \array_fill(0, self::MAX_LEVEL, null);
        $cur = $this->head;

        for ($i = $this->level; $i >= 0; --$i) {
            while ($cur->forward[$i] !== null && $cur->forward[$i]->key < $e) {
                $cur = $cur->forward[$i];
            }
            $update[$i] = $cur;
        }

        $target = $cur->forward[0];
        if ($target === null || $target->key !== $e) {
            throw new \OutOfRangeException("dslib.NOT_FOUND: key {$e} not found in SkipList");
        }

        for ($i = 0; $i <= $this->level; ++$i) {
            if ($update[$i]->forward[$i] === null || $update[$i]->forward[$i] !== $target) {
                break;
            }
            $update[$i]->forward[$i] = $target->forward[$i];
        }

        // 降低 level：若顶层已空则下降
        while ($this->level > 0 && $this->head->forward[$this->level] === null) {
            --$this->level;
        }
        --$this->size;
    }

    /**
     * 只读查找：从最高层下降查找 e，命中返回 e（key-only），否则抛
     * \OutOfRangeException（dslib.NOT_FOUND）。O(log n) avg。不改状态。
     */
    public function find(int $e): int
    {
        $node = $this->findNode($e);
        if ($node === null) {
            throw new \OutOfRangeException("dslib.NOT_FOUND: key {$e} not found in SkipList");
        }

        return $e;
    }

    /** 谓词：存在键 e 返回真，否则假；空跳表恒假。O(log n) avg。无错误路径。 */
    public function contains(int $e): bool
    {
        return $this->findNode($e) !== null;
    }

    /**
     * 只读最小键（底层链表头结点的后继）。O(1)。
     * 空跳表抛 \OutOfRangeException（dslib.EMPTY）。
     */
    public function min(): int
    {
        if ($this->head->forward[0] === null) {
            throw new \OutOfRangeException('dslib.EMPTY: min from empty SkipList');
        }

        return $this->head->forward[0]->key;
    }

    /**
     * 只读最大键（底层链表尾结点）。O(log n) avg。
     * 空跳表抛 \OutOfRangeException（dslib.EMPTY）。
     */
    public function max(): int
    {
        if ($this->head->forward[0] === null) {
            throw new \OutOfRangeException('dslib.EMPTY: max from empty SkipList');
        }
        $cur = $this->head;
        for ($i = $this->level; $i >= 0; --$i) {
            while ($cur->forward[$i] !== null) {
                $cur = $cur->forward[$i];
            }
        }

        return $cur->key;
    }

    /** 键个数。O(1)。 */
    public function size(): int
    {
        return $this->size;
    }

    /** 空返回真，否则假。O(1)。 */
    public function empty(): bool
    {
        return $this->size === 0;
    }

    /** 清空全部结点（回到仅头结点的空跳表状态），size == 0。O(n)。 */
    public function clear(): void
    {
        $this->head = new SkipNode(null, \array_fill(0, self::MAX_LEVEL, null));
        $this->level = 0;
        $this->size = 0;
    }

    /**
     * 按升序产出键数组（底层有序链表顺序，assert_items 口径，契约 §5）。
     *
     * @return list<int>
     */
    public function items(): array
    {
        $result = [];
        $cur = $this->head->forward[0];
        while ($cur !== null) {
            $result[] = $cur->key;
            $cur = $cur->forward[0];
        }

        return $result;
    }

    /** 惯用别名：count == size（\Countable 接口，非矩阵规范方法）。 */
    public function count(): int
    {
        return $this->size;
    }

    // ---- 内部方法 ----

    /**
     * 查找键为 e 的结点（只读，底层入口经多层索引加速）。返回 SkipNode 或 null。
     */
    private function findNode(int $e): ?SkipNode
    {
        $cur = $this->head;
        for ($i = $this->level; $i >= 0; --$i) {
            while ($cur->forward[$i] !== null && $cur->forward[$i]->key < $e) {
                $cur = $cur->forward[$i];
            }
        }
        $nxt = $cur->forward[0];
        if ($nxt === null || $nxt->key !== $e) {
            return null;
        }

        return $nxt;
    }

    /**
     * 随机层数（抛硬币 p=1/2，上限 MAX_LEVEL-1）。跨语言随机数序列不一致
     * 但不影响 assert_items 升序快照（底层链表有序序列唯一确定）。
     */
    private function randomLevel(): int
    {
        $lvl = 0;
        while (\mt_rand(0, 1) === 0 && $lvl < self::MAX_LEVEL - 1) {
            ++$lvl;
        }

        return $lvl;
    }
}
