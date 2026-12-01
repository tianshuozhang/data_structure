# 二叉排序树（bst）契约（spec/containers/bst.md）

> spec_version: 1
> 本文件是三语言（C++ / Python / R）二叉排序树实现的唯一契约依据。方法名严格取自 `spec/00-naming.md` 封闭词表；错误码严格取自 `spec/errors.json`。与本文冲突的实现一律以本文为准；改本文须走贡献流程（开发文档 §11：提案 Issue → 契约评审 → bump spec_version → 三语言同步窗口）。
> 本实现类常量/属性：`SPEC_ID = "dslib.bst@1"`。

## 1. 概述与教材对应

- **二叉排序树（Binary Sort Tree / 二叉查找树 BST）**：或为空树，或为满足下述性质的二叉树——左子树所有结点键 **<** 根键 **<** 右子树所有结点键（严蔚敏 §9.1.1 定义、王道 5.4.1；**严格不等**，即不允许等键，见 §2 不变量 2）。中序遍历得严格递增键序列——这是 BST 的判定性性质。
- 教材对应：
  - 严蔚敏《数据结构（C 语言版）》§9.1 静态查找表对照 + §9.1.1 有序表与二分查找的对照基础；BST 的定义与操作在严蔚敏教材归入 **§9.2 动态查找表**（§9.2.1 二叉排序树：定义、插入、删除、查找）——**本契约核准口径：BST 对应严蔚敏 §9.2.1（动态查找表之二叉排序树）**；查找章节 §9.1 的静态查找表（顺序/有序/分块）不属本结构。
  - 王道《数据结构考研复习指导》（2026 版）第 5 章树与二叉树：**5.4 树的应用——5.4.1 二叉排序树**（BST 定义、查找、插入、删除，含删除的三种情形）。
  - 本批 M3 树族按王道第 5 章统一口径（binarytree.md §1 同步注明）。
- **词表契合度注记（本版关键优势）**：BST 是树族中词表契合度最高的结构——`insert / erase / find / contains / min / max` **全部在 `00-naming.md` 词表内**（§1.2 查找与成员 + §1.5 有序结构），且 `insert/erase/find` 的键值语义与词表语义栏天然匹配、`min/max` 落在 §1.5「有序结构」栏（BST 正是该栏首个落地的结构，AVL/跳表后续沿用同一口径）。本结构**无需任何词表外方法**。
- **词表缺口与裁剪决策**：
  - 中序遍历（教学上 BST 有序性的直接呈现）**不在词表**：由矩阵保留断言词 `assert_inorder`（FORMAT.md §3）承载；先序/后序快照断言（`assert_preorder`/`assert_postorder`）同样可用，用于对账删除后的树形结构。
  - `floor` / `ceil` / `range_query`（词表 §1.5 已在词表内！）：**本版不提供**——已在词表不构成自创问题，但三者各自引入新的返回值语义（floor/ceil 返回「元素或哨兵」、range_query 返回序列）需在本契约逐一定义返回值口径与哨兵编码，为控制本批（三结构）的契约审评面积，**floor/ceil/range_query 定义随 M3 后续批次（AVL 等有序结构）统一裁定**后回补本结构（§6 演进项登记）；**首版实现禁止提供**（三语言一致性优先——一个语言先实现即形成行为分叉）。
  - 建树（按序列构造重载）、深度、取根/孩子、结构相等：待词表扩展提案（§6），与 binarytree.md §1 同口径。
- **键值域**：键为整数（FORMAT.md §2 白名单）。本版 BST 为**纯键集**（key-only，不携带卫星数据）——教材 BST 结点含 key + data，词表 `find` 语义返回「被观测的元素」，纯键下 `find(k)` 即返回 `k` 本身（见 §4 第 3 条决策）；key+data 扩展待词表与值域提案。
- 教材伪码为 1-based 下标，本库内部一律 0-based（实现文件头注释必须说明此差异，见开发文档 §6）；存储载体（二叉链表）为实现细节，本契约只约束行为。

