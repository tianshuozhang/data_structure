# 栈（Stack）契约（spec/containers/stack.md）

> spec_version: 1
> 本文件是五语言（C++ / Python / R / Ruby / PHP）栈实现的唯一契约依据。方法名严格取自 `spec/00-naming.md` 封闭词表；错误码严格取自 `spec/errors.json`。与本文冲突的实现一律以本文为准；改本文须走贡献流程（开发文档 §11：提案 Issue → 契约评审 → bump spec_version → 五语言同步窗口）。
> 本实现类常量/属性：`SPEC_ID = "dslib.stack@1"`。

## 1. 概述与教材对应

- 栈是后进先出（LIFO）的受限线性表：只允许在栈顶一端插入（push）与删除（pop）。
- 教材对应：
  - 严蔚敏《数据结构（C 语言版）》§3.1 抽象数据类型栈的定义、§3.2 栈的应用（数制转换/括号匹配）、§3.4 队列（对照阅读）。
  - 王道《数据结构考研复习指导》第 3 章栈和队列，3.1 栈（约 P57 起）：顺序栈与链栈基本操作。
- 教材伪码为 1-based 下标，本库内部一律 0-based（实现文件头注释必须说明此差异，见开发文档 §6）。
- 存储载体（顺序/链式）是实现细节，本契约只约束行为，不指定载体；两种实现的均摊复杂度承诺一致。

## 2. 状态不变量

设内部存储为 `items`，`size()` 为公开规模观测，则任意公开方法调用前后不变量恒成立：

1. `size() == items 中实际元素个数`（代码中须有直接对应物，如 `size_` 字段或存储长度本身）。
2. 栈顶即 `items` 的规范顺序（见第 5 节）中最后一个元素；`top()` 恒等价于「该顺序末尾元素的只读观测」。
3. `empty() == (size() == 0)`；空栈时不存在栈顶，`top()` / `pop()` 必须抛 `dslib.EMPTY`。
4. 任何方法不得违反「fail before mutate」：抛错路径下 `size()` 与元素序列保持不变（开发文档 §5.5.1 第 4 条）。

## 3. 构造 / 初值 / 复制语义（五语言分别写明）

- **C++**：默认值语义。`Stack<T> s;` 构造空栈；拷贝构造/拷贝赋值为元素深拷贝（值拷贝）；引用语义须显式用指针/引用实现，本契约不提供。
- **Python**：`Stack()` 返回对象为引用语义；赋值（`b = a`）为别名，不复制；深拷贝须显式 `copy.deepcopy(a)`。`__init__` 构造空栈，不接受参数（本版不提供容量参数）。
- **R（R6）**：`Stack$new()` 返回引用语义对象；赋值为别名；**必须**提供 `$clone()` 方法做深拷贝（开发文档 §5 R 条目），clone 后两个对象互不影响。`new()` 构造空栈。
- **Ruby**：`Ds::Stack.new` 返回引用语义对象；赋值为别名；深拷贝由使用方自行 `Marshal`/`dup`（本版不提供专用 clone 方法）。`new` 构造空栈。
- **PHP**：`new DsLib\Stack()` 返回引用语义对象（PHP 对象赋值即引用计数别名）；深拷贝须显式 `clone`（语言内建 `__clone` 语义，本版不额外定制）。`new` 构造空栈。
- 五语言初值一致：新构造的栈 `size() == 0` 且 `empty()` 为真。本版不提供带初始元素列表的构造重载。

## 4. 方法契约

方法集严格来自 `spec/00-naming.md` §1.1 与 §1.4：`push / pop / top / size / empty / clear`。`peek` 一律视为 `top` 的本地惯用别名（00-naming §3 别名规则），不单列为规范方法，不进入测试矩阵。以下签名中元素记作 `e`，参数名五语言同形（00-naming §4）。

