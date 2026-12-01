# 跳表（skiplist）契约（spec/containers/skiplist.md）

> spec_version: 1
> 本文件是五语言（C++ / Python / R / Ruby / PHP）跳表实现的唯一契约依据。方法名严格取自 `spec/00-naming.md` 封闭词表；错误码严格取自 `spec/errors.json`。与本文冲突的实现一律以本文为准；改本文须走贡献流程（开发文档 §11：提案 Issue → 契约评审 → bump spec_version → 五语言同步窗口）。
> 本实现类常量/属性：`SPEC_ID = "dslib.skiplist@1"`。

## 1. 概述与教材对应

- **跳表（Skip List）**：有序链表的多层索引结构，通过概率性多层指针实现 O(log n) 平均复杂度的插入/查找/删除。底层为完整有序链表，上层为稀疏索引层（每层约一半结点向上提升），查找时从最高层下降、逐层缩小范围。跳表是平衡树的概率替代方案（无需旋转，实现简洁）。
- 教材对应：
  - 严蔚敏《数据结构（C 语言版）》**不覆盖跳表**（严著动态查找表 §9.2 以二叉排序树/B 树为主，跳表超出严著范围）——**本结构以王道/教材外补充为核准口径**，实现文件头注明严著不覆盖此结构。
  - 王道《数据结构考研复习指导》（2026 版）**跳表属教材外补充**（王道查找章第 7 章以散列表为结尾，跳表未进入正文；部分拓展阅读提及跳表作为平衡树的概率替代）。**本契约核准口径：跳表对应王道第 7 章查找的教材外补充（概率有序结构），严著不覆盖此结构**。408 考纲对跳表无要求，本结构属 M5 教材外补充定位。
- **词表契合度注记（本结构词表契合度高，任务单确认）**：跳表的教材核心操作——`insert`（插入键）、`erase`（删除键）、`find`（查找键）、`contains`（键存在性谓词）、`min`/`max`（最小/最大键）、`size`/`empty`/`clear`——**全部在 `00-naming.md` 词表内**（§1.1 通用只读观测 + §1.2 查找与成员 + §1.5 有序结构）。本结构**无需任何词表外方法**（与 bst/avl/rbtree 同为词表契合度最高的结构族——有序结构的词表天然适配）。
- **insert 语义设计决策**：
  - **`insert(e)` 的跳表语义定义**：`insert(e)` = ① 若键 e 已存在则抛 `dslib.KEY_EXISTS`（键唯一性，与 bst/avl/rbtree 口径一致）；② 否则在底层有序链表的正确位置插入 e，并按概率（抛硬币，p = 1/2）决定提升到上层索引的层数，构建多层索引指针；`size` 增 1。
  - **与其他结构 insert 的语义差异（契约级显式标注）**：bst/avl/rbtree 的 `insert(e)` 是「有序插入 + 旋转/变色平衡」；**跳表的 `insert(e)` 是「有序插入 + 概率多层索引提升」**——无旋转/变色，平衡靠概率（随机层数）。00-naming §1.2「插入（有序结构/键值结构主用）」语义栏允许结构特化。
- **find 语义设计决策**：
  - **`find(e)` 返回找到的键本身**（与 bst/avl/rbtree key-only 口径一致——纯键集，find 返回被观测的元素，返回值恒等于 e 本身；信息量在「找到 vs 抛错」的二值性）。从最高层下降查找 e，命中则返回 e，否则抛 NOT_FOUND。
- **min/max 语义设计决策**：
  - **`min()` 返回最小键**（底层有序链表的头结点的后继，即最左结点）；**`max()` 返回最大键**（底层有序链表的尾结点，即最右结点）。与 bst/avl/rbtree 的 min/max 口径一致（§1.5 有序结构栏——跳表是有序结构，栏位语义成立）。
