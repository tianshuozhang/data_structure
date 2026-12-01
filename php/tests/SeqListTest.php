<?php

declare(strict_types=1);

/**
 * seqlist 测试：spec/tests/seqlist.json 矩阵逐 case 转写 + 契约附加用例。
 *
 * 覆盖（契约 seqlist.md §7）：
 *   - 矩阵 case 1~8：get_at/set_at/insert_at/remove_at/append/contains 逐步教学；
 *   - 矩阵 error case 9~13：BOUNDS×3 + INVALID×2（errors.json 两码覆盖）；
 *   - 尾插等价性（insert_at(size, e) ≡ append(e)）；
 *   - SPEC_ID 对账（开发文档 §3.4）；
 *   - 引用语义（契约 §3 PHP 条目：别名/clone）；
 *   - fail-before-mutate（契约 §2 不变量 4）。
 */

namespace DsLib\Tests;

use DsLib\SeqList;
use PHPUnit\Framework\TestCase;

/** 矩阵文件头对账（spec/tests/seqlist.json：{"adt":"seqlist","spec_version":1}）。 */
final class SeqListTest extends TestCase
{
    private const ADT = 'seqlist';
    private const SPEC_VERSION = 1;

    public function test_case_1_get_set(): void
    {
        /** case 1：append×2 → get_at×2 → set_at → items。 */
        $s = new SeqList();
        $s->append(1);
        $s->append(2);
        $this->assertSame(2, $s->size());
        $this->assertSame([1, 2], \iterator_to_array($s));
        $this->assertSame(1, $s->get_at(0));
        $this->assertSame(2, $s->get_at(1));
        $s->set_at(1, 9);
        $this->assertSame([1, 9], \iterator_to_array($s));
    }

    public function test_case_2_head_and_middle_insert(): void
    {
        /** case 2：头插/中插的右移对账。 */
        $s = new SeqList();
        $s->insert_at(0, 1);
        $this->assertSame([1], \iterator_to_array($s));
        $s->insert_at(0, 2);
        $this->assertSame([2, 1], \iterator_to_array($s));
        $s->insert_at(1, 3);
        $this->assertSame([2, 3, 1], \iterator_to_array($s));
        $this->assertSame(3, $s->size());
    }

    public function test_case_3_tail_insert_equivalence(): void
    {
        /** case 3：insert_at(3, 4) 尾插（i == size 合法，与 append 等价）。 */
        $s = new SeqList();
        $s->append(1);
        $s->append(2);
        $s->append(3);
        $s->insert_at(3, 4);
        $this->assertSame([1, 2, 3, 4], \iterator_to_array($s));
        $this->assertSame(4, $s->size());
    }

    public function test_case_4_remove_to_empty(): void
    {
        /** case 4：插入/移除交替直至空表。 */
        $s = new SeqList();
        $s->append(10);
        $s->insert_at(1, 10);
        $this->assertSame(2, $s->size());
        $this->assertSame([10, 10], \iterator_to_array($s));
        $this->assertSame(10, $s->remove_at(0));
        $this->assertSame(1, $s->size());
        $this->assertSame(10, $s->remove_at(0));
        $this->assertSame(0, $s->size());
        $this->assertSame([], \iterator_to_array($s));
        $this->assertTrue($s->empty());
    }

    public function test_case_5_remove_last_of_two(): void
    {
        /** case 5：单元素表 remove_at(0)。 */
        $s = new SeqList();
        $s->append(5);
        $this->assertSame(5, $s->remove_at(0));
        $this->assertSame(0, $s->size());
        $this->assertTrue($s->empty());
    }

    public function test_case_6_contains_both_branches(): void
    {
        /** case 6：contains 真假两分支。 */
        $s = new SeqList();
        $s->append(1);
        $s->append(2);
        $this->assertTrue($s->contains(2));
        $this->assertFalse($s->contains(9));
        $this->assertFalse($s->empty());
    }

    public function test_case_7_contains_on_empty(): void
    {
        /** case 7：空表 contains 恒假，不抛错（契约 §2 不变量 3）。 */
        $s = new SeqList();
        $this->assertFalse($s->contains(7));
    }

