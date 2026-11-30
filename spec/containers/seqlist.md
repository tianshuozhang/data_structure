# 顺序表（seqlist）契约（spec/containers/seqlist.md）

> spec_version: 1
> 本文件是五语言（C++ / Python / R / Ruby / PHP）顺序表实现的唯一契约依据。方法名严格取自 `spec/00-naming.md` 封闭词表；错误码严格取自 `spec/errors.json`。与本文冲突的实现一律以本文为准；改本文须走贡献流程（开发文档 §11：提案 Issue → 契约评审 → bump spec_version → 五语言同步窗口）。
> 本实现类常量/属性：`SPEC_ID = "dslib.seqlist@1"`。

## 1. 概述与教材对应

- 顺序表是线性表的顺序存储实现：元素存放在一段连续存储中，逻辑相邻即物理相邻，下标访问是其独有优势。
- 教材对应：
  - 严蔚敏《数据结构（C 语言版）》§2.2 线性表的顺序表示和实现（顺序表定义、InsertList/DeleteList 伪码、移动元素代价分析）。
  - 王道《数据结构考研复习指导》第 2 章线性表，2.2 顺序表（约 P38 起）：按位插入/删除、按值查找（LocateElem）。
- 教材伪码为 1-based 下标，本库内部一律 0-based（实现文件头注释必须说明此差异，见开发文档 §6）。
- 本契约只约束行为不指定载体细节（动态数组扩容策略是实现自由度），但复杂度承诺按顺序表特性如实给出（第 4 节）。
- `contains` 即教材 LocateElem（按值查找第一个等值元素）的谓词化版本：只回答「存在与否」，不返回位置（本版不提供 locate 位置返回方法；如需须先修订 00-naming 词表）。

## 2. 状态不变量

设内部存储为 `items`，`size()` 为公开规模观测，则任意公开方法调用前后不变量恒成立：

1. `size() == items 中实际元素个数`（代码中须有直接对应物，如 `size_` 字段或存储长度本身）。
2. 对任意合法下标 `i ∈ [0, size-1]`：`get_at(i)` 返回第 `i` 个元素；元素唯一规范顺序即下标正序（第 5 节）。
3. `empty() == (size() == 0)`；空表上 `get_at/set_at/remove_at/contains` 之外的按下标操作均无合法下标，`get_at/set_at/remove_at` 必须抛错（第 4 节）。`contains` 对空表恒返回 `false`，不抛错。
4. 任何方法不得违反「fail before mutate」：抛错路径下 `size()` 与元素序列保持不变（开发文档 §5.5.1 第 4 条）。

## 3. 构造 / 初值 / 复制语义（五语言分别写明）

- **C++**：默认值语义。`SeqList<T> s;` 构造空表；拷贝构造/拷贝赋值为元素深拷贝（值拷贝）；引用语义须显式用指针/引用实现，本契约不提供。
- **Python**：`SeqList()` 返回对象为引用语义；赋值（`b = a`）为别名，不复制；深拷贝须显式 `copy.deepcopy(a)`。`__init__` 构造空表，不接受参数（本版不提供容量参数）。
- **R（R6）**：`SeqList$new()` 返回引用语义对象；赋值为别名；**必须**提供 `$clone()` 方法做深拷贝（开发文档 §5 R 条目），clone 后两个对象互不影响。`new()` 构造空表。
- **Ruby**：`Ds::SeqList.new` 返回引用语义对象；赋值为别名；深拷贝由使用方自行 `Marshal`/`dup`（本版不提供专用 clone 方法）。`new` 构造空表。
- **PHP**：`new DsLib\SeqList()` 返回引用语义对象（PHP 对象赋值即引用计数别名）；深拷贝须显式 `clone`（语言内建 `__clone` 语义，本版不额外定制）。`new` 构造空表。
- 五语言初值一致：新构造的顺序表 `size() == 0` 且 `empty()` 为真。本版不提供带初始元素列表的构造重载。

## 4. 方法契约

方法集严格来自 `spec/00-naming.md` §1.1、§1.2 与 §1.3：`get_at / set_at / insert_at / remove_at / append / size / empty / clear`（通用观测）+ `contains`（查找谓词）。以下签名中元素记作 `e`、下标记作 `i`，参数名五语言同形（00-naming §4）。

