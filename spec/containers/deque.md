# 双端队列（Deque）契约（spec/containers/deque.md）

> spec_version: 1
> 本文件是五语言（C++ / Python / R / Ruby / PHP）双端队列实现的唯一契约依据。方法名严格取自 `spec/00-naming.md` 封闭词表；错误码严格取自 `spec/errors.json`。与本文冲突的实现一律以本文为准；改本文须走贡献流程（开发文档 §11：提案 Issue → 契约评审 → bump spec_version → 五语言同步窗口）。
> 本实现类常量/属性：`SPEC_ID = "dslib.deque@1"`。

## 1. 概述与教材对应

- 双端队列（double-ended queue，deque）是两端均允许插入与删除的受限线性表：可在头端与尾端分别执行压入（push_front / push_back）与弹出（pop_front / pop_back）操作。
- 教材对应：
  - 严蔚敏《数据结构（C 语言版）》§3.4 队列（双端队列为队列的拓展形态，对照阅读其队列定义与受限讨论）。
  - 王道《数据结构考研复习指导》第 3 章栈和队列，3.2 队列（双端队列/受限双端队列考点，约 P64 起）。
- 教材伪码为 1-based 下标，本库内部一律 0-based（实现文件头注释必须说明此差异，见开发文档 §6）。
- 存储载体（顺序/链式）是实现细节，本契约只约束行为，不指定载体；两种实现的均摊复杂度承诺一致。
- 受限变体（输入/输出受限双端队列）不是本库承诺；本契约提供完整双端操作。

## 2. 状态不变量

设内部存储为 `items`，`size()` 为公开规模观测，则任意公开方法调用前后不变量恒成立：

1. `size() == items 中实际元素个数`（代码中须有直接对应物，如 `size_` 字段或存储长度本身）。
2. **规范顺序（见第 5 节）为头→尾**；头端元素即该顺序第一个元素，尾端元素即该顺序最后一个元素。`pop_front` 移除并返回该顺序第一个元素；`pop_back` 移除并返回该顺序最后一个元素。
3. `empty() == (size() == 0)`；空队列时两端均不存在元素，`pop_front` / `pop_back` 必须抛 `dslib.EMPTY`。
4. 任何方法不得违反「fail before mutate」：抛错路径下 `size()` 与元素序列保持不变（开发文档 §5.5.1 第 4 条）。

## 3. 构造 / 初值 / 复制语义（五语言分别写明）

- **C++**：默认值语义。`Deque<T> d;` 构造空队列；拷贝构造/拷贝赋值为元素深拷贝（值拷贝）；引用语义须显式用指针/引用实现，本契约不提供。
- **Python**：`Deque()` 返回对象为引用语义；赋值（`b = a`）为别名，不复制；深拷贝须显式 `copy.deepcopy(a)`。`__init__` 构造空队列，不接受参数（本版不提供容量参数）。
- **R（R6）**：`Deque$new()` 返回引用语义对象；赋值为别名；**必须**提供 `$clone()` 方法做深拷贝（开发文档 §5 R 条目），clone 后两个对象互不影响。`new()` 构造空队列。
- **Ruby**：`Ds::Deque.new` 返回引用语义对象；赋值为别名；深拷贝由使用方自行 `Marshal`/`dup`（本版不提供专用 clone 方法）。`new` 构造空队列。
- **PHP**：`new DsLib\Deque()` 返回引用语义对象（PHP 对象赋值即引用计数别名）；深拷贝须显式 `clone`（语言内建 `__clone` 语义，本版不额外定制）。`new` 构造空队列。
- 五语言初值一致：新构造的队列 `size() == 0` 且 `empty()` 为真。本版不提供带初始元素列表的构造重载。

## 4. 方法契约

方法集严格来自 `spec/00-naming.md` §1.4 双端行与 §1.1 通用行：`push_front / push_back / pop_front / pop_back / size / empty / clear`。

**关于两端只读观测的边界裁定（本版定死，不改词表）**：词表中 `front` 登记在队列行（`dequeue` 对应的只读队头观测），未为双端行提供 `back`。因本契约要求两端观测语义对称或干脆都不提供，且禁止修改 `00-naming.md`，故本版**不提供 `front` 只读观测方法**：头端语义通过 `pop_front` 返回值承载，尾端语义通过 `pop_back` 返回值承载（「back 观测本版不提供，back 语义通过 pop_back 返回值承载；front 同理不提供，front 语义通过 pop_front 返回值承载」）。测试矩阵中观测两端元素一律用「push 后立即 pop」观测法。未来若要引入只读观测，须先走 §11 流程修订词表，再 bump 本文件版本。

以下签名中元素记作 `e`，参数名五语言同形（00-naming §4）。