- **assert_items 快照口径**：`assert_items` = **升序（底层有序链表的顺序，即键值升序）**——跳表的规范顺序即有序性（与 bst 中序有序性口径一致）。跳表的有序性是确定性的（不依赖概率层数——层数只影响查找效率，不影响底层链表的有序顺序）。
- **概率层数的跨语言一致性问题（关键决策记录）**：跳表的索引层数由随机数决定，跨语言/跨运行的随机数序列不同 → **树形/多层结构快照跨语言不一致**。但本契约的 `assert_items` 快照口径为**底层有序链表升序**（不依赖索引层结构），故 assert_items 跨语言一致（只要 insert/erase/find/contains/min/max 行为一致，底层链表有序序列唯一确定）。**注意**：跳表的 `assert_preorder`/`assert_inorder`/`assert_postorder` 树遍历断言对跳表**不适用**（跳表非树结构，多层索引指针非父子关系）——矩阵只用 `assert_items`（升序）+ `assert_size` 对账。
- **键值域**：键为整数（FORMAT.md §2 白名单；纯键集 key-only，不携带卫星数据——与 bst 同口径，key+data 扩展待词表提案）。
- 教材伪码为 1-based 下标（如有），本库内部一律 0-based（实现文件头注释必须说明此差异，见开发文档 §6）；存储载体（多层链表 + 前进指针数组）为实现细节，随机数生成器为实现自由选择（但必须保证 assert_items 升序快照一致——不依赖随机数）。

## 2. 状态不变量

设内部存储为多层链表（底层 L0 为完整有序链表，L1..Lmax 为索引层），`size()` 为公开规模观测（= 底层链表结点个数 = 键个数），则任意公开方法调用前后不变量恒成立：

1. **有序性不变量（判定性）**：底层链表 L0 的结点按键值**严格递增**排列（严格不等，即不允许等键，见不变量 2）。**推论**：assert_items 快照为严格递增序列——这是跳表有序性的可验证形态（与 bst 中序有序性等价）。
2. **键唯一性不变量（由严格不等保证）**：跳表中不存在重复键。`insert` 对已存在键抛 `dslib.KEY_EXISTS`（fail before mutate，见 §4）；因此 `erase`/`find`/`contains` 对给定键至多命中一个结点。
3. **索引层不变量（结构性，概率性）**：每层索引 Lk（k ≥ 1）的结点是 L(k-1) 层结点的子集，按键值升序排列；Lk 层结点通过前进指针指向本层下一个结点。索引层结构依赖随机数（概率性提升），**跨语言/跨运行不一致**——但底层 L0 链表有序序列唯一确定（不依赖索引层），assert_items 跨语言一致。
4. `size() == 底层链表 L0 的结点个数 == 键个数`。
5. `empty() == (size() == 0)`。空跳表上 `erase`/`find` 抛 `NOT_FOUND`、`min`/`max` 抛 `EMPTY`（§4）；`contains` 对空跳表恒 `false`，不抛错。
6. **fail before mutate**：`insert`（KEY_EXISTS）与 `erase`（NOT_FOUND）在抛错路径下 `size()` 与底层链表保持不变（开发文档 §5.5.1 第 4 条）。

## 3. 构造 / 初值 / 复制语义（五语言分别写明）

- **无参构造（五语言一致，与矩阵工厂模式对齐）**：构造空跳表（仅头结点 + 空底层链表），不接受任何参数；键用 `insert` 逐个插入（概率提升构建索引层）构建。
- **C++**：默认值语义。`SkipList<T> sl;` 构造空跳表；拷贝构造/拷贝赋值为**递归深拷贝**（多层链表逐结点复制，复制后两跳表无共享结点；**注意**：拷贝时索引层结构复制原跳表的层数，不重新掷随机数——保证拷贝后的跳表与原跳表结构一致）；引用语义须显式用指针/引用实现，本契约不提供。
- **Python**：`SkipList()` 返回对象为引用语义；赋值（`b = a`）为别名，不复制；深拷贝须显式 `copy.deepcopy(a)`（递归复制多层链表，拷贝层数与原一致）。`__init__` 构造空跳表，不接受参数。
- **R（R6）**：`SkipList$new()` 返回引用语义对象；赋值为别名；**必须**提供 `$clone()` 方法做递归深拷贝（开发文档 §5 R 条目），clone 后两个对象（含多层链表）互不影响，拷贝层数与原一致。
- **Ruby**：`Ds::SkipList.new` 引用语义；深拷贝由实现自行提供（非矩阵范围）。
- **PHP**：`new SkipList()` 引用语义；深拷贝按语言惯例，实现注明。
- 五语言初值一致：新构造的跳表 `size() == 0` 且 `empty()` 为真。