## 2. 状态不变量

设内部存储为二叉链表/等价载体，`size()` 为公开规模观测，则任意公开方法调用前后不变量恒成立：

1. **BST 性质（判定性不变量，递归定义）**：对任意结点 x，其左子树（若存在）中任意结点键 < x 的键，其右子树（若存在）中任意结点键 > x 的键；每棵子树自身满足本性质（递归闭合）。**推论**：中序遍历序列严格递增——这是 `assert_inorder` 断言可验证的等价形态。
2. **键唯一性不变量（由严格不等保证）**：树中不存在重复键。`insert` 对已存在键抛 `dslib.KEY_EXISTS`（fail before mutate，见 §4）；因此 `erase`/`find`/`contains` 对给定键至多命中一个结点（删除/查找无歧义）。
3. `size() == 树中实际结点个数`。
4. `empty() == (size() == 0)`。空树上 `erase`/`find` 抛 `NOT_FOUND`、`min`/`max` 抛 `EMPTY`（§4）；`contains` 对空树恒 `false`，不抛错。
5. 任何方法不得违反「fail before mutate」：抛错路径下 `size()` 与树结构保持不变（开发文档 §5.5.1 第 4 条）。

## 3. 构造 / 初值 / 复制语义（三语言分别写明）

- **无参构造（三语言一致，与矩阵工厂模式对齐）**：构造空树，不接受任何参数；结点用 `insert` 逐个插入构建（BST 建树 = 逐个 insert，教材口径）。本版不提供「按序列建树」重载（§1 裁剪）。
- **C++**：默认值语义。`BST<T> t;` 构造空树；拷贝构造/拷贝赋值为**递归深拷贝**（结点逐个复制、子树递归复制，复制后两树无共享结点）；引用语义须显式用指针/引用实现，本契约不提供。
- **Python**：`BST()` 返回对象为引用语义；赋值（`b = a`）为别名，不复制；深拷贝须显式 `copy.deepcopy(a)`（递归复制子树）。`__init__` 构造空树，不接受参数。
- **R（R6）**：`BST$new()` 返回引用语义对象；赋值为别名；**必须**提供 `$clone()` 方法做**递归深拷贝**（开发文档 §5 R 条目），clone 后两个对象（含子树）互不影响。
- 三语言初值一致：新构造的 BST `size() == 0` 且 `empty()` 为真。

## 4. 方法契约

方法集严格来自 `spec/00-naming.md` §1.1、§1.2 与 §1.5：`insert / erase / find / contains / min / max / size / empty / clear`。以下签名中键记作 `e`（整数，参数名五语言同形约定 00-naming §4），`k` 亦记 `e`（本结构 key-only，键即元素）。