| # | 方法 | 签名（同形记法） | 前置条件 | 后置条件 | 复杂度（best/avg/worst/space） | 错误行为 |
|---|---|---|---|---|---|---|
| 1 | `push_front(e)` | `void push_front(T e)` | 无（接受任意可存储元素） | `size` 增 1；`e` 成为规范顺序（头→尾）的第一个元素 | O(1)/O(1)/O(1)/O(1)（顺序实现按均摊；链式严格 O(1)） | 无（本版不定义容量上限错误） |
| 2 | `push_back(e)` | `void push_back(T e)` | 无 | `size` 增 1；`e` 成为规范顺序的最后一个元素 | O(1)/O(1)/O(1)/O(1)（同上） | 无 |
| 3 | `pop_front()` | `T pop_front()` | 队列非空 | 移除头端元素并**返回被移除元素**（即规范顺序第一个元素）；`size` 减 1 | O(1)/O(1)/O(1)/O(1) | 空队列抛 `dslib.EMPTY`（异常类型按 errors.json：cpp `std::out_of_range` / py `IndexError` / R `simpleError` / Ruby `RuntimeError` / PHP `OutOfRangeException`，消息必须含 `"dslib.EMPTY"`） |
| 4 | `pop_back()` | `T pop_back()` | 队列非空 | 移除尾端元素并**返回被移除元素**（即规范顺序最后一个元素）；`size` 减 1 | O(1)/O(1)/O(1)/O(1) | 空队列抛 `dslib.EMPTY`（同上映射） |
| 5 | `size()` | `std::size_t/int size()` | 无 | 返回元素个数 | O(1)/O(1)/O(1)/O(1) | 无 |
| 6 | `empty()` | `bool empty()` | 无 | 空返回真，否则假 | O(1)/O(1)/O(1)/O(1) | 无 |
| 7 | `clear()` | `void clear()` | 无 | `size == 0`，元素全部移除 | O(1)/O(n)/O(n)/O(1)（元素析构/析构遍历；顺序结构长度字段重置则为 O(1)~O(n)，按实现注明） | 无 |

补充约定：

- 所有抛错点先检查后变更（fail before mutate），`pop_front` / `pop_back` 在空队列上不产生任何状态变化（不变量 4）。
- `pop_front` / `pop_back` 返回被移除元素（00-naming §1.4、FORMAT.md §1），result 记录即该值。
- 无参方法在矩阵中的 op 记法：`["pop_front"]`、`["pop_back"]`、`["size"]`、`["empty"]`、`["clear"]`。

## 5. 迭代顺序

- **规范顺序：头 → 尾（即 push_back 次序视角；`push_front` 插入的元素出现在该顺序更靠前的位置）**。这是 `assert_items` / `debug_repr` 快照与 Ruby `each`（`include Enumerable`）共享的唯一顺序承诺。
- 示例：依次 `push_back(1) push_back(2) push_front(0)`，规范顺序为 `[0, 1, 2]`。
- 本契约的可迭代性仅对提供迭代能力的语言（Ruby `each`、Python `__iter__`、C++ `begin/end` 等）生效；迭代器只读，不得暴露可变内部状态。
- 逆序（尾→头）不是本库承诺；如需逆序观察，用例应通过 `pop_back` 序列自行表达。

## 6. 演进规则

- 本契约 `spec_version = 1`；矩阵文件 `spec/tests/deque.json` 文件头 `spec_version` 必须与此一致（FORMAT.md §5）。
- 任何签名/语义/错误行为变更必须 bump `spec_version`，走开发文档 §11 贡献流程（提案 → 评审 → bump → 五语言同步窗口）；纯文字勘误不 bump，但须评审。
- 每语言实现携带 `SPEC_ID = "dslib.deque@1"`，与矩阵对账（开发文档 §3.4）；不一致即 CI 失败。
- 只加不改：新增操作（如只读 `front` / `back` 观测、受限变体支持）须先修订 `00-naming.md` 词表再动本文件；本版两端观测缺口以第 4 节裁定为准，不得由实现擅自行自补。

## 7. 测试矩阵引用

- 矩阵文件：`spec/tests/deque.json`（相对本仓库根路径），格式见 `spec/tests/FORMAT.md`。
- 矩阵文件头 `{"adt":"deque","spec_version":1}`，与第 6 节一致；矩阵必须覆盖：双端交替操作（push_front / push_back 混合，pop_front / pop_back 混合）的正序逐步教学 case、`assert_size` / `assert_items` 用例、`"error":"EMPTY"` 用例 **≥2 条（front 端与 back 端各一）**（覆盖 errors.json 的 EMPTY 码）。
