# 字典树（trie）契约（spec/containers/trie.md）

> spec_version: 1
> 本文件是五语言（C++ / Python / R / Ruby / PHP）字典树实现的唯一契约依据。方法名严格取自 `spec/00-naming.md` 封闭词表；错误码严格取自 `spec/errors.json`。与本文冲突的实现一律以本文为准；改本文须走贡献流程（开发文档 §11：提案 Issue → 契约评审 → bump spec_version → 五语言同步窗口）。
> 本实现类常量/属性：`SPEC_ID = "dslib.trie@1"`。

## 1. 概述与教材对应

- **字典树（Trie / 前缀树 / 字符树）**：多叉树结构，根为空串，每条从根到某结点的路径对应一个字符串前缀；标记为「词终」的结点表示该路径对应的完整字符串已插入。支持高效的前缀匹配与前缀查询。
- 教材对应：
  - 严蔚敏《数据结构（C 语言版）》**未深入覆盖字典树**（严著树章 §6 以二叉树为主，字典树/前缀树超出严著正文范围）——**本结构以王道为主要核准口径**，实现文件头注明严著不覆盖此结构。
  - 王道《数据结构考研复习指导》（2026 版）**第 5 章树与二叉树：5.5 树与森林——5.5.2 并查集**节后的树的应用讨论中提及字典树/前缀树（部分版次归入 5.5 树的应用拓展或查找章字符串匹配讨论）。**本契约核准口径：字典树对应王道第 5 章树的应用拓展（前缀树/字典树），严著不覆盖此结构，以王道为唯一教材口径**。注意：408 考纲对字典树的要求较浅，本结构属 M3 尾批的教材外补充定位。
- **词表契合度注记（本结构词表契合度中等，任务单预警确认）**：字典树的教材核心操作——`insert(字符串)` 插入、`contains(字符串)` 查询完整字符串是否存在、`erase(字符串)` 删除、前缀匹配查询——`insert`/`contains` 在词表内（§1.2），但字符串作为元素类型与词表 §1.2 的「键/值」语义需适配（词表值域白名单为整数/短字符串/布尔/null/同质数组，短字符串属白名单，FORMAT.md §2）。本版裁剪决策（任务单方案复核论证后定稿）：
  - **字典树作为容器（字符串集管理）**——无参构造空 Trie + 词表内 `insert(e)`（e = 短字符串，插入完整字符串）+ `contains(e)`（查询完整字符串是否存在）+ `find(e)`（返回找到的字符串本身，与 bst 的 key-only find 口径一致）+ `size / empty / clear`。
  - **`erase` 裁剪待提案**：erase 在词表内（§1.2），但字典树的 erase 涉及「删除词终标记 + 清理无子结点的路径」的语义复杂性（删除后是否回收共享前缀结点影响树形快照确定性），为控制本批契约审评面积，**erase 本版不定义不实现**（§6 登记待统一裁定后回补）。
  - **前缀匹配查询（prefix_query / starts_with）不在词表 → 裁剪，待提案**：字典树的教材特色操作「按前缀列出所有匹配字符串」无词表内方法名承载（`range_query` 为有序结构的区间查询，语义为数值区间 [lo, hi) 非前缀匹配）。**本版不提供前缀查询**，容器只承载「完整字符串的插入 + 存在性查询」的最小子集；前缀查询待词表扩展提案（§6 登记）。
- **insert 语义设计决策（本契约核心决策记录，任务单授权论证后定稿）**：
  - **`insert(e)` 的字典树语义定义（新语义绑定，§4 方法 1）**：`insert(e)` = ① 若字符串 e 已在 Trie 中（已存在词终标记）则抛 `dslib.KEY_EXISTS`（字符串唯一性，与 bst 键唯一性口径一致）；② 否则沿 e 的字符序列从根下降，逐字符创建/复用子结点，在末字符对应结点标记词终；`size` 增 1。
  - **与其他结构 insert 的语义差异（契约级显式标注）**：bst/avl/rbtree 的 `insert(e)` 是「单键有序插入」；huffman 的 `insert(w)` 是「权值叶入森林 + 归一」；并查集的 `insert(e)` 是「初始化单元素等价类」；**字典树的 `insert(e)` 是「沿字符序列下降建/复用路径 + 标记词终」**——e 为短字符串（非整数），元素类型为字符串是本结构与 M3 树族的类型差异（FORMAT.md §2 白名单允许短字符串）。00-naming §1.2「插入（有序结构/键值结构主用）」语义栏允许结构特化，本结构即结构特化样本。
