# 并查集（unionfind）契约（spec/containers/unionfind.md）

> spec_version: 1
> 本文件是五语言（C++ / Python / R / Ruby / PHP）并查集实现的唯一契约依据。方法名严格取自 `spec/00-naming.md` 封闭词表；错误码严格取自 `spec/errors.json`。与本文冲突的实现一律以本文为准；改本文须走贡献流程（开发文档 §11：提案 Issue → 契约评审 → bump spec_version → 五语言同步窗口）。
> 本实现类常量/属性：`SPEC_ID = "dslib.unionfind@1"`。

## 1. 概述与教材对应

- **并查集（Union-Find / Disjoint Set Union, DSU / 等价类关系管理）**：维护一组互不相交的集合（等价类），支持判定元素所属集合与合并两集合。教材以**树形表示**（每个集合一棵树，根代表集合标识），路径压缩 + 按秩/按规模合并使单次操作近似 O(α(n))。
- 教材对应：
  - 严蔚敏《数据结构（C 语言版）》**§6.2 树和森林——等价类问题**（等价关系的判定与合并，MFSet 集合表示：树形表示、find/union 操作、路径压缩与按秩合并的优化讨论）。**本契约核准口径：并查集对应严蔚敏 §6.2**。
  - 王道《数据结构考研复习指导》（2026 版）**第 5 章树与二叉树：5.5 树与森林——5.5.2 并查集**（并查集定义、find、union，路径压缩与 Union-by-rank 优化；与 5.5.1 哈夫曼树同节）。**本契约核准口径：并查集对应王道 5.5.2**。
- **词表契合度注记（本结构是 M3 尾批词表契合度最低的结构，任务单预警确认）**：并查集的教材核心操作——`union(a, b)`（合并两元素所在集合）——**不在 `00-naming.md` 词表内**，一律禁止自创方法名承载。本版裁剪决策（任务单方案复核论证后定稿）：
  - **并查集作为容器（元素集管理）**——无参构造空并查集 + 词表内 `insert(e)`（初始化单元素集合）+ `find(e)`（返回元素 e 所属集合的**根代表元**）+ `contains(e)`（元素是否存在）+ `size / empty / clear`。
  - **`union(a, b)` 不在词表 → 裁剪，待提案**：并查集最核心的「合并两集合」操作无词表内方法名可承载（`insert` 语义已绑定为「初始化单元素集合」，不可重载为合并；`set_at`/`insert_at` 为线性表操作，语义错位）。**本版诚实裁剪：不提供 union 操作**，容器只承载「元素集初始化 + 所属集合查询」的最小子集；合并操作待词表扩展提案（§6 登记）。此裁剪使本结构退化为「不相交集的静态观测器」——教学上可用于演示「每个元素初始自成一类」的初始化形态与 `find` 的根返回，但无法演示合并演化（教学核心动态受限，§1 诚实注记此限制）。
- **insert 语义设计决策（本契约核心决策记录，任务单授权论证后定稿）**：
  - **`insert(e)` 的并查集语义定义（新语义绑定，§4 方法 1）**：`insert(e)` = ① 若 e 已存在则抛 `dslib.KEY_EXISTS`（与 bst/avl/rbtree 的键唯一性口径一致——并查集元素唯一，不可重复初始化）；② 否则新建以 e 自身为根的单元素集合（parent[e] = e，rank/size[e] = 0/1），`size` 增 1。
  - **与其他结构 insert 的语义差异（契约级显式标注）**：bst/avl/rbtree 的 `insert(e)` 是「有序插入」；huffman 的 `insert(w)` 是「权值叶入森林 + 归一」；**并查集的 `insert(e)` 是「初始化单元素等价类」**——元素自成一类，无合并则 find(e) 恒返回 e 自身。00-naming §1.2「插入（有序结构/键值结构主用）」语义栏允许结构特化，本结构即结构特化样本。
- **find 语义设计决策**：
  - **`find(e)` 返回元素 e 所属集合的根代表元**（根 = parent 链向上追溯至 parent[x] == x 的结点）。本结构 key-only，根代表元即元素值本身（整数）。`find` 的返回值承载「所属集合标识」的信息量——不同元素的 find 返回值相同即同属一类（本版无 union，故每个元素的 find 恒返回自身，但 find 语义定义为根返回以备 union 提案后一致）。**路径压缩**为实现内部优化（find 时将路径上结点直接挂到根），不改变对外可见的返回值语义（根标识不变），实现可启用。
  - 与 bst/avl 的 `find(e)`（返回找到的元素本身）语义差异：并查集的 `find(e)` 返回的是**集合标识**（根），不是 e 本身（除非 e 自身为根）。本版无 union 下 e 恒为自身根，故返回值 == e，但语义口径为「根代表元」。
