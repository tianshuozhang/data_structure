# 串（string）契约（spec/containers/string.md）

> spec_version: 1
> 本文件是五语言（C++ / Python / R / Ruby / PHP）串实现的唯一契约依据。方法名严格取自 `spec/00-naming.md` 封闭词表；错误码严格取自 `spec/errors.json`。与本文冲突的实现一律以本文为准；改本文须走贡献流程（开发文档 §11：提案 Issue → 契约评审 → bump spec_version → 五语言同步窗口）。
> 本实现类常量/属性：`SPEC_ID = "dslib.string@1"`。

## 1. 概述与教材对应

- 串（字符串）是**元素类型限定为字符的线性表**：本库按「字符线性表」处理串——每个元素是一个字符（矩阵值域内即短字符串的长度为 1 的特例），`size` 即串长。
- 教材对应：
  - 严蔚敏《数据结构（C 语言版）》§4.1 串类型的定义（串的逻辑结构、基本操作集）、§4.2 串的表示和实现（定长顺序/堆分配/块链）、§4.3 串的模式匹配算法（BF 与 KMP）。
  - 王道《数据结构考研复习指导》（2026 版）第 4 章串：4.1 串的定义和实现（4.1.1 定义、4.1.2 存储结构、4.1.3 基本操作）、4.2 串的模式匹配（4.2.1 简单模式匹配、4.2.2 KMP、4.2.3 KMP 进一步优化）。
- 教材串基本操作集（SubString/Concat/StrCompare/Index 等十余个）**超出 `00-naming.md` 现有词表**（求子串、拼接、按串定位均无对应操作词）。处理规则：按任务单 DOD #2，本版方法集**裁剪到词表内**：`get_at / set_at / insert_at / remove_at / append / size / empty / clear / contains`（即字符线性表全套）；子串/拼接/比较/定位等**一律不自创，待词表扩展提案**（§6）。
- **KMP 匹配算法（含 BF、next 数组）不属于本容器契约**：按开发文档 §9，算法（同 M6 排序）属**算法函数库**范畴，不进入容器公开方法。串的匹配入口（`index`/`match` 类方法名）**待 M6 词表提案**后另行定义；本契约不定义任何 KMP 相关容器方法。
- 教材伪码为 1-based 下标，本库内部一律 0-based（实现文件头注释必须说明此差异，见开发文档 §6）。
- 存储载体（定长顺序/堆分配/块链）是实现细节，本契约只约束行为；复杂度承诺按「以字符为元素的顺序表」如实给出（第 4 节）。

## 2. 状态不变量

设内部存储为 `items`（字符序列），`size()` 为公开规模观测，则任意公开方法调用前后不变量恒成立：

1. `size() == items 中实际字符个数`（代码中须有直接对应物，如 `size_` 字段或存储长度本身）；`size()` 即教材「串长」。
2. 对任意合法下标 `i ∈ [0, size-1]`：`get_at(i)` 返回第 `i` 个字符；元素唯一规范顺序即下标正序（第 5 节）。
3. `empty() == (size() == 0)`；空串即教材「零个字符的串」（注意区分空串 ∅ 与空白串：本契约不设字符集白名单，空白字符与普通字符同等对待）。空串上 `get_at/set_at/remove_at` 必须抛错（第 4 节）；`contains` 对空串恒返回 `false`，不抛错。
4. 任何方法不得违反「fail before mutate」：抛错路径下 `size()` 与字符序列保持不变（开发文档 §5.5.1 第 4 条）。
5. 本契约不设最大串长上限（区别于教材定长顺序存储 MAXSTRLEN 截断语义；超长行为属运行环境资源问题，不定义溢出错误码）。

## 3. 构造 / 初值 / 复制语义（五语言分别写明）

