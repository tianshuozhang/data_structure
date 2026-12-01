<?php

declare(strict_types=1);

/**
 * unionfind 测试：spec/tests/unionfind.json 矩阵逐 case 转写 + 契约附加用例。
 *
 * 覆盖（契约 unionfind.md §7）：
 *   - 矩阵 case 1~6：空构造/单元素/多元素乱序/find 返回值/contains/clear；
 *   - 矩阵 error case 7~10：KEY_EXISTS×2 + NOT_FOUND×2（FORMAT.md §4 门禁）；
 *   - SPEC_ID 对账（开发文档 §3.4）；
 *   - 引用语义（契约 §3 PHP 条目）；
 *   - fail-before-mutate（契约 §2 不变量 6）。
 */

namespace DsLib\Tests;

use DsLib\UnionFind;
use PHPUnit\Framework\TestCase;

/** 矩阵文件头对账（spec/tests/unionfind.json：{"adt":"unionfind","spec_version":1}）。 */
final class UnionFindTest extends TestCase
{
    private const ADT = 'unionfind';
    private const SPEC_VERSION = 1;

    public function test_case_1_empty(): void
    {
        $uf = new UnionFind();
        $this->assertSame(0, $uf->size());
        $this->assertSame([], $uf->items());
        $this->assertTrue($uf->empty());
    }

    public function test_case_2_single_insert(): void
    {
        $uf = new UnionFind();
        $uf->insert(5);
        $this->assertSame(1, $uf->size());
        $this->assertSame([5], $uf->items());
        $this->assertSame(5, $uf->find(5));
        $this->assertTrue($uf->contains(5));
        $this->assertFalse($uf->contains(3));
        $this->assertFalse($uf->empty());
    }

    public function test_case_3_multi_insert_ascending(): void
    {
        $uf = new UnionFind();
        $uf->insert(3);
        $uf->insert(1);
        $uf->insert(2);
        $this->assertSame(3, $uf->size());
        $this->assertSame([1, 2, 3], $uf->items());
        $this->assertSame(1, $uf->find(1));
        $this->assertSame(2, $uf->find(2));
        $this->assertSame(3, $uf->find(3));
        $this->assertTrue($uf->contains(1));
        $this->assertFalse($uf->contains(9));
    }

    public function test_case_4_multi_insert_ascending_2(): void
    {
        $uf = new UnionFind();
        $uf->insert(7);
        $uf->insert(2);
        $uf->insert(9);
        $uf->insert(4);
        $this->assertSame(4, $uf->size());
        $this->assertSame([2, 4, 7, 9], $uf->items());
        $this->assertSame(9, $uf->find(9));
        $this->assertSame(2, $uf->find(2));
        $this->assertSame(4, $uf->find(4));
        $this->assertSame(7, $uf->find(7));
    }

    public function test_case_5_contains_on_empty(): void
    {
        $uf = new UnionFind();
        $this->assertFalse($uf->contains(7));
        $this->assertTrue($uf->empty());
    }

    public function test_case_6_clear_then_insert(): void
    {
        $uf = new UnionFind();
        $uf->insert(5);
        $uf->insert(3);
        $uf->clear();
        $this->assertSame(0, $uf->size());
        $this->assertTrue($uf->empty());
        $uf->insert(7);
        $this->assertSame(1, $uf->size());
        $this->assertSame([7], $uf->items());
        $this->assertSame(7, $uf->find(7));
    }

    public function test_case_7_error_key_exists(): void
    {
        $uf = new UnionFind();
        $uf->insert(5);
        $this->expectException(\InvalidArgumentException::class);
        $this->expectExceptionMessage('dslib.KEY_EXISTS');
        $uf->insert(5);
    }

    public function test_case_8_error_key_exists_after_others(): void
    {
        $uf = new UnionFind();
        $uf->insert(5);
        $uf->insert(3);
        $this->expectException(\InvalidArgumentException::class);
        $this->expectExceptionMessage('dslib.KEY_EXISTS');
        $uf->insert(5);
    }

    public function test_case_9_error_not_found_find(): void
    {
        $uf = new UnionFind();
        $this->expectException(\OutOfRangeException::class);
        $this->expectExceptionMessage('dslib.NOT_FOUND');
        $uf->find(1);
    }

    public function test_case_10_error_not_found_find_missing(): void
    {
        $uf = new UnionFind();
        $uf->insert(5);
        $uf->insert(3);
        $this->expectException(\OutOfRangeException::class);
        $this->expectExceptionMessage('dslib.NOT_FOUND');
        $uf->find(9);
    }

    public function test_spec_id(): void
    {
        $this->assertSame('dslib.' . self::ADT . '@' . self::SPEC_VERSION, UnionFind::SPEC_ID);
    }

    public function test_alias_is_reference(): void
    {
        $a = new UnionFind();
        $b = $a;
        $b->insert(1);
        $this->assertSame(1, $a->size());
        $this->assertSame($a, $b);
    }

    public function test_clone_is_independent(): void
    {
        $a = new UnionFind();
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
        $uf = new UnionFind();
        $uf->insert(5);
        try {
            $uf->insert(5);
            $this->fail('expected InvalidArgumentException');
        } catch (\InvalidArgumentException) {
        }
        $this->assertSame(1, $uf->size());
    }

    public function test_count_alias(): void
    {
        $uf = new UnionFind();
        $this->assertSame(0, \count($uf));
        $uf->insert(1);
        $this->assertSame($uf->size(), \count($uf));
    }
}