## 4. 方法契约

方法集严格来自 `spec/00-naming.md` §1.1、§1.2 与 §1.5：`insert / erase / find / contains / min / max / size / empty / clear`。以下签名中键记作 `e`（整数，参数名五语言同形）。

| # | 方法 | 签名（同形记法） | 前置条件 | 后置条件 | 复杂度（best/avg/worst/space） | 错误行为 |
|---|---|---|---|---|---|---|
| 1 | `insert(e)` | `void insert(T e)` | `e` 不与跳表中已有键重复 | 在底层链表 L0 的正确有序位置插入 e（保持严格递增，不变量 1）；按概率（p = 1/2 抛硬币）决定提升层数，构建 L1..Lmax 索引指针；`size` 增 1 | O(1)/O(log n)/O(n)/O(log n)（平均 O(log n) 概率平衡；最坏 O(n) 退化至单层链表；space = 期望层数 O(log n) 个指针） | 键已存在抛 `dslib.KEY_EXISTS`（errors.json：cpp `std::invalid_argument` / py `ValueError` / R `simpleError` / Ruby `RuntimeError` / PHP `InvalidArgumentException`，消息必须含 `"dslib.KEY_EXISTS"`；fail before mutate，跳表不变） |
| 2 | `erase(e)` | `void erase(T e)` | 跳表非空且存在键 e | 在底层链表 L0 及所有索引层中删除键为 e 的结点（从最高层下降定位，逐层摘除）；`size` 减 1；有序性保持 | O(1)/O(log n)/O(n)/O(1)（平均 O(log n)；最坏 O(n)） | 空跳表或键不存在抛 `dslib.NOT_FOUND`（errors.json：cpp `std::out_of_range` / py `KeyError` / R `simpleError` / Ruby `KeyError` / PHP `OutOfRangeException`，消息必须含 `"dslib.NOT_FOUND"`） |
| 3 | `find(e)` | `T find(T e)` | 跳表非空且存在键 e | **只读返回被找到的键**；本结构 key-only（§1 值域），故返回值恒等于 e 本身；从最高层下降查找 e，命中则返回 e；不改状态 | O(1)/O(log n)/O(n)/O(1) | 空跳表或键不存在抛 `dslib.NOT_FOUND`（同 erase 映射） |
| 4 | `contains(e)` | `bool contains(T e)` | 无 | 存在键 e 返回真，否则假；空跳表恒假 | O(1)/O(log n)/O(n)/O(1) | 无 |
| 5 | `min()` | `T min()` | 跳表非空 | 只读返回**最小键**（底层链表头结点的后继，即最左结点；00-naming §1.5 有序结构栏）；不改状态 | O(1)/O(1)/O(1)/O(1)（头结点后继直接访问） | 空跳表抛 `dslib.EMPTY`（errors.json：cpp `std::out_of_range` / py `IndexError` / R `simpleError` / Ruby `RuntimeError` / PHP `OutOfRangeException`，消息必须含 `"dslib.EMPTY"`） |
| 6 | `max()` | `T max()` | 跳表非空 | 只读返回**最大键**（底层链表尾结点，即最右结点）；不改状态 | O(1)/O(log n)/O(n)/O(1)（从最高层下降至尾，或底层尾指针；实现自由选择，平均 O(log n)） | 空跳表抛 `dslib.EMPTY`（同上映射） |
| 7 | `size()` | `std::size_t/int size()` | 无 | 返回键个数 | O(1)/O(1)/O(1)/O(1) | 无 |
| 8 | `empty()` | `bool empty()` | 无 | 空返回真，否则假 | O(1)/O(1)/O(1)/O(1) | 无 |
| 9 | `clear()` | `void clear()` | 无 | `size == 0`，全部结点移除（回到仅头结点的空跳表状态） | O(1)/O(n)/O(n)/O(1) | 无 |

补充约定：

