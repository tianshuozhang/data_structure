<?php

declare(strict_types=1);

/**
 * DsLib\Trie — 字典树（Trie / 前缀树 / 字符树），dslib 五语言实现之 PHP 版。
 *
 * 教材对应（契约 spec/containers/trie.md §1）：
 *   - 严蔚敏《数据结构（C 语言版）》未覆盖字典树——以王道为唯一教材口径。
 *   - 王道《数据结构考研复习指导》（2026 版）第 5 章树与森林树的应用拓展中
 *     提及字典树/前缀树。408 考纲要求较浅，本结构属 M3 尾批教材外补充定位。
 *
 * 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
 *   教材伪码为 1-based 下标（如有），本库内部一律 0-based；存储载体（子结点
 *   映射等）为实现细节，契约只约束行为。
 *
 * 裁剪决策注记（契约 §1）：
 *   - erase 不提供（词终标记清除 + 共享前缀路径回收的语义复杂性，§6 登记）；
 *   - 前缀匹配查询（prefix_query / starts_with）不在词表，§6 登记；
 *   - 本版只承载「完整字符串的插入 + 存在性查询 + find」最小子集。
 *
 * insert / find 语义设计决策（契约 §1）：
 *   - insert(e) = 沿 e 的字符序列从根下降，逐字符创建/复用子结点，末字符
 *     结点标记词终；e 已存在抛 KEY_EXISTS；
 *   - find(e) = 沿字符序列下降至末字符结点，词终标记存在则返回 e，否则抛
 *     NOT_FOUND（与 bst key-only 口径一致）；
 *   - 值域为短字符串，字符集限定 a-z；空串或非 a-z 字符抛 INVALID。
 *
 * 载体（多叉树，契约 §1：实现细节）：结点为 PHP array（children = 字符→结点
 *   关联数组 + terminal 布尔）；根结点对应空串，无词终标记。
 *
 * 复杂度表（契约 §4；|e| = 字符串长度）：
 *   | 方法     | best  | avg   | worst | space | 备注                          |
 *   |----------|-------|-------|-------|-------|-------------------------------|
 *   | insert   | O(|e|)| O(|e|)| O(|e|)| O(|e|)| 下降深度支配                 |
 *   | find     | O(|e|)| O(|e|)| O(|e|)| O(1)  |                               |
 *   | contains | O(|e|)| O(|e|)| O(|e|)| O(1)  |                               |
 *   | size     | O(1)  | O(1)  | O(1)  | O(1)  | $size 计数字段               |
 *   | empty    | O(1)  | O(1)  | O(1)  | O(1)  |                               |
 *   | clear    | O(1)  | O(n)  | O(n)  | O(1)  | 根重置                       |
 *
 * 引用语义（契约 §3 PHP 条目）：PHP 对象赋值即引用计数别名；深拷贝须显式 clone。
 *
 * 契约：spec/containers/trie.md @ spec_version 1（SPEC_ID 见类内常量）。
 */

namespace DsLib;

/**
 * 字典树。规范顺序为字典序（深度优先按子结点字符序 a-z 升序，契约 §5）；
 * 错误码见 spec/errors.json。
 */
final class Trie implements \Countable
{
    /** 与测试矩阵 spec/tests/trie.json 头部 spec_version 对账。 */
    public const SPEC_ID = 'dslib.trie@1';

    /** @var array{children: array<string, array>, terminal: bool} 根结点。 */
    private array $root;

    /** 已插入字符串个数（词终结点数）。 */
    private int $size = 0;

    /** 构造空 Trie（仅根结点，根无词终标记）。契约 §3：不接受参数。 */
    public function __construct()
    {
        $this->root = $this->newNode();
    }

    /**
     * 插入字符串 e：沿 e 的字符序列从根下降，逐字符创建/复用子结点，末字符
     * 结点标记词终。size 增 1。
     * e 为空或非 a-z 抛 \InvalidArgumentException（dslib.INVALID）；e 已存在抛
     * \InvalidArgumentException（dslib.KEY_EXISTS，fail before mutate）。O(|e|)。
     */
    public function insert(string $e): void
    {
        $this->validateString($e);
        // 沿字符序列下降，逐字符创建/复用子结点（引用传递以修改树结构）
        $cur = &$this->root;
        $len = \strlen($e);
        for ($i = 0; $i < $len; ++$i) {
            $ch = $e[$i];
            if (!isset($cur['children'][$ch])) {
                $cur['children'][$ch] = $this->newNode();
            }
            $cur = &$cur['children'][$ch];
        }
        if ($cur['terminal']) {
            throw new \InvalidArgumentException("dslib.KEY_EXISTS: string \"{$e}\" already exists in Trie");
        }
        $cur['terminal'] = true;
        ++$this->size;
    }

