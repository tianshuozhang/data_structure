<?php

declare(strict_types=1);

/**
 * DsLib\Graph — 图（顶点集管理容器），dslib 五语言实现之 PHP 版。
 *
 * 教材对应（契约 spec/containers/graph.md §1）：
 *   - 严蔚敏《数据结构（C 语言版）》第 7 章图（邻接矩阵/邻接表、遍历、算法）。
 *   - 王道《数据结构考研复习指导》第 6 章图。
 *
 * 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
 *   教材伪码 1-based 顶点编号 1..n，本库内部 0-based（顶点编号约定 >= 0，
 *   非负整数）；存储载体为实现细节，契约只约束行为。
 *
 * 裁剪决策注记（契约 §1，本结构为全库词表契合度最低的结构）：
 *   图的核心操作（add_edge/remove_edge/neighbors/degree/has_edge）全部不在
 *   00-naming.md 词表内——本版诚实裁剪：不提供任何边操作，容器只承载
 *   「顶点集管理」最小子集。
 *   - insert(e) = 添加孤立顶点 e（初始无邻接边，度为 0）；
 *   - contains / size / empty / clear：通用只读观测；
 *   - find / erase / min / max / 边操作 / BFS/DFS/算法：不提供（词表缺口）。
 *
 * 诚实注记（契约 §1）：本版图容器退化为「顶点集管理器」——图的教材
 *   核心（边集、邻接关系、遍历、算法）全部不在本版契约范围内。
 *
 * 载体（顶点集，契约 §1：实现细节）：$vertices 为 PHP 数组（顶点编号 → true），
 *   本版无边操作，邻接结构为预留空位。
 *
 * 复杂度表（契约 §4）：
 *   | 方法     | best | avg | worst | space | 备注                          |
 *   |----------|------|-----|-------|-------|-------------------------------|
 *   | insert   | O(1) | O(1)| O(1)  | O(1)  | 顶点集插入                   |
 *   | contains | O(1) | O(1)| O(1)  | O(1)  |                               |
 *   | size     | O(1) | O(1)| O(1)  | O(1)  | $size 计数字段               |
 *   | empty    | O(1) | O(1)| O(1)  | O(1)  |                               |
 *   | clear    | O(1) | O(n)| O(n)  | O(1)  | 顶点集清空                   |
 *
 * 引用语义（契约 §3 PHP 条目）：PHP 对象赋值即引用计数别名；深拷贝须显式 clone。
 *
 * 契约：spec/containers/graph.md @ spec_version 1（SPEC_ID 见类内常量）。
 */

namespace DsLib;

/**
 * 图（顶点集管理容器，本版无边操作）。规范顺序为顶点编号升序（契约 §5）；
 * 错误码见 spec/errors.json。
 */
final class Graph implements \Countable
{
    /** 与测试矩阵 spec/tests/graph.json 头部 spec_version 对账。 */
    public const SPEC_ID = 'dslib.graph@1';

    /** @var array<int, true> 顶点集：顶点编号 → true。 */
    private array $vertices = [];

    /** 顶点个数。 */
    private int $size = 0;

    /** 构造空图（空顶点集）。契约 §3：不接受参数。 */
    public function __construct()
    {
    }

    /**
     * 添加孤立顶点 e（在顶点集中添加 e，初始无邻接边——本版无边操作，顶点
     * 孤立）。size 增 1。e 已存在抛 \InvalidArgumentException（dslib.KEY_EXISTS，
     * fail before mutate）。O(1)。
     */
    public function insert(int $e): void
    {
        if (\array_key_exists($e, $this->vertices)) {
            throw new \InvalidArgumentException("dslib.KEY_EXISTS: vertex {$e} already exists in Graph");
        }
        $this->vertices[$e] = true;
        ++$this->size;
    }

    /** 谓词：顶点 e 存在返回真，否则假；空图恒假。O(1)。无错误路径。 */
    public function contains(int $e): bool
    {
        return \array_key_exists($e, $this->vertices);
    }

    /** 顶点个数。O(1)。 */
    public function size(): int
    {
        return $this->size;
    }

    /** 空图返回真，否则假。O(1)。 */
    public function empty(): bool
    {
        return $this->size === 0;
    }

    /** 清空顶点集，size == 0。O(n)。 */
    public function clear(): void
    {
        $this->vertices = [];
        $this->size = 0;
    }

    /**
     * 按顶点编号升序产出数组（assert_items 口径，契约 §5）。
     *
     * @return list<int>
     */
    public function items(): array
    {
        $keys = \array_keys($this->vertices);
        \sort($keys);  // 顶点编号升序（确定性口径）
        return \array_map('intval', $keys);
    }

    /** 惯用别名：count == size（\Countable 接口，非矩阵规范方法）。 */
    public function count(): int
    {
        return $this->size;
    }
}
