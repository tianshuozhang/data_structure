# 双向链表（DoublyLinkList，带头结点）契约（spec/containers/doublylinklist.md）

> spec_version: 1
> 本文件是五语言（C++ / Python / R / Ruby / PHP）双向链表实现的唯一契约依据。方法名严格取自 `spec/00-naming.md` 封闭词表；错误码严格取自 `spec/errors.json`。与本文冲突的实现一律以本文为准；改本文须走贡献流程（开发文档 §11：提案 Issue → 契约评审 → bump spec_version → 五语言同步窗口）。
> 本实现类常量/属性：`SPEC_ID = "dslib.doublylinklist@1"`。
> 行为语义与 `spec/containers/linklist.md`（若已存在）逐条一致；双向链表与单链表在本契约层面的差异只体现在复杂度表（见第 4 节注记）。

## 1. 概述与教材对应

- 双向链表（带头结点）是线性表的链式存储之一：每个结点含 `prev` / `next` 两个指针与数据域；头结点不存数据，空表时头结点的 `next` 指向尾哨兵（或空）且对称成立。插入/删除只改指针、不移动元素；定位（按下标访问）仍需沿链行走。
- 教材对应：
  - 严蔚敏《数据结构（C 语言版）》§2.3 线性表的链式表示和实现——双向链表小节（带头结点、`prior`/`next` 双向指针及插入/删除指针修改顺序）。
  - 王道《数据结构考研复习指导》第 2 线性表章——双链表小节：带头结点双链表的建立、插入（`p->next->prior = s` 等四步指针操作）与删除。
- 教材伪码为 1-based 下标，本库内部一律 0-based（实现文件头注释必须说明此差异，见开发文档 §6）。
- 「双向」「带头结点」是存储实现细节，本契约只约束行为；公开 API 与单链表契约完全同构（方法集、有效范围、错误码、迭代顺序均一致），唯一差异是复杂度上界的达成方式（见第 4 节）。

## 2. 状态不变量

设内部存储为带 `prev`/`next` 双向指针的结点序列（含头结点），`size()` 为公开规模观测，则任意公开方法调用前后不变量恒成立：

1. `size() == 实际元素结点个数`（不含头结点/尾哨兵；代码中须有直接对应物，如 `size_` 字段）。
2. 正序遍历（头结点沿 `next`）与逆序遍历（尾沿 `prev` 回头结点）得到同一元素序列的正序与反序；任意结点满足 `node->next->prev == node`（双向对称性）。
3. `empty() == (size() == 0)`；空表时不存在任何有效下标，任何 `get_at/set_at/insert_at/remove_at` 必须按第 4 节抛 `dslib.BOUNDS` / `dslib.INVALID`。
4. 任何方法不得违反「fail before mutate」：抛错路径下 `size()` 与元素序列保持不变（开发文档 §5.5.1 第 4 条）。

## 3. 构造 / 初值 / 复制语义（五语言分别写明）

- **C++**：默认值语义。`DoublyLinkList<T> l;` 构造空表（仅头结点）；拷贝构造/拷贝赋值为元素深拷贝（值拷贝）；引用语义须显式用指针/引用实现，本契约不提供。
- **Python**：`DoublyLinkList()` 返回对象为引用语义；赋值（`b = a`）为别名，不复制；深拷贝须显式 `copy.deepcopy(a)`。`__init__` 构造空表，不接受参数（本版不提供容量/初始元素参数）。
- **R（R6）**：`DoublyLinkList$new()` 返回引用语义对象；赋值为别名；**必须**提供 `$clone()` 方法做深拷贝（开发文档 §5 R 条目），clone 后两个对象互不影响。`new()` 构造空表。
- **Ruby**：`Ds::DoublyLinkList.new` 返回引用语义对象；赋值为别名；深拷贝由使用方自行 `Marshal`/`dup`（本版不提供专用 clone 方法）。`new` 构造空表。
- **PHP**：`new DsLib\DoublyLinkList()` 返回引用语义对象（PHP 对象赋值即引用计数别名）；深拷贝须显式 `clone`（语言内建 `__clone` 语义，本版不额外定制）。`new` 构造空表。
- 五语言初值一致：新构造的表 `size() == 0` 且 `empty()` 为真。本版不提供带初始元素列表的构造重载。

## 4. 方法契约

方法集与 linklist 契约完全相同，严格来自 `spec/00-naming.md` §1.1 与 §1.3：`get_at / set_at / insert_at / remove_at / append / size / empty / clear / contains`。以下签名中元素记作 `e`，下标记作 `i`，参数名五语言同形（00-naming §4）。

有效下标范围：读/写/删 `0 <= i < size()`；插入 `0 <= i <= size()`（`i == size()` 等价于尾部插入）。

