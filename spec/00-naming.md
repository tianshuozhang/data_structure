# dslib 命名总则（spec/00-naming.md）

> spec_version: 1
> 本文件是全部五语言（C++ / Python / R / Ruby / PHP）实现的命名唯一依据。与本文冲突的实现一律以本文为准；改本文须走贡献流程（开发文档 §11：提案 Issue → 契约评审 → bump spec_version → 五语言同步窗口）。

## 1. 操作词表（封闭集合，一次性定死）

公开方法名只允许取自下表。词表之外禁止自创方法名；发现新需求必须先修订本文件（走 §11 贡献流程）再写代码。

### 1.1 通用只读观测

| 操作 | 语义 |
|---|---|
| `size` | 元素个数 |
| `empty` | 是否为空（谓词） |
| `clear` | 清空全部元素 |

### 1.2 查找与成员

| 操作 | 语义 |
|---|---|
| `insert` | 插入（有序结构/键值结构主用） |
| `erase` | 按键/值移除 |
| `find` | 查找，返回被观测的元素或哨兵（按各结构契约第 4 节） |
| `contains` | 是否包含某键/值（谓词） |

### 1.3 线性表（seqlist / linklist 等）

| 操作 | 语义 |
|---|---|
| `get_at(i)` | 读下标 i 的元素 |
| `set_at(i, e)` | 写下标 i 的元素 |
| `insert_at(i, e)` | 在下标 i 处插入 e，其后元素右移 |
| `remove_at(i)` | 移除下标 i 处元素并**返回被移除元素** |
| `append(e)` | 尾部追加 |

### 1.4 栈 / 队列 / 双端

| 操作 | 语义 |
|---|---|
| `push` / `pop` / `top` | 栈：压栈 / 出栈（pop 返回被移除元素）/ 只读栈顶 |
| `enqueue` / `dequeue` / `front` | 队列：入队 / 出队（dequeue 返回被移除元素）/ 只读队头 |
| `push_front` / `push_back` / `pop_front` / `pop_back` | 双端：两端压入；pop_* 返回被移除元素 |

### 1.5 有序结构（BST/AVL/跳表等）

| 操作 | 语义 |
|---|---|
| `floor` / `ceil` | ≤ / ≥ 给定键的最大/最小元素 |
| `range_query(lo, hi)` | 区间查询，**左闭右开 [lo, hi)**（全局统一约定） |
| `min` / `max` | 最小 / 最大元素 |

### 1.6 保留断言操作词（测试矩阵专用，不进入实现公开 API）

`assert_size` / `assert_items`（及后续按需扩展的 `assert_order`、`assert_preorder` 等）。各语言 runner 统一实现，见 `spec/tests/FORMAT.md` §3。

## 2. 跨语言保留字 / 惯用语避让表

| 禁用名 | 原因 | 规范做法 |
|---|---|---|
| `delete` | C++ 关键字 | 一律用 `erase` |
| `range` | Python 内建 `range` 歧义 | 一律用 `range_query` |
| `find` | Ruby `Enumerable#find` 语义冲突 | 规范方法仍名 `find`，语义以契约为准；Ruby 端文档必须标注与 `Enumerable#find` 的差异 |
| `contains` | Ruby 惯用 `include?` | 规范方法仍名 `contains`，Ruby 端按别名规则提供 `include?` 别名 |

## 3. 惯用法糖别名规则

- 各语言允许提供本地惯用别名：Ruby `[]` / `include?`、Python `__getitem__`、C++ `operator[]` 等。
- **测试矩阵只测规范方法**；别名不进入跨语言一致性验证范围。
- 新增公开别名必须先在本文件登记（走 §11 提案），禁止在实现里自创。已知特例：PHP 与 ext-ds 互转方法 `toDs()` / `fromDs()`（开发文档 §5.5.2 授权）。

## 4. 参数名跨语言同形约定

公开方法参数名五语言尽量同形，降低对照成本：下标 `i`、元素 `e`、区间端点 `lo` / `hi`。

## 5. 错误码使用约定

- 错误码封闭集合与五语言异常映射见 `spec/errors.json`（机器可读）。
- 格式固定为 `"dslib.<CODE>"`（如 `"dslib.EMPTY"`），建议人类可读消息形如 `"dslib.<CODE>: <human message>"`。
- 实现抛异常时**必须**携带错误码字符串，供 runner 断言（见 `spec/tests/FORMAT.md` §4）。
- 边界检查必须先于状态变更（fail before mutate）；禁止把库内错误翻译成语言通用错误（如把 BOUNDS 抛成 Python `Exception`）。
- 契约条目必须写明：方法签名、语义、均摊复杂度上界、错误行为（引用错误码）。

## 6. 区间约定

全库统一左闭右开 `[lo, hi)`。`range_query(lo, hi)` 及一切涉及区间的操作（含后续树/图结构）一律遵守，各契约文件不再各自声明。
