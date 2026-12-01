<?php

declare(strict_types=1);

/**
 * sorting 测试：spec/tests/sorting.json 矩阵逐 case 转写 + 契约附加用例。
 *
 * 覆盖（契约 spec/algorithms/sorting.md §7）：
 *   - 矩阵 case 1~13：空数组/单元素/已序/逆序/乱序/重复值/负值/大数组；
 *   - 本结构无 error 用例（纯函数不抛错，§4）；
 *   - SPEC_ID 对账（开发文档 §3.4）；
 *   - 纯函数不变量（不修改输入数组，契约 §2 不变量 3）；
 *   - 元素守恒不变量（契约 §2 不变量 2）；
 *   - 有序性不变量（契约 §2 不变量 1）。
 */

namespace DsLib\Tests;

use DsLib\Sorting;
use PHPUnit\Framework\TestCase;

/** 矩阵文件头对账（spec/tests/sorting.json：{"adt":"sorting","spec_version":1}）。 */
final class SortingTest extends TestCase
{
    private const ADT = 'sorting';
    private const SPEC_VERSION = 1;

    public function test_case_1_empty(): void
    {
        $this->assertSame([], Sorting::sort([]));
    }

    public function test_case_2_single_element(): void
    {
        $this->assertSame([42], Sorting::sort([42]));
    }

    public function test_case_3_already_sorted(): void
    {
        $this->assertSame([1, 2, 3, 4, 5], Sorting::sort([1, 2, 3, 4, 5]));
    }

    public function test_case_4_reverse_order(): void
    {
        $this->assertSame([1, 2, 3, 4, 5], Sorting::sort([5, 4, 3, 2, 1]));
    }

    public function test_case_5_random_with_duplicates(): void
    {
        $this->assertSame([1, 1, 2, 3, 4, 5, 6, 9], Sorting::sort([3, 1, 4, 1, 5, 9, 2, 6]));
    }

    public function test_case_6_all_duplicates(): void
    {
        $this->assertSame([1, 1, 2, 2, 3, 3], Sorting::sort([3, 3, 1, 1, 2, 2]));
    }

    public function test_case_7_negative_values(): void
    {
        $this->assertSame([-3, -1, 0, 1, 2], Sorting::sort([-3, 1, -1, 0, 2]));
    }

    public function test_case_8_large_array(): void
    {
        $this->assertSame(
            [0, 1, 2, 3, 4, 5, 6, 7, 8, 9],
            Sorting::sort([7, 2, 9, 4, 3, 8, 1, 6, 5, 0])
        );
    }

    public function test_case_9_mixed_positive_negative(): void
    {
        $this->assertSame([-10, -5, 0, 5, 10], Sorting::sort([10, -10, 5, -5, 0]));
    }

    public function test_case_10_single_one(): void
    {
        $this->assertSame([1], Sorting::sort([1]));
    }

    public function test_case_11_all_same(): void
    {
        $this->assertSame([8, 8, 8, 8], Sorting::sort([8, 8, 8, 8]));
    }

    public function test_case_12_two_elements(): void
    {
        $this->assertSame([1, 2], Sorting::sort([2, 1]));
    }

    public function test_case_13_large_range(): void
    {
        $this->assertSame([-25, 0, 25, 50, 75, 100], Sorting::sort([100, 50, 25, 75, 0, -25]));
    }

    public function test_spec_id(): void
    {
        $this->assertSame('dslib.' . self::ADT . '@' . self::SPEC_VERSION, Sorting::SPEC_ID);
    }

    public function test_pure_function_does_not_mutate_input(): void
    {
        $original = [3, 1, 4, 1, 5, 9, 2, 6];
        $snapshot = $original;
        Sorting::sort($original);
        $this->assertSame($snapshot, $original);
    }

    public function test_element_conservation(): void
    {
        $arrays = [
            [3, 1, 4, 1, 5, 9, 2, 6],
            [5, 4, 3, 2, 1],
            [-3, 1, -1, 0, 2],
            [8, 8, 8, 8],
            [],
        ];
        foreach ($arrays as $arr) {
            $result = Sorting::sort($arr);
            $sorted = $arr;
            \sort($sorted);
            $this->assertSame($sorted, $result, 'multiset mismatch');
            $this->assertSame(\count($arr), \count($result), 'length mismatch');
        }
    }

    public function test_ascending_order(): void
    {
        $arrays = [
            [3, 1, 4, 1, 5, 9, 2, 6],
            [5, 4, 3, 2, 1],
            [-3, 1, -1, 0, 2],
            [100, 50, 25, 75, 0, -25],
        ];
        foreach ($arrays as $arr) {
            $result = Sorting::sort($arr);
            for ($i = 1; $i < \count($result); ++$i) {
                $this->assertLessThanOrEqual($result[$i - 1], $result[$i], 'not ascending');
            }
        }
    }

    public function test_boundary_cases(): void
    {
        $this->assertSame([], Sorting::sort([]));
        $this->assertSame([42], Sorting::sort([42]));
    }

    public function test_not_instantiable(): void
    {
        $reflection = new \ReflectionClass(Sorting::class);
        $this->assertFalse($reflection->isInstantiable(), 'Sorting should not be instantiable');
    }
}