- **C++**：默认值语义。`String s;` 构造空串；拷贝构造/拷贝赋值为字符深拷贝（值拷贝）；引用语义须显式用指针/引用实现，本契约不提供。
- **Python**：`String()` 返回对象为引用语义；赋值（`b = a`）为别名，不复制；深拷贝须显式 `copy.deepcopy(a)`。`__init__` 构造空串，不接受参数。
- **R（R6）**：`String$new()` 返回引用语义对象；赋值为别名；**必须**提供 `$clone()` 方法做深拷贝（开发文档 §5 R 条目），clone 后两个对象互不影响。`new()` 构造空串。
- **Ruby**：`Ds::String.new` 返回引用语义对象；赋值为别名；深拷贝由使用方自行 `Marshal`/`dup`（本版不提供专用 clone 方法）。`new` 构造空串。注意：本类与 Ruby 内建 `String` 不同名空间（`Ds::`），实现文件头须注明这一差异。
- **PHP**：`new DsLib\Str()` 返回引用语义对象（PHP 对象赋值即引用计数别名）；深拷贝须显式 `clone`（语言内建 `__clone` 语义，本版不额外定制）。`new` 构造空串。注意：类名 `String` 在 PHP 是保留字（`Stringable` 亦受语言保留限制），PHP 端类名固定用 `DsLib\Str`，其余语言类名不受影响；此差异由各语言实现文件头注明。
- 五语言初值一致：新构造的串 `size() == 0` 且 `empty()` 为真。本版不提供带初始串面值的构造重载（初始内容用 `append` 逐字符构建）。

## 4. 方法契约

方法集严格来自 `spec/00-naming.md` §1.1、§1.2 与 §1.3：`get_at / set_at / insert_at / remove_at / append / size / empty / clear`（通用观测）+ `contains`（查找谓词）。以下签名中字符元素记作 `e`、下标记作 `i`，参数名五语言同形（00-naming §4）。

| # | 方法 | 签名（同形记法） | 前置条件 | 后置条件 | 复杂度（best/avg/worst/space） | 错误行为 |
|---|---|---|---|---|---|---|
| 1 | `get_at(i)` | `const T&/T get_at(int i)` | `i ∈ [0, size-1]` | 只读返回下标 `i` 的字符；不改状态 | O(1)/O(1)/O(1)/O(1) | 越界（`i > size-1`）抛 `dslib.BOUNDS`；`i < 0` 抛 `dslib.INVALID`（errors.json：cpp `std::out_of_range` / `std::invalid_argument`、py `IndexError` / `ValueError`、R `simpleError`、Ruby `RuntimeError` / `ArgumentError`、PHP `OutOfRangeException` / `InvalidArgumentException`，消息必须含对应 `"dslib.<CODE>"`） |
| 2 | `set_at(i, e)` | `void set_at(int i, T e)` | `i ∈ [0, size-1]`；`e` 为单个字符 | 下标 `i` 字符被 `e` 替换；`size` 不变 | O(1)/O(1)/O(1)/O(1) | 同 `get_at`：越界抛 `BOUNDS`、负数抛 `INVALID` |
| 3 | `insert_at(i, e)` | `void insert_at(int i, T e)` | `i ∈ [0, size]`（**含两端**：`i == 0` 为头插、`i == size` 为尾插）；`e` 为单个字符 | `e` 成为新下标 `i` 的字符，原 `[i, size-1]` 各右移一位；`size` 增 1 | O(1)/O(n)/O(n)/O(1)（移动 `size - i` 个字符；触发扩容另计均摊） | 越界（`i > size`）抛 `BOUNDS`；`i < 0` 抛 `INVALID` |
| 4 | `remove_at(i)` | `T remove_at(int i)` | `i ∈ [0, size-1]` | 移除下标 `i` 字符并**返回被移除字符**；其右字符各左移一位；`size` 减 1 | O(1)/O(n)/O(n)/O(1)（移动 `size - 1 - i` 个字符） | 越界（含空串上任何 `i`）抛 `BOUNDS`；`i < 0` 抛 `INVALID` |
| 5 | `append(e)` | `void append(T e)` | `e` 为单个字符 | `e` 成为新末尾字符；`size` 增 1 | O(1)均摊/O(1)均摊/O(n)单次/O(1) | 无（本版不定义容量上限错误） |
| 6 | `contains(e)` | `bool contains(T e)` | `e` 为单个字符 | 串中存在与 `e` 相等的字符则返回真，否则假；空串恒假。语义即教材 Index/按值定位的谓词化版本（只答存在与否，不返回位置） | O(1)/O(n)/O(n)/O(1)（顺序扫描） | 无 |
| 7 | `size()` | `std::size_t/int size()` | 无 | 返回字符个数（即串长） | O(1)/O(1)/O(1)/O(1) | 无 |
| 8 | `empty()` | `bool empty()` | 无 | 空返回真，否则假 | O(1)/O(1)/O(1)/O(1) | 无 |
| 9 | `clear()` | `void clear()` | 无 | `size == 0`，字符全部移除 | O(1)/O(n)/O(n)/O(1)（按实现注明） | 无 |

