# 稀疏矩阵（sparsematrix）契约（spec/containers/sparsematrix.md）

> spec_version: 1
> 本文件是五语言（C++ / Python / R / Ruby / PHP）稀疏矩阵实现的唯一契约依据。方法名严格取自 `spec/00-naming.md` 封闭词表；错误码严格取自 `spec/errors.json`。与本文冲突的实现一律以本文为准；改本文须走贡献流程（开发文档 §11：提案 Issue → 契约评审 → bump spec_version → 五语言同步窗口）。
> 本实现类常量/属性：`SPEC_ID = "dslib.sparsematrix@1"`。

## 1. 概述与教材对应

- 稀疏矩阵：非零元素个数远小于矩阵总元素个数的矩阵；本库采用**三元组顺序表**表示（行号、列号、值，按行序为主序存放非零元）。
- 教材对应：
  - 严蔚敏《数据结构（C 语言版）》§5.1 数组的定义、§5.2 数组的顺序表示和实现（地址计算基础）、§5.3 矩阵的压缩存储——稀疏矩阵三元组顺序表（TSMatrix 及其转置算法）在 §5.3.2。
  - 王道《数据结构考研复习指导》（2026 版）第 5 章数组和广义表：5.1 数组（5.1.1 数组的类型定义、5.1.2 数组的顺序表示及操作实现）、5.2 矩阵的压缩存储（5.2.1 特殊矩阵、5.2.2 稀疏矩阵的压缩存储：三元组表）。
- **词表缺口与裁剪决策（本版关键约定）**：矩阵的天然操作是二维下标 `get_at(i, j)`、行数 `rows`、列数 `cols`、转置 `transpose`、三元组导入导出等——**这些方法名均不在 `00-naming.md` 词表内，一律禁止自创**。本版裁剪方案：
  - **观测层按「一维展开下标」处理**：公开的按位观测统一用一维下标 `i ∈ [0, nnz-1]`（`nnz` = 非零元个数），即 `get_at(i)` 读三元组顺序表中第 `i` 个非零元。**二维封装（`get_at(i, j)` 双下标语义）待词表扩展提案**（§6），提案落地前不定义。
  - **不设形状参数（rows/cols）**：测试矩阵（FORMAT.md §3）的每个 case 由 runner 以**无参构造**建新实例（M1 全部 ADT 同构的工厂模式），带形状/三元组参数的构造重载无法进入矩阵覆盖范围、会形成矩阵测不到的行为分叉，故本版**一律无参构造**，行号/列号只要求非负（§2）；矩阵形状由内容隐含（教学口径：`行数 = 最大行号 + 1`、`列数 = 最大列号 + 1`），`rows`/`cols` 观测与形状校验**待二维封装词表提案一并考虑**。
  - **导入导出用词表内方案**：不用任何导入导出方法名——写入靠 `append`/`insert_at` 逐三元组构建，读出靠 `size`/`get_at` 只读观测（`assert_items` 快照即导出的对账形态）。
  - 转置等矩阵算法：**待词表扩展提案**，本版不提供（转置算法的教学呈现归 M6 算法函数库提案一并考虑）。
- **值域**：矩阵元素值为整数（FORMAT.md §2 白名单；零元隐含不存，三元组值域即非零整数）。
- 教材伪码为 1-based 下标，本库内部一律 0-based（实现文件头注释必须说明此差异，见开发文档 §6）。

## 2. 状态不变量

设内部存储为三元组顺序表 `items`（每项为 `(row, col, value)`），`size()` 为公开规模观测（= 非零元个数 `nnz`），则任意公开方法调用前后不变量恒成立：

1. `size() == items 中实际三元组个数 == 矩阵非零元个数 nnz`（代码中须有直接对应物）。
2. **三元组按行序为主序排列（矩阵特有不变量，教材 TSMatrix 约定）**：对任意 `0 ≤ k < size-1`，记第 `k` 项为 `(rk, ck)`、第 `k+1` 项为 `(rk', ck')`，则 `rk < rk'`（不同行，严格行升序），或 `rk == rk' 且 ck < ck'`（同行，严格列升序）。即：**不存在重复 (row, col)，且整体按 (row, col) 字典序严格递增**。
3. **坐标合法**：每个三元组满足 `row ≥ 0`、`col ≥ 0`、`value != 0`（零元不进三元组表——稀疏矩阵表示法的根本约定）。本版无形状上界（无 rows/cols，见 §1 裁剪），行号/列号只要求非负。
4. `empty() == (size() == 0)`（全零矩阵即空三元组表）。空表上 `get_at/set_at/remove_at` 必须抛错（第 4 节）；`contains` 对空表恒返回 `false`，不抛错。
5. 任何方法不得违反「fail before mutate」：抛错路径下 `size()` 与三元组序列保持不变（开发文档 §5.5.1 第 4 条）。
6. 本版不承诺动态修改后的重排效率（`set_at`/`insert_at` 维持字典序所需的移动代价如实计入复杂度，第 4 节）。

