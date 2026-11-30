# 单链表（LinkList）契约（spec/containers/linklist.md）

> spec_version: 1
> 本文件是五语言（C++ / Python / R / Ruby / PHP）单链表实现的唯一契约依据。方法名严格取自 `spec/00-naming.md` 封闭词表；错误码严格取自 `spec/errors.json`。与本文冲突的实现一律以本文为准；改本文须走贡献流程（开发文档 §11：提案 Issue → 契约评审 → bump spec_version → 五语言同步窗口）。
> 本实现类常量/属性：`SPEC_ID = "dslib.linklist@1"`。

## 1. 概述与教材对应

- 单链表是链式存储的线性表：元素存放在离散结点中，结点间由指针（next）串联，逻辑次序 == 指针链接次序。
- 教材对应：
  - 严蔚敏《数据结构（C 语言版）》§2.3 线性表的链式表示和实现（单链表：GetElem / ListInsert / ListDelete / 头插法与尾插法建表）。
  - 王道《数据结构考研复习指导》第 2 章线性表，2.3 线性表的链式表示（单链表基本操作、带头结点单链表）。
- 教材伪码为 1-based 下标，本库内部一律 0-based（实现文件头注释必须说明此差异，见开发文档 §6）。
- **行为契约与顺序表（seqlist）完全一致**：线性表的行为契约不依赖存储载体，本文件第 2~5 节与 seqlist 契约逐条同义；差异仅在复杂度表（第 4 节）。两实现未来跑各自矩阵，可对同批行为用例交叉验证。
- **带头结点（dummy head）是实现细节，不外泄**：结点结构、头结点存在性均属内部表示，任何公开方法不得暴露结点/指针/头结点；对外可观测的只有「下标定位的元素序列」。

## 2. 状态不变量

设内部存储为链式结点序列，`size()` 为公开规模观测，则任意公开方法调用前后不变量恒成立：

1. `size() == 实际结点中有效元素个数`（代码中须有直接对应物，如 `size_` 字段，或遍历计数；若用遍历计数则 `size()` 本身 O(n)，与第 4 节复杂度表一致方可）。
2. 元素的逻辑下标序列 == 沿 next 指针从头结点后第一个有效结点起顺序枚举的次序（即迭代顺序，见第 5 节）。
3. `empty() == (size() == 0)`；空表上不存在任何有效下标。
4. 任何方法不得违反「fail before mutate」：抛错路径下 `size()` 与元素序列保持不变（开发文档 §5.5.1 第 4 条）。

## 3. 构造 / 初值 / 复制语义（五语言分别写明）

- **C++**：默认值语义。`LinkList<T> l;` 构造空表；拷贝构造/拷贝赋值为元素深拷贝（逐结点复制，非指针共享）；引用语义须显式用指针/引用实现，本契约不提供。
- **Python**：`LinkList()` 返回对象为引用语义；赋值（`b = a`）为别名，不复制；深拷贝须显式 `copy.deepcopy(a)`。`__init__` 构造空表，不接受参数（本版不提供容量参数——链表无容量概念）。
- **R（R6）**：`LinkList$new()` 返回引用语义对象；赋值为别名；**必须**提供 `$clone()` 方法做深拷贝（开发文档 §5 R 条目），clone 后两个对象互不影响。`new()` 构造空表。
- **Ruby**：`Ds::LinkList.new` 返回引用语义对象；赋值为别名；深拷贝由使用方自行 `Marshal`/`dup`（本版不提供专用 clone 方法）。`new` 构造空表。
- **PHP**：`new DsLib\LinkList()` 返回引用语义对象（PHP 对象赋值即引用计数别名）；深拷贝须显式 `clone`（语言内建 `__clone` 语义，本版不额外定制）。`new` 构造空表。
- 五语言初值一致：新构造的链表 `size() == 0` 且 `empty()` 为真。本版不提供带初始元素列表的构造重载。

## 4. 方法契约

方法集严格来自 `spec/00-naming.md` §1.3 与 §1.2：`get_at / set_at / insert_at / remove_at / append / size / empty / clear / contains`。以下签名中元素记作 `e`，下标记作 `i`，参数名五语言同形（00-naming §4）。

有效下标范围与顺序表（seqlist）契约**完全一致**：读/写/删的合法 `i` 为 `0 ≤ i < size()`；插入/追加的合法 `i` 为 `0 ≤ i ≤ size()`（`i == size()` 即尾插）。

