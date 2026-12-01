<?php

declare(strict_types=1);

/**
 * graph 测试：spec/tests/graph.json 矩阵逐 case 转写 + 契约附加用例。
 *
 * 覆盖（契约 graph.md §7）：
 *   - 矩阵 case 1~6：空构造/单顶点/多顶点升序/contains/clear；
 *   - 矩阵 error case 7~8：KEY_EXISTS×2（FORMAT.md §4 门禁）；
 *   - SPEC_ID 对账（开发文档 §3.4）；
 *   - 引用语义（契约 §3 PHP 条目）。
 */

namespace DsLib\Tests;

use DsLib\Graph;
use PHPUnit\Framework\TestCase;

/** 矩阵文件头对账（spec/tests/graph.json：{"adt":"graph","spec_version":1}）。 */
final class GraphTest extends TestCase
{
    private const ADT = 'graph';
    private const SPEC_VERSION = 1;

    public function test_case_1_empty(): void
    {
        $g = new Graph();
        $this->assertSame(0, $g->size());
        $this->assertSame([], $g->items());
        $this->assertTrue($g->empty());
    }

    public function test_case_2_single_insert(): void
    {
        $g = new Graph();
        $g->insert(5);
        $this->assertSame(1, $g->size());
        $this->assertSame([5], $g->items());
        $this->assertTrue($g->contains(5));
        $this->assertFalse($g->contains(3));
        $this->assertFalse($g->empty());
    }

    public function test_case_3_multi_insert_ascending(): void
    {
        $g = new Graph();
        $g->insert(3);
        $g->insert(1);
        $g->insert(2);
        $this->assertSame(3, $g->size());
        $this->assertSame([1, 2, 3], $g->items());
        $this->assertTrue($g->contains(1));
        $this->assertTrue($g->contains(2));
        $this->assertTrue($g->contains(3));
        $this->assertFalse($g->contains(9));
    }

    public function test_case_4_multi_insert_ascending_2(): void
    {
        $g = new Graph();
        $g->insert(7);
        $g->insert(2);
        $g->insert(9);
        $g->insert(4);
        $g->insert(0);
        $this->assertSame(5, $g->size());
        $this->assertSame([0, 2, 4, 7, 9], $g->items());
        $this->assertTrue($g->contains(0));
        $this->assertTrue($g->contains(9));
        $this->assertFalse($g->contains(5));
    }

    public function test_case_5_contains_on_empty(): void
    {
        $g = new Graph();
        $this->assertFalse($g->contains(7));
        $this->assertTrue($g->empty());
    }

    public function test_case_6_clear_then_insert(): void
    {
        $g = new Graph();
        $g->insert(5);
        $g->insert(3);
        $g->clear();
        $this->assertSame(0, $g->size());
        $this->assertTrue($g->empty());
        $g->insert(7);
        $this->assertSame(1, $g->size());
        $this->assertSame([7], $g->items());
        $this->assertTrue($g->contains(7));
    }

    public function test_case_7_error_key_exists(): void
    {
        $g = new Graph();
        $g->insert(5);
        $this->expectException(\InvalidArgumentException::class);
        $this->expectExceptionMessage('dslib.KEY_EXISTS');
        $g->insert(5);
    }

    public function test_case_8_error_key_exists_after_others(): void
    {
        $g = new Graph();
        $g->insert(5);
        $g->insert(3);
        $this->expectException(\InvalidArgumentException::class);
        $this->expectExceptionMessage('dslib.KEY_EXISTS');
        $g->insert(5);
    }

    public function test_spec_id(): void
    {
        $this->assertSame('dslib.' . self::ADT . '@' . self::SPEC_VERSION, Graph::SPEC_ID);
    }

    public function test_alias_is_reference(): void
    {
        $a = new Graph();
        $b = $a;
        $b->insert(1);
        $this->assertSame(1, $a->size());
        $this->assertSame($a, $b);
    }

    public function test_clone_is_independent(): void
    {
        $a = new Graph();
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
        $g = new Graph();
        $g->insert(5);
        try {
            $g->insert(5);
            $this->fail('expected InvalidArgumentException');
        } catch (\InvalidArgumentException) {
        }
        $this->assertSame(1, $g->size());
    }

    public function test_count_alias(): void
    {
        $g = new Graph();
        $this->assertSame(0, \count($g));
        $g->insert(1);
        $this->assertSame($g->size(), \count($g));
    }
}
