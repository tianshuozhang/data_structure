<?php

declare(strict_types=1);

/**
 * 矩阵 runner 测试：十六结构各跑一份矩阵 + 对账/error 方向性自检。
 *
 * 覆盖（PHP 车道 M1-M6 DOD，对齐 python/tests/test_matrix_runner.py）：
 *   - 十六矩阵全跑通：stack / seqlist / linklist / doublylinklist / queue / deque
 *     / string / sparsematrix / glist / unionfind / trie / graph / hash / skiplist
 *     / bloomfilter / sorting
 *     （spec/tests/<adt>.json 逐 case：普通 case 的 out 逐位比对 + error case 的
 *     "dslib.<CODE>" 消息断言 + assert_size/assert_items 保留词）；
 *   - 对账自检：矩阵 spec_version ↔ 实现 SPEC_ID 一致（FORMAT.md §5，方向性——
 *     错位版本必须抛错而不是静默通过）；
 *   - error 方向性自检：error case 必须真的抛错（不抛 → 失败；消息不含
 *     "dslib.<CODE>" → 失败）——区分「真的抛了错」与「返回值碰巧等于预期」
 *     （FORMAT.md §4）；
 *   - JSON 解析器自检：白名单类型 + 浮点词法拒绝 + PHP 松散比较（0 == null /
 *     "" == null / true == "x"）类型敏感比对陷阱。
 */

namespace DsLib\Tests;

use DsLib\Json;
use DsLib\JsonParser;
use DsLib\MatrixRunner;
use DsLib\MatrixRunnerError;
use PHPUnit\Framework\TestCase;

/** 全部十六矩阵名（= spec/tests/<adt>.json 主名，与注册表键一致）。 */
final class MatrixRunnerTest extends TestCase
{
    private const M1_ADTS = ['stack', 'seqlist', 'linklist', 'doublylinklist', 'queue', 'deque'];
    private const M2_ADTS = ['string', 'sparsematrix', 'glist'];
    private const M3_ADTS = ['unionfind', 'trie'];
    private const M4_ADTS = ['graph'];
    private const M5_ADTS = ['hash', 'skiplist', 'bloomfilter'];
    private const M6_ADTS = ['sorting'];
    private const ALL_ADTS = [
        ...self::M1_ADTS,
        ...self::M2_ADTS,
        ...self::M3_ADTS,
        ...self::M4_ADTS,
        ...self::M5_ADTS,
        ...self::M6_ADTS,
    ];

    public function test_matrix_passes(): void
    {
        /** 逐矩阵：对账 + 全部 case（普通 out 比对 + error 断言 + 保留词）通过（失败清单为空）。 */
        foreach (self::ALL_ADTS as $adt) {
            $failures = MatrixRunner::run($adt);
            $this->assertSame([], $failures, "[matrix {$adt}] failures:\n" . \implode("\n", $failures));
        }
    }

    public function test_all_adts_registered(): void
    {
        /** 注册表完备性：十六结构全部注册（少注册 = 该矩阵测试静默缺失）。 */
        $registered = MatrixRunner::registeredAdts();
        foreach (self::ALL_ADTS as $adt) {
            $this->assertContains($adt, $registered);
        }
    }

    public function test_unregistered_adt_reports_failure(): void
    {
        /** 未注册 adt → 失败明细非空（不抛出——失败走返回值通道）。 */
        $failures = MatrixRunner::run('no_such_adt');
        $this->assertNotSame([], $failures);
        $this->assertStringContainsString('no registered PHP implementation', $failures[0]);
    }

    // ---- 对账自检（FORMAT.md §5）：错位版本必须抛错（方向性） ----

    public function test_version_mismatch_fails_closed(): void
    {
        /** spec_version 错位 → checkSpecVersion 抛错（对账失败即 CI 失败）。 */
        $root = MatrixRunner::loadMatrix('stack');
        // 篡改 spec_version 为错位值（实现声明 @1）：重放根对象成员为错位副本。
        $members = [];
        foreach ($root->obj_v as [$k, $v]) {
            $members[] = [$k, $k === 'spec_version' ? Json::integer(2) : $v];
        }
        $tampered = Json::object_($members);
        $factory = MatrixRunner::sessionFactory('stack');
        $this->expectException(MatrixRunnerError::class);
        $this->expectExceptionMessage('does not match implementation SPEC_ID');
        MatrixRunner::checkSpecVersion($tampered, $factory(), 'stack');
    }

    // ---- error 方向性自检（FORMAT.md §4）：error case 必须真的抛携带码的错 ----

    public function test_error_case_passes_when_code_matches(): void
    {
        /** 正向：真实 error case（EMPTY）通过——失败清单为空（六矩阵已覆盖，单元级复核）。 */
        $case = self::makeCase([self::op('pop')], error: Json::string('EMPTY'));
        $failures = [];
        self::runCaseIn($case, 0, $failures);
        $this->assertSame([], $failures);
    }

    public function test_no_exception_fails_directionality(): void
    {
        /** error case 不抛错 → 失败（「expected error ... but no exception was thrown」）。 */
        $case = self::makeCase([self::op('push', Json::integer(1)), self::op('pop')], error: Json::string('EMPTY'));
        $failures = [];
        self::runCaseIn($case, 0, $failures);
        $this->assertCount(1, $failures);
        $this->assertStringContainsString('but no exception was thrown', $failures[0]);
    }

