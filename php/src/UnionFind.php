<?php

declare(strict_types=1);

/**
 * DsLib\UnionFind — 并查集（Union-Find / DSU / 等价类关系管理），dslib
 * 五语言实现之 PHP 版。
 *
 * 教材对应（契约 spec/containers/unionfind.md §1）：
 *   - 严蔚敏《数据结构（C 语言版）》§6.2 树和森林——等价类问题（MFSet 集合
 *     表示：树形表示、find/union 操作、路径压缩与按秩合并优化）。
 *   - 王道《数据结构考研复习指导》（2026 版）第 5 章树与二叉树：5.5.2 并查集。
 *
 * 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
 *   教材伪码为 1-based 下标，本库内部一律 0-based（本结构无下标方法）；
 *   存储载体（父指针映射）为实现细节，契约只约束行为。
 *
 * 裁剪决策注记（契约 §1，本结构为 M3 尾批词表契合度最低的结构）：
 *   并查集核心操作 union(a,b) 不在 00-naming.md 词表内——本版诚实裁剪：
 *   不提供 union 操作，容器只承载「元素集初始化 + 所属集合查询」最小子集。
 *   - insert(e)：初始化单元素等价类（parent[e]=e，e 自成一类）；
 *   - find(e)：返回 e 所属集合的根代表元（本版无 union 故恒返回 e 自身）；
 *   - contains / size / empty / clear：通用只读观测；
 *   - union / erase / min / max：不提供（词表缺口，§6 登记）。
 *
 * 载体（父指针映射 + 秩映射，契约 §1：实现细节）：$parent 为 PHP 数组
 *   （元素 → 父元素），$rank 为 PHP 数组（元素 → 秩，本版无 union 故秩
 *   初始化为 0 不变化）。根满足 parent[r]==r。
 *
 * 复杂度表（契约 §4；本版无 union，退化为 O(1)）：
 *   | 方法     | best | avg | worst | space | 备注                          |
 *   |----------|------|-----|-------|-------|-------------------------------|
 *   | insert   | O(1) | O(1)| O(1)  | O(1)  | 哈希映射插入                 |
 *   | find     | O(1) | O(1)| O(1)  | O(1)  | 本版单元素集合根即自身       |
 *   | contains | O(1) | O(1)| O(1)  | O(1)  | 哈希映射键查询               |
 *   | size     | O(1) | O(1)| O(1)  | O(1)  | $size 计数字段               |
 *   | empty    | O(1) | O(1)| O(1)  | O(1)  |                               |
 *   | clear    | O(1) | O(n)| O(n)  | O(1)  | 映射清空                     |
 *
 * 引用语义（契约 §3 PHP 条目）：PHP 对象赋值即引用计数别名；深拷贝须显式 clone。
 *
 * 契约：spec/containers/unionfind.md @ spec_version 1（SPEC_ID 见类内常量）。
 */

namespace DsLib;

/**
 * 并查集（静态观测器，本版无 union）。规范顺序为元素值升序，每元素对应
 * 其 find 根代表元（契约 §5）；错误码见 spec/errors.json。
 */
final class UnionFind implements \Countable
{
    /** 与测试矩阵 spec/tests/unionfind.json 头部 spec_version 对账。 */
    public const SPEC_ID = 'dslib.unionfind@1';

    /** @var array<int, int> 父指针映射：元素 → 父元素（根满足 parent[r]==r）。 */
    private array $parent = [];

    /** @var array<int, int> 秩映射（本版无 union，初始化为 0 不变化）。 */
    private array $rank = [];

    /** 已初始化元素个数（= parent 映射中元素个数）。 */
    private int $size = 0;

    /** 构造空并查集（契约 §3：不接受参数）。 */
    public function __construct()
    {
    }

    /**
     * 初始化单元素等价类：parent[e]=e（根自指），rank[e]=0，size 增 1。
     * e 已存在抛 \InvalidArgumentException（dslib.KEY_EXISTS，fail before mutate）。O(1)。
     */
    public function insert(int $e): void
    {
        if (\array_key_exists($e, $this->parent)) {
            throw new \InvalidArgumentException("dslib.KEY_EXISTS: element {$e} already exists in UnionFind");
        }
        $this->parent[$e] = $e;
        $this->rank[$e] = 0;
        ++$this->size;
    }

    /**
     * 只读返回 e 所属集合的根代表元（沿 parent 链向上至 parent[r]==r）。
     * 本版无 union 故恒返回 e 自身（e 即根）。路径压缩可启用但不改变根返回
     * 语义。e 不存在抛 \OutOfRangeException（dslib.NOT_FOUND）。O(1)（本版单元素集合）。
     */
    public function find(int $e): int
    {
        if (!\array_key_exists($e, $this->parent)) {
            throw new \OutOfRangeException("dslib.NOT_FOUND: element {$e} not found in UnionFind");
        }

        return $this->rootOf($e);
    }

    /**
     * 谓词：元素 e 已初始化返回真，否则假；空并查集恒假。O(1)。无错误路径。
     */
    public function contains(int $e): bool
    {
        return \array_key_exists($e, $this->parent);
    }

    /** 已初始化元素个数。O(1)。 */
    public function size(): int
    {
        return $this->size;
    }

    /** 空返回真，否则假。O(1)。 */
    public function empty(): bool
    {
        return $this->size === 0;
    }

    /** 清空全部元素（parent/rank 映射清空），size == 0。O(n)。 */
    public function clear(): void
    {
        $this->parent = [];
        $this->rank = [];
        $this->size = 0;
    }

    /**
     * 按元素值升序，每元素对应其 find 根代表元，产出数组（assert_items 口径）。
     * 本版无 union，每元素自身即根，故数组恒等于元素值的升序列表（契约 §5）。
     *
     * @return list<int>
     */
    public function items(): array
    {
        $keys = \array_keys($this->parent);
        \sort($keys);
        $result = [];
        foreach ($keys as $e) {
            $result[] = $this->find((int) $e);
        }

        return $result;
    }

    /** 惯用别名：count == size（\Countable 接口，非矩阵规范方法）。 */
    public function count(): int
    {
        return $this->size;
    }

    /**
     * 沿 parent 链向上至根（parent[r]==r）。路径压缩（find 时将路径上结点
     * 直接挂到根）——本版单元素集合无优化效果，但实现启用以备 union 提案。
     */
    private function rootOf(int $e): int
    {
        $cur = $e;
        while ($this->parent[$cur] !== $cur) {
            // 路径压缩（halving）：将 cur 直接挂到祖父。
            $parent = $this->parent[$cur];
            if (\array_key_exists($parent, $this->parent) && $this->parent[$parent] !== $parent) {
                $this->parent[$cur] = $this->parent[$parent];
            }
            $cur = $this->parent[$cur];
        }

        return $cur;
    }
}
