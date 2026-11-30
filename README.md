<div align="center">

# 📚 dslib — 五语言教科书级数据结构库

**Textbook-grade data structures in five languages, one shared contract**
**五语言共享同一契约的教科书级数据结构库**

![Languages](https://img.shields.io/badge/Languages-5-blue?style=flat-square)
![C++](https://img.shields.io/badge/C++-✅-00599C?style=flat-square&logo=cplusplus&logoColor=white)
![R](https://img.shields.io/badge/R-🚧-276DC3?style=flat-square&logo=r&logoColor=white)
![Python](https://img.shields.io/badge/Python-🚧-3776AB?style=flat-square&logo=python&logoColor=white)
![Ruby](https://img.shields.io/badge/Ruby-❌-CC342D?style=flat-square&logo=ruby&logoColor=white)
![PHP](https://img.shields.io/badge/PHP-❌-777BB4?style=flat-square&logo=php&logoColor=white)
![License](https://img.shields.io/badge/License-MIT-success?style=flat-square)

</div>

---

## 📖 Overview · 简介

**English** — A textbook-grade data structure library covering the 408 / Yan Weimin curriculum, implemented in five languages (C++ / Python / R / Ruby / PHP). All five share one API contract and one JSON test-matrix suite, so behavior stays consistent across languages. Teaching-first: every implementation is readable line by line.

**中文** — 一套以 408 / 严蔚敏教材结构为范围底版的**教科书级数据结构库**（教学验证赛道），跨 **5 种语言**（C++ / Python / R / Ruby / PHP），共享**同一 API 契约**与**同一测试矩阵**——行为一致性靠机器对账，不靠口头约定。

三重价值（开发文档 §1）：

1. **学习/教学范本**——可读性优先，实现逐行可被「刚学完该结构理论课的学生」读懂，文件头注释标教材章节、复杂度表与 0-based 差异；
2. **补全各语言缺失的 ADT**——R / Ruby 尤甚；
3. **跨语言行为一致性**——五语言实现跑**同一份 JSON 测试矩阵**，行为对账靠机器而非口头约定。

**定位红线**：明确不做工业性能竞争（STL/Boost/sortedcontainers）、并发安全、持久化/分布式、跨语言性能排名。

## 🧩 核心机制：spec 契约体系 + 测试矩阵

- **spec/ 是唯一事实源**：每个 ADT 一份契约 markdown（七节模板：教材对应、状态不变量、复制语义、方法契约、迭代顺序、演进规则、矩阵引用），方法名严格取自 `spec/00-naming.md` **封闭词表**，错误码严格映射 `spec/errors.json`。
- **同一矩阵驱动五语言**：`spec/tests/*.json` 是跨语言复用的测试矩阵——每条 case 是「操作序列 + 期望输出」或「期望错误码」；各语言 runner 读同一份 JSON 执行比对，天然保证行为一致。
- **SPEC_ID 对账防漂移**：每个实现类携带 `SPEC_ID = "dslib.<adt>@<spec_version>"`，runner 启动时校验与矩阵版本一致，不一致即 CI 失败。
- **只加不改**：新增结构/语言/测试类型都不需要改动既有实现（spec §10 演进规则）。

## 🗺️ 仓库结构

```
data_structure/
├── spec/                     # ★ 规范内核：五语言共享的唯一耦合点
│   ├── 00-naming.md          # 封闭操作词表 + 保留字避让表
│   ├── errors.json           # 错误码 → 各语言异常映射（机器可读）
│   ├── containers/           # 每 ADT 一份契约 markdown（六份）
│   └── tests/                # 测试矩阵 JSON（六份）+ FORMAT.md 格式规范
├── cpp/                      # C++ 实现（规范参考实现）
│   ├── include/ds/           # header-only，一 ADT 一 .hpp（M1 六结构）
│   ├── tests/                # googletest 单测 + JSON 矩阵 runner
│   ├── examples/             # 教学演示程序（逐步演示 + 错误路径 + 教材应用）
│   ├── benchmarks/           # 教学基准（只收集 CSV 不排名）
│   └── CMakeLists.txt
├── python/                   # Python 包脚手架（PyPI: dslib，src layout）
├── r/                        # R 包（CRAN: dslib，R6 六结构已落盘）
├── docs/                     # 调研报告 / 开发文档 / EXECUTION_LEDGER
├── 线性表/                    # legacy 408 时代代码（待迁移，见下节）
├── 栈、队列和数组/              # legacy 408 时代代码（待迁移，见下节）
└── .github/workflows/        # 每语言独立 CI job（cpp.yml / r.yml / python.yml）
```

Ruby（`ruby/`）与 PHP（`php/`）目录尚未创建（M1 五链启动时建立）。

## 📊 支持矩阵

✅ 已定稿　🚧 实验性（脚手架或实现进行中）　❌ 计划中

### M1：线性表（顺序/单链/双链）、栈、队列（含双端）

| 结构 | C++ | R | Python | Ruby | PHP |
|---|---|---|---|---|---|
| seqlist / linklist / doublylinklist / stack / queue / deque | ✅ 契约 + 实现 + 矩阵 runner + examples + benchmarks | 🚧 R6 六类与 testthat 测试已落盘；矩阵 runner 与 CRAN 流程进行中 | 🚧 仅包脚手架（src layout + ruff/mypy CI） | ❌ | ❌ |

### M2 ~ M6（全部计划中）

| 阶段 | 内容 | C++ | R | Python | Ruby | PHP |
|---|---|---|---|---|---|---|
| M2 | 串（KMP）、数组（稀疏矩阵）、广义表 | ❌ | ❌ | ❌ | ❌ | ❌ |
| M3 | 树：二叉树、BST、AVL/红黑树、堆、哈夫曼、并查集、Trie | ❌ | ❌ | ❌ | ❌ | ❌ |
| M4 | 图：邻接表/矩阵、BFS/DFS、最短路、MST、拓扑排序 | ❌ | ❌ | ❌ | ❌ | ❌ |
| M5 | 查找：哈希（链址/开放定址）、跳表、布隆过滤器 | ❌ | ❌ | ❌ | ❌ | ❌ |
| M6 | 排序算法集 | ❌ | ❌ | ❌ | ❌ | ❌ |

实际进度以 [docs/EXECUTION_LEDGER.md](docs/EXECUTION_LEDGER.md)（唯一进度事实源）为准，本矩阵随发布节奏同步。

## 🚀 快速开始

### C++（✅ M1 可用）

header-only，无需构建库本体，直接 include：

```bash
g++ -std=c++17 -I cpp/include demo.cpp -o demo
```

构建测试 / 演示 / 基准（CMake + FetchContent googletest）：

```bash
cmake -S cpp -B cpp/build && cmake --build cpp/build && ctest --test-dir cpp/build
```

详见 [cpp/README.md](cpp/README.md)。

### R（🚧 实现落盘，矩阵链路进行中）

R6 类（引用语义，`$clone()` 深拷贝）位于 `r/R/`，testthat 测试位于 `r/tests/testthat/`：

```r
source("r/R/stack_class.R")
s <- Stack$new()
s$push(1L)
s$pop()
```

矩阵 runner 与 CRAN 合规流程进行中（EXECUTION_LEDGER WP-R2）；详见 [r/README.md](r/README.md)。

### Python（🚧 脚手架）

包结构（`src/dslib/` + py.typed + ruff/mypy/pytest CI）已就绪，结构实现未开始，详见 [python/README.md](python/README.md)。

### Ruby / PHP（❌ 计划中）

尚未启动；接入方式见开发文档 §10「新增语言」。

## 📄 文档

| 文档 | 内容 |
|---|---|
| [docs/调研报告.md](docs/调研报告.md) | 立项调研：各语言生态缺口、是否值得做、怎么做 |
| [docs/开发文档.md](docs/开发文档.md) | 编码开发唯一依据：仓库结构、契约体系、测试矩阵规范、五语言实现规范、教学/基准规范、里程碑、§16 子 agent 调度手册 |
| [docs/EXECUTION_LEDGER.md](docs/EXECUTION_LEDGER.md) | 工作包执行状态注册表（唯一进度事实源） |
| [spec/tests/FORMAT.md](spec/tests/FORMAT.md) | 测试矩阵 JSON 格式规范 |

## 🗃 legacy 代码说明（408 时代存档）

仓库根的 `线性表/`（SeqList / LinkList / DoublyLinkList）与 `栈、队列和数组/`（SqStack / LiStack / SqQueue / LinkQueue）是项目早期（408 备考时代）的 `.h/.cpp` 成对模板实现，**仅作存档**。按开发文档 §2 迁移策略，它们将平移至 `cpp/legacy/`（**待迁移**），不修复不维护——已知问题（模板与 .cpp 分离编译链接错误、InitList 为私有、构造未定义等）不修，禁止照 legacy 改代码。新实现一律以 `cpp/include/ds/` header-only 重写。