| # | 方法 | 签名（同形记法） | 前置条件 | 后置条件 | 复杂度（best/avg/worst/space，链式单链表） | 错误行为 |
|---|---|---|---|---|---|---|
| 1 | `get_at(i)` | `const T&/T get_at(i)` | `0 ≤ i < size()` | 只读返回下标 i 的元素；不改状态 | 定位须遍历：O(1)/O(n)/O(n)/O(1) | 越界（`i > size-1`）抛 `dslib.BOUNDS`（异常类型按 errors.json：cpp `std::out_of_range` / py `IndexError` / R `simpleError` / Ruby `RuntimeError` / PHP `OutOfRangeException`，消息必须含 `"dslib.BOUNDS"`）；`i < 0` 抛 `dslib.INVALID`（cpp `std::invalid_argument` / py `ValueError` / R `simpleError` / Ruby `ArgumentError` / PHP `InvalidArgumentException`，消息必须含 `"dslib.INVALID"`）——与 seqlist 契约同约定 |
| 2 | `set_at(i, e)` | `void set_at(i, T e)` | `0 ≤ i < size()` | 下标 i 的元素被替换为 e；`size` 不变 | 定位遍历后原位改写：O(1)/O(n)/O(n)/O(1) | 同 `get_at`：越界抛 `BOUNDS`、负数抛 `INVALID`；先检查后改写（fail before mutate） |
| 3 | `insert_at(i, e)` | `void insert_at(i, T e)` | `0 ≤ i ≤ size()` | e 插入为下标 i 的元素，原 i 及其后元素右移；`size` 增 1 | 定位 O(n) + 改链 O(1)：best O(1)（i==0 头插）/ avg O(n) / worst O(n) / space O(1)（新建 1 结点） | `i < 0` 抛 `dslib.INVALID`；`i > size()` 抛 `dslib.BOUNDS`（同上映射） |
| 4 | `remove_at(i)` | `T remove_at(i)` | `0 ≤ i < size()` | 移除下标 i 的元素并**返回被移除元素**；其后元素左移；`size` 减 1 | 定位 O(n) + 改链 O(1)：best O(1)（i==0）/ avg O(n) / worst O(n) / space O(1) | 越界抛 `dslib.BOUNDS`（同上映射）；空表上任何 `i` 必然越界，同样抛 `BOUNDS`（空表不是独立错误码场景，见 errors.json：EMPTY 仅用于「对空结构执行需要元素的操作」，下标类操作一律 BOUNDS） |
| 5 | `append(e)` | `void append(e)` | 无 | e 成为新的尾部元素；`size` 增 1 | 无尾指针缓存则须遍历到尾：O(1)/O(n)/O(n)/O(1)；若实现维护尾指针缓存可写到 best O(1)/O(1)/O(1)，但尾指针缓存是实现细节不外泄（第 1 节） | 无 |
| 6 | `size()` | `std::size_t/int size()` | 无 | 返回元素个数 | O(1)/O(1)/O(1)/O(1)（须维护 size_ 字段；若靠遍历计数则为 O(n)，本契约要求 O(1)） | 无 |
| 7 | `empty()` | `bool empty()` | 无 | 空返回真，否则假 | O(1)/O(1)/O(1)/O(1) | 无 |
| 8 | `clear()` | `void clear()` | 无 | `size == 0`，全部结点释放/移除 | O(n)/O(n)/O(n)/O(1)（须逐结点释放） | 无 |
| 9 | `contains(e)` | `bool contains(T e)` | 无 | 序列中存在等于 e 的元素返回真，否则假；只读 | 沿链顺序比较：O(1)/O(n)/O(n)/O(1) | 无 |

补充约定：

- 所有抛错点先检查后变更（fail before mutate）；`get_at`/`set_at`/`insert_at`/`remove_at` 在越界路径上不产生任何状态变化（不变量 4）。
- `remove_at` 返回被移除元素（00-naming §1.3、FORMAT.md §1），result 记录即该值。
- `insert_at(size(), e)` 合法且等价于 `append(e)`；`append` 是规范方法，不是 `insert_at` 的别名（两者都进入测试矩阵）。
- `contains` 按值相等判定（同 seqlist 语义），不按引用/指针相等。
- 无参方法在矩阵中的 op 记法：`["size"]`、`["empty"]`、`["clear"]`。
- 复杂度表与顺序表（seqlist）契约的差异是两实现唯一的契约级差异：链式定位靠遍历（get_at O(n)），插入/删除本身改链 O(1)（定位 O(n)）；顺序表定位 O(1)、插入/删除需搬移 O(n)。

## 5. 迭代顺序

- **规范顺序：下标正序（0 → size()-1）**，即链上沿 next 指针的自然顺序。这是 `assert_items` / `debug_repr` 快照与 Ruby `each`（`include Enumerable`）、Python `__iter__`、C++ `begin/end` 等共享的唯一顺序承诺。
- 示例：`append(1) append(2) insert_at(0, 0)` 后规范顺序为 `[0, 1, 2]`。
- 本契约的可迭代性仅对提供迭代能力的语言生效；迭代器只读，不得暴露可变内部状态（不得外泄结点/next 指针）。
- 逆序不是本库承诺；如需逆序观察，用例应通过 `remove_at(size()-1)` 序列自行表达。

## 6. 演进规则

- 本契约 `spec_version = 1`；矩阵文件 `spec/tests/linklist.json` 文件头 `spec_version` 必须与此一致（FORMAT.md §5）。
- 任何签名/语义/错误行为变更必须 bump `spec_version`，走开发文档 §11 贡献流程（提案 → 评审 → bump → 五语言同步窗口）；纯文字勘误不 bump，但须评审。
- 每语言实现携带 `SPEC_ID = "dslib.linklist@1"`，与矩阵对账（开发文档 §3.4）；不一致即 CI 失败。
- 只加不改：新增操作（如按值删除 `erase`）须先修订 `00-naming.md` 词表再动本文件。
- 与 seqlist 契约的行为条款（第 2/3/5 节及第 4 节的语义、错误行为）有意保持逐条同义；修改任一文件的这些条款必须同步评审另一文件（行为契约不依赖载体原则）。

## 7. 测试矩阵引用

- 矩阵文件：`spec/tests/linklist.json`（相对本仓库根路径），格式见 `spec/tests/FORMAT.md`。
- 矩阵文件头 `{"adt":"linklist","spec_version":1}`，与第 6 节一致；矩阵必须覆盖：get_at/set_at/insert_at/remove_at/append/contains 的正序逐步教学 case、`assert_size`/`assert_items` 用例、`"error":"BOUNDS"` 用例（覆盖 errors.json 的 BOUNDS 码，含读越界、写越界、插越界、删越界与空表删）。
- 矩阵行为用例与 seqlist 矩阵（未来产出）须保持同批 error/断言/教学 case，保证两实现跑同一行为不同矩阵可交叉验证。
