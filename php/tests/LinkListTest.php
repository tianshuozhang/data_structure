<?php

declare(strict_types=1);

/**
 * linklist 测试：spec/tests/linklist.json 矩阵逐 case 转写 + 契约附加用例。
 *
 * 覆盖（契约 linklist.md §7）：
 *   - 矩阵 case 1~7：append/get_at/set_at/insert_at/remove_at/contains 逐步教学；
 *   - 矩阵 error case 8~14：读越界/写越界/插越界/删越界/空表删（BOUNDS×5）+
 *     负参（INVALID×2）；
 *   - SPEC_ID 对账（开发文档 §3.4）；
 *   - 引用语义（契约 §3 PHP 条目：别名/clone）；
 *   - fail-before-mutate（契约 §2 不变量 4）。
 */

namespace DsLib\Tests;

use DsLib\LinkList;
use PHPUnit\Framework\TestCase;

/** 矩阵文件头对账（spec/tests/linklist.json：{"adt":"linklist","spec_version":1}）。 */
final class LinkListTest extends TestCase
{
    private const ADT = 'linklist';
    private const SPEC_VERSION = 1;

    public function test_case_1_basic_lifecycle(): void
    {
        /** case 1：empty→append→size→append→assert_size/assert_items→get_at×2→empty。 */
        $l = new LinkList();
        $this->assertTrue($l->empty());
        $l->append(1);
        $this->assertSame(1, $l->size());
        $l->append(2);
        $this->assertSame(2, $l->size());
        $this->assertSame([1, 2], \iterator_to_array($l));
        $this->assertSame(1, $l->get_at(0));
        $this->assertSame(2, $l->get_at(1));
        $this->assertFalse($l->empty());
    }

    public function test_case_2_insert_positions(): void
    {
        /** case 2：头插/中插/尾插的右移对账。 */
        $l = new LinkList();
        $l->append(10);
        $l->append(20);
        $l->append(30);
        $this->assertSame([10, 20, 30], \iterator_to_array($l));
        $l->insert_at(0, 5);
        $this->assertSame([5, 10, 20, 30], \iterator_to_array($l));
        $l->insert_at(2, 15);
        $this->assertSame([5, 10, 15, 20, 30], \iterator_to_array($l));
        $l->insert_at(5, 40);
        $this->assertSame(6, $l->size());
        $this->assertSame([5, 10, 15, 20, 30, 40], \iterator_to_array($l));
    }

    public function test_case_3_remove_positions(): void
    {
        /** case 3：中间删/头删直至空表。 */
        $l = new LinkList();
        $l->append(1);
        $l->append(2);
        $l->append(3);
        $this->assertSame(2, $l->remove_at(1));
        $this->assertSame([1, 3], \iterator_to_array($l));
        $this->assertSame(2, $l->size());
        $this->assertSame(1, $l->remove_at(0));
        $this->assertSame([3], \iterator_to_array($l));
        $this->assertSame(3, $l->remove_at(0));
        $this->assertTrue($l->empty());
        $this->assertSame(0, $l->size());
    }

    public function test_case_4_set_at(): void
    {
        /** case 4：set_at 原位改写。 */
        $l = new LinkList();
        $l->append('a');
        $l->append('b');
        $l->set_at(1, 'c');
        $this->assertSame(['a', 'c'], \iterator_to_array($l));
        $this->assertSame('c', $l->get_at(1));
        $this->assertSame(2, $l->size());
    }

    public function test_case_5_clear_and_reuse(): void
    {
        /** case 5：clear 后可复用（尾指针缓存自愈验证）。 */
        $l = new LinkList();
        $l->append(3);
        $l->append(4);
        $l->clear();
        $this->assertSame(0, $l->size());
        $this->assertTrue($l->empty());
        $l->append(7);
        $this->assertSame([7], \iterator_to_array($l));
    }

    public function test_case_6_contains_both_branches(): void
    {
        /** case 6：contains 真假分支。 */
        $l = new LinkList();
        $l->append(1);
        $l->append(2);
        $l->append(3);
        $this->assertTrue($l->contains(2));
        $this->assertFalse($l->contains(9));
        $this->assertTrue($l->contains(1));
        $this->assertTrue($l->contains(3));
    }

    public function test_case_7_contains_on_empty(): void
    {
        /** case 7：空表 contains 恒假。 */
        $l = new LinkList();
        $this->assertFalse($l->contains(1));
    }

    public function test_error_bounds_cases(): void
    {
        /** error case 8~13：读越界/写越界/插越界/删越界/空表删 → BOUNDS（六种场景合一参数化）。 */
        $cases = [
            [['get_at', [0]]],                                    // 空表读
            [['append', [1]], ['get_at', [1]]],                   // 读越界
            [['append', [1]], ['set_at', [5, 2]]],                // 写越界
            [['insert_at', [2, 1]]],                              // 空表插越界
            [['append', [1]], ['insert_at', [2, 2]]],             // 非空表插越界
            [['remove_at', [0]]],                                 // 空表删
            [['append', [1]], ['remove_at', [1]]],                // 删越界
        ];
        foreach ($cases as $ops) {
            $l = new LinkList();
            $last = \count($ops) - 1;
            foreach ($ops as $k => [$method, $args]) {
                if ($k !== $last) {
                    $l->{$method}(...$args);
                } else {
                    try {
                        $l->{$method}(...$args);
                        $this->fail("expected dslib.BOUNDS from {$method}");
                    } catch (\OutOfRangeException $ex) {
                        $this->assertStringContainsString('dslib.BOUNDS', $ex->getMessage());
                    }
                }
            }
        }
    }

    public function test_error_invalid_cases(): void
    {
        /** error case 14~15：get_at(-1) / insert_at(-1, 9) → INVALID。 */
        $l = new LinkList();
        $l->append(1);
        $l->append(2);
        try {
            $l->get_at(-1);
            $this->fail('expected dslib.INVALID');
        } catch (\InvalidArgumentException $ex) {
            $this->assertStringContainsString('dslib.INVALID', $ex->getMessage());
        }
        try {
            $l->insert_at(-1, 9);
            $this->fail('expected dslib.INVALID');
        } catch (\InvalidArgumentException $ex) {
            $this->assertStringContainsString('dslib.INVALID', $ex->getMessage());
        }
    }

    public function test_spec_id(): void
    {
        /** SPEC_ID 对账（契约 §6）。 */
        $this->assertSame('dslib.' . self::ADT . '@' . self::SPEC_VERSION, LinkList::SPEC_ID);
    }

    public function test_alias_and_clone(): void
    {
        /** 引用语义（契约 §3 PHP 条目）：赋值为别名；clone 为独立副本。 */
        $a = new LinkList();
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
        /** fail-before-mutate（契约 §2 不变量 4）：越界/负参路径不改状态。 */
        $l = new LinkList();
        $l->append(1);
        $l->append(2);
        foreach (
            [
                ['get_at', [-1]],
                ['set_at', [-1, 9]],
                ['insert_at', [-1, 9]],
                ['remove_at', [-1]],
                ['set_at', [9, 9]],
                ['insert_at', [9, 9]],
                ['remove_at', [9]],
            ] as [$method, $args]
        ) {
            try {
                $l->{$method}(...$args);
                $this->fail("expected exception from {$method}");
            } catch (\OutOfRangeException | \InvalidArgumentException) {
            }
        }
        $this->assertSame(2, $l->size());
        $this->assertSame([1, 2], \iterator_to_array($l));
    }
}
