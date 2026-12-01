<?php

declare(strict_types=1);

/**
 * doublylinklist 测试：spec/tests/doublylinklist.json 矩阵逐 case 转写 + 契约附加用例。
 *
 * 覆盖（契约 doublylinklist.md §7，与 linklist 矩阵行为用例同构）：
 *   - 矩阵 case 1~6：append/insert_at/get_at/set_at/remove_at/contains 逐步教学；
 *   - 矩阵 error case 7~13：BOUNDS×5 + INVALID×1（errors.json 两码覆盖）；
 *   - SPEC_ID 对账（开发文档 §3.4）；
 *   - 引用语义（契约 §3 PHP 条目：别名/clone）；
 *   - fail-before-mutate（契约 §2 不变量 4）。
 */

namespace DsLib\Tests;

use DsLib\DoublyLinkList;
use PHPUnit\Framework\TestCase;

/** 矩阵文件头对账（spec/tests/doublylinklist.json：{"adt":"doublylinklist","spec_version":1}）。 */
final class DoublyLinkListTest extends TestCase
{
    private const ADT = 'doublylinklist';
    private const SPEC_VERSION = 1;

    public function test_case_1_basic_lifecycle(): void
    {
        /** case 1：empty→append×2→头插→assert_size/items→get_at×2→尾删→assert。 */
        $l = new DoublyLinkList();
        $this->assertTrue($l->empty());
        $l->append(1);
        $l->append(2);
        $l->insert_at(0, 0);
        $this->assertSame(3, $l->size());
        $this->assertSame([0, 1, 2], \iterator_to_array($l));
        $this->assertSame(0, $l->get_at(0));
        $this->assertSame(2, $l->get_at(2));
        $this->assertSame(2, $l->remove_at(2));
        $this->assertSame(2, $l->size());
        $this->assertSame([0, 1], \iterator_to_array($l));
    }

    public function test_case_2_insert_set_remove_contains(): void
    {
        /** case 2：中插→assert_items→set_at→get_at→remove_at→contains 真假分支。 */
        $l = new DoublyLinkList();
        $l->append(10);
        $l->append(20);
        $l->append(30);
        $l->insert_at(1, 15);
        $this->assertSame([10, 15, 20, 30], \iterator_to_array($l));
        $l->set_at(2, 25);
        $this->assertSame(25, $l->get_at(2));
        $this->assertSame(15, $l->remove_at(1));
        $this->assertSame([10, 25, 30], \iterator_to_array($l));
        $this->assertSame(3, $l->size());
        $this->assertTrue($l->contains(25));
        $this->assertFalse($l->contains(99));
    }

    public function test_case_3_single_element(): void
    {
        /** case 3：头插单元素→assert_size→头删→empty。 */
        $l = new DoublyLinkList();
        $l->insert_at(0, 5);
        $this->assertSame(1, $l->size());
        $this->assertSame(5, $l->remove_at(0));
        $this->assertTrue($l->empty());
    }

    public function test_case_4_string_elements(): void
    {
        /** case 4：字符串元素（元素类型泛化）。 */
        $l = new DoublyLinkList();
        $l->append('a');
        $l->append('b');
        $this->assertSame(['a', 'b'], \iterator_to_array($l));
        $this->assertSame('b', $l->get_at(1));
        $this->assertSame('b', $l->remove_at(1));
        $this->assertSame(1, $l->size());
    }

    public function test_case_5_clear(): void
    {
        /** case 5：clear 后 size==0 且 empty 为真。 */
        $l = new DoublyLinkList();
        $l->append(3);
        $l->append(4);
        $l->clear();
        $this->assertSame(0, $l->size());
        $this->assertTrue($l->empty());
    }

    public function test_case_6_remove_then_contains(): void
    {
        /** case 6：删空后 contains 恒假。 */
        $l = new DoublyLinkList();
        $l->append(7);
        $this->assertSame(7, $l->remove_at(0));
        $this->assertSame(0, $l->size());
        $this->assertFalse($l->contains(7));
    }

    public function test_error_bounds_cases(): void
    {
        /** error case 7~11, 13：读/写/删越界 + 插越界 + clear 后读 → BOUNDS。 */
        $cases = [
            [['get_at', [0]]],                                    // 空表读
            [['append', [1]], ['get_at', [1]]],                   // 读越界
            [['append', [1]], ['set_at', [1, 2]]],                // 写越界
            [['append', [1]], ['remove_at', [1]]],                // 删越界
            [['append', [1]], ['insert_at', [3, 5]]],             // 插越界
            [['append', [8]], ['clear', []], ['get_at', [0]]],    // clear 后读
        ];
        foreach ($cases as $ops) {
            $l = new DoublyLinkList();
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

    public function test_error_insert_at_invalid(): void
    {
        /** error case 12：insert_at(-1, 5) 负参 → INVALID。 */
        $l = new DoublyLinkList();
        $this->expectException(\InvalidArgumentException::class);
        $this->expectExceptionMessage('dslib.INVALID');
        $l->insert_at(-1, 5);
    }

    public function test_tail_insert_equivalence_with_append(): void
    {
        /** 尾插等价性（契约 §4）：insert_at(size, e) ≡ append(e)。 */
        $a = new DoublyLinkList();
        $a->append(1);
        $a->insert_at($a->size(), 2);
        $b = new DoublyLinkList();
        $b->append(1);
        $b->append(2);
        $this->assertSame(\iterator_to_array($b), \iterator_to_array($a));
    }

    public function test_spec_id(): void
    {
        /** SPEC_ID 对账（契约 §6）。 */
        $this->assertSame('dslib.' . self::ADT . '@' . self::SPEC_VERSION, DoublyLinkList::SPEC_ID);
    }

    public function test_alias_and_clone(): void
    {
        /** 引用语义（契约 §3 PHP 条目）：赋值为别名；clone 为独立副本。 */
        $a = new DoublyLinkList();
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
        $l = new DoublyLinkList();
        $l->append(1);
        $l->append(2);
        foreach (
            [
                ['get_at', [-1]],
                ['set_at', [-1, 9]],
                ['insert_at', [-1, 9]],
                ['remove_at', [-1]],
                ['get_at', [9]],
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