| # | 方法 | 签名（同形记法） | 前置条件 | 后置条件 | 复杂度（best/avg/worst/space） | 错误行为 |
|---|---|---|---|---|---|---|
| 1 | `get_at(i)` | `const T&/T get_at(int i)` | `0 <= i < size()` | 只读返回下标 i 的元素；不改状态 | O(1)/O(n)/O(n)/O(1) | 越界抛 `dslib.BOUNDS`（cpp `std::out_of_range` / py `IndexError` / R `simpleError` / Ruby `RuntimeError` / PHP `OutOfRangeException`，消息必须含 `"dslib.BOUNDS"`） |
| 2 | `set_at(i, e)` | `void set_at(int i, T e)` | `0 <= i < size()` | 下标 i 元素被 `e` 替换；`size` 不变 | O(1)/O(n)/O(n)/O(1) | 越界抛 `dslib.BOUNDS`（同上映射） |
| 3 | `insert_at(i, e)` | `void insert_at(int i, T e)` | `0 <= i <= size()` | `size` 增 1；`e` 位于下标 i，其后元素右移 | O(1)/O(n)/O(n)/O(1) | `i < 0` 抛 `dslib.INVALID`（cpp `std::invalid_argument` / py `ValueError` / R `simpleError` / Ruby `ArgumentError` / PHP `InvalidArgumentException`，消息必须含 `"dslib.INVALID"`）；`i > size()` 抛 `dslib.BOUNDS`（同 get_at 映射，消息必须含 `"dslib.BOUNDS"`） |
| 4 | `remove_at(i)` | `T remove_at(int i)` | `0 <= i < size()` | 移除下标 i 元素并**返回被移除元素**；`size` 减 1 | O(1)/O(n)/O(n)/O(1) | 越界抛 `dslib.BOUNDS`（同 get_at 映射） |
| 5 | `append(e)` | `void append(T e)` | 无 | `size` 增 1；`e` 成为尾元素 | O(1)/O(1)/O(1)/O(1)（双向链表持尾指针，严格 O(1)，无单链表「先走至尾」的 O(n) 情形） | 无 |
| 6 | `size()` | `std::size_t/int size()` | 无 | 返回元素个数 | O(1)/O(1)/O(1)/O(1) | 无 |
| 7 | `empty()` | `bool empty()` | 无 | 空返回真，否则假 | O(1)/O(1)/O(1)/O(1) | 无 |
| 8 | `clear()` | `void clear()` | 无 | `size == 0`，元素全部移除 | O(1)/O(n)/O(n)/O(1)（逐结点析构遍历） | 无 |
| 9 | `contains(e)` | `bool contains(T e)` | 无 | 含等于 `e` 的元素返回真，否则假 | O(1)/O(n)/O(n)/O(1) | 无 |

补充约定：

- **复杂度表为上界承诺，与 linklist 契约一致；实现可利用双向性缩短实际行走但不改变上界**。例如 `get_at(size()-1)` / `remove_at(size()-1)` / `set_at(size()-1)` 可从尾哨兵向头回走，使尾端操作实际 O(1)（王道教材「双链表找前驱 O(1)」的落点）；本契约不要求、也不禁止该优化，仅承诺上界不变（定位类仍按 O(n) 上界陈述）。实现文件头复杂度表如体现「尾端 O(1)」的实际写法，须与代码一致（开发文档 §5.5.1 第 2 条）。
- 所有抛错点先检查后变更（fail before mutate）：`insert_at(负)` / `remove_at(越界)` 等在非法路径上不产生任何状态变化（不变量 4）。
- `remove_at` 返回被移除元素（00-naming §1.3、FORMAT.md §1），result 记录即该值。
- `contains` 采用等值比较（`==`）；不定义自定义相等谓词参数（本版）。
- 无参方法在矩阵中的 op 记法：`["size"]`、`["empty"]`、`["clear"]`。

## 5. 迭代顺序

- **规范顺序：头 → 尾（即元素下标次序 0, 1, …, size()-1）**。这是 `assert_items` / `debug_repr` 快照与可迭代语言（Ruby `each` + `include Enumerable`、Python `__iter__`、C++ `begin/end`）共享的唯一顺序承诺，与 linklist 契约一致。
- 示例：空表上 `append(1) append(2) insert_at(0, 0)` 后规范顺序为 `[0, 1, 2]`。
- 本契约的可迭代性仅对提供迭代能力的语言生效；迭代器只读，不得暴露可变内部状态。
- 逆序（尾 → 头）不是本库承诺；如需逆序观察，用例应通过 `remove_at(size()-1)` 序列自行表达。

## 6. 演进规则

- 本契约 `spec_version = 1`；矩阵文件 `spec/tests/doublylinklist.json` 文件头 `spec_version` 必须与此一致（FORMAT.md §5）。
- 任何签名/语义/错误行为变更必须 bump `spec_version`，走开发文档 §11 贡献流程（提案 → 评审 → bump → 五语言同步窗口）；纯文字勘误不 bump，但须评审。
- 每语言实现携带 `SPEC_ID = "dslib.doublylinklist@1"`，与矩阵对账（开发文档 §3.4）；不一致即 CI 失败。
- 只加不改：新增操作（如 `push_front` / `pop_back`）须先修订 `00-naming.md` 词表再动本文件。

## 7. 测试矩阵引用

- 矩阵文件：`spec/tests/doublylinklist.json`（相对本仓库根路径），格式见 `spec/tests/FORMAT.md`。
- 矩阵文件头 `{"adt":"doublylinklist","spec_version":1}`，与第 6 节一致；矩阵必须覆盖：append/insert_at/get_at/set_at/remove_at 的正序逐步教学 case、`assert_size`/`assert_items` 用例、`"error":"BOUNDS"` 与 `"error":"INVALID"` 用例（覆盖 errors.json 中本结构用到的两个码；与 linklist 矩阵行为用例同构）。