## 3. 构造 / 初值 / 复制语义（五语言分别写明）

- **无参构造（五语言一致，与矩阵工厂模式对齐，§1 裁剪）**：构造全零矩阵（空三元组表），不接受任何参数；初始三元组用 `append`/`insert_at` 逐个构建（词表内导入方案）。
- **C++**：默认值语义。`SparseMatrix a;` 构造空三元组表；拷贝构造/拷贝赋值为深拷贝（值拷贝）；引用语义须显式用指针/引用实现，本契约不提供。
- **Python**：`SparseMatrix()` 返回对象为引用语义；赋值（`b = a`）为别名，不复制；深拷贝须显式 `copy.deepcopy(a)`。`__init__` 构造空表，不接受参数。
- **R（R6）**：`SparseMatrix$new()` 返回引用语义对象；赋值为别名；**必须**提供 `$clone()` 方法做深拷贝（开发文档 §5 R 条目），clone 后两个对象互不影响。`new()` 构造空表。
- **Ruby**：`Ds::SparseMatrix.new` 返回引用语义对象；赋值为别名；深拷贝由使用方自行 `Marshal`/`dup`（本版不提供专用 clone 方法）。`new` 构造空表。
- **PHP**：`new DsLib\SparseMatrix()` 返回引用语义对象（PHP 对象赋值即引用计数别名）；深拷贝须显式 `clone`（语言内建 `__clone` 语义，本版不额外定制）。`new` 构造空表。
- 五语言初值一致：新构造的稀疏矩阵 `size() == 0` 且 `empty()` 为真。

## 4. 方法契约

方法集严格来自 `spec/00-naming.md` §1.1、§1.2 与 §1.3：`get_at / set_at / insert_at / remove_at / append / size / empty / clear`（通用观测）+ `contains`（查找谓词）。以下签名中一维展开下标记作 `i`、三元组元素记作 `e = [row, col, value]`，参数名五语言同形（00-naming §4）。

| # | 方法 | 签名（同形记法） | 前置条件 | 后置条件 | 复杂度（best/avg/worst/space） | 错误行为 |
|---|---|---|---|---|---|---|
| 1 | `get_at(i)` | `const T&/T get_at(int i)` | `i ∈ [0, size-1]` | 只读返回三元组顺序表第 `i` 项 `[row, col, value]`；不改状态 | O(1)/O(1)/O(1)/O(1) | 越界（`i > size-1`）抛 `dslib.BOUNDS`；`i < 0` 抛 `dslib.INVALID`（errors.json 映射同 seqlist：cpp `std::out_of_range` / `std::invalid_argument`、py `IndexError` / `ValueError`、R `simpleError`、Ruby `RuntimeError` / `ArgumentError`、PHP `OutOfRangeException` / `InvalidArgumentException`，消息必须含对应 `"dslib.<CODE>"`） |
| 2 | `set_at(i, e)` | `void set_at(int i, T e)` | `i ∈ [0, size-1]`；`e = [row, col, value]` 且替换后仍满足 §2 全部不变量（坐标非负、`value != 0`、字典序严格递增、无重复） | 第 `i` 项三元组被 `e` 替换；`size` 不变 | O(1)/O(1)/O(n)/O(1)（合法性校验需对前后邻居比较 O(1)；若实现选择全表校验则 O(n)，如实注明） | 下标非法同 `get_at`；替换后违反不变量（含 `value == 0`）抛 `dslib.INVALID` |
| 3 | `insert_at(i, e)` | `void insert_at(int i, T e)` | `i ∈ [0, size]`（**含两端**）；`e` 合法且插入后仍满足 §2 全部不变量 | `e` 成为三元组表第 `i` 项，原 `[i, size-1]` 各右移一位；`size` 增 1 | O(1)/O(n)/O(n)/O(1) | 越界（`i > size`）抛 `BOUNDS`；`i < 0` 或 `e` 非法/插入后违反不变量抛 `INVALID` |
| 4 | `remove_at(i)` | `T remove_at(int i)` | `i ∈ [0, size-1]` | 移除第 `i` 项三元组并**返回被移除三元组**；`size` 减 1 | O(1)/O(n)/O(n)/O(1)（移动 `size - 1 - i` 项） | 越界（含空表上任何 `i`）抛 `BOUNDS`；`i < 0` 抛 `INVALID` |
| 5 | `append(e)` | `void append(T e)` | `e = [row, col, value]` 合法，且作为新表尾仍满足 §2 不变量（即 `e` 的 `(row, col)` 严格大于现有表尾的 `(row, col)`，坐标非负且 `value != 0`） | `e` 成为新表尾；`size` 增 1 | O(1)/O(1)/O(1)均摊/O(1)（表尾校验 O(1)；扩容均摊另计） | `e` 非法（坐标为负 / 零值 / 不大于表尾即乱序或重复）抛 `dslib.INVALID` |
| 6 | `contains(e)` | `bool contains(T e)` | `e` 为三元组 | 表中存在与 `e` 完全相等（row、col、value 三者皆等）的三元组则返回真，否则假；空表恒假 | O(1)/O(n)/O(n)/O(1)（顺序扫描） | 无 |
| 7 | `size()` | `std::size_t/int size()` | 无 | 返回非零元个数 `nnz`（**不是** `rows*cols`——教材矩阵「元素个数」与三元组表「表长」的区分，实现注释须点明） | O(1)/O(1)/O(1)/O(1) | 无 |
| 8 | `empty()` | `bool empty()` | 无 | 非零元个数为 0（全零矩阵）返回真，否则假 | O(1)/O(1)/O(1)/O(1) | 无 |
| 9 | `clear()` | `void clear()` | 无 | `size == 0`，三元组全部移除（本版无形状状态，无形状可清） | O(1)/O(n)/O(n)/O(1)（按实现注明） | 无 |

