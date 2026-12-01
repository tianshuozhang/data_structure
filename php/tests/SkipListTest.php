<?php

declare(strict_types=1);

/**
 * skiplist 测试：spec/tests/skiplist.json 矩阵逐 case 转写 + 契约附加用例。
 *
 * 覆盖（契约 skiplist.md §7）：
 *   - 矩阵 case 1~9：空构造/乱序升序/erase/find/contains/min/max/clear；
 *   - 矩阵 error case 10~16：KEY_EXISTS×2 + NOT_FOUND×3 + EMPTY×2（FORMAT.md §4 门禁）；
 *   - SPEC_ID 对账（开发文档 §3.4）；
 *   - 引用语义（契约 §3 PHP 条目）。
 */

namespace DsLib\Tests;

use DsLib\SkipList;
use PHPUnit\Framework\TestCase;

/** 矩阵文件头对账（spec/tests/skiplist.json：{"adt":"skiplist","spec_version":1}）。 */
final class SkipListTest extends TestCase
{
    private const ADT = 'skiplist';
    private const SPEC_VERSION = 1;

    public function test_case_1_empty(): void
    {
        $sl = new SkipList();
        $this->assertSame(0, $sl->size());
        $this->assertSame([], $sl->items());
        $this->assertTrue($sl->empty());
    }

    public function test_case_2_single_insert(): void
    {
        $sl = new SkipList();
        $sl->insert(5);
        $this->assertSame(1, $sl->size());
        $this->assertSame([5], $sl->items());
        $this->assertSame(5, $sl->find(5));
        $this->assertTrue($sl->contains(5));
        $this->assertFalse($sl->contains(3));
        $this->assertFalse($sl->empty());
    }

    public function test_case_3_multi_insert_ascending(): void
    {
        $sl = new SkipList();
        $sl->insert(5);
        $sl->insert(3);
        $sl->insert(8);
        $sl->insert(1);
        $sl->insert(4);
        $sl->insert(7);
        $sl->insert(9);
        $this->assertSame(7, $sl->size());
        $this->assertSame([1, 3, 4, 5, 7, 8, 9], $sl->items());
        $this->assertSame(3, $sl->find(3));
        $this->assertSame(4, $sl->find(4));
        $this->assertSame(8, $sl->find(8));
        $this->assertTrue($sl->contains(9));
        $this->assertFalse($sl->contains(6));
    }

    public function test_case_4_erase_preserves_order(): void
    {
        $sl = new SkipList();
        $sl->insert(5);
        $sl->insert(3);
        $sl->insert(8);
        $sl->insert(1);
        $sl->insert(4);
        $sl->erase(3);
        $this->assertSame(4, $sl->size());
        $this->assertSame([1, 4, 5, 8], $sl->items());
        $sl->erase(1);
        $this->assertSame(3, $sl->size());
        $this->assertSame([4, 5, 8], $sl->items());
        $this->assertFalse($sl->contains(3));
        $this->assertTrue($sl->contains(4));
    }

    public function test_case_5_find_and_contains(): void
    {
        $sl = new SkipList();
        $sl->insert(5);
        $sl->insert(3);
        $sl->insert(8);
        $this->assertSame(3, $sl->find(3));
        $this->assertSame(8, $sl->find(8));
        $this->assertSame(5, $sl->find(5));
        $this->assertTrue($sl->contains(8));
        $this->assertFalse($sl->contains(6));
    }

    public function test_case_6_contains_on_empty(): void
    {
        $sl = new SkipList();
        $this->assertFalse($sl->contains(7));
        $this->assertTrue($sl->empty());
    }

    public function test_case_7_min_max(): void
    {
        $sl = new SkipList();
        $sl->insert(5);
        $sl->insert(3);
        $sl->insert(8);
        $sl->insert(1);
        $this->assertSame(1, $sl->min());
        $this->assertSame(8, $sl->max());
    }

    public function test_case_8_single_min_max(): void
    {
        $sl = new SkipList();
        $sl->insert(4);
        $this->assertSame(4, $sl->min());
        $this->assertSame(4, $sl->max());
    }

    public function test_case_9_clear_then_insert(): void
    {
        $sl = new SkipList();
        $sl->insert(5);
        $sl->insert(3);
        $sl->clear();
        $this->assertSame(0, $sl->size());
        $this->assertTrue($sl->empty());
        $sl->insert(7);
        $this->assertSame(1, $sl->size());
        $this->assertSame([7], $sl->items());
        $this->assertSame(7, $sl->find(7));
    }

    public function test_case_10_error_key_exists(): void
    {
        $sl = new SkipList();
        $sl->insert(5);
        $this->expectException(\InvalidArgumentException::class);
        $this->expectExceptionMessage('dslib.KEY_EXISTS');
        $sl->insert(5);
    }

    public function test_case_11_error_key_exists_after_others(): void
    {
        $sl = new SkipList();
        $sl->insert(5);
        $sl->insert(3);
        $this->expectException(\InvalidArgumentException::class);
        $this->expectExceptionMessage('dslib.KEY_EXISTS');
        $sl->insert(5);
    }

    public function test_case_12_error_not_found_erase_empty(): void
    {
        $sl = new SkipList();
        $this->expectException(\OutOfRangeException::class);
        $this->expectExceptionMessage('dslib.NOT_FOUND');
        $sl->erase(1);
    }

    public function test_case_13_error_not_found_erase_missing(): void
    {
        $sl = new SkipList();
        $sl->insert(5);
        $this->expectException(\OutOfRangeException::class);
        $this->expectExceptionMessage('dslib.NOT_FOUND');
        $sl->erase(9);
    }

    public function test_case_14_error_not_found_find_missing(): void
    {
        $sl = new SkipList();
        $sl->insert(5);
        $sl->insert(3);
        $this->expectException(\OutOfRangeException::class);
        $this->expectExceptionMessage('dslib.NOT_FOUND');
        $sl->find(9);
    }

    public function test_case_15_error_empty_min(): void
    {
        $sl = new SkipList();
        $this->expectException(\OutOfRangeException::class);
        $this->expectExceptionMessage('dslib.EMPTY');
        $sl->min();
    }

    public function test_case_16_error_empty_max_after_clear(): void
    {
        $sl = new SkipList();
        $sl->insert(5);
        $sl->max();
        $sl->clear();
        $this->expectException(\OutOfRangeException::class);
        $this->expectExceptionMessage('dslib.EMPTY');
        $sl->max();
    }

    public function test_spec_id(): void
    {
        $this->assertSame('dslib.' . self::ADT . '@' . self::SPEC_VERSION, SkipList::SPEC_ID);
    }

    public function test_alias_is_reference(): void
    {
        $a = new SkipList();
        $b = $a;
        $b->insert(1);
        $this->assertSame(1, $a->size());
        $this->assertSame($a, $b);
    }

    public function test_clone_is_independent(): void
    {
        $a = new SkipList();
        $a->insert(1);
        $a->insert(2);
        $b = clone $a;
        $this->assertNotSame($a, $b);
        $this->assertSame(2, $b->size());
        $b->insert(3);
        $this->assertSame(2, $a->size());
    }

    public function test_count_alias(): void
    {
        $sl = new SkipList();
        $this->assertSame(0, \count($sl));
        $sl->insert(1);
        $this->assertSame($sl->size(), \count($sl));
    }
}