- **find 语义设计决策**：
  - **`find(e)` 返回找到的字符串本身**（与 bst key-only 口径一致——find 返回被观测的元素，纯字符串集下 find(e) 返回 e 本身；返回值的信息量在「找到 vs 抛错」的二值性）。find 沿字符序列下降至末字符结点，若词终标记存在则返回 e，否则抛 NOT_FOUND。
- **assert_items 快照口径（任务单指定）**：`assert_items` = **所有已插入字符串的字典序（lexicographic order）**——按字符串字典序升序排列。字典树的中序遍历（按字符序深度优先）天然产生字典序序列，这是字典树的核心教学性质（与 bst 的中序有序性类比）。
- **值域**：元素为**短字符串**（FORMAT.md §2 白名单；字符集限定为小写英文字母 a-z，避免大小写/Unicode 排序的跨语言差异；空字符串 `""` 不允许——insert("") 抛 `dslib.INVALID`，空串无字符序列无法建路径）。
- 教材伪码为 1-based 下标（如有），本库内部一律 0-based（实现文件头注释必须说明此差异，见开发文档 §6）；存储载体（指针数组/哈希表子结点映射等）为实现细节，本契约只约束行为。

## 2. 状态不变量

设内部存储为多叉树（根结点对应空串，每结点含子结点映射 + 词终标记），`size()` 为公开规模观测（= 已插入完整字符串个数，即词终标记数为 size），则任意公开方法调用前后不变量恒成立：

1. **字典树性质（判定性不变量，递归定义）**：从根到任意词终结点的路径上的字符序列拼接 = 该结点对应的完整字符串；每个词终结点标记一个已插入字符串。**推论**：字典树的深度优先遍历（按子结点字符序 a-z 升序访问）产生全部已插入字符串的字典序序列——这是 `assert_items` 断言可验证的等价形态。
2. **字符串唯一性不变量**：Trie 中不存在重复字符串（词终标记唯一对应一个字符串）。`insert` 对已存在字符串抛 `dslib.KEY_EXISTS`（fail before mutate，见 §4）；因此 `find`/`contains` 对给定字符串至多命中一个词终结点。
3. **子结点字符序不变量（确定性口径）**：每个结点的子结点按字符 a-z 升序排列（深度优先遍历的确定性保证，三语言快照逐位一致依赖此序）。
4. `size() == 词终结点个数 == 已插入字符串个数`。
5. `empty() == (size() == 0)`。空 Trie 上 `find` 抛 `NOT_FOUND`、`contains` 恒 `false`（不抛错）。
6. **fail before mutate**：`insert`（KEY_EXISTS / INVALID）在抛错路径下 `size()` 与树结构保持不变（开发文档 §5.5.1 第 4 条）。

## 3. 构造 / 初值 / 复制语义（五语言分别写明）

- **无参构造（五语言一致，与矩阵工厂模式对齐）**：构造空 Trie（仅根结点，根无词终标记，根对应空串），不接受任何参数；字符串用 `insert` 逐个插入构建。
- **C++**：默认值语义。`Trie t;` 构造空 Trie；拷贝构造/拷贝赋值为**递归深拷贝**（结点逐个复制、子树递归复制，复制后两 Trie 无共享结点）；引用语义须显式用指针/引用实现，本契约不提供。
- **Python**：`Trie()` 返回对象为引用语义；赋值（`b = a`）为别名，不复制；深拷贝须显式 `copy.deepcopy(a)`（递归复制子树）。`__init__` 构造空 Trie，不接受参数。
- **R（R6）**：`Trie$new()` 返回引用语义对象；赋值为别名；**必须**提供 `$clone()` 方法做递归深拷贝（开发文档 §5 R 条目），clone 后两个对象（含子树）互不影响。
- **Ruby**：`Ds::Trie.new` 引用语义；深拷贝由实现自行提供（非矩阵范围）。
- **PHP**：`new Trie()` 引用语义；深拷贝按语言惯例，实现注明。
- 五语言初值一致：新构造的 Trie `size() == 0` 且 `empty()` 为真。

