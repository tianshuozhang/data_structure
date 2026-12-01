<?php

declare(strict_types=1);

/**
 * stack 测试：spec/tests/stack.json 矩阵逐 case 转写 + 契约附加用例。
 *
 * 覆盖（契约 stack.md §7）：
 *   - 矩阵 case 1~4：push/pop/top 正序逐步教学 + assert_size/assert_items 对账；
 *   - 矩阵 error case 5~6："error":"EMPTY"（errors.json EMPTY 码全覆盖）；
 *   - SPEC_ID 对账（开发文档 §3.4）；
 *   - 引用语义（契约 §3 PHP 条目：别名/clone）；
 *   - fail-before-mutate（契约 §2 不变量 4）；
 *   - 惯用别名（00-naming §3：非矩阵核心断言的加分用例）。
 */

namespace DsLib\Tests;

use DsLib\Stack;
use PHPUnit\Framework\TestCase;

/** 矩阵文件头对账（spec/tests/stack.json：{"adt":"stack","spec_version":1}）。 */
final class StackTest extends TestCase
{
    private const ADT = 'stack';
    private const SPEC_VERSION = 1;

    public function test_case_1_basic_lifecycle(): void
    {
        /** case 1：empty→push→size→push→items→top→pop→size/items→pop→empty。 */
        $s = new Stack();
        $this->assertTrue($s->empty());
        $s->push(1);
        $this->assertSame(1, $s->size());
        $s->push(2);
        $this->assertSame([1, 2], \iterator_to_array($s));  // assert_items：栈底→栈顶
        $this->assertSame(2, $s->top());
        $this->assertSame(2, $s->pop());
        $this->assertSame(1, $s->size());
        $this->assertSame([1], \iterator_to_array($s));
        $this->assertSame(1, $s->pop());
        $this->assertTrue($s->empty());
    }

    public function test_case_2_three_pushes_lifo(): void
    {
        /** case 2：三次压栈后 LIFO 弹出（30→20→10）。 */
        $s = new Stack();
        $s->push(10);
        $s->push(20);
        $s->push(30);
        $this->assertSame(3, $s->size());
        $this->assertSame([10, 20, 30], \iterator_to_array($s));
        $this->assertSame(30, $s->top());
        $this->assertSame(30, $s->pop());
        $this->assertSame(20, $s->pop());
        $this->assertSame(10, $s->pop());
        $this->assertSame(0, $s->size());
    }

    public function test_case_3_string_elements(): void
    {
        /** case 3：字符串元素（元素类型泛化）。 */
        $s = new Stack();
        $s->push('a');
        $s->push('b');
        $this->assertSame(['a', 'b'], \iterator_to_array($s));
        $this->assertSame('b', $s->top());
        $this->assertSame('b', $s->pop());
        $this->assertSame(1, $s->size());
    }

    public function test_case_4_clear(): void
    {
        /** case 4：clear 后 size==0 且 empty 为真。 */
        $s = new Stack();
        $s->push(3);
        $s->push(4);
        $s->clear();
        $this->assertSame(0, $s->size());
        $this->assertTrue($s->empty());
    }

    public function test_case_5_error_pop_on_empty(): void
    {
        /** case 5：空栈 pop → \OutOfRangeException，消息含 "dslib.EMPTY"。 */
        $s = new Stack();
        $this->expectException(\OutOfRangeException::class);
        $this->expectExceptionMessage('dslib.EMPTY');
        $s->pop();
    }

    public function test_case_6_error_top_after_clear(): void
    {
        /** case 6：push 后 clear 再 top → \OutOfRangeException，消息含 "dslib.EMPTY"。 */
        $s = new Stack();
        $s->push(7);
        $s->clear();
        $this->expectException(\OutOfRangeException::class);
        $this->expectExceptionMessage('dslib.EMPTY');
        $s->top();
    }

    public function test_spec_id(): void
    {
        /** SPEC_ID 对账（契约 §6：与矩阵 spec_version 一致，不一致即 CI 失败）。 */
        $this->assertSame('dslib.' . self::ADT . '@' . self::SPEC_VERSION, Stack::SPEC_ID);
    }

    public function test_alias_is_reference(): void
    {
        /** 引用语义（契约 §3 PHP 条目）：$b = $a 为别名，对 $b 的操作对 $a 可见。 */
        $a = new Stack();
        $b = $a;
        $b->push(1);
        $this->assertSame(1, $a->size());
        $this->assertSame(1, $a->top());
        $this->assertSame($a, $b);
    }

    public function test_clone_is_independent(): void
    {
        /** clone 得独立副本（契约 §3 PHP 条目）：互不影响。 */
        $a = new Stack();
        $a->push(1);
        $a->push(2);
        $b = clone $a;
        $this->assertNotSame($a, $b);
        $this->assertSame(2, $b->size());
        $this->assertSame([1, 2], \iterator_to_array($b));
        $b->push(3);
        $this->assertSame(2, $a->size());
        $this->assertSame(2, $a->top());
        $a->pop();
        $this->assertSame(3, $b->size());
    }

    public function test_pop_on_empty_keeps_state(): void
    {
        /** fail-before-mutate（契约 §2 不变量 4）：抛错路径下 size 与元素序列不变。 */
        $s = new Stack();
        try {
            $s->pop();
            $this->fail('expected OutOfRangeException');
        } catch (\OutOfRangeException) {
        }
        $this->assertSame(0, $s->size());
        $this->assertSame([], \iterator_to_array($s));
    }

    public function test_top_on_empty_keeps_state(): void
    {
        $s = new Stack();
        try {
            $s->top();
            $this->fail('expected OutOfRangeException');
        } catch (\OutOfRangeException) {
        }
        $this->assertSame(0, $s->size());
        $this->assertSame([], \iterator_to_array($s));
    }

    public function test_count_alias(): void
    {
        /** 惯用别名：count($s) == $s->size()（\Countable，非矩阵规范方法）。 */
        $s = new Stack();
        $this->assertSame(0, \count($s));
        $s->push(1);
        $this->assertSame($s->size(), \count($s));
    }

    public function test_iter_readonly_bottom_to_top(): void
    {
        /** getIterator 按规范顺序（栈底→栈顶）只读产出，不暴露可变内部状态。 */
        $s = new Stack();
        $s->push(1);
        $s->push(2);
        $s->push(3);
        $this->assertSame([1, 2, 3], \iterator_to_array($s));
        $s->push(4);
        $this->assertSame(4, $s->size());  // 迭代未改变状态
    }
}