    public function test_wrong_code_fails_directionality(): void
    {
        /** 抛错但消息不含 "dslib.<CODE>" → 失败（码必须精确匹配）。 */
        $case = self::makeCase([self::op('pop')], error: Json::string('BOUNDS'));
        $failures = [];
        self::runCaseIn($case, 0, $failures);
        $this->assertCount(1, $failures);
        $this->assertStringContainsString('expected exception carrying "dslib.BOUNDS"', $failures[0]);
    }

    // ---- JSON 解析器自检：白名单类型 + 浮点拒绝（解析器即规范） ----

    public function test_whitelist_types_roundtrip(): void
    {
        /** 白名单 6 类（null/bool/int/str/arr/obj）全部可解析，载荷无损。 */
        $root = (new JsonParser('{"a":1,"b":[true,false,null,"x",[-2,3]]}'))->parse();
        $this->assertSame('obj', $root->kind);
        $a = Json::find($root, 'a');
        $b = Json::find($root, 'b');
        $this->assertNotNull($a);
        $this->assertNotNull($b);
        $this->assertSame('int', $a->kind);
        $this->assertSame(1, $a->int_v);
        $this->assertSame('arr', $b->kind);
        $this->assertSame(
            ['bool', 'bool', 'null', 'str', 'arr'],
            \array_map(static fn (Json $e): string => $e->kind, $b->arr_v)
        );
        $this->assertSame(-2, $b->arr_v[4]->arr_v[0]->int_v);  // 负整数
    }

    public function test_float_rejected_at_lexer(): void
    {
        /** 浮点在词法层直接拒绝（FORMAT.md §2 禁止项）。 */
        foreach (['[1.5]', '[1e3]', '[1E3]'] as $text) {
            try {
                (new JsonParser($text))->parse();
                $this->fail("expected floating-point rejection for {$text}");
            } catch (MatrixRunnerError $e) {
                $this->assertStringContainsString('floating-point', $e->getMessage());
            }
        }
    }

    public function test_trailing_characters_rejected(): void
    {
        /** 值尾部多余字符拒绝。 */
        $this->expectException(MatrixRunnerError::class);
        $this->expectExceptionMessage('trailing characters');
        (new JsonParser('{} {}'))->parse();
    }

    public function test_unsupported_escape_rejected(): void
    {
        /** \u 转义按白名单思维直接拒绝。 */
        $this->expectException(MatrixRunnerError::class);
        $this->expectExceptionMessage('unsupported escape');
        (new JsonParser('["\u0041"]'))->parse();
    }

    // ---- 类型敏感比对自检（PHP 松散比较的坑——DOD 重点自查项） ----

    public function test_bool_int_never_equal(): void
    {
        /** bool 与 int 恒不等（kind 门）：PHP 的 true == 1 坑被 kind 门切断。 */
        $this->assertFalse(Json::same(Json::boolean(true), Json::integer(1)));
        $this->assertFalse(Json::same(Json::boolean(false), Json::integer(0)));
        $this->assertTrue(Json::same(Json::boolean(true), Json::boolean(true)));
        $this->assertTrue(Json::same(Json::integer(1), Json::integer(1)));
    }

    public function test_null_vs_zero_never_equal(): void
    {
        /** null 与 0 恒不等（PHP 的 0 == null 坑被 kind 门切断；"" == null 同理）。 */
        $this->assertFalse(Json::same(Json::nullValue(), Json::integer(0)));
        $this->assertFalse(Json::same(Json::nullValue(), Json::string('')));
        $this->assertTrue(Json::same(Json::nullValue(), Json::nullValue()));
    }

    public function test_str_vs_number_never_equal(): void
    {
        /** 字符串与数字恒不等（kind 门；PHP 8 前 "1" == 1 松散坑同样被切断）。 */
        $this->assertFalse(Json::same(Json::string('1'), Json::integer(1)));
        $this->assertTrue(Json::same(Json::string('1'), Json::string('1')));
    }

    public function test_nested_array_type_sensitivity(): void
    {
        /** 嵌套数组的类型敏感递归：[true] != [1]。 */
        $a = Json::array_([Json::boolean(true)]);
        $b = Json::array_([Json::integer(1)]);
        $this->assertFalse(Json::same($a, $b));
    }

    // ---- 测试辅助（构造 case 的 Json 形态；走 runCase 私有入口的反射封装） ----

    /** 一条 op 的 Json 形态：[方法名, 参数...]。 */
    private static function op(string $method, Json ...$args): Json
    {
        return Json::array_([Json::string($method), ...$args]);
    }

    /** 单个 case 的 Json 对象形态（ops 必填；error 与 out 互斥，FORMAT.md §3）。 */
    private static function makeCase(array $ops, ?array $out = null, ?Json $error = null): Json
    {
        $members = [['ops', Json::array_($ops)]];
        if ($error !== null) {
            $members[] = ['error', $error];
        } elseif ($out !== null) {
            $members[] = ['out', Json::array_($out)];
        }

        return Json::object_($members);
    }

    /** 对单 case 执行 runCase（公开入口，单元级方向性自检用；矩阵级已由 run() 覆盖）。 */
    private static function runCaseIn(Json $case, int $caseIndex, array &$failures): void
    {
        $factory = MatrixRunner::sessionFactory('stack');
        MatrixRunner::runCase($case, $factory, $caseIndex, $failures);
    }
}