## 4. 方法契约

方法集严格来自 `spec/00-naming.md` §1.1 与 §1.2：`insert / find / contains / size / empty / clear`（**本版最小集**，§1 裁剪决策）。以下签名中元素记作 `e`（短字符串，参数名五语言同形）。

| # | 方法 | 签名（同形记法） | 前置条件 | 后置条件 | 复杂度（best/avg/worst/space） | 错误行为 |
|---|---|---|---|---|---|---|
| 1 | `insert(e)` | `void insert(string e)` | `e` 非空字符串且字符均在 a-z 范围；`e` 不与 Trie 中已有字符串重复 | 沿 e 的字符序列从根下降，逐字符创建/复用子结点（子结点按字符序 a-z 升序，不变量 3），在末字符对应结点标记词终；`size` 增 1 | O(|e|)/O(|e|)/O(|e|)/O(|e|)（|e| = 字符串长度，下降深度支配） | e 为空字符串或含非 a-z 字符抛 `dslib.INVALID`（errors.json：cpp `std::invalid_argument` / py `ValueError` / R `simpleError` / Ruby `ArgumentError` / PHP `InvalidArgumentException`，消息必须含 `"dslib.INVALID"`；fail before mutate，树不变）；e 已存在抛 `dslib.KEY_EXISTS`（同上 INVALID 的语言映射除 Ruby 为 RuntimeError，消息必须含 `"dslib.KEY_EXISTS"`；fail before mutate，树不变） |
| 2 | `find(e)` | `string find(string e)` | Trie 非空且存在字符串 e | **只读返回被找到的字符串**；本结构 key-only（§1 值域），故返回值恒等于 e 本身——返回值的信息量在「找到 vs 抛错」的二值性（未找到抛 NOT_FOUND）；沿字符序列下降至末字符结点，词终标记存在则返回 e；不改状态 | O(|e|)/O(|e|)/O(|e|)/O(1) | e 为空或非 a-z 抛 `dslib.INVALID`（同 insert 映射）；空 Trie 或字符串不存在抛 `dslib.NOT_FOUND`（errors.json：cpp `std::out_of_range` / py `KeyError` / R `simpleError` / Ruby `KeyError` / PHP `OutOfRangeException`，消息必须含 `"dslib.NOT_FOUND"`） |
| 3 | `contains(e)` | `bool contains(string e)` | 无 | 存在字符串 e（词终标记存在）返回真，否则假；空 Trie 恒假；e 为空或非 a-z 返回 false（不抛错——谓词路径不报参数错，与 insert/find 的参数校验路径区分） | O(|e|)/O(|e|)/O(|e|)/O(1) | 无 |
| 4 | `size()` | `std::size_t/int size()` | 无 | 返回已插入字符串个数（词终结点数） | O(1)/O(1)/O(1)/O(1) | 无 |
| 5 | `empty()` | `bool empty()` | 无 | 空返回真，否则假 | O(1)/O(1)/O(1)/O(1) | 无 |
| 6 | `clear()` | `void clear()` | 无 | `size == 0`，全部结点移除（回到仅根结点的空 Trie 状态） | O(1)/O(n)/O(n)/O(1) | 无 |

补充约定：

