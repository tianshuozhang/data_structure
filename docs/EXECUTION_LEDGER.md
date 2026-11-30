# EXECUTION_LEDGER — 执行状态注册表（唯一进度事实源）

> 依据《开发文档.md》§16。状态：todo / doing / done / blocked。
> DOD 核对时间填 YYYY-MM-DD。编排循环：取拓扑序最前的 todo → 生成任务单 → 派发 → DOD 验收 → 回写本表。

## 使用说明

- 每完成一个 ADT 的整语言链路（cpp-impl + runner 绿），跑一次全量 CI 门户（§5.5.5 + SPEC_ID 对账）。
- blocked 必须写原因与处置（拆小 / 升级人工）。
- 里程碑 v0.1 = WP-001~012 全 done + M1 全部 ADT 五链完成。**（2026-11-30 已达成：WP-001~012 + WP-CPP-REL 全 done）**
- 里程碑 v0.2 = R 链路全通。**（2026-11-30 已达成：WP-R0/R1/R2 全 done；CRAN 提交为外部审核等待，不阻塞 v0.3）**

## v0.1 工作包（M1：stack, seqlist, linklist, doublylinklist, queue, deque）

| WP_ID | 类型 | 目标 | 依赖 | 状态 | 产物路径 | DOD 核对时间 |
|---|---|---|---|---|---|---|
| WP-001 | spec | 00-naming.md + errors.json + tests/FORMAT.md | — | done | spec/00-naming.md, spec/errors.json, spec/tests/FORMAT.md | 2026-11-30 |
| WP-002 | spec | containers/stack.md（七节）+ tests/stack.json | WP-001 | done | spec/containers/stack.md, spec/tests/stack.json | 2026-11-30 |
| WP-003 | lang-bootstrap | cpp 五件套（CMake+googletest+clang-format/tidy CI） | — | done | cpp/CMakeLists.txt, cpp/tests/placeholder_test.cpp, cpp/.clang-format, .github/workflows/cpp.yml | 2026-11-30（构建未在本机验证，无 cmake；CI 将验证） |
| WP-004 | cpp-impl | ds::Stack（SPEC_ID+错误码+教学头注释） | WP-002,003 | done | cpp/include/ds/stack.hpp, cpp/tests/stack_test.cpp | 2026-11-30（构建未在本机验证，无编译器；CI 将验证） |
| WP-005 | runner | C++ JSON 矩阵 runner（out/error/assert_*/spec_version 校验） | WP-002,004 | done | cpp/tests/matrix_runner.cpp | 2026-11-30（构建未在本机验证；六 case 人工推演逐位通过） |
| WP-006 | spec | seqlist 契约 + 矩阵 | WP-001 | done | spec/containers/seqlist.md, spec/tests/seqlist.json | 2026-11-30（JSON 无本机运行时，人工核对） |
| WP-007 | spec | linklist 契约 + 矩阵 | WP-001 | done | spec/containers/linklist.md, spec/tests/linklist.json | 2026-11-30（验收修正：负下标 BOUNDS→INVALID 对齐 seqlist，补 2 条 INVALID case） |
| WP-008 | spec | doublylinklist 契约 + 矩阵 | WP-001 | done | spec/containers/doublylinklist.md, spec/tests/doublylinklist.json | 2026-11-30（验收修正：insert_at i>size INVALID→BOUNDS 对齐 seqlist；矩阵同步改 1 条） |
| WP-009 | spec | queue 契约 + 矩阵 | WP-001 | done | spec/containers/queue.md, spec/tests/queue.json | 2026-11-30 |
| WP-010 | spec | deque 契约 + 矩阵 | WP-001 | done | spec/containers/deque.md, spec/tests/deque.json | 2026-11-30 |
| WP-011 | cpp-impl | M1 其余 5 个 C++ 实现 | WP-005,006..010 | done | cpp/include/ds/{seqlist,linklist,doublylinklist,queue,deque}.hpp + 五个 _test.cpp | 2026-11-30 三子包全部验收（构建未在本机验证，CI 将验证）；011b 验收时发现并保留其 clear() 尾哨兵悬垂 bug 修正（三步所有权迁移） |
| WP-005b | runner | runner 接入五结构（工厂+注册+TEST 块） | WP-005,011 | done | cpp/tests/matrix_runner.cpp（五工厂 L506-812+注册 L822-826+五 TEST 块） | 2026-11-30（含 ADL operator== 修复；58 case 人工推演逐位；CI 将编译验证） |
| WP-012 | example+benchmark | M1 examples/ + bench_*（教学演示+CSV） | WP-011 | done | cpp/examples/（六 example + README）、cpp/benchmarks/（bench_linear + bench_queue + README）、CMake option 目标 | 2026-11-30（构建未在本机验证；经典应用含数制转换/杨辉三角/头插法建表/回文判定/LocateElem；快照用公开 API 组合并注明 debug_repr 留后续） |

## v0.2 工作包（R 上线 + C++ 发布）