- **assert_items 快照口径（任务单指定）**：`assert_items` = **各元素所属集合代表元的有序序列**——按元素值升序排列，每个元素对应其 `find(e)` 的返回值（根代表元）。本版无 union，快照恒为 `[元素值的升序列表]`（每个元素自身即根）；union 提案后快照将呈现合并后的等价类分布。
- **键值域**：元素为整数（FORMAT.md §2 白名单）。
- 教材伪码为 1-based 下标，本库内部一律 0-based（实现文件头注释必须说明此差异，见开发文档 §6）；存储载体（父指针数组/哈希表等）为实现细节，本契约只约束行为。

## 2. 状态不变量

设内部存储为父指针映射 `parent`（每个元素 e 映射至 parent[e]，根结点满足 parent[e] == e），`size()` 为公开规模观测（= 已初始化元素个数），则任意公开方法调用前后不变量恒成立：

1. **森林不变量（结构性）**：每个已 insert 的元素 e 存在于 `parent` 映射中；从 e 沿 parent 链向上追溯**有限步**必到达根 r 满足 `parent[r] == r`（无环、无悬挂）。**推论**：`find(e)` 的根返回良定义（终止且有解）。
2. **元素唯一性不变量**：`parent` 映射的键集（已初始化元素集）无重复。`insert` 对已存在元素抛 `dslib.KEY_EXISTS`（fail before mutate，见 §4）。
3. **根自身父指针不变量**：根 r 满足 `parent[r] == r`（自指）。非根元素 x 满足 `parent[x] != x`。
4. `size() == parent 映射中元素个数 == 已初始化元素个数`。
5. `empty() == (size() == 0)`。空并查集上 `find`/`contains` 对任意 e：`find` 抛 `NOT_FOUND`、`contains` 返回 `false`（不抛错）。
6. **fail before mutate**：`insert`（KEY_EXISTS）在抛错路径下 `size()` 与 parent 映射保持不变（开发文档 §5.5.1 第 4 条）。本版无其他抛错方法（find 的 NOT_FOUND 为只读观测，无状态变更）。

## 3. 构造 / 初值 / 复制语义（五语言分别写明）

- **无参构造（五语言一致，与矩阵工厂模式对齐）**：构造空并查集（空 parent 映射），不接受任何参数；元素用 `insert` 逐个初始化单元素集合构建。
- **C++**：默认值语义。`UnionFind<T> uf;` 构造空容器；拷贝构造/拷贝赋值为**深拷贝**（parent 映射逐项复制，复制后两对象无共享内部状态）；引用语义须显式用指针/引用实现，本契约不提供。
- **Python**：`UnionFind()` 返回对象为引用语义；赋值（`b = a`）为别名，不复制；深拷贝须显式 `copy.deepcopy(a)`。`__init__` 构造空容器，不接受参数。
- **R（R6）**：`UnionFind$new()` 返回引用语义对象；赋值为别名；**必须**提供 `$clone()` 方法做深拷贝（开发文档 §5 R 条目），clone 后两个对象互不影响。
- **Ruby**：`Ds::UnionFind.new` 引用语义；深拷贝由实现自行提供（非矩阵范围）。
- **PHP**：`new UnionFind()` 引用语义；深拷贝按语言惯例，实现注明。
- 五语言初值一致：新构造的并查集 `size() == 0` 且 `empty()` 为真。

## 4. 方法契约

方法集严格来自 `spec/00-naming.md` §1.1 与 §1.2：`insert / find / contains / size / empty / clear`（**本版最小集**，§1 裁剪决策）。以下签名中元素记作 `e`（整数，参数名五语言同形）。

| # | 方法 | 签名（同形记法） | 前置条件 | 后置条件 | 复杂度（best/avg/worst/space） | 错误行为 |
|---|---|---|---|---|---|---|
| 1 | `insert(e)` | `void insert(T e)` | `e` 未在并查集中初始化 | 新建以 e 为根的单元素集合：`parent[e] = e`（根自指，不变量 3）、rank/size 初始化；`size` 增 1。**本版无 union，insert 后 e 自成一类** | O(1)/O(1)/O(1)/O(1)（哈希映射插入） | e 已存在抛 `dslib.KEY_EXISTS`（errors.json：cpp `std::invalid_argument` / py `ValueError` / R `simpleError` / Ruby `RuntimeError` / PHP `InvalidArgumentException`，消息必须含 `"dslib.KEY_EXISTS"`；fail before mutate，映射不变） |
| 2 | `find(e)` | `T find(T e)` | e 已在并查集中初始化 | **只读返回 e 所属集合的根代表元**（沿 parent 链向上至 `parent[r] == r`，返回 r；可启用路径压缩优化但不改变根返回语义，不变量 1）；本版无 union 故恒返回 e 自身（e 即根，不变量 3）；不改状态（路径压缩为实现内部优化，对外可见的根标识不变） | O(1)/O(α(n))/O(α(n))/O(1)（路径压缩 + 按秩合并下近似常数；本版无 union，退化至 O(1)——单元素集合根即自身） | e 不存在抛 `dslib.NOT_FOUND`（errors.json：cpp `std::out_of_range` / py `KeyError` / R `simpleError` / Ruby `KeyError` / PHP `OutOfRangeException`，消息必须含 `"dslib.NOT_FOUND"`） |
| 3 | `contains(e)` | `bool contains(T e)` | 无 | e 已初始化（在 parent 映射中）返回真，否则假；空并查集恒假 | O(1)/O(1)/O(1)/O(1) | 无 |
| 4 | `size()` | `std::size_t/int size()` | 无 | 返回已初始化元素个数 | O(1)/O(1)/O(1)/O(1) | 无 |
| 5 | `empty()` | `bool empty()` | 无 | 空返回真，否则假 | O(1)/O(1)/O(1)/O(1) | 无 |
| 6 | `clear()` | `void clear()` | 无 | `size == 0`，parent 映射清空 | O(1)/O(n)/O(n)/O(1) | 无 |