| # | 方法 | 签名（同形记法） | 前置条件 | 后置条件 | 复杂度（best/avg/worst/space） | 错误行为 |
|---|---|---|---|---|---|---|
| 1 | `push(e)` | `void push(T e)` | 无（接受任意可存储元素） | `size` 增 1；`e` 成为新栈顶 | O(1)/O(1)/O(1)/O(1)（顺序实现按均摊；链式严格 O(1)） | 无（本版不定义容量上限错误） |
| 2 | `pop()` | `T pop()` | 栈非空 | 移除栈顶元素并**返回被移除元素**；`size` 减 1 | O(1)/O(1)/O(1)/O(1) | 空栈抛 `dslib.EMPTY`（异常类型按 errors.json：cpp `std::out_of_range` / py `IndexError` / R `simpleError` / Ruby `RuntimeError` / PHP `OutOfRangeException`，消息必须含 `"dslib.EMPTY"`） |
| 3 | `top()` | `const T&/T top()` | 栈非空 | 只读返回栈顶元素；不改状态 | O(1)/O(1)/O(1)/O(1) | 空栈抛 `dslib.EMPTY`（同上映射） |
| 4 | `size()` | `std::size_t/int size()` | 无 | 返回元素个数 | O(1)/O(1)/O(1)/O(1) | 无 |
| 5 | `empty()` | `bool empty()` | 无 | 空返回真，否则假 | O(1)/O(1)/O(1)/O(1) | 无 |
| 6 | `clear()` | `void clear()` | 无 | `size == 0`，元素全部移除 | O(1)/O(n)/O(n)/O(1)（元素析构/析构遍历；顺序表长度字段重置则为 O(1)~O(n)，按实现注明） | 无 |

补充约定：

- 所有抛错点先检查后变更（fail before mutate），`pop`/`top` 在空栈上不产生任何状态变化（不变量 4）。
- `pop` 返回被移除元素（00-naming §1.4、FORMAT.md §1），result 记录即该值。
- 无参方法在矩阵中的 op 记法：`["pop"]`、`["top"]`、`["size"]`、`["empty"]`、`["clear"]`。

## 5. 迭代顺序

- **规范顺序：栈底 → 栈顶（即入栈先后次序）**。这是 `assert_items` / `debug_repr` 快照与 Ruby `each`（`include Enumerable`）共享的唯一顺序承诺。
- 示例：依次 `push(1) push(2) push(3)`，规范顺序为 `[1, 2, 3]`（FORMAT.md §3 示例中 `assert_items` 比对 `[2,1]` 即为两次 push 的正序快照）。
- 本契约的可迭代性仅对提供迭代能力的语言（Ruby `each`、Python `__iter__`、C++ `begin/end` 等）生效；迭代器只读，不得暴露可变内部状态。
- 逆序（栈顶→栈底）不是本库承诺；如需逆序观察，用例应通过 `pop` 序列自行表达。

## 6. 演进规则

- 本契约 `spec_version = 1`；矩阵文件 `spec/tests/stack.json` 文件头 `spec_version` 必须与此一致（FORMAT.md §5）。
- 任何签名/语义/错误行为变更必须 bump `spec_version`，走开发文档 §11 贡献流程（提案 → 评审 → bump → 五语言同步窗口）；纯文字勘误不 bump，但须评审。
- 每语言实现携带 `SPEC_ID = "dslib.stack@1"`，与矩阵对账（开发文档 §3.4）；不一致即 CI 失败。
- 只加不改：新增操作（如批量 push）须先修订 `00-naming.md` 词表再动本文件。

## 7. 测试矩阵引用

- 矩阵文件：`spec/tests/stack.json`（相对本仓库根路径），格式见 `spec/tests/FORMAT.md`。
- 矩阵文件头 `{"adt":"stack","spec_version":1}`，与第 6 节一致；矩阵必须覆盖：push/pop/top 的正序逐步教学 case、`assert_size`/`assert_items` 用例、`"error":"EMPTY"` 用例（覆盖 errors.json 的 EMPTY 码）。
