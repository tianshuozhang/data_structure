# EXECUTION_LEDGER — 执行状态注册表（唯一进度事实源）

> 依据《开发文档.md》§16（车道制）。状态：todo / doing / done / blocked / dropped。
> 编排模型（2026-12-01 定稿，开发文档 §16.4）：**语言车道制**——每门语言一个子 agent 全程负责该语言 M1–M6 全部工作包；五车道并行互不阻塞；spec 契约/矩阵由编排者统一派发产出（车道 agent 只消费）。

## 车道状态总览

| 车道 | agent | 范围 | 当前状态 |
|---|---|---|---|
| cpp | （参考实现车道） | M1 ✅ M2 ✅ M3+ 待派 | M1/M2 已交付；M3 起按 spec 就绪逐结构推进 |
| python | 车道 agent | M1–M6 全程 | M1 已交付（六模块+113 测试）；M2 起交车道 agent |
| r | 车道 agent | M1–M6 全程 | M1/M2 已交付（九结构+runner）；M3 起交车道 agent |
| ruby | 车道 agent | M1–M6 全程 | M1 已交付（从 tag v0.3.0 恢复：六结构+runner）；M2 起交车道 agent |
| php | 车道 agent | M1–M6 全程 | 未启动；从 bootstrap 开始全程负责 |

## 已交付基线（验收 done，车道 agent 的起点）

| 范围 | 内容 |
|---|---|
| spec 体系 | 00-naming、errors.json、FORMAT.md + M1 六结构契约/矩阵 + M2 三结构契约/矩阵 |
| C++ M1+M2 | 九实现 + 单测 + 矩阵 runner（九注册）+ examples + benchmarks + README |
| R M1+M2 | R6 九类 + testthat + R 矩阵 runner（九注册） |
| Python M1 | 六模块 + 113 测试（矩阵 runner 未建，归 python 车道） |
| Ruby M1 | 六类 + Enumerable + minitest 107 测试 + 矩阵 runner（v0.3.0 恢复） |
| CI | cpp.yml / python.yml / r.yml / ruby.yml（php.yml 待 php 车道建） |

## spec 层工作包（编排者统一派发，车道 agent 只消费）

| WP_ID | 内容 | 状态 | 备注 |
|---|---|---|---|
| spec-M1/M2 | 九结构契约+矩阵 | done | |
| WP-T4a | M3 首批：binarytree/bst/heap 契约+矩阵 | doing | 已派发（含 FORMAT.md 追加遍历断言词授权） |
| WP-T4b | M3 次批：AVL/红黑树/哈夫曼 契约+矩阵 | todo | T4a 完成后派 |
| WP-T4c | M3 尾批：并查集/Trie 契约+矩阵 | todo | |
| spec-M4/M5/M6 | 图/查找/排序 契约+矩阵（含 KMP 入口词表提案） | todo | M3 后展开 |

## 车道工作包（每语言一个子 agent 全程）

| WP_ID | 车道 | 任务 | 状态 |
|---|---|---|---|
| LANE-PY | python | 全程：M1 矩阵 runner 补齐 → M2 三结构+注册 → M3 起逐结构（spec 就绪即做） → … → M6 | todo |
| LANE-R | r | 全程：M3 起逐结构（M1/M2 已交付） → … → M6 | todo |
| LANE-RB | ruby | 全程：M2 三结构+runner 注册（M1 已交付） → M3 起 → … → M6 | todo |
| LANE-PH | php | 全程：bootstrap（脚手架+CI） → M1 六结构+runner → M2 → … → M6 | todo |

## blocked 记录

（无）