补充约定：

- **`union(a, b)` 本版不提供**（§1 裁剪：union 不在词表，绝对禁止自创方法名）。并查集最核心的合并操作待词表扩展提案（§6 登记）。**首版实现不得自创 union 或任何合并方法名**。
- **`erase` / `min` / `max` 本版不提供**（§1 裁剪）：并查集无序（非有序结构），min/max 语义错位；erase 待词表扩展提案（§6）。**首版实现不得自创上述任何方法**。
- **按秩合并 / 按规模合并优化**：本版无 union 操作，优化暂无触发场景；union 提案落地时一并定义合并策略与秩/规模维护口径。
- **路径压缩**：find 实现可启用路径压缩（find 时将路径上结点直接挂到根），但本版单元素集合下无优化效果（根即自身）；优化不改变 find 返回值语义。
- 无参方法在矩阵中的 op 记法：`["size"]`、`["empty"]`、`["clear"]`。

## 5. 迭代顺序

- **规范顺序（assert_items 快照口径）：元素值升序，每元素对应其 find 根代表元**——即 `assert_items` 快照 = 按元素值升序排列，每个位置记录该元素的 `find(e)` 返回值（根代表元）。本版无 union，每个元素自身即根，故快照恒等于元素值的升序列表（如 insert(3) insert(1) insert(2) → assert_items `[1, 2, 3]`，每元素 find 返回自身）。union 提案后快照将呈现合并后的等价类分布（如 union(1,2) 后元素 1、2 的 find 均返回同一根，快照对应位置记录该根值）。
- 选择理由：元素值升序是跨语言确定性口径（避免哈希映射迭代序差异）；每元素记录根代表元使 `assert_items` 直接对账等价类分布（教学核心观测）。
- 可迭代性仅对提供迭代能力的语言生效且按**元素值升序**；迭代器只读，不得暴露可变内部状态。

## 6. 演进规则

- 本契约 `spec_version = 1`；矩阵文件 `spec/tests/unionfind.json` 文件头 `spec_version` 必须与此一致（FORMAT.md §5）。
- 任何签名/语义/错误行为变更必须 bump `spec_version`，走开发文档 §11 贡献流程（提案 → 评审 → bump → 五语言同步窗口）；纯文字勘误不 bump，但须评审。
- 每语言实现携带 `SPEC_ID = "dslib.unionfind@1"`，与矩阵对账（开发文档 §3.4）；不一致即 CI 失败。
- 只加不改：**`union(a, b)`（合并两集合——并查集核心操作，词表缺口首要项）、按秩/按规模合并策略定义、`erase`、连通分量计数、`min`/`max`**——均须先修订 `00-naming.md` 词表（或本契约回补定义）再动本文件，首版实现不得自创任何上述方法（§1 裁剪决策逐项登记）。

## 7. 测试矩阵引用

- 矩阵文件：`spec/tests/unionfind.json`（相对本仓库根路径），格式见 `spec/tests/FORMAT.md`。
- 矩阵文件头 `{"adt":"unionfind","spec_version":1}`，与第 6 节一致；矩阵必须覆盖：
  - 空并查集构造 + `assert_size`/`assert_items`（`[]`）+ `empty` 真值 case；
  - **单元素初始化** case（insert 1 次：size = 1，assert_items `[e]`，find 返回 e 自身）；
  - **成体系多元素 insert** case（insert ≥3 个乱序值：size 对账，assert_items 升序对账，逐元素 find 返回自身——本版无 union 的静态观测教学呈现）；
  - `find` 返回值对账 case（找到返回根代表元，本版 = e 本身）；
  - `contains` 真假两分支（含空并查集恒假）；
  - `clear` 后可继续 `insert` case（回到空并查集重新初始化）；
  - `"error":"KEY_EXISTS"`（重复元素 insert）用例至少 1 条；
  - `"error":"NOT_FOUND"`（空并查集 find / 非空并查集 find 不存在元素）用例至少 2 条（FORMAT.md §4 门禁：本结构用到的 KEY_EXISTS/NOT_FOUND 两码各至少 1 条，已全覆盖）。
