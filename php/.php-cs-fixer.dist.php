<?php

declare(strict_types=1);

// php-cs-fixer 配置（开发文档 §5 PHP 条目：PHPUnit + php-cs-fixer）。
// 规则集：@PSR12 + declare_strict_types（每文件顶 declare(strict_types=1)）。
// 检查范围：src/ 与 tests/；PHP >= 8.2（与 composer.json require 下界一致）。
//
// 说明：本库公开方法名与 spec/00-naming.md 封闭词表逐字一致（get_at 等，
// 五语言同形契约 API）——@PSR12 只含格式类 fixer（不含标识符改名类），
// snake_case 公开方法名不会被 fixer 重命名；有意为之，见 php/README.md。

$finder = (new PhpCsFixer\Finder())
    ->in([__DIR__ . '/src', __DIR__ . '/tests']);

return (new PhpCsFixer\Config())
    ->setRules([
        '@PSR12' => true,
        'declare_strict_types' => true,
    ])
    ->setFinder($finder);