| # | 方法 | 签名（同形记法） | 前置条件 | 后置条件 | 复杂度（best/avg/worst/space） | 错误行为 |
|---|---|---|---|---|---|---|
| 1 | `get_at(i)` | `const T&/T get_at(int i)` | `i ∈ [0, size-1]` | 只读返回下标 `i` 的元素；不改状态 | O(1)/O(1)/O(1)/O(1) | 越界（`i > size-1`）抛 `dslib.BOUNDS`；`i < 0` 抛 `dslib.INVALID`（errors.json：cpp `std::out_of_range` / `std::invalid_argument`、py `IndexError` / `ValueError`、R `simpleError`、Ruby `RuntimeError` / `ArgumentError`、PHP `OutOfRangeException` / `InvalidArgumentException`，消息必须含对应 `"dslib.<CODE>"`） |
| 2 | `set_at(i, e)` | `void set_at(int i, T e)` | `i ∈ [0, size-1]` | 下标 `i` 元素被 `e` 替换；`size` 不变 | O(1)/O(1)/O(1)/O(1) | 同 `get_at`：越界抛 `BOUNDS`、负数抛 `INVALID` |
| 3 | `insert_at(i, e)` | `void insert_at(int i, T e)` | `i ∈ [0, size]`（**含两端**：`i == 0` 为头插、`i == size` 为尾插） | `e` 成为新下标 `i` 的元素，原 `[i, size-1]` 元素各右移一位；`size` 增 1 | O(1)/O(n)/O(n)/O(1)（avg/worst 移动 `size - i` 个元素；`i == size` 时 best 为 0 次移动；触发扩容另计均摊，见下） | 越界（`i > size`）抛 `BOUNDS`；`i < 0` 抛 `INVALID` |
| 4 | `remove_at(i)` | `T remove_at(int i)` | `i ∈ [0, size-1]` | 移除下标 `i` 元素并**返回被移除元素**；其右元素各左移一位；`size` 减 1 | O(1)/O(n)/O(n)/O(1)（移动 `size - 1 - i` 个元素） | 越界（含空表上任何 `i`）抛 `BOUNDS`；`i < 0` 抛 `INVALID` |
| 5 | `append(e)` | `void append(T e)` | 无 | `e` 成为新末尾元素；`size` 增 1 | O(1)均摊/O(1)均摊/O(n)单次/O(1)（动态数组倍增/常数因子扩容下均摊 O(1)；单次扩容最坏 O(n)） | 无（本版不定义容量上限错误） |
| 6 | `contains(e)` | `bool contains(T e)` | 无 | 表中存在与 `e` 相等的元素则返回真，否则假；空表恒假 | O(1)/O(n)/O(n)/O(1)（顺序扫描， LocateElem 对应） | 无 |
| 7 | `size()` | `std::size_t/int size()` | 无 | 返回元素个数 | O(1)/O(1)/O(1)/O(1) | 无 |
| 8 | `empty()` | `bool empty()` | 无 | 空返回真，否则假 | O(1)/O(1)/O(1)/O(1) | 无 |
| 9 | `clear()` | `void clear()` | 无 | `size == 0`，元素全部移除 | O(1)/O(n)/O(n)/O(1)（元素析构遍历；长度字段重置则为 O(1)~O(n)，按实现注明） | 无 |

补充约定：

- 所有抛错点先检查后变更（fail before mutate）：`set_at/insert_at/remove_at` 在非法 `i` 上不产生任何状态变化（不变量 4）。
- `remove_at` 返回被移除元素（00-naming §1.3、FORMAT.md §1），result 记录即该值。
- **`insert_at(size, e)` 与 `append(e)` 语义等价**（同为尾插），矩阵以专门 case 对账（第 7 节）。
- 扩容策略（倍增/常数因子）是实现自由度，本契约只锁均摊复杂度上界；不提供缩容承诺。
- `append` 与 `insert_at` 触发扩容时均摊进各自操作的复杂度承诺，不单列 reserve/capacity 方法（本版词表不含）。
- 无参方法在矩阵中的 op 记法：`["size"]`、`["empty"]`、`["clear"]`。

## 5. 迭代顺序

- **规范顺序：下标 0 → size-1（即下标正序）**。这是 `assert_items` / `debug_repr` 快照与可迭代语言构造（Ruby `each`、Python `__iter__`、C++ `begin/end` 等）共享的唯一顺序承诺。
- 示例：`insert_at(0,1)`、`append(2)`、`insert_at(1,3)` 之后规范顺序为 `[1, 3, 2]`。
- 本契约的可迭代性仅对提供迭代能力的语言生效；迭代器只读，不得暴露可变内部状态。
- 本契约不承诺逆序迭代；如需逆序观察，用例应通过 `remove_at(size-1)` 序列自行表达。

## 6. 演进规则

- 本契约 `spec_version = 1`；矩阵文件 `spec/tests/seqlist.json` 文件头 `spec_version` 必须与此一致（FORMAT.md §5）。
- 任何签名/语义/错误行为变更必须 bump `spec_version`，走开发文档 §11 贡献流程（提案 → 评审 → bump → 五语言同步窗口）；纯文字勘误不 bump，但须评审。
- 每语言实现携带 `SPEC_ID = "dslib.seqlist@1"`，与矩阵对账（开发文档 §3.4）；不一致即 CI 失败。
- 只加不改：新增操作（如按值定位返回位置的 `locate`、批量 `extend`）须先修订 `00-naming.md` 词表再动本文件。

## 7. 测试矩阵引用

- 矩阵文件：`spec/tests/seqlist.json`（相对本仓库根路径），格式见 `spec/tests/FORMAT.md`。
- 矩阵文件头 `{"adt":"seqlist","spec_version":1}`，与第 6 节一致；矩阵必须覆盖：
  - get_at/set_at/insert_at/remove_at/append 的正序逐步教学 case（每步 `assert_size` / `assert_items` 对账）；
  - `insert_at(size, e)` 与 `append(e)` 尾插等价性 case；
  - `insert_at(0, e)` 头插 case 与 `append` 尾插 case；
  - `contains` 真假两分支；
  - `"error":"BOUNDS"` 与 `"error":"INVALID"` 用例各至少 1 条（FORMAT.md §4 门禁）。
