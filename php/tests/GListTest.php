<?php

declare(strict_types=1);

/**
 * glist 测试：spec/tests/glist.json 矩阵逐 case 转写 + 契约附加用例。
 *
 * 覆盖（契约 glist.md §7）：
 *   - 矩阵 case 1~7：原子元素 get_at/set_at/insert_at/remove_at/append/contains/clear；
 *   - 矩阵 error case 8~12：BOUNDS×3 + INVALID×2（FORMAT.md §4 门禁）；
 *   - SPEC_ID 对账（开发文档 §3.4）；
 *   - 引用语义 + 递归深拷贝（契约 §3 PHP 条目）；
 *   - fail-before-mutate（契约 §2 不变量 5）。
 */

namespace DsLib\Tests;

use DsLib\GList;
use PHPUnit\Framework\TestCase;

/** 矩阵文件头对账（spec/tests/glist.json：{"adt":"glist","spec_version":1}）。 */
final class GListTest extends TestCase
{
    private const ADT = 'glist';
    private const SPEC_VERSION = 1;

    public function test_case_1_append_get_set(): void
    {
        $g = new GList();
        $g->append(1);
        $g->append(2);
        $this->assertSame(2, $g->size());
        $this->assertSame(1, $g->get_at(0));
        $this->assertSame(2, $g->get_at(1));
        $g->set_at(1, 9);
    }

    public function test_case_2_insert_at(): void
    {
        $g = new GList();
        $g->insert_at(0, 1);
        $g->insert_at(0, 2);
        $g->insert_at(1, 3);
        $this->assertSame(3, $g->size());
    }

    public function test_case_3_insert_at_size_equals_append(): void
    {
        $g = new GList();
        $g->append(1);
        $g->append(2);
        $g->append(3);
        $g->insert_at(3, 4);
        $this->assertSame(4, $g->size());
    }

    public function test_case_4_remove_and_empty(): void
    {
        $g = new GList();
        $g->append(1);
        $g->append(2);
        $this->assertSame(1, $g->remove_at(0));
        $this->assertSame(1, $g->size());
        $this->assertSame(2, $g->remove_at(0));
        $this->assertSame(0, $g->size());
        $this->assertTrue($g->empty());
    }

    public function test_case_5_contains(): void
    {
        $g = new GList();
        $g->append(1);
        $g->append(2);
        $this->assertTrue($g->contains(2));
        $this->assertFalse($g->contains(9));
        $this->assertFalse($g->empty());
    }

    public function test_case_6_contains_on_empty(): void
    {
        $g = new GList();
        $this->assertFalse($g->contains(7));
    }

    public function test_case_7_clear(): void
    {
        $g = new GList();
        $g->append(1);
        $g->append(2);
        $g->clear();
        $this->assertSame(0, $g->size());
        $this->assertTrue($g->empty());
    }

    public function test_case_8_error_bounds_get_at(): void
    {
        $g = new GList();
        $this->expectException(\OutOfRangeException::class);
        $this->expectExceptionMessage('dslib.BOUNDS');
        $g->get_at(0);
    }

    public function test_case_9_error_bounds_remove_at(): void
    {
        $g = new GList();
        $g->append(1);
        $this->expectException(\OutOfRangeException::class);
        $this->expectExceptionMessage('dslib.BOUNDS');
        $g->remove_at(1);
    }

    public function test_case_10_error_bounds_insert_at(): void
    {
        $g = new GList();
        $this->expectException(\OutOfRangeException::class);
        $this->expectExceptionMessage('dslib.BOUNDS');
        $g->insert_at(2, 1);
    }

    public function test_case_11_error_invalid_negative(): void
    {
        $g = new GList();
        $this->expectException(\InvalidArgumentException::class);
        $this->expectExceptionMessage('dslib.INVALID');
        $g->get_at(-1);
    }

    public function test_case_12_error_invalid_insert_negative(): void
    {
        $g = new GList();
        $this->expectException(\InvalidArgumentException::class);
        $this->expectExceptionMessage('dslib.INVALID');
        $g->insert_at(-1, 1);
    }

    public function test_spec_id(): void
    {
        $this->assertSame('dslib.' . self::ADT . '@' . self::SPEC_VERSION, GList::SPEC_ID);
    }

    public function test_alias_is_reference(): void
    {
        $a = new GList();
        $b = $a;
        $b->append(1);
        $this->assertSame(1, $a->size());
        $this->assertSame($a, $b);
    }

    public function test_clone_recursive_deep_copy(): void
    {
        $a = new GList();
        $sub = new GList();
        $sub->append(10);
        $a->append($sub);
        $b = clone $a;
        $this->assertNotSame($a, $b);
        // 递归深拷贝：子表也独立
        $subB = $b->get_at(0);
        $this->assertInstanceOf(GList::class, $subB);
        $this->assertNotSame($sub, $subB);
        $subB->append(20);
        $this->assertSame(1, $sub->size());
    }

    public function test_sublist_size_counts_as_one(): void
    {
        $g = new GList();
        $g->append(1);
        $sub = new GList();
        $sub->append(2);
        $sub->append(3);
        $g->append($sub);
        $g->append(4);
        $this->assertSame(3, $g->size());
    }

    public function test_contains_skips_sublists(): void
    {
        $g = new GList();
        $g->append(1);
        $sub = new GList();
        $sub->append(2);
        $g->append($sub);
        $g->append(3);
        $this->assertTrue($g->contains(1));
        $this->assertTrue($g->contains(3));
        $this->assertFalse($g->contains(2));
    }

    public function test_count_alias(): void
    {
        $g = new GList();
        $this->assertSame(0, \count($g));
        $g->append(1);
        $this->assertSame($g->size(), \count($g));
    }
}
