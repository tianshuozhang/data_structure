<?php

declare(strict_types=1);

/**
 * trie 测试：spec/tests/trie.json 矩阵逐 case 转写 + 契约附加用例。
 *
 * 覆盖（契约 trie.md §7）：
 *   - 矩阵 case 1~7：空构造/单字符串/乱序字典序/共享前缀/find/contains/clear；
 *   - 矩阵 error case 8~14：KEY_EXISTS×2 + NOT_FOUND×2 + INVALID×2（FORMAT.md §4 门禁）；
 *   - SPEC_ID 对账（开发文档 §3.4）；
 *   - 引用语义（契约 §3 PHP 条目）；
 *   - fail-before-mutate（契约 §2 不变量 6）。
 */

namespace DsLib\Tests;

use DsLib\Trie;
use PHPUnit\Framework\TestCase;

/** 矩阵文件头对账（spec/tests/trie.json：{"adt":"trie","spec_version":1}）。 */
final class TrieTest extends TestCase
{
    private const ADT = 'trie';
    private const SPEC_VERSION = 1;

    public function test_case_1_empty(): void
    {
        $t = new Trie();
        $this->assertSame(0, $t->size());
        $this->assertSame([], $t->items());
        $this->assertTrue($t->empty());
    }

    public function test_case_2_single_insert(): void
    {
        $t = new Trie();
        $t->insert('cat');
        $this->assertSame(1, $t->size());
        $this->assertSame(['cat'], $t->items());
        $this->assertSame('cat', $t->find('cat'));
        $this->assertTrue($t->contains('cat'));
        $this->assertFalse($t->contains('car'));
        $this->assertFalse($t->empty());
    }

    public function test_case_3_lexicographic_order(): void
    {
        $t = new Trie();
        $t->insert('dog');
        $t->insert('apple');
        $t->insert('banana');
        $this->assertSame(3, $t->size());
        $this->assertSame(['apple', 'banana', 'dog'], $t->items());
        $this->assertSame('apple', $t->find('apple'));
        $this->assertSame('banana', $t->find('banana'));
        $this->assertSame('dog', $t->find('dog'));
        $this->assertTrue($t->contains('apple'));
        $this->assertFalse($t->contains('cat'));
    }

    public function test_case_4_shared_prefix(): void
    {
        $t = new Trie();
        $t->insert('cat');
        $t->insert('car');
        $t->insert('card');
        $this->assertSame(3, $t->size());
        $this->assertSame(['car', 'card', 'cat'], $t->items());
        $this->assertSame('car', $t->find('car'));
        $this->assertSame('card', $t->find('card'));
        $this->assertSame('cat', $t->find('cat'));
        $this->assertFalse($t->contains('ca'));
        $this->assertFalse($t->contains('cars'));
    }

    public function test_case_5_prefix_chains(): void
    {
        $t = new Trie();
        $t->insert('ab');
        $t->insert('abc');
        $t->insert('abcd');
        $t->insert('a');
        $this->assertSame(4, $t->size());
        $this->assertSame(['a', 'ab', 'abc', 'abcd'], $t->items());
        $this->assertSame('a', $t->find('a'));
        $this->assertSame('ab', $t->find('ab'));
        $this->assertSame('abc', $t->find('abc'));
        $this->assertSame('abcd', $t->find('abcd'));
        $this->assertTrue($t->contains('a'));
        $this->assertFalse($t->contains('abcde'));
    }

    public function test_case_6_contains_on_empty(): void
    {
        $t = new Trie();
        $this->assertFalse($t->contains('xyz'));
        $this->assertTrue($t->empty());
    }

    public function test_case_7_clear_then_insert(): void
    {
        $t = new Trie();
        $t->insert('cat');
        $t->insert('dog');
        $t->clear();
        $this->assertSame(0, $t->size());
        $this->assertTrue($t->empty());
        $t->insert('ant');
        $this->assertSame(1, $t->size());
        $this->assertSame(['ant'], $t->items());
        $this->assertSame('ant', $t->find('ant'));
    }

    public function test_case_8_error_key_exists(): void
    {
        $t = new Trie();
        $t->insert('cat');
        $this->expectException(\InvalidArgumentException::class);
        $this->expectExceptionMessage('dslib.KEY_EXISTS');
        $t->insert('cat');
    }

    public function test_case_9_error_key_exists_after_others(): void
    {
        $t = new Trie();
        $t->insert('cat');
        $t->insert('dog');
        $this->expectException(\InvalidArgumentException::class);
        $this->expectExceptionMessage('dslib.KEY_EXISTS');
        $t->insert('cat');
    }

    public function test_case_10_error_not_found_find(): void
    {
        $t = new Trie();
        $this->expectException(\OutOfRangeException::class);
        $this->expectExceptionMessage('dslib.NOT_FOUND');
        $t->find('cat');
    }

    public function test_case_11_error_not_found_find_missing(): void
    {
        $t = new Trie();
        $t->insert('cat');
        $t->insert('dog');
        $this->expectException(\OutOfRangeException::class);
        $this->expectExceptionMessage('dslib.NOT_FOUND');
        $t->find('bird');
    }

    public function test_case_12_error_invalid_empty_string(): void
    {
        $t = new Trie();
        $this->expectException(\InvalidArgumentException::class);
        $this->expectExceptionMessage('dslib.INVALID');
        $t->insert('');
    }

    public function test_case_13_error_invalid_find_empty(): void
    {
        $t = new Trie();
        $t->insert('cat');
        $this->expectException(\InvalidArgumentException::class);
        $this->expectExceptionMessage('dslib.INVALID');
        $t->find('');
    }

    public function test_spec_id(): void
    {
        $this->assertSame('dslib.' . self::ADT . '@' . self::SPEC_VERSION, Trie::SPEC_ID);
    }

    public function test_alias_is_reference(): void
    {
        $a = new Trie();
        $b = $a;
        $b->insert('cat');
        $this->assertSame(1, $a->size());
        $this->assertSame($a, $b);
    }

    public function test_clone_is_independent(): void
    {
        $a = new Trie();
        $a->insert('cat');
        $b = clone $a;
        $this->assertNotSame($a, $b);
        $this->assertSame(1, $b->size());
        $b->insert('dog');
        $this->assertSame(1, $a->size());
    }

    public function test_fail_before_mutate_insert(): void
    {
        $t = new Trie();
        $t->insert('cat');
        try {
            $t->insert('cat');
            $this->fail('expected InvalidArgumentException');
        } catch (\InvalidArgumentException) {
        }
        $this->assertSame(1, $t->size());
    }

    public function test_contains_non_az_returns_false(): void
    {
        $t = new Trie();
        $this->assertFalse($t->contains(''));
        $this->assertFalse($t->contains('Cat'));
        $this->assertFalse($t->contains('ca1'));
    }

    public function test_count_alias(): void
    {
        $t = new Trie();
        $this->assertSame(0, \count($t));
        $t->insert('cat');
        $this->assertSame($t->size(), \count($t));
    }
}
