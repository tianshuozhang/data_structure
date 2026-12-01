<?php

declare(strict_types=1);

/**
 * 脚手架占位测试：断言 DsLib\Bootstrap 可用且 VERSION 常量存在。
 *
 * lang-bootstrap 阶段的恒真占位（对齐 python/tests/test_placeholder.py），
 * 首个数据结构实现落地后由 tests/ 下真实测试类取代。
 */

namespace DsLib\Tests;

use DsLib\Bootstrap;
use PHPUnit\Framework\TestCase;

final class BootstrapTest extends TestCase
{
    public function testPackageAutoloadable(): void
    {
        $this->assertTrue(Bootstrap::ready());
    }

    public function testVersionConstant(): void
    {
        $this->assertSame('0.0.1', Bootstrap::VERSION);
    }

    public function testPlaceholder(): void
    {
        $this->assertTrue(true);
    }
}