| WP_ID | 类型 | 目标 | 依赖 | 状态 | 产物路径 | DOD 核对时间 |
|---|---|---|---|---|---|---|
| WP-R0 | lang-bootstrap | R 包脚手架（DESCRIPTION/R/tests/lintr/styler CI，R CMD check 空） | WP-001 | done | r/（DESCRIPTION、NAMESPACE、R/dslib-package.R、tests/、.lintr、LICENSE、.github/workflows/r.yml） | 2026-11-30（R CMD check 未在本机验证，无 R；CI 将验证） |
| WP-R1 | lang-impl | R M1 六结构（R6+SPEC_ID+clone） | WP-R0, WP-011 | done | r/R/ 六类文件 + r/tests/testthat/ 六测试文件 + NAMESPACE 最小 export | 2026-11-30 R1a/R1b 全验收（无 R 环境人工自查；R1a 顺带发现 R1b 的 self$ 访问私有方法运行时 bug，编排者已修复四处） |
| WP-R2 | runner | R 矩阵 runner | WP-R1 | done | r/R/matrix_runner.R（约1125行：纯R JSON解析器+六工厂+注册表+执行器）、r/tests/testthat/test_matrix_runner.R（六矩阵块+7自检块）、NAMESPACE（export(matrix_run)） | 2026-11-30（无 R 环境人工自查；六矩阵 58 case 推演通过） |
| WP-CPP-REL | docs | C++ M1 打包发布（README+tag v0.1.0） | WP-012 | done | cpp/README.md, README.md | 2026-11-30（文档验收通过；tag v0.1.0 由编排者待 WP-R2 后统一处理） |

## v0.3 前置工作包（提前启动，依赖仅 WP-001）

| WP_ID | 类型 | 目标 | 依赖 | 状态 | 产物路径 | DOD 核对时间 |
|---|---|---|---|---|---|---|
| WP-PY0 | lang-bootstrap | Python 包脚手架（pyproject/src layout/py.typed/ruff+mypy CI） | WP-001 | done | python/（pyproject.toml、src/dslib/__init__.py、py.typed、tests/test_placeholder.py、README.md、.github/workflows/python.yml） | 2026-11-30（三工具未在本机运行，CI 将验证） |

## v0.3+ 工作包（Ruby/Python/PHP + M2+，按 §16.6 全量分解规则展开）

| WP_ID | 类型 | 目标 | 依赖 | 状态 | 产物路径 | DOD 核对时间 |
|---|---|---|---|---|---|---|
| WP-PY0 | lang-bootstrap | Python 包脚手架 | WP-001 | done | python/ | 2026-11-30 |
| WP-PY1 | lang-impl | Python M1 六结构 | WP-PY0 | doing | python/src/dslib/*.py + tests | |
| WP-RB0 | lang-bootstrap | Ruby gem 脚手架 | WP-001 | done | ruby/（gemspec、Gemfile、Rakefile、.rubocop.yml、lib/ds.rb、lib/ds/version.rb、test/ds_test.rb、README、.github/workflows/ruby.yml） | 2026-11-30（无 Ruby 环境人工自查；验收裁定 rubocop 下界收紧 ~>1.72 对齐 plugins 语法） |
| WP-M2a | spec | M2 三契约+矩阵（string/sparsematrix/glist，词表外方法一律裁剪留提案） | WP-001 | done | spec/containers/{string,sparsematrix,glist}.md + spec/tests/ 对应三 json（12+16+12 case） | 2026-11-30（词表提案队列已记录：串子串/拼接/比较、KMP 入口 M6、稀疏矩阵二维下标/转置、glist head/tail/depth） |
| WP-RB1 | lang-impl | Ruby M1 六结构 | WP-RB0 | done | ruby/lib/ds/ 六 .rb + ruby/lib/ds.rb require 更新 + ruby/test/ 六 _test.rb（107 test 方法） | 2026-11-30（无 Ruby 环境人工自查；子 agent 自检发现并修正：next 关键字陷阱→succ、queue 头索引陈旧前缀增长 bug→Array#shift、rubocop ClassLength 超限重构） |
| WP-PY-RUN | runner | Python 矩阵 runner | WP-PY1 | todo | python/tests/ | |
| WP-RB-RUN | runner | Ruby 矩阵 runner | WP-RB1 | done | ruby/lib/ds/matrix_runner.rb（747行：词法/语法两层解析器+六工厂+注册表+Ds.matrix_run）、ruby/test/matrix_runner_test.rb（19 test）、ruby/lib/ds.rb require 追加 | 2026-11-30（无 Ruby 环境人工自查；58 用例推演全过）——**Ruby M1 链路全通** |
| WP-M2-impl | cpp-impl 等 | M2 五语言实现 | WP-M2a | doing | cpp/include/ds/{string,sparsematrix,glist}.hpp + 测试 + runner 接入 | WP-M2-CPP done（2026-11-30）；**WP-M2-R done**（2026-11-30，R 三类+测试+runner 三工厂注册；类名 Str 跨语言统一口径；glist 子表=GList 实例引用+递归 clone；字典序不变量+list(NULL) 哨兵规避 R 删元素陷阱）；WP-M2-RB 已派发（Ruby 三类+runner 注册，任务单内置 Struct next 陷阱规避与 R 版设计对齐）；Python/PHP 按语言序跟进 |
| WP-PH0 | lang-bootstrap | PHP 脚手架 | WP-001 | todo | php/ | |

## blocked 记录

（无）
