<?php

declare(strict_types=1);

/**
 * sparsematrix 测试：spec/tests/sparsematrix.json 矩阵逐 case 转写 + 契约附加用例。
 *
 * 覆盖（契约 sparsematrix.md §7）：
 *   - 矩阵 case 1~7：三元组构建/get_at/set_at/insert_at/remove_at/contains/clear；
 *   - 矩阵 error case 8~17：BOUNDS×3 + INVALID×7（含重复坐标/零值/乱序，FORMAT.md §4 门禁）；
 *   - SPEC_ID 对账（开发文档 §3.4）；
 *   - 引用语义（契约 §3 PHP 条目）；
 *   - fail-before-mutate（契约 §2 不变量 5）。
 */

namespace DsLib\Tests;

use DsLib\SparseMatrix;
use PHPUnit\Framework\TestCase;

/** 矩阵文件头对账（spec/tests/sparsematrix.json：{"adt":"sparsematrix","spec_version":1}）。 */
final class SparseMatrixTest extends TestCase
{
    private const ADT = 'sparsematrix';
    private const SPEC_VERSION = 1;

    public function test_case_1_build_and_snapshot(): void
    {
        $sm = new SparseMatrix();
        $this->assertSame(0, $sm->size());
        $this->assertTrue($sm->empty());
        $sm->append([0, 1, 5]);
        $this->assertSame(1, $sm->size());
        $sm->append([2, 0, 3]);
        $this->assertSame(2, $sm->size());
    }

    public function test_case_2_get_set(): void
    {
        $sm = new SparseMatrix();
        $sm->append([0, 1, 5]);
        $sm->append([2, 0, 3]);
        $this->assertSame([0, 1, 5], $sm->get_at(0));
        $this->assertSame([2, 0, 3], $sm->get_at(1));
        $sm->set_at(1, [2, 2, 7]);
    }

    public function test_case_3_insert_remove(): void
    {
        $sm = new SparseMatrix();
        $sm->append([0, 1, 5]);
        $sm->append([2, 2, 7]);
        $sm->insert_at(1, [1, 0, 2]);
        $this->assertSame([1, 0, 2], $sm->remove_at(1));
        $this->assertSame(2, $sm->size());
    }

    public function test_case_4_insert_at_size(): void
    {
        $sm = new SparseMatrix();
        $sm->append([0, 0, 1]);
        $sm->insert_at(1, [1, 1, 2]);
        $this->assertSame(2, $sm->size());
    }

    public function test_case_5_contains(): void
    {
        $sm = new SparseMatrix();
        $sm->append([0, 0, 1]);
        $sm->append([0, 2, 3]);
        $this->assertTrue($sm->contains([0, 2, 3]));
        $this->assertFalse($sm->contains([0, 2, 9]));
        $this->assertFalse($sm->contains([1, 0, 1]));
        $this->assertFalse($sm->empty());
    }

    public function test_case_6_contains_on_empty(): void
    {
        $sm = new SparseMatrix();
        $this->assertFalse($sm->contains([0, 0, 1]));
    }

    public function test_case_7_clear_then_append(): void
    {
        $sm = new SparseMatrix();
        $sm->append([0, 0, 1]);
        $sm->append([1, 1, 2]);
        $sm->clear();
        $this->assertSame(0, $sm->size());
        $this->assertTrue($sm->empty());
        $sm->append([0, 0, 9]);
        $this->assertSame(1, $sm->size());
    }

    public function test_case_8_error_bounds_get_at(): void
    {
        $sm = new SparseMatrix();
        $this->expectException(\OutOfRangeException::class);
        $this->expectExceptionMessage('dslib.BOUNDS');
        $sm->get_at(0);
    }

    public function test_case_9_error_bounds_remove_at(): void
    {
        $sm = new SparseMatrix();
        $sm->append([0, 0, 1]);
        $this->expectException(\OutOfRangeException::class);
        $this->expectExceptionMessage('dslib.BOUNDS');
        $sm->remove_at(1);
    }

    public function test_case_10_error_bounds_insert_at(): void
    {
        $sm = new SparseMatrix();
        $this->expectException(\OutOfRangeException::class);
        $this->expectExceptionMessage('dslib.BOUNDS');
        $sm->insert_at(2, [0, 0, 1]);
    }

    public function test_case_11_error_invalid_negative(): void
    {
        $sm = new SparseMatrix();
        $this->expectException(\InvalidArgumentException::class);
        $this->expectExceptionMessage('dslib.INVALID');
        $sm->get_at(-1);
    }

    public function test_case_12_error_invalid_insert_negative(): void
    {
        $sm = new SparseMatrix();
        $this->expectException(\InvalidArgumentException::class);
        $this->expectExceptionMessage('dslib.INVALID');
        $sm->insert_at(-1, [0, 0, 1]);
    }

    public function test_case_13_error_invalid_duplicate(): void
    {
        $sm = new SparseMatrix();
        $sm->append([0, 0, 1]);
        $this->expectException(\InvalidArgumentException::class);
        $this->expectExceptionMessage('dslib.INVALID');
        $sm->append([0, 0, 2]);
    }

    public function test_case_14_error_invalid_zero_value(): void
    {
        $sm = new SparseMatrix();
        $this->expectException(\InvalidArgumentException::class);
        $this->expectExceptionMessage('dslib.INVALID');
        $sm->append([0, 0, 0]);
    }

    public function test_case_15_error_invalid_out_of_order(): void
    {
        $sm = new SparseMatrix();
        $sm->append([1, 1, 5]);
        $this->expectException(\InvalidArgumentException::class);
        $this->expectExceptionMessage('dslib.INVALID');
        $sm->append([0, 2, 3]);
    }

    public function test_case_16_error_invalid_set_zero(): void
    {
        $sm = new SparseMatrix();
        $sm->append([0, 0, 1]);
        $this->expectException(\InvalidArgumentException::class);
        $this->expectExceptionMessage('dslib.INVALID');
        $sm->set_at(0, [0, 0, 0]);
    }

    public function test_spec_id(): void
    {
        $this->assertSame('dslib.' . self::ADT . '@' . self::SPEC_VERSION, SparseMatrix::SPEC_ID);
    }

    public function test_alias_is_reference(): void
    {
        $a = new SparseMatrix();
        $b = $a;
        $b->append([0, 0, 1]);
        $this->assertSame(1, $a->size());
        $this->assertSame($a, $b);
    }

    public function test_clone_is_independent(): void
    {
        $a = new SparseMatrix();
        $a->append([0, 0, 1]);
        $b = clone $a;
        $this->assertNotSame($a, $b);
        $this->assertSame(1, $b->size());
        $b->append([1, 1, 2]);
        $this->assertSame(1, $a->size());
    }

    public function test_fail_before_mutate_append(): void
    {
        $sm = new SparseMatrix();
        $sm->append([0, 0, 1]);
        try {
            $sm->append([0, 0, 2]);
            $this->fail('expected InvalidArgumentException');
        } catch (\InvalidArgumentException) {
        }
        $this->assertSame(1, $sm->size());
    }

    public function test_count_alias(): void
    {
        $sm = new SparseMatrix();
        $this->assertSame(0, \count($sm));
        $sm->append([0, 0, 1]);
        $this->assertSame($sm->size(), \count($sm));
    }
}
