<?php

declare(strict_types=1);

/**
 * deque 测试：spec/tests/deque.json 矩阵逐 case 转写 + 契约附加用例。
 *
 * 覆盖（契约 deque.md §7）：
 *   - 矩阵 case 1~4：双端交替操作（push_front/push_back 混合、pop_front/pop_back
 *     混合）的逐步教学；
 *   - 矩阵 error case 5~7："error":"EMPTY"×3（front 端与 back 端各覆盖，契约 §7
 *     要求 ≥2 条）；
 *   - SPEC_ID 对账（开发文档 §3.4）；
 *   - 引用语义（契约 §3 PHP 条目：别名/clone）；
 *   - fail-before-mutate（契约 §2 不变量 4）；
 *   - 两端观测用「push 后立即 pop」观测法（契约 §4 边界裁定：本版不提供
 *     front/back 只读观测方法）。
 */

namespace DsLib\Tests;

use DsLib\Deque;
use PHPUnit\Framework\TestCase;

/** 矩阵文件头对账（spec/tests/deque.json：{"adt":"deque","spec_version":1}）。 */
final class DequeTest extends TestCase
{
    private const ADT = 'deque';
    private const SPEC_VERSION = 1;

    public function test_case_1_basic_both_ends(): void
    {
        /** case 1：push_back×2→push_front→size/items→pop_front→size→pop_back→items。 */
        $d = new Deque();
        $d->push_back(1);
        $d->push_back(2);
        $d->push_front(0);
        $this->assertSame(3, $d->size());
        $this->assertSame([0, 1, 2], \iterator_to_array($d));  // assert_items：头→尾
        $this->assertSame(0, $d->pop_front());
        $this->assertSame(2, $d->size());
        $this->assertSame(2, $d->pop_back());
        $this->assertSame([1], \iterator_to_array($d));
    }

    public function test_case_2_interleaved_both_ends(): void
    {
        /** case 2：双端混合压入/弹出直至清空。 */
        $d = new Deque();
        $d->push_front(2);
        $d->push_back(3);
        $d->push_front(1);
        $d->push_back(4);
        $this->assertSame([1, 2, 3, 4], \iterator_to_array($d));
        $this->assertSame(4, $d->pop_back());
        $this->assertSame(1, $d->pop_front());
        $this->assertSame([2, 3], \iterator_to_array($d));
        $d->push_back(5);
        $this->assertSame(2, $d->pop_front());
        $this->assertSame(5, $d->pop_back());
        $this->assertSame([3], \iterator_to_array($d));
        $d->clear();
        $this->assertTrue($d->empty());
        $this->assertSame(0, $d->size());
    }

    public function test_case_3_alternating_single(): void
    {
        /** case 3：单元素双端交替（push 后立即 pop 观测法，契约 §4 边界裁定）。 */
        $d = new Deque();
        $d->push_back(7);
        $this->assertSame(7, $d->pop_back());
        $d->push_front(8);
        $this->assertSame(8, $d->pop_front());
        $this->assertTrue($d->empty());
        $this->assertSame(0, $d->size());
    }

    public function test_case_4_drain_both_ends(): void
    {
        /** case 4：三元素双端排空（pop_front/pop_back 交替）。 */
        $d = new Deque();
        $d->push_front(1);
        $d->push_back(2);
        $d->push_front(0);
        $this->assertSame(3, $d->size());
        $this->assertFalse($d->empty());
        $this->assertSame(0, $d->pop_front());
        $this->assertSame(2, $d->pop_back());
        $this->assertSame(1, $d->pop_front());
        $this->assertSame(0, $d->size());
    }

    public function test_error_empty_front_end(): void
    {
        /** error case 5：空队列 pop_front → \OutOfRangeException，消息含 "dslib.EMPTY"。 */
        $d = new Deque();
        $this->expectException(\OutOfRangeException::class);
        $this->expectExceptionMessage('dslib.EMPTY');
        $d->pop_front();
    }

    public function test_error_empty_back_end(): void
    {
        /** error case 6：pop_back 后再 pop_back → EMPTY（back 端覆盖）。 */
        $d = new Deque();
        $d->push_back(1);
        $this->assertSame(1, $d->pop_back());
        $this->expectException(\OutOfRangeException::class);
        $this->expectExceptionMessage('dslib.EMPTY');
        $d->pop_back();
    }

    public function test_error_empty_front_after_pop(): void
    {
        /** error case 7：pop_front 后再 pop_front → EMPTY（front 端二次覆盖）。 */
        $d = new Deque();
        $d->push_front(1);
        $this->assertSame(1, $d->pop_front());
        $this->expectException(\OutOfRangeException::class);
        $this->expectExceptionMessage('dslib.EMPTY');
        $d->pop_front();
    }

    public function test_spec_id(): void
    {
        /** SPEC_ID 对账（契约 §6）。 */
        $this->assertSame('dslib.' . self::ADT . '@' . self::SPEC_VERSION, Deque::SPEC_ID);
    }

    public function test_alias_and_clone(): void
    {
        /** 引用语义（契约 §3 PHP 条目）：赋值为别名；clone 为独立副本。 */
        $a = new Deque();
        $b = $a;
        $b->push_back(1);
        $this->assertSame(1, $a->size());
        $c = clone $a;
        $c->push_back(2);
        $this->assertSame(1, $a->size());
        $this->assertSame(2, $c->size());
        $this->assertSame([1], \iterator_to_array($a));
    }

    public function test_fail_before_mutate(): void
    {
        /** fail-before-mutate（契约 §2 不变量 4）：空队列两端 pop 不改状态。 */
        $d = new Deque();
        foreach (['pop_front', 'pop_back'] as $method) {
            try {
                $d->{$method}();
                $this->fail("expected dslib.EMPTY from {$method}");
            } catch (\OutOfRangeException) {
            }
        }
        $this->assertSame(0, $d->size());
        $this->assertSame([], \iterator_to_array($d));
    }
}