- 所有抛错点先检查后变更（fail before mutate）：`insert`（KEY_EXISTS）与 `erase`（NOT_FOUND）在抛错路径上跳表不变（不变量 6）。
- `erase` 为 void（被删键即参数，无返回信息量，与 bst/heap §4 同口径）。
- **`floor` / `ceil` / `range_query`（词表 §1.5 已在词表内！）：本版不提供**——与 bst/avl/rbtree 同理由，随后续批次统一裁定后回补（§6 登记）。**首版实现禁止提供**。
- **概率层数观测、最大层数观测、key+data 卫星数据、随机数种子控制、迭代器层序遍历**：均待词表扩展提案（§6 登记）。
- 无参方法在矩阵中的 op 记法：`["min"]`、`["max"]`、`["size"]`、`["empty"]`、`["clear"]`。

## 5. 迭代顺序

- **规范顺序（assert_items 快照口径）：升序（底层有序链表顺序，即键值严格递增）**——即跳表的有序键序列（严格递增，不变量 1）。这是 `assert_items` / `debug_repr` 快照与可迭代语言构造（Python `__iter__`、C++ `begin/end`、R 私有方法）共享的唯一顺序承诺。选择理由：跳表的规范观测即其有序性（与 bst 中序有序性口径一致），底层链表顺序唯一确定（不依赖概率索引层），跨语言一致。
- **注意**：跳表的 `assert_preorder`/`assert_inorder`/`assert_postorder` 树遍历断言**不适用**（跳表非树结构，多层索引指针非父子关系）——矩阵只用 `assert_items`（升序）+ `assert_size` 对账。
- 示例：依次 `insert(5) insert(3) insert(8) insert(1) insert(4)`，assert_items `[1, 3, 4, 5, 8]`（升序，与 bst 中序一致）。`erase(3)` 后 assert_items `[1, 4, 5, 8]`。
- 可迭代性仅对提供迭代能力的语言生效且为**升序**；迭代器只读，不得暴露可变内部状态。

## 6. 演进规则

- 本契约 `spec_version = 1`；矩阵文件 `spec/tests/skiplist.json` 文件头 `spec_version` 必须与此一致（FORMAT.md §5）。
- 任何签名/语义/错误行为变更必须 bump `spec_version`，走开发文档 §11 贡献流程（提案 → 评审 → bump → 五语言同步窗口）；纯文字勘误不 bump，但须评审。
- 每语言实现携带 `SPEC_ID = "dslib.skiplist@1"`，与矩阵对账（开发文档 §3.4）；不一致即 CI 失败。
- 只加不改：**`floor` / `ceil` / `range_query`（词表内、本版未定义——随 bst/avl/rbtree 后续批次统一裁定后回补）、概率层数观测、最大层数观测、key+data 卫星数据、随机数种子控制**——均须先修订 `00-naming.md` 词表（或本契约回补定义）再动本文件，首版实现不得自创任何上述方法（§1 裁剪决策逐项登记）。

## 7. 测试矩阵引用

- 矩阵文件：`spec/tests/skiplist.json`（相对本仓库根路径），格式见 `spec/tests/FORMAT.md`。
- 矩阵文件头 `{"adt":"skiplist","spec_version":1}`，与第 6 节一致；矩阵必须覆盖：
  - 空跳表构造 + `assert_size`/`assert_items`（`[]`）+ `empty` 真值 case；
  - **乱序插入 → 升序有序性**对账 case（一次成体系插入 ≥5 个乱序键，assert_items 升序 + assert_size——验证底层链表有序序列不依赖概率索引层）；
  - `erase` 后有序性保持 case（erase 中间键，剩余键升序不变）；
  - `find` 返回值对账 case（找到返回键本身，out 记 e）；
  - `contains` 真假两分支（含空跳表恒假）；
  - `min`/`max` 返回值 case（含多结点跳表）；
  - `clear` 后可继续 `insert` case；
  - `"error":"KEY_EXISTS"`（重复键 insert）用例至少 1 条；
  - `"error":"NOT_FOUND"`（空跳表 erase / 非空跳表 erase 不存在键 / find 不存在键）用例至少 3 条；
  - `"error":"EMPTY"`（空跳表 min / 空跳表 max）用例至少 2 条（FORMAT.md §4 门禁：本结构用到的 EMPTY/KEY_EXISTS/NOT_FOUND 三码各至少 1 条，已全覆盖）。
