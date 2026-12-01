<?php

declare(strict_types=1);

/**
 * dslib.bootstrap — 脚手架占位：断言 autoloader 可用且 VERSION 常量存在。
 *
 * lang-bootstrap 阶段的恒真占位（对齐 python/tests/test_placeholder.py），
 * M1 六结构实现落地后由 tests/ 下真实测试类取代。
 */

namespace DsLib;

final class Bootstrap
{
    public const VERSION = '0.0.1';

    public static function ready(): bool
    {
        return true;
    }
}