    public function test_case_8_clear(): void
    {
        /** case 8：clear 后 size==0、items==[]、empty 为真。 */
        $s = new SeqList();
        $s->append(1);
        $s->append(2);
        $s->clear();
        $this->assertSame(0, $s->size());
        $this->assertSame([], \iterator_to_array($s));
        $this->assertTrue($s->empty());
    }

    public function test_case_9_error_get_at_bounds(): void
    {
        /** case 9：空表 get_at(0) → BOUNDS。 */
        $s = new SeqList();
        $this->expectException(\OutOfRangeException::class);
        $this->expectExceptionMessage('dslib.BOUNDS');
        $s->get_at(0);
    }

    public function test_case_10_error_remove_at_bounds(): void
    {
        /** case 10：remove_at(1) 越界 → BOUNDS。 */
        $s = new SeqList();
        $s->append(1);
        $this->expectException(\OutOfRangeException::class);
        $this->expectExceptionMessage('dslib.BOUNDS');
        $s->remove_at(1);
    }

    public function test_case_11_error_insert_at_bounds(): void
    {
        /** case 11：insert_at(2, 1) 越界 → BOUNDS。 */
        $s = new SeqList();
        $this->expectException(\OutOfRangeException::class);
        $this->expectExceptionMessage('dslib.BOUNDS');
        $s->insert_at(2, 1);
    }

    public function test_case_12_error_get_at_invalid(): void
    {
        /** case 12：get_at(-1) 负参 → INVALID。 */
        $s = new SeqList();
        $this->expectException(\InvalidArgumentException::class);
        $this->expectExceptionMessage('dslib.INVALID');
        $s->get_at(-1);
    }

    public function test_case_13_error_insert_at_invalid(): void
    {
        /** case 13：insert_at(-1, 1) 负参 → INVALID。 */
        $s = new SeqList();
        $this->expectException(\InvalidArgumentException::class);
        $this->expectExceptionMessage('dslib.INVALID');
        $s->insert_at(-1, 1);
    }

    public function test_tail_insert_equivalence_with_append(): void
    {
        /** 尾插等价性（契约 §4 补充约定）：insert_at(size, e) ≡ append(e)。 */
        $a = new SeqList();
        $a->append(1);
        $a->append(2);
        $a->insert_at($a->size(), 3);
        $b = new SeqList();
        $b->append(1);
        $b->append(2);
        $b->append(3);
        $this->assertSame(\iterator_to_array($b), \iterator_to_array($a));
    }

    public function test_spec_id(): void
    {
        /** SPEC_ID 对账（契约 §6）。 */
        $this->assertSame('dslib.' . self::ADT . '@' . self::SPEC_VERSION, SeqList::SPEC_ID);
    }

    public function test_alias_and_clone(): void
    {
        /** 引用语义（契约 §3 PHP 条目）：赋值为别名；clone 为独立副本。 */
        $a = new SeqList();
        $b = $a;
        $b->append(1);
        $this->assertSame(1, $a->size());
        $c = clone $a;
        $c->append(2);
        $this->assertSame(1, $a->size());
        $this->assertSame(2, $c->size());
        $this->assertSame([1], \iterator_to_array($a));
    }

    public function test_fail_before_mutate(): void
    {
        /** fail-before-mutate（契约 §2 不变量 4）：越界 set_at/insert_at 不改状态。 */
        $s = new SeqList();
        $s->append(1);
        $s->append(2);
        foreach (
            [
                ['set_at', [5, 9]],
                ['insert_at', [3, 9]],
                ['remove_at', [2]],
                ['get_at', [-1]],
                ['set_at', [-1, 9]],
                ['insert_at', [-1, 9]],
                ['remove_at', [-1]],
            ] as [$method, $args]
        ) {
            try {
                $s->{$method}(...$args);
                $this->fail("expected exception from {$method}");
            } catch (\OutOfRangeException | \InvalidArgumentException) {
            }
        }
        $this->assertSame(2, $s->size());
        $this->assertSame([1, 2], \iterator_to_array($s));
    }
}
