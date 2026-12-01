<?php

declare(strict_types=1);

/**
 * string 测试：spec/tests/string.json 矩阵逐 case 转写 + 契约附加用例。
 *
 * 覆盖（契约 string.md §7）：
 *   - 矩阵 case 1~6：append/get_at/set_at/insert_at/remove_at/contains 正序教学；
 *   - 矩阵 error case 7~12：BOUNDS×3 + INVALID×2（FORMAT.md §4 门禁）；
 *   - SPEC_ID 对账（开发文档 §3.4）；
 *   - 引用语义（契约 §3 PHP 条目：别名/clone）；
 *   - fail-before-mutate（契约 §2 不变量 4）。
 */

namespace DsLib\Tests;

use DsLib\Str;
use PHPUnit\Framework\TestCase;

/** 矩阵文件头对账（spec/tests/string.json：{"adt":"string","spec_version":1}）。 */
final class StrTest extends TestCase
{
    private const ADT = 'string';
    private const SPEC_VERSION = 1;

    public function test_case_1_append_get_set(): void
    {
        $s = new Str();
        $s->append('d');
        $s->append('s');
        $this->assertSame(2, $s->size());
        $this->assertSame(['d', 's'], \iterator_to_array($s));
        $this->assertSame('d', $s->get_at(0));
        $this->assertSame('s', $s->get_at(1));
        $s->set_at(1, 'b');
        $this->assertSame(['d', 'b'], \iterator_to_array($s));
    }

    public function test_case_2_insert_at(): void
    {
        $s = new Str();
        $s->insert_at(0, 'b');
        $this->assertSame(['b'], \iterator_to_array($s));
        $s->insert_at(0, 'a');
        $this->assertSame(['a', 'b'], \iterator_to_array($s));
        $s->insert_at(1, 'c');
        $this->assertSame(['a', 'c', 'b'], \iterator_to_array($s));
        $this->assertSame(3, $s->size());
    }

    public function test_case_3_insert_at_size_equals_append(): void
    {
        $s = new Str();
        $s->append('a');
        $s->append('b');
        $s->append('c');
        $s->insert_at(3, 'd');
        $this->assertSame(['a', 'b', 'c', 'd'], \iterator_to_array($s));
        $this->assertSame(4, $s->size());
    }

    public function test_case_4_remove_and_empty(): void
    {
        $s = new Str();
        $s->append('a');
        $s->append('b');
        $this->assertSame('a', $s->remove_at(0));
        $this->assertSame(1, $s->size());
        $this->assertSame(['b'], \iterator_to_array($s));
        $this->assertSame('b', $s->remove_at(0));
        $this->assertSame(0, $s->size());
        $this->assertSame([], \iterator_to_array($s));
        $this->assertTrue($s->empty());
    }

    public function test_case_5_contains(): void
    {
        $s = new Str();
        $s->append('a');
        $s->append('b');
        $this->assertTrue($s->contains('b'));
        $this->assertFalse($s->contains('z'));
        $this->assertFalse($s->empty());
    }

    public function test_case_6_contains_on_empty(): void
    {
        $s = new Str();
        $this->assertFalse($s->contains('a'));
    }

    public function test_case_7_clear(): void
    {
        $s = new Str();
        $s->append('x');
        $s->append('y');
        $s->clear();
        $this->assertSame(0, $s->size());
        $this->assertSame([], \iterator_to_array($s));
        $this->assertTrue($s->empty());
    }

    public function test_case_8_error_bounds_get_at(): void
    {
        $s = new Str();
        $this->expectException(\OutOfRangeException::class);
        $this->expectExceptionMessage('dslib.BOUNDS');
        $s->get_at(0);
    }

    public function test_case_9_error_bounds_remove_at(): void
    {
        $s = new Str();
        $s->append('a');
        $this->expectException(\OutOfRangeException::class);
        $this->expectExceptionMessage('dslib.BOUNDS');
        $s->remove_at(1);
    }

    public function test_case_10_error_bounds_insert_at(): void
    {
        $s = new Str();
        $this->expectException(\OutOfRangeException::class);
        $this->expectExceptionMessage('dslib.BOUNDS');
        $s->insert_at(2, 'a');
    }

    public function test_case_11_error_invalid_negative(): void
    {
        $s = new Str();
        $this->expectException(\InvalidArgumentException::class);
        $this->expectExceptionMessage('dslib.INVALID');
        $s->get_at(-1);
    }

    public function test_case_12_error_invalid_insert_negative(): void
    {
        $s = new Str();
        $this->expectException(\InvalidArgumentException::class);
        $this->expectExceptionMessage('dslib.INVALID');
        $s->insert_at(-1, 'a');
    }

    public function test_spec_id(): void
    {
        $this->assertSame('dslib.' . self::ADT . '@' . self::SPEC_VERSION, Str::SPEC_ID);
    }

    public function test_alias_is_reference(): void
    {
        $a = new Str();
        $b = $a;
        $b->append('a');
        $this->assertSame(1, $a->size());
        $this->assertSame($a, $b);
    }

    public function test_clone_is_independent(): void
    {
        $a = new Str();
        $a->append('a');
        $a->append('b');
        $b = clone $a;
        $this->assertNotSame($a, $b);
        $this->assertSame(2, $b->size());
        $b->append('c');
        $this->assertSame(2, $a->size());
    }

    public function test_fail_before_mutate_insert_at(): void
    {
        $s = new Str();
        $s->append('a');
        try {
            $s->insert_at(5, 'b');
            $this->fail('expected OutOfRangeException');
        } catch (\OutOfRangeException) {
        }
        $this->assertSame(1, $s->size());
        $this->assertSame(['a'], \iterator_to_array($s));
    }

    public function test_count_alias(): void
    {
        $s = new Str();
        $this->assertSame(0, \count($s));
        $s->append('a');
        $this->assertSame($s->size(), \count($s));
    }

    public function test_iter_readonly(): void
    {
        $s = new Str();
        $s->append('a');
        $s->append('b');
        $s->append('c');
        $this->assertSame(['a', 'b', 'c'], \iterator_to_array($s));
        $s->append('d');
        $this->assertSame(4, $s->size());
    }
}
