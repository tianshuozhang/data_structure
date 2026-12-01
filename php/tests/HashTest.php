<?php

declare(strict_types=1);

/**
 * hash 测试：spec/tests/hash.json 矩阵逐 case 转写 + 契约附加用例。
 *
 * 覆盖（契约 hash.md §7）：
 *   - 矩阵 case 1~7：空构造/乱序插入序/erase 保持插入序/find/contains/clear；
 *   - 矩阵 error case 8~13：KEY_EXISTS×2 + NOT_FOUND×4（FORMAT.md §4 门禁）；
 *   - SPEC_ID 对账（开发文档 §3.4）；
 *   - 引用语义（契约 §3 PHP 条目）；
 *   - fail-before-mutate（契约 §2 不变量 6）。
 */

namespace DsLib\Tests;

use DsLib\Hash;
use PHPUnit\Framework\TestCase;

/** 矩阵文件头对账（spec/tests/hash.json：{"adt":"hash","spec_version":1}）。 */
final class HashTest extends TestCase
{
    private const ADT = 'hash';
    private const SPEC_VERSION = 1;

    public function test_case_1_empty(): void
    {
        $h = new Hash();
        $this->assertSame(0, $h->size());
        $this->assertSame([], $h->items());
        $this->assertTrue($h->empty());
    }

    public function test_case_2_single_insert(): void
    {
        $h = new Hash();
        $h->insert(5);
        $this->assertSame(1, $h->size());
        $this->assertSame([5], $h->items());
        $this->assertSame(5, $h->find(5));
        $this->assertTrue($h->contains(5));
        $this->assertFalse($h->contains(3));
        $this->assertFalse($h->empty());
    }

    public function test_case_3_insertion_order(): void
    {
        $h = new Hash();
        $h->insert(5);
        $h->insert(3);
        $h->insert(8);
        $h->insert(1);
        $this->assertSame(4, $h->size());
        $this->assertSame([5, 3, 8, 1], $h->items());
        $this->assertSame(3, $h->find(3));
        $this->assertSame(1, $h->find(1));
        $this->assertSame(8, $h->find(8));
        $this->assertTrue($h->contains(8));
        $this->assertFalse($h->contains(9));
    }

    public function test_case_4_erase_preserves_order(): void
    {
        $h = new Hash();
        $h->insert(5);
        $h->insert(3);
        $h->insert(8);
        $h->insert(1);
        $h->erase(3);
        $this->assertSame(3, $h->size());
        $this->assertSame([5, 8, 1], $h->items());
        $h->erase(8);
        $this->assertSame(2, $h->size());
        $this->assertSame([5, 1], $h->items());
        $this->assertFalse($h->contains(3));
        $this->assertTrue($h->contains(5));
        $this->assertTrue($h->contains(1));
    }

    public function test_case_5_find_and_contains(): void
    {
        $h = new Hash();
        $h->insert(10);
        $h->insert(20);
        $h->insert(30);
        $this->assertSame(10, $h->find(10));
        $this->assertSame(20, $h->find(20));
        $this->assertSame(30, $h->find(30));
        $this->assertTrue($h->contains(10));
        $this->assertFalse($h->contains(40));
    }

    public function test_case_6_contains_on_empty(): void
    {
        $h = new Hash();
        $this->assertFalse($h->contains(7));
        $this->assertTrue($h->empty());
    }

    public function test_case_7_clear_then_insert(): void
    {
        $h = new Hash();
        $h->insert(5);
        $h->insert(3);
        $h->clear();
        $this->assertSame(0, $h->size());
        $this->assertTrue($h->empty());
        $h->insert(7);
        $this->assertSame(1, $h->size());
        $this->assertSame([7], $h->items());
        $this->assertSame(7, $h->find(7));
    }

    public function test_case_8_error_key_exists(): void
    {
        $h = new Hash();
        $h->insert(5);
        $this->expectException(\InvalidArgumentException::class);
        $this->expectExceptionMessage('dslib.KEY_EXISTS');
        $h->insert(5);
    }

    public function test_case_9_error_key_exists_after_others(): void
    {
        $h = new Hash();
        $h->insert(5);
        $h->insert(3);
        $this->expectException(\InvalidArgumentException::class);
        $this->expectExceptionMessage('dslib.KEY_EXISTS');
        $h->insert(5);
    }

    public function test_case_10_error_not_found_erase_empty(): void
    {
        $h = new Hash();
        $this->expectException(\OutOfRangeException::class);
        $this->expectExceptionMessage('dslib.NOT_FOUND');
        $h->erase(1);
    }

    public function test_case_11_error_not_found_erase_missing(): void
    {
        $h = new Hash();
        $h->insert(5);
        $this->expectException(\OutOfRangeException::class);
        $this->expectExceptionMessage('dslib.NOT_FOUND');
        $h->erase(9);
    }

    public function test_case_12_error_not_found_find_missing(): void
    {
        $h = new Hash();
        $h->insert(5);
        $h->insert(3);
        $this->expectException(\OutOfRangeException::class);
        $this->expectExceptionMessage('dslib.NOT_FOUND');
        $h->find(9);
    }

    public function test_case_13_error_not_found_find_after_erase(): void
    {
        $h = new Hash();
        $h->insert(5);
        $h->insert(3);
        $h->erase(3);
        $this->expectException(\OutOfRangeException::class);
        $this->expectExceptionMessage('dslib.NOT_FOUND');
        $h->find(3);
    }

    public function test_spec_id(): void
    {
        $this->assertSame('dslib.' . self::ADT . '@' . self::SPEC_VERSION, Hash::SPEC_ID);
    }

    public function test_alias_is_reference(): void
    {
        $a = new Hash();
        $b = $a;
        $b->insert(1);
        $this->assertSame(1, $a->size());
        $this->assertSame($a, $b);
    }

    public function test_clone_is_independent(): void
    {
        $a = new Hash();
        $a->insert(1);
        $a->insert(2);
        $b = clone $a;
        $this->assertNotSame($a, $b);
        $this->assertSame(2, $b->size());
        $b->insert(3);
        $this->assertSame(2, $a->size());
    }

    public function test_fail_before_mutate_insert(): void
    {
        $h = new Hash();
        $h->insert(5);
        try {
            $h->insert(5);
            $this->fail('expected InvalidArgumentException');
        } catch (\InvalidArgumentException) {
        }
        $this->assertSame(1, $h->size());
    }

    public function test_count_alias(): void
    {
        $h = new Hash();
        $this->assertSame(0, \count($h));
        $h->insert(1);
        $this->assertSame($h->size(), \count($h));
    }
}