    /**
     * 只读查找：沿字符序列下降至末字符结点，词终标记存在则返回 e 本身
     * （key-only），否则抛 \OutOfRangeException（dslib.NOT_FOUND）。
     * e 为空或非 a-z 抛 \InvalidArgumentException（dslib.INVALID）。O(|e|)。不改状态。
     */
    public function find(string $e): string
    {
        $this->validateString($e);
        $node = $this->descend($e);
        if ($node === null || !$node['terminal']) {
            throw new \OutOfRangeException("dslib.NOT_FOUND: string \"{$e}\" not found in Trie");
        }

        return $e;
    }

    /**
     * 谓词：存在完整字符串 e（词终标记存在）返回真，否则假；空 Trie 恒假。
     * e 为空或非 a-z 返回 false（谓词路径不报参数错，契约 §4 补充约定）。
     * O(|e|)。无错误路径。
     */
    public function contains(string $e): bool
    {
        if (!$this->validString($e)) {
            return false;
        }
        $node = $this->descend($e);

        return $node !== null && $node['terminal'];
    }

    /** 已插入字符串个数（词终结点数）。O(1)。 */
    public function size(): int
    {
        return $this->size;
    }

    /** 空 Trie 返回真，否则假。O(1)。 */
    public function empty(): bool
    {
        return $this->size === 0;
    }

    /** 清空全部结点（回到仅根结点的空 Trie 状态），size == 0。O(n)。 */
    public function clear(): void
    {
        $this->root = $this->newNode();
        $this->size = 0;
    }

    /**
     * 按字典序收集所有已插入字符串（assert_items 口径，契约 §5）。
     * 深度优先按子结点字符序 a-z 升序访问，天然产生字典序。
     *
     * @return list<string>
     */
    public function items(): array
    {
        $result = [];
        $this->collect($this->root, '', $result);

        return $result;
    }

    /** 惯用别名：count == size（\Countable 接口，非矩阵规范方法）。 */
    public function count(): int
    {
        return $this->size;
    }

    // ---- 内部方法 ----

    /** 新建结点（children 空关联数组 + terminal false）。 */
    private function newNode(): array
    {
        return ['children' => [], 'terminal' => false];
    }

    /** 字符串校验：非空且字符均在 a-z 范围。 */
    private function validString(string $e): bool
    {
        if ($e === '') {
            return false;
        }
        $len = \strlen($e);
        for ($i = 0; $i < $len; ++$i) {
            $ch = $e[$i];
            if ($ch < 'a' || $ch > 'z') {
                return false;
            }
        }

        return true;
    }

    /** 字符串校验抛错（insert/find 用）。 */
    private function validateString(string $e): void
    {
        if (!$this->validString($e)) {
            throw new \InvalidArgumentException('dslib.INVALID: string must be non-empty and contain only a-z characters');
        }
    }

    /**
     * 沿字符序列下降（只读）：返回末字符对应结点，或 null（路径不存在）。
     * 返回的是数组值的拷贝（只读用途，不修改树结构）。
     *
     * @return array{children: array<string, array>, terminal: bool}|null
     */
    private function descend(string $e): ?array
    {
        $cur = $this->root;
        $len = \strlen($e);
        for ($i = 0; $i < $len; ++$i) {
            $ch = $e[$i];
            if (!isset($cur['children'][$ch])) {
                return null;
            }
            $cur = $cur['children'][$ch];
        }

        return $cur;
    }

    /**
     * 递归收集字典序字符串序列：node 当前结点，prefix 已积累的前缀。
     * 子结点按字符序 a-z 升序访问（ksort 保证确定性）。
     *
     * @param array{children: array<string, array>, terminal: bool} $node
     * @param list<string> $result
     */
    private function collect(array $node, string $prefix, array &$result): void
    {
        if ($node['terminal']) {
            $result[] = $prefix;
        }
        $children = $node['children'];
        \ksort($children);  // 按字符序 a-z 升序
        foreach ($children as $ch => $child) {
            $this->collect($child, $prefix . $ch, $result);
        }
    }
}