- **`erase` 本版不提供**（§1 裁剪：erase 涉及词终标记清除 + 共享前缀路径回收的语义复杂性，待统一裁定后回补，§6 登记）。**首版实现不得自创 erase**。
- **前缀匹配查询（prefix_query / starts_with / longest_prefix）不在词表 → 裁剪，待提案**（§6 登记）。**首版实现不得自创任何前缀查询方法名**。
- `contains` 对空字符串/非 a-z 字符串返回 `false`（谓词路径不报参数错），与 `insert`/`find` 的参数校验抛 `INVALID` 区分——理由：`contains` 是只读谓词，对任意输入返回布尔值是更安全的契约（避免 contains 抛错导致矩阵 error case 的误用）。
- 无参方法在矩阵中的 op 记法：`["size"]`、`["empty"]`、`["clear"]`。

## 5. 迭代顺序

- **规范顺序（assert_items 快照口径）：字典序（lexicographic order，深度优先按子结点字符序 a-z 升序）**——即 Trie 的字典序字符串序列（严格递增，不变量 1 推论）。这是 `assert_items` / `debug_repr` 快照与可迭代语言构造（Python `__iter__`、C++ `begin/end`、R 私有方法）共享的唯一顺序承诺。选择理由：字典树的规范观测即其字典序序列，深度优先遍历按字符序 a-z 天然产生字典序（与 bst 中序有序性类比）。
- 示例：依次 `insert("cat") insert("car") insert("dog")`，assert_items `["car", "cat", "dog"]`（字典序：car < cat < dog）。树形：根 → c → a → {r(词终), t(词终)}，根 → d → o → g(词终)。
- 可迭代性仅对提供迭代能力的语言生效且为**字典序**；迭代器只读，不得暴露可变内部状态。

## 6. 演进规则

- 本契约 `spec_version = 1`；矩阵文件 `spec/tests/trie.json` 文件头 `spec_version` 必须与此一致（FORMAT.md §5）。
- 任何签名/语义/错误行为变更必须 bump `spec_version`，走开发文档 §11 贡献流程（提案 → 评审 → bump → 五语言同步窗口）；纯文字勘误不 bump，但须评审。
- 每语言实现携带 `SPEC_ID = "dslib.trie@1"`，与矩阵对账（开发文档 §3.4）；不一致即 CI 失败。
- 只加不改：**`erase`（词终标记清除 + 共享前缀路径回收）、前缀匹配查询（prefix_query / starts_with / longest_prefix）、key+data 卫星数据、字符集扩展（Unicode/大小写）、取结点/深度**——均须先修订 `00-naming.md` 词表（或本契约回补定义）再动本文件，首版实现不得自创任何上述方法（§1 裁剪决策逐项登记）。

## 7. 测试矩阵引用

- 矩阵文件：`spec/tests/trie.json`（相对本仓库根路径），格式见 `spec/tests/FORMAT.md`。
- 矩阵文件头 `{"adt":"trie","spec_version":1}`，与第 6 节一致；矩阵必须覆盖：
  - 空 Trie 构造 + `assert_size`/`assert_items`（`[]`）+ `empty` 真值 case；
  - **单字符串插入** case（insert 1 次：size = 1，assert_items `[e]`，find/contains 对账）；
  - **乱序插入 → 字典序有序性**对账 case（一次成体系插入 ≥3 个乱序字符串，assert_items 字典序 + assert_size）；
  - **共享前缀** case（插入有公共前缀的字符串如 "cat"/"car"/"card"，assert_items 字典序对账，验证共享路径正确）；
  - `find` 返回值对账 case（找到返回字符串本身，out 记 e）；
  - `contains` 真假两分支（含空 Trie 恒假；含前缀但非完整字符串的负 case——如插入 "cat" 后 contains("ca") 为 false）；
  - `clear` 后可继续 `insert` case；
  - `"error":"KEY_EXISTS"`（重复字符串 insert）用例至少 1 条；
  - `"error":"NOT_FOUND"`（空 Trie find / 非空 Trie find 不存在字符串）用例至少 2 条；
  - `"error":"INVALID"`（insert/find 空字符串或非 a-z 字符）用例至少 1 条（FORMAT.md §4 门禁：本结构用到的 INVALID/KEY_EXISTS/NOT_FOUND 三码各至少 1 条，已全覆盖）。