| # | 方法 | 签名（同形记法） | 前置条件 | 后置条件 | 复杂度（best/avg/worst/space） | 错误行为 |
|---|---|---|---|---|---|---|
| 1 | `insert(e)` | `void insert(T e)` | `e` 不与树中已有键重复 | `e` 作为新叶结点插入（沿 BST 性质下降到空位，教材插入算法）；`size` 增 1 | O(1)/O(log n)/O(n)/O(1)（树高支配：平衡 ~log n，退化单枝 n——实现注释须点明两种形态） | 树中已存在键 `e` 抛 `dslib.KEY_EXISTS`（errors.json：cpp `std::invalid_argument` / py `ValueError` / R `simpleError`，消息必须含 `"dslib.KEY_EXISTS"`；fail before mutate，树不变） |
| 2 | `erase(e)` | `void erase(T e)` | 树非空且存在键 `e` | 删除键为 `e` 的结点，教材三情形（王道 5.4.1 / 严蔚敏 §9.2.1 删除算法）：**情形 1 叶结点**——直接摘除；**情形 2 单孩子**——孩子结点顶替被删结点位置；**情形 3 双孩子**——以**直接前驱**（中序前驱 = 左子树最右结点，其键填入被删结点）替代并删除该前驱结点（前驱必无右孩子，转化为情形 1/2）；三情形下 BST 性质保持；`size` 减 1 | O(1)/O(log n)/O(n)/O(1)（定位 + 情形 3 的双下降，树高支配） | 空树或键不存在抛 `dslib.NOT_FOUND`（cpp `std::out_of_range` / py `KeyError` / R `simpleError`，消息必须含 `"dslib.NOT_FOUND"`） |
| 3 | `find(e)` | `T find(T e)` | 树非空且存在键 `e` | **只读返回被找到的元素**；本结构 key-only（§1 值域），故返回值恒等于 `e` 本身——**返回值的信息量在「找到 vs 抛错」的二值性**（未找到抛 NOT_FOUND 即下方错误栏），这正是 00-naming §1.2「find 返回被观测的元素或哨兵」中「哨兵路径以异常承载」的落地（errors.json NOT_FOUND 描述明确覆盖 find-by-key）；不改状态 | O(1)/O(log n)/O(n)/O(1)（树高支配） | 空树或键不存在抛 `dslib.NOT_FOUND`（同 erase 映射；「被观测的返回值」原则：找到 → out 记 `e`，未找到 → error case，FORMAT.md §1/§4 无哨兵值二义性） |
| 4 | `contains(e)` | `bool contains(T e)` | 无 | 存在键 `e` 返回真，否则假；空树恒假 | O(1)/O(log n)/O(n)/O(1) | 无 |
| 5 | `min()` | `T min()` | 树非空 | 只读返回**最小键**（最左下结点；00-naming §1.5 有序结构栏）；不改状态 | O(1)/O(log n)/O(n)/O(1)（沿左链下降，树高支配） | 空树抛 `dslib.EMPTY`（cpp `std::out_of_range` / py `IndexError` / R `simpleError`，消息必须含 `"dslib.EMPTY"`） |
| 6 | `max()` | `T max()` | 树非空 | 只读返回**最大键**（最右下结点）；不改状态 | O(1)/O(log n)/O(n)/O(1) | 空树抛 `dslib.EMPTY`（同上映射） |
| 7 | `size()` | `std::size_t/int size()` | 无 | 返回结点个数 | O(1)/O(1)/O(1)/O(1) | 无 |
| 8 | `empty()` | `bool empty()` | 无 | 空返回真，否则假 | O(1)/O(1)/O(1)/O(1) | 无 |
| 9 | `clear()` | `void clear()` | 无 | `size == 0`，全部结点移除 | O(1)/O(n)/O(n)/O(1) | 无 |

补充约定：

- 所有抛错点先检查后变更（fail before mutate）：`insert`（KEY_EXISTS）与 `erase`（NOT_FOUND）在抛错路径上树结构不变（不变量 5）。
- `erase` 为 void（被删键即参数，无返回信息量，与 binarytree.md §4 同口径）。
- **中序遍历有序性（BST 核心教学性质）不走公开 API**：由 `assert_inorder` 断言承载（FORMAT.md §3）；矩阵以「插入乱序序列后 assert_inorder 得严格递增序列」对账（§7）。树形结构对账辅以 `assert_preorder`（删除三情形的形状验证）。
- **`floor` / `ceil` / `range_query` 已在词表（§1.5）但本版不定义不实现**（§1 裁剪：返回值/哨兵口径随 M3 后续批次统一裁定，首版三语言一致禁提供，§6 登记）。
- 无参方法在矩阵中的 op 记法：`["min"]`、`["max"]`、`["size"]`、`["empty"]`、`["clear"]`。

## 5. 迭代顺序