补充约定：

- 所有抛错点先检查后变更（fail before mutate）：`set_at/insert_at/append` 在非法输入上不产生任何状态变化（不变量 5）。
- `remove_at` 返回被移除三元组（00-naming §1.3、FORMAT.md §1），result 记录即该值（JSON 形态为 `[row, col, value]` 同质整数数组）。
- **本版无「按矩阵坐标修改某非零元的值」的二维操作**（`get_at(i, j)` 双下标语义待词表提案，§1）；用例可通过一维下标定位三元组完成同等教学演示。
- `append`/`insert_at`/`set_at` 抛 `INVALID` 的校验与 §2 不变量一一对应（非负坐标、非零值、字典序、无重复）。
- 无参方法在矩阵中的 op 记法：`["size"]`、`["empty"]`、`["clear"]`。

## 5. 迭代顺序

- **规范顺序：三元组 (row, col) 字典序严格递增（行序为主序）**——即 §2 不变量 2 的排列本身。这是 `assert_items` / `debug_repr` 快照与可迭代语言构造（Ruby `each`、Python `__iter__`、C++ `begin/end` 等）共享的唯一顺序承诺，也与教材 TSMatrix 三元组表的存放顺序一致。
- 快照形态：每项为 `[row, col, value]` 三整数数组（同质数组，FORMAT.md §2 白名单内）。
- 示例：3×3 矩阵含非零元 (0,1)=5、(2,0)=3，则规范顺序为 `[[0,1,5],[2,0,3]]`。
- 本契约的可迭代性仅对提供迭代能力的语言生效；迭代器只读，不得暴露可变内部状态。

## 6. 演进规则

- 本契约 `spec_version = 1`；矩阵文件 `spec/tests/sparsematrix.json` 文件头 `spec_version` 必须与此一致（FORMAT.md §5）。
- 任何签名/语义/错误行为变更必须 bump `spec_version`，走开发文档 §11 贡献流程（提案 → 评审 → bump → 五语言同步窗口）；纯文字勘误不 bump，但须评审。
- 每语言实现携带 `SPEC_ID = "dslib.sparsematrix@1"`，与矩阵对账（开发文档 §3.4）；不一致即 CI 失败。
- 只加不改：矩阵特有操作（二维下标 `get_at(i, j)`/`set_at(i, j)`、`rows`/`cols` 观测、转置 `transpose`、三元组导入导出方法、十字链表表示等）**均须先修订 `00-naming.md` 词表再动本文件**——本版按任务单裁定为「待词表扩展提案」，提案落地前实现不得自创任何上述方法。

## 7. 测试矩阵引用

- 矩阵文件：`spec/tests/sparsematrix.json`（相对本仓库根路径），格式见 `spec/tests/FORMAT.md`。
- 矩阵文件头 `{"adt":"sparsematrix","spec_version":1}`，与第 6 节一致；矩阵必须覆盖：
  - 构造 + `assert_size`/`assert_items` 的三元组顺序表快照对账 case（快照为 `[[row,col,value],...]` 形态，验证行序为主序）；
  - get_at/set_at/insert_at/remove_at/append 的一维下标操作 case（含 `remove_at` 返回值对账）；
  - `insert_at(size, e)` 与 `append(e)` 等价性 case（合法表尾追加）；
  - `contains` 真假两分支（含全零矩阵上恒假 case）；
  - `clear` case（clear 后可继续 `append`）；
  - `"error":"BOUNDS"`、`"error":"INVALID"` 用例各至少 1 条（FORMAT.md §4 门禁；INVALID 须覆盖 `append` 非法输入的矩阵特有类型：重复坐标、零值、乱序）。
