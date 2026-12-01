<?php

declare(strict_types=1);

/**
 * queue 测试：spec/tests/queue.json 矩阵逐 case 转写 + 契约附加用例。
 *
 * 覆盖（契约 queue.md §7）：
 *   - 矩阵 case 1~5：enqueue/dequeue/front 逐步教学（体现 FIFO 次序）；
 *   - 矩阵 error case 6~9："error":"EMPTY"×4（dequeue on empty、front on empty、
 *     clear 后 front、二次 dequeue）；
 *   - SPEC_ID 对账（开发文档 §3.4）；
 *   - 引用语义（契约 §3 PHP 条目：别名/clone）；
 *   - fail-before-mutate（契约 §2 不变量 4）。
 */

namespace DsLib\Tests;

use DsLib\Queue;
use PHPUnit\Framework\TestCase;

/** 矩阵文件头对账（spec/tests/queue.json：{"adt":"queue","spec_version":1}）。 */
final class QueueTest extends TestCase
{
    private const ADT = 'queue';
    private const SPEC_VERSION = 1;

    public function test_case_1_basic_lifecycle(): void
    {
        /** case 1：empty→enqueue→size→enqueue→items→front→dequeue→assert→dequeue→empty。 */
        $q = new Queue();
        $this->assertTrue($q->empty());
        $q->enqueue(1);
        $this->assertSame(1, $q->size());
        $q->enqueue(2);
        $this->assertSame([1, 2], \iterator_to_array($q));  // assert_items：队头→队尾
        $this->assertSame(1, $q->front());
        $this->assertSame(1, $q->dequeue());
        $this->assertSame(1, $q->size());
        $this->assertSame([2], \iterator_to_array($q));
        $this->assertSame(2, $q->dequeue());
        $this->assertTrue($q->empty());
    }

    public function test_case_2_fifo_order(): void
    {
        /** case 2：三次入队按 FIFO 次序出队（10→20→30）。 */
        $q = new Queue();
        $q->enqueue(10);
        $q->enqueue(20);
        $q->enqueue(30);
        $this->assertSame(3, $q->size());
        $this->assertSame([10, 20, 30], \iterator_to_array($q));
        $this->assertSame(10, $q->front());
        $this->assertSame(10, $q->dequeue());
        $this->assertSame(20, $q->dequeue());
        $this->assertSame(30, $q->dequeue());
        $this->assertSame(0, $q->size());
    }

    public function test_case_3_interleaved(): void
    {
        /** case 3：入队/出队交替。 */
        $q = new Queue();
        $q->enqueue(1);
        $this->assertSame(1, $q->dequeue());
        $q->enqueue(2);
        $q->enqueue(3);
        $this->assertSame(2, $q->dequeue());
        $this->assertSame(3, $q->front());
        $this->assertSame([3], \iterator_to_array($q));
        $this->assertSame(1, $q->size());
    }

    public function test_case_4_string_elements(): void
    {
        /** case 4：字符串元素（元素类型泛化）。 */
        $q = new Queue();
        $q->enqueue('a');
        $q->enqueue('b');
        $this->assertSame(['a', 'b'], \iterator_to_array($q));
        $this->assertSame('a', $q->front());
        $this->assertSame('a', $q->dequeue());
        $this->assertSame(1, $q->size());
    }

    public function test_case_5_clear(): void
    {
        /** case 5：clear 后 size==0 且 empty 为真。 */
        $q = new Queue();
        $q->enqueue(3);
        $q->enqueue(4);
        $q->clear();
        $this->assertSame(0, $q->size());
        $this->assertTrue($q->empty());
    }

    public function test_error_empty_cases(): void
    {
        /** error case 6~9：EMPTY×4（dequeue on empty / front on empty / clear 后
         * front / 二次 dequeue），异常类型与消息码逐个断言。 */
        $q1 = new Queue();
        try {
            $q1->dequeue();
            $this->fail('expected dslib.EMPTY');
        } catch (\OutOfRangeException $ex) {
            $this->assertStringContainsString('dslib.EMPTY', $ex->getMessage());
        }

        $q2 = new Queue();
        try {
            $q2->front();
            $this->fail('expected dslib.EMPTY');
        } catch (\OutOfRangeException $ex) {
            $this->assertStringContainsString('dslib.EMPTY', $ex->getMessage());
        }

        $q3 = new Queue();
        $q3->enqueue(7);
        $q3->clear();
        try {
            $q3->front();
            $this->fail('expected dslib.EMPTY');
        } catch (\OutOfRangeException $ex) {
            $this->assertStringContainsString('dslib.EMPTY', $ex->getMessage());
        }

        $q4 = new Queue();
        $q4->enqueue(5);
        $this->assertSame(5, $q4->dequeue());
        try {
            $q4->dequeue();
            $this->fail('expected dslib.EMPTY');
        } catch (\OutOfRangeException $ex) {
            $this->assertStringContainsString('dslib.EMPTY', $ex->getMessage());
        }
    }

    public function test_spec_id(): void
    {
        /** SPEC_ID 对账（契约 §6）。 */
        $this->assertSame('dslib.' . self::ADT . '@' . self::SPEC_VERSION, Queue::SPEC_ID);
    }

    public function test_alias_and_clone(): void
    {
        /** 引用语义（契约 §3 PHP 条目）：赋值为别名；clone 为独立副本。 */
        $a = new Queue();
        $b = $a;
        $b->enqueue(1);
        $this->assertSame(1, $a->size());
        $c = clone $a;
        $c->enqueue(2);
        $this->assertSame(1, $a->size());
        $this->assertSame(2, $c->size());
        $this->assertSame([1], \iterator_to_array($a));
    }

    public function test_fail_before_mutate(): void
    {
        /** fail-before-mutate（契约 §2 不变量 4）：空队 dequeue/front 不改状态。 */
        $q = new Queue();
        foreach (['dequeue', 'front'] as $method) {
            try {
                $q->{$method}();
                $this->fail("expected dslib.EMPTY from {$method}");
            } catch (\OutOfRangeException) {
            }
        }
        $this->assertSame(0, $q->size());
        $this->assertSame([], \iterator_to_array($q));
    }
}