补充约定：

- 所有抛错点先检查后变更（fail before mutate）：`set_at/insert_at/remove_at` 在非法 `i` 上不产生任何状态变化（不变量 4）。
- `remove_at` 返回被移除字符（00-naming §1.3、FORMAT.md §1），result 记录即该值。
- **`insert_at(size, e)` 与 `append(e)` 语义等价**（同为尾插），矩阵以专门 case 对账（第 7 节）。
- 字符的载体类型是实现自由度（C++ `char`、Python/Ruby/PHP 单字符 string、R 长度 1 的 character），但对外行为承诺「一元一字符」；`contains` 的比较即该载体上的相等比较，跨语言行为一致。
- **子串（substr）、拼接（concat）、串比较（compare）、按串定位（index/KMP）均不在本版方法集**：词表无对应操作词，一律禁止自创，待词表扩展提案（§6、§1）。
- 无参方法在矩阵中的 op 记法：`["size"]`、`["empty"]`、`["clear"]`。

## 5. 迭代顺序

- **规范顺序：下标 0 → size-1（即字符正序）**。这是 `assert_items` / `debug_repr` 快照与可迭代语言构造（Ruby `each`、Python `__iter__`、C++ `begin/end` 等）共享的唯一顺序承诺。
- 示例：`append('a')`、`insert_at(0, 'b')`、`set_at(1, 'c')` 之后规范顺序为 `["b", "c"]`。
- 本契约的可迭代性仅对提供迭代能力的语言生效；迭代器只读，不得暴露可变内部状态。
- 本契约不承诺逆序迭代；如需逆序观察，用例应通过 `remove_at(size-1)` 序列自行表达。

## 6. 演进规则

- 本契约 `spec_version = 1`；矩阵文件 `spec/tests/string.json` 文件头 `spec_version` 必须与此一致（FORMAT.md §5）。
- 任何签名/语义/错误行为变更必须 bump `spec_version`，走开发文档 §11 贡献流程（提案 → 评审 → bump → 五语言同步窗口）；纯文字勘误不 bump，但须评审。
- 每语言实现携带 `SPEC_ID = "dslib.string@1"`，与矩阵对账（开发文档 §3.4）；不一致即 CI 失败。
- 只加不改：串特有的操作（`substr` 子串、`concat` 拼接、`compare` 串比较、`index`/KMP 匹配入口、空白判断等）**均须先修订 `00-naming.md` 词表再动本文件**——本版按任务单裁定为「待词表扩展提案」，提案落地前实现不得自创任何上述方法。
- KMP 匹配算法属 M6 算法函数库范畴（开发文档 §9）：其函数入口（含 next 数组生成）待 M6 阶段词表提案，与本容器契约解耦。

## 7. 测试矩阵引用

- 矩阵文件：`spec/tests/string.json`（相对本仓库根路径），格式见 `spec/tests/FORMAT.md`。
- 矩阵文件头 `{"adt":"string","spec_version":1}`，与第 6 节一致；矩阵必须覆盖：
  - get_at/set_at/insert_at/remove_at/append 的正序逐步教学 case（每步 `assert_size` / `assert_items` 对账；字符值用短字符串承载，如 `"a"`）；
  - `insert_at(size, e)` 与 `append(e)` 尾插等价性 case；
  - `insert_at(0, e)` 头插 case；
  - `contains` 真假两分支（含空串上恒假 case）；
  - `"error":"BOUNDS"` 与 `"error":"INVALID"` 用例各至少 1 条（FORMAT.md §4 门禁）。
