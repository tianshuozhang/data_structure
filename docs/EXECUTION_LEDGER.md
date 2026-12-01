# EXECUTION_LEDGER — 执行状态注册表（唯一进度事实源）

> 依据《开发文档.md》§16。状态：todo / doing / done / blocked / dropped。
> DOD 核对时间填 YYYY-MM-DD。编排循环：取拓扑序最前的 todo → 生成任务单 → 派发 → DOD 验收 → 回写本表。

## 使用说明

- **2026-12-01 三语言收缩（重新编排）**：语言范围收缩为 C++/Python/R。原五语言编排作废（Ruby/PHP 全部 WP 标 dropped；Ruby 历史交付保留于 git 历史 tag v0.3.0）。本注册表按三语言重新编排，历史 WP 记录见 git 历史。
- 语言推进顺序（开发文档 §9）：**C++（定契约+参考实现）→ Python → R**。
- blocked 必须写原因与处置。

## 当前已交付基线（收缩时点盘点，全部验收 done）

| 范围 | 内容 | 状态 |
|---|---|---|
| spec 体系 | 00-naming、errors.json、FORMAT.md + M1 六结构契约/矩阵 + M2 三结构契约/矩阵 | done |
| C++ M1 | 六实现 + 单测 + 矩阵 runner（六注册）+ examples + benchmarks + README | done |
| C++ M2 | Str/SparseMatrix/GList 三实现 + 单测 + runner 三注册 | done |
| R M1 | R6 六类 + testthat + R 矩阵 runner（六注册） | done |
| R M2 | R6 三类 + testthat + runner 三注册 | done |
| Python M1 | 六模块（Generic + ClassVar SPEC_ID + mypy strict 目标）+ 113 测试 | done（验收 2026-12-01） |
| Python 脚手架 | pyproject + src layout + CI | done |
| CI | cpp.yml / r.yml / python.yml（ruby.yml 已删） | done |

## 三语言重新编排的工作包

| WP_ID | 类型 | 目标 | 依赖 | 状态 | 产物路径 | DOD 核对时间 |
|---|---|---|---|---|---|---|
| WP-T1 | runner | Python 矩阵 runner（六 M1 结构注册，对齐 C++/R 版行为） | Python M1 done | doing | python/src/dslib/matrix_runner.py + python/tests/test_matrix_runner.py | |
| WP-T2 | lang-impl | Python M2 三结构（Str/SparseMatrix/GList）+ runner 注册 | WP-T1 | todo | python/src/dslib/{str,sparsematrix,glist}.py + 测试 | |
| WP-T3 | docs | python/README 使用文档补全（根 README 已三语言化重写） | WP-T2 | todo | python/README.md | |
| WP-T4 | spec | M3 树族契约+矩阵（二叉树/BST/AVL/红黑树/堆/哈夫曼/并查集/Trie——体量大，拆多批派发） | spec 体系 done | doing | spec/containers/ + spec/tests/ | T4a 首批（binarytree/bst/heap）已派发；AVL/红黑树/哈夫曼/并查集/Trie 为后续批次 |
| WP-T5+ | cpp-impl→Python→R | M3 各结构五链（每个结构：cpp-impl+runner 注册 → Python → R） | WP-T4 各契约 | todo | — | M3 逐结构展开登记 |
| WP-M6 | spec+impl | M4 图 / M5 查找 / M6 排序（含词表提案：KMP 入口等） | M3 完成 | todo | — | 后续展开 |

### dropped（三语言收缩，不再执行）

| 原 WP | 原内容 | 处置 |
|---|---|---|
| WP-RB1/RB-RUN 等 Ruby 全部 | Ruby M1（已交付）/M2（半程） | 移出范围；git tag v0.3.0 存档 |
| WP-PH0 及 PHP 全部 | PHP 脚手架+实现 | 移出范围；从未启动 |
| WP-M2-RB | Ruby M2 三结构 | 移出范围（会话中断时已停止） |

## blocked 记录

（无）
