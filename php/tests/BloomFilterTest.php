<?php

declare(strict_types=1);

/**
 * bloomfilter 测试：spec/tests/bloomfilter.json 矩阵逐 case 转写 + 契约附加用例。
 *
 * 覆盖（契约 bloomfilter.md §7）：
 *   - 矩阵 case 1~7：空构造/单元素/多元素/幂等 insert/clear（无 error 用例）；
 *   - SPEC_ID 对账（开发文档 §3.4）；
 *   - 引用语义（契约 §3 PHP 条目）；
 *   - 无假阴性保证（契约 §2 不变量 1）；
 *   - 幂等置位（契约 §2 不变量 2）。
 */

namespace DsLib\Tests;

use DsLib\BloomFilter;
use PHPUnit\Framework\TestCase;

/** 矩阵文件头对账（spec/tests/bloomfilter.json：{"adt":"bloomfilter","spec_version":1}）。 */
final class BloomFilterTest extends TestCase
{
    private const ADT = 'bloomfilter';
    private const SPEC_VERSION = 1;

    public function test_case_1_empty(): void
    {
        $bf = new BloomFilter();
        $this->assertSame(0, $bf->size());
        $this->assertTrue($bf->empty());
        $this->assertFalse($bf->contains(7));
    }

    public function test_case_2_single_insert(): void
    {
        $bf = new BloomFilter();
        $bf->insert(5);
        $this->assertSame(1, $bf->size());
        $this->assertTrue($bf->contains(5));
        $this->assertFalse($bf->empty());
    }

    public function test_case_3_multi_insert(): void
    {
        $bf = new BloomFilter();
        $bf->insert(5);
        $bf->insert(3);
        $bf->insert(8);
        $bf->insert(1);
        $this->assertSame(4, $bf->size());
        $this->assertTrue($bf->contains(5));
        $this->assertTrue($bf->contains(3));
        $this->assertTrue($bf->contains(8));
        $this->assertTrue($bf->contains(1));
    }

    public function test_case_4_idempotent_insert(): void
    {
        $bf = new BloomFilter();
        $bf->insert(7);
        $bf->insert(7);
        $bf->insert(7);
        $this->assertSame(3, $bf->size());
        $this->assertTrue($bf->contains(7));
    }

    public function test_case_5_three_elements(): void
    {
        $bf = new BloomFilter();
        $bf->insert(10);
        $bf->insert(20);
        $bf->insert(30);
        $this->assertTrue($bf->contains(10));
        $this->assertTrue($bf->contains(20));
        $this->assertTrue($bf->contains(30));
    }

    public function test_case_6_clear_then_insert(): void
    {
        $bf = new BloomFilter();
        $bf->insert(5);
        $bf->insert(3);
        $bf->clear();
        $this->assertSame(0, $bf->size());
        $this->assertTrue($bf->empty());
        $bf->insert(7);
        $this->assertSame(1, $bf->size());
        $this->assertTrue($bf->contains(7));
    }

    public function test_case_7_five_elements(): void
    {
        $bf = new BloomFilter();
        $bf->insert(1);
        $bf->insert(2);
        $bf->insert(3);
        $bf->insert(4);
        $bf->insert(5);
        $this->assertSame(5, $bf->size());
        $this->assertTrue($bf->contains(1));
        $this->assertTrue($bf->contains(2));
        $this->assertTrue($bf->contains(3));
        $this->assertTrue($bf->contains(4));
        $this->assertTrue($bf->contains(5));
        $this->assertFalse($bf->empty());
    }

    public function test_spec_id(): void
    {
        $this->assertSame('dslib.' . self::ADT . '@' . self::SPEC_VERSION, BloomFilter::SPEC_ID);
    }

    public function test_alias_is_reference(): void
    {
        $a = new BloomFilter();
        $b = $a;
        $b->insert(1);
        $this->assertSame(1, $a->size());
        $this->assertSame($a, $b);
    }

    public function test_clone_is_independent(): void
    {
        $a = new BloomFilter();
        $a->insert(1);
        $a->insert(2);
        $b = clone $a;
        $this->assertNotSame($a, $b);
        $this->assertSame(2, $b->size());
        $b->insert(3);
        $this->assertSame(2, $a->size());
    }

    public function test_no_false_negative(): void
    {
        $bf = new BloomFilter();
        for ($i = 1; $i <= 20; ++$i) {
            $bf->insert($i);
        }
        for ($i = 1; $i <= 20; ++$i) {
            $this->assertTrue($bf->contains($i), "false negative for {$i}");
        }
    }

    public function test_empty_contains_always_false(): void
    {
        $bf = new BloomFilter();
        $this->assertFalse($bf->contains(0));
        $this->assertFalse($bf->contains(999));
    }

    public function test_count_alias(): void
    {
        $bf = new BloomFilter();
        $this->assertSame(0, \count($bf));
        $bf->insert(1);
        $this->assertSame($bf->size(), \count($bf));
    }
}