- **规范顺序（assert_items 快照口径）：中序（左→根→右）**——即 BST 的有序键序列（严格递增，不变量 1 推论）。这是 `assert_items` / `debug_repr` 快照与可迭代语言构造（Python `__iter__`、C++ `begin/end`、R 私有方法）共享的唯一顺序承诺。选择理由：BST 的规范观测即其有序性，`assert_items` 与 `assert_inorder` 在本结构下语义一致（矩阵优先用 `assert_inorder` 表述教学意图，`assert_items` 用于一致性对账，二者序列必须相等）。
- 先序 / 后序 / 层序快照：分别由 `assert_preorder` / `assert_postorder` 承载（FORMAT.md §3）；层序快照本结构不承诺专用断言词（`assert_items` 已定中序；如需层序观测待 runner 扩展提案）。**注意**：本结构的 `assert_items` 是中序（与其他结构不同层），runner 按各契约 §5 的该结构口径实现快照，FORMAT.md §3 的「迭代顺序按契约第 5 节」即此意。
- 示例：依次 `insert(5) insert(3) insert(8) insert(1) insert(4)`，中序（assert_items/assert_inorder）`[1,3,4,5,8]`，先序 `[5,3,1,4,8]`。`erase(3)`（双孩子，直接前驱 1 填位）：中序 `[1,4,5,8]`，先序 `[5,1,4,8]`。
- 可迭代性仅对提供迭代能力的语言生效且为**中序**；迭代器只读，不得暴露可变内部状态。

## 6. 演进规则

- 本契约 `spec_version = 1`；矩阵文件 `spec/tests/bst.json` 文件头 `spec_version` 必须与此一致（FORMAT.md §5）。
- 任何签名/语义/错误行为变更必须 bump `spec_version`，走开发文档 §11 贡献流程（提案 → 评审 → bump → 三语言同步窗口）；纯文字勘误不 bump，但须评审。
- 每语言实现携带 `SPEC_ID = "dslib.bst@1"`，与矩阵对账（开发文档 §3.4）；不一致即 CI 失败。
- 只加不改：`floor` / `ceil` / `range_query`（词表内、本版未定义——M3 后续批次统一裁定后回补）；key+data 卫星数据、按序列建树、depth、取根/孩子、结构相等、AVL 平衡化等**均须先修订 `00-naming.md` 词表（或本契约回补定义）再动本文件**，首版实现不得自创任何上述方法。

## 7. 测试矩阵引用

- 矩阵文件：`spec/tests/bst.json`（相对本仓库根路径），格式见 `spec/tests/FORMAT.md`。
- 矩阵文件头 `{"adt":"bst","spec_version":1}`，与第 6 节一致；矩阵必须覆盖：
  - 空树构造 + `assert_size`/`assert_inorder`（`[]`）+ `empty` 真值 case；
  - **乱序插入 → 中序有序性**对账 case（一次成体系插入 ≥5 个乱序键，`assert_inorder` 严格递增 + `assert_size`）；
  - `insert` 逐个的 `assert_inorder` 逐步教学 case（每步有序性保持）；
  - `erase` **三情形各至少 1 条** case（叶 / 单孩子 / 双孩子——双孩子 case 以 `assert_preorder` 验证直接前驱填位后的树形，王道 5.4.1 三情形教学覆盖）；
  - `find` 返回值对账 case（找到返回键本身，out 记 `e`）；
  - `contains` 真假两分支（含空树恒假）；
  - `min`/`max` 返回值 case（含多结点树）；
  - `clear` case（clear 后可继续 `insert`）；
  - `"error":"KEY_EXISTS"`（重复键 insert）用例至少 1 条；
  - `"error":"NOT_FOUND"`（空树 erase / 非空树 erase 不存在键 / find 不存在键）用例至少 3 条；
  - `"error":"EMPTY"`（空树 min / 空树 max）用例至少 2 条（FORMAT.md §4 门禁：本结构用到的 EMPTY/KEY_EXISTS/NOT_FOUND 三码各至少 1 条，已全覆盖）。
