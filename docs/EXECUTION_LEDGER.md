# EXECUTION_LEDGER — 执行状态注册表（唯一进度事实源）

> 依据《开发文档.md》§16（车道制）。状态：todo / doing / done / blocked / dropped。
> 编排模型（2026-12-01 定稿，开发文档 §16.4）：**语言车道制**——每门语言一个子 agent 全程负责该语言 M1–M6 全部工作包；五车道并行互不阻塞；spec 契约/矩阵由编排者统一派发产出（车道 agent 只消费）。

## 车道状态总览

| 车道 | agent | 范围 | 当前状态 |
|---|---|---|---|
| cpp | （参考实现车道） | M1 ✅ M2 ✅ M3 首批 ✅ | M3a 三结构（BinaryTree/Bst/Heap）+ tree_probe.hpp 白盒探针 + runner 三注册三 TEST 块验收 2026-12-01；M3 次批（AVL/红黑树/哈夫曼）待 spec 层派发 |
| python | LANE-PY agent | M1–M6 全程 | **doing**：M1 runner + M2 三结构（车道 agent 已派发） |
| r | LANE-R agent | M1–M6 全程 | **doing**：M3 契约就绪检查 + 推进（车道 agent 已派发） |
| ruby | LANE-RB agent | M1–M6 全程 | **doing**：M2 三结构 + runner 注册（车道 agent 已派发） |
| php | LANE-PH agent | M1–M6 全程 | **doing**：bootstrap + M1（车道 agent 已派发） |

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
| WP-T4a | M3 首批：binarytree/bst/heap 契约+矩阵 | done | 2026-12-01 验收（13+17+15 case，PowerShell 语义模拟修 4 矩阵错；FORMAT.md 追加三遍历断言词；关键裁剪：完全二叉树补位插入/小顶堆 erase(min) 承载 extract-min/bst find 返回键） |
| WP-T4b | M3 次批：AVL/红黑树/哈夫曼 契约+矩阵 | done | 2026-12-01 验收（avl 25/rbtree 24 抽检推演一致；**huffman 独立复核发现真缺陷已修**：契约补定并列左右位规则「后入森林者为左」、case 4/5 内部和值错 9→6/50→18——T4b 模拟器哈夫曼引擎自身 bug 同引擎复验成盲点，编排者父权和复验修正，d43984c） |
| spec-M4/M5/M6 | 图/查找/排序 契约+矩阵（含 KMP 入口词表提案） | todo | M3 后展开 |

## 车道工作包（每语言一个子 agent 全程）

| WP_ID | 车道 | 任务 | 状态 |
|---|---|---|---|
| LANE-PY | python | 全程：M1 矩阵 runner 补齐 → M2 三结构+注册 → M3 起逐结构（spec 就绪即做） → … → M6 | doing（**M2+M3 首批 done**：六结构 + runner 十二注册 + 树断言词验收 2026-12-01；其三处矩阵缺陷报告对账定性——两处过时情报一处 heap.md 笔误（已修，8073cb3）；xfail 解锁；车道继续 M3 次批起） |
| LANE-R | r | 全程：M3 起逐结构（M1/M2 已交付） → … → M6 | doing（M3 首批 done：三类+测试+runner 十二注册验收；矩阵缺陷修复闭环（551af05）+ 锁已解锁（49d747c）；车道继续 M3 次批） |
| LANE-RB | ruby | 全程：M2 三结构+runner 注册（M1 已交付） → M3 起 → … → M6 | doing（**M2+M3 首批 done**：六结构（Str/SparseMatrix/GList/BinaryTree/BST/Heap）+ runner 十二注册 + 树断言词 + 六测试文件验收 2026-12-01；bst 不 include Enumerable 的 find 避让落实；awk 全矩阵模拟对账；车道继续 M3 次批起） |
| LANE-PH | php | 全程：bootstrap（脚手架+CI） → M1 六结构+runner → M2 → … → M6 | doing（**M1 done**：bootstrap+六结构+runner+91 测试验收 2026-12-01；自查修 contains 松散比较坑/clone 尾哨兵悬空两真 bug、Deque 载体改 SplDoublyLinkedList；车道继续 M2） |

## blocked 记录

（无）
