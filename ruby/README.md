# dslib（Ruby 版）

教科书级数据结构库的 Ruby 实现（Gem 名 `dslib`，命名空间 `Ds`，如 `Ds::Stack`）：五语言（C++/Python/R/Ruby/PHP）共享同一 API 契约，本目录是其 Ruby 端。

契约与规范的唯一事实源是 [`spec/`](../spec/)（命名总则 [00-naming.md](../spec/00-naming.md)、错误码映射 [errors.json](../spec/errors.json)、各 ADT 契约 `spec/containers/*.md`、测试矩阵 `spec/tests/*.json`）；开发总纲见 [docs/开发文档.md](../docs/开发文档.md)。

> 定位说明：本库面向教学（可读性优先），不追求工业性能；若需维护活跃的通用算法/结构库，可选用 [algorithms](https://rubygems.org/gems/algorithms) gem 作为替代。
