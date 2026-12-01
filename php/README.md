# dslib（PHP 版）

教科书级数据结构库的 PHP 实现（`DsLib\` 命名空间纯 PHP）：五语言（C++/Python/R/Ruby/PHP）共享同一 API 契约，本目录是其 PHP 端（车道制重启，2026-12-01）。

契约与规范的唯一事实源是 [`spec/`](../spec/)（命名总则 [00-naming.md](../spec/00-naming.md)、错误码映射 [errors.json](../spec/errors.json)、各 ADT 契约 `spec/containers/*.md`、测试矩阵 `spec/tests/*.json`）；开发总纲见 [docs/开发文档.md](../docs/开发文档.md)。

要点：

- **公开方法名与 `spec/00-naming.md` 封闭词表逐字一致**（`get_at` / `push_front` 等，五语言同形）——有意偏离 PHP camelCase 惯例，跨语言一致性优先（开发文档 §5.5.1 第 5 条）。
- 错误码按 `spec/errors.json` PHP 列映射：`EMPTY` / `BOUNDS` / `NOT_FOUND` → `OutOfRangeException`，`INVALID` / `KEY_EXISTS` → `InvalidArgumentException`，异常消息含 `dslib.<CODE>`。
- 每文件顶 `declare(strict_types=1)`；每类携带 `SPEC_ID` 常量与矩阵对账（开发文档 §3.4）。
- 矩阵 runner：`DsLib\MatrixRunner::run_matrix('<adt>')` 读 `spec/tests/<adt>.json`（极简 JSON 解析器为教学交付物，不用 `json_decode`），向上试探定位 `spec/tests/`。

本机/CI：

```
composer install
composer test        # PHPUnit（tests/）
composer lint        # php-cs-fixer --dry-run（差异即 fail）
composer lint-fix    # php-cs-fixer 自动修复
```
