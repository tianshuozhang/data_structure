<?php

declare(strict_types=1);

/**
 * DsLib\Hash — 哈希表（链地址法 separate chaining），dslib 五语言实现之 PHP 版。
 *
 * 注意：本类名为 DsLib\Hash，与 PHP 无内建 Hash 类冲突——位于 DsLib 命名空间下。
 *
 * 教材对应（契约 spec/containers/hash.md §1）：
 *   - 严蔚敏《数据结构（C 语言版）》§9.3 哈希表（构造方法、链地址法与开放
 *     定址法、查找分析）。
 *   - 王道《数据结构考研复习指导》第 7 章查找：7.4 散列表（7.4.3 处理冲突
 *     的方法）。
 *
 * 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
 *   教材伪码为 1-based，本库内部 0-based；哈希函数、桶数为实现细节。
 *
 * 链地址法决策（契约 §1）：本版定死为链地址法——erase 语义清晰（从桶
 *   链表摘除，无墓碑问题），不依赖装填因子严格维护。
 *
 * insert / find 语义设计决策（契约 §1）：
 *   - insert(e) = 哈希 e 到桶 h(e)，链入桶链表尾部；e 已存在抛 KEY_EXISTS；
 *   - find(e) = 哈希到桶，在桶链表查找，命中返回 e，否则抛 NOT_FOUND；
 *   - 纯键集 key-only（与 bst 同口径）。
 *
 * assert_items 快照口径（契约 §5）：插入序——按 insert 调用次序排列。
 *   erase 后保持剩余键的原始插入相对序（不重排）。实现用 $order 数组维护
 *   插入序记录（与桶数组并行）。
 *
 * 载体（桶数组 + 链表，契约 §1：实现细节）：$buckets 为桶数组（每桶为键
 *   数组），$order 为插入序数组。桶数定死为 16（实现选择，不影响跨语言
 *   一致性——插入序快照不依赖桶数/哈希函数）。
 *
 * 复杂度表（契约 §4）：
 *   | 方法     | best | avg  | worst | space | 备注                                |
 *   |----------|------|------|-------|-------|-------------------------------------|
 *   | insert   | O(1) | O(1) | O(n)  | O(1)  | 哈希 + 链表尾插                     |
 *   | erase    | O(1) | O(1) | O(n)  | O(1)  | 哈希 + 链表扫描摘除                |
 *   | find     | O(1) | O(1) | O(n)  | O(1)  |                                     |
 *   | contains | O(1) | O(1) | O(n)  | O(1)  |                                     |
 *   | size     | O(1) | O(1) | O(1)  | O(1)  | $size 计数字段                     |
 *   | empty    | O(1) | O(1) | O(1)  | O(1)  |                                     |
 *   | clear    | O(1) | O(n) | O(n)  | O(1)  | 桶数组 + 插入序数组清空            |
 *
 * 引用语义（契约 §3 PHP 条目）：PHP 对象赋值即引用计数别名；深拷贝须显式 clone。
 *
 * 契约：spec/containers/hash.md @ spec_version 1（SPEC_ID 见类内常量）。
 */

namespace DsLib;

/**
 * 哈希表（链地址法）。规范顺序为插入序（契约 §5）；错误码见 spec/errors.json。
 */
final class Hash implements \Countable
{
    /** 与测试矩阵 spec/tests/hash.json 头部 spec_version 对账。 */
    public const SPEC_ID = 'dslib.hash@1';

    /** 桶数（实现选择常数，不影响跨语言一致性——插入序快照不依赖桶数）。 */
    private const BUCKET_COUNT = 16;

    /** @var list<list<int>> 桶数组：每桶为键数组（链地址法）。 */
    private array $buckets;

    /** @var list<int> 插入序数组（assert_items 快照口径，契约 §5）。 */
    private array $order;

    /** 键个数。 */
    private int $size = 0;

    /** 构造空哈希表（契约 §3：不接受参数）。 */
    public function __construct()
    {
        $this->buckets = \array_fill(0, self::BUCKET_COUNT, []);
        $this->order = [];
    }

    /**
     * 插入键 e：哈希到桶 h(e)，链入桶链表尾部 + 插入序数组尾部。size 增 1。
     * 键已存在抛 \InvalidArgumentException（dslib.KEY_EXISTS，fail before mutate）。O(1) avg。
     */
    public function insert(int $e): void
    {
        if ($this->contains($e)) {
            throw new \InvalidArgumentException("dslib.KEY_EXISTS: key {$e} already exists in Hash");
        }
        $this->buckets[$this->bucketIndex($e)][] = $e;
        $this->order[] = $e;
        ++$this->size;
    }

    /**
     * 按键删除：哈希到桶 h(e)，在桶链表中找到 e 并摘除；插入序数组中 e 移除
     *（保持剩余键原始插入相对序，不变量 5）。size 减 1。
     * 空或键不存在抛 \OutOfRangeException（dslib.NOT_FOUND，fail before mutate）。O(1) avg。
     */
    public function erase(int $e): void
    {
        $idx = $this->bucketIndex($e);
        $bucket = $this->buckets[$idx];
        $pos = \array_search($e, $bucket, true);
        if ($pos === false) {
            throw new \OutOfRangeException("dslib.NOT_FOUND: key {$e} not found in Hash");
        }
        \array_splice($this->buckets[$idx], (int) $pos, 1);
        $orderPos = \array_search($e, $this->order, true);
        if ($orderPos !== false) {
            \array_splice($this->order, (int) $orderPos, 1);
        }
        --$this->size;
    }

    /**
     * 只读查找：哈希到桶，在桶链表查找，命中返回 e（key-only），否则抛
     * \OutOfRangeException（dslib.NOT_FOUND）。O(1) avg。不改状态。
     */
    public function find(int $e): int
    {
        $bucket = $this->buckets[$this->bucketIndex($e)];
        if (!\in_array($e, $bucket, true)) {
            throw new \OutOfRangeException("dslib.NOT_FOUND: key {$e} not found in Hash");
        }

        return $e;
    }

    /** 谓词：存在键 e 返回真，否则假；空哈希表恒假。O(1) avg。无错误路径。 */
    public function contains(int $e): bool
    {
        return \in_array($e, $this->buckets[$this->bucketIndex($e)], true);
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

    /** 清空全部桶 + 插入序数组，size == 0。O(n)。 */
    public function clear(): void
    {
        $this->buckets = \array_fill(0, self::BUCKET_COUNT, []);
        $this->order = [];
        $this->size = 0;
    }

    /**
     * 按插入序产出键数组（assert_items 口径，契约 §5）。
     *
     * @return list<int>
     */
    public function items(): array
    {
        return $this->order;
    }

    /** 惯用别名：count == size（\Countable 接口，非矩阵规范方法）。 */
    public function count(): int
    {
        return $this->size;
    }

    /**
     * 哈希函数：e 的绝对值取模桶数（实现选择，不影响跨语言一致性——
     * 插入序快照不依赖哈希函数）。
     */
    private function bucketIndex(int $e): int
    {
        $hash = $e >= 0 ? $e : -$e;

        return $hash % self::BUCKET_COUNT;
    }
}
