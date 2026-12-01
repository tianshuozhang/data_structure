# dslib::UnionFind —— 并查集（Union-Find / DSU / 等价类关系管理），dslib
# 五语言实现之 R 版。
#
# 契约：spec/containers/unionfind.md @ spec_version 1（SPEC_ID 见类内 active binding）。
#
# 教材对应（契约 §1）：
#   - 严蔚敏《数据结构（C 语言版）》§6.2 树和森林——等价类问题（MFSet 集合
#     表示：树形表示、find/union 操作、路径压缩与按秩合并优化讨论）。
#   - 王道《数据结构考研复习指导》（2026 版）第 5 章树与二叉树：5.5.2 并查集
#     （并查集定义、find、union，路径压缩与 Union-by-rank 优化）。
#
# 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
#   教材伪码为 1-based 下标，本库公开方法一律 0-based；本结构无下标方法，
#   存储载体（父指针映射）为实现细节，契约只约束行为。
#
# 裁剪决策注记（契约 §1，任务单方案复核论证后定稿）：
#   - 并查集的核心操作 union(a, b) 不在 00-naming.md 词表内 → 本版不提供 union。
#     容器退化为「不相交集的静态观测器」——元素初始化为单元素集合，find 恒
#     返回元素自身（无 union 故无合并演化）。此裁剪是词表封闭性约束下的诚实
#     妥协（§1 诚实注记）。
#   - insert(e) 的并查集语义 = 初始化单元素等价类（parent[e] = e，根自指）。
#   - find(e) 返回 e 所属集合的根代表元（本版无 union，恒返回 e 自身）。
#   - erase / min / max 本版不提供（§1 裁剪：无序结构，语义错位 / 待提案）。
#
# 状态不变量（契约 §2）在本类的对应物：
#   1. 森林不变量：每个已 insert 的元素 e 在 parent 映射中，沿 parent 链
#      向上有限步必到达根 r（parent[r] == r，无环无悬挂）；
#   2. 元素唯一性：parent 映射键集无重复，insert 对已存在元素抛 KEY_EXISTS；
#   3. 根自身父指针不变量：根 r 满足 parent[r] == r；非根 x 满足 parent[x] != x；
#   4. size() == parent 映射中元素个数（O(1) 观测，私有计数）；
#   5. empty() == (size() == 0)；空并查集 find 抛 NOT_FOUND、contains 恒 FALSE；
#   6. fail before mutate：insert（KEY_EXISTS）抛错路径下 size 与映射不变。
#
# 载体（父指针 environment 映射，契约 §1：实现细节）：parent 为 environment，
# 每个元素 e 映射至 parent[e]（根满足 parent[e] == e）。R 的 environment 是
# 哈希映射（字符键），整数键经 as.character 转换存储——与 linklist 用环境
# 模拟结点同一机制。
#
# 路径压缩（契约 §4 补充约定）：find 实现可启用路径压缩，但本版单元素集合下
# 无优化效果（根即自身）；优化不改变 find 返回值语义。
#
# R6 引用语义（契约 §3 R 条目）：
#   UnionFind$new() 返回引用语义对象；赋值（b <- a）为别名，不复制；
#   深拷贝必须显式调用 $clone()（本类自实现深拷贝，复制 parent 映射 + 计数）。
#
# 复杂度（契约 §4）：
#   insert/contains O(1)（哈希映射插入/查找）；find O(1)（本版无 union，
#   单元素集合根即自身；路径压缩 + 按秩合并下近似 O(α(n))，待 union 提案）；
#   size/empty O(1)；clear O(1)。

#' dslib UnionFind: Union-Find / Disjoint Set Union (R6 class)
#'
#' @description R6 类实现的并查集（Union-Find / DSU / 等价类关系管理），行为
#'   完全对齐三语言共享契约 `spec/containers/unionfind.md`（spec_version 1）。
#'   方法集：`insert / find / contains / size / empty / clear`，名称与语义
#'   逐条取自契约，与 C++ / Python 实现可交叉验证。
#'
#' @details 教材对应：严蔚敏《数据结构（C 语言版）》§6.2 等价类问题、王道
#'   《数据结构考研复习指导》（2026 版）5.5.2 并查集。
#'
#'   载体：父指针 environment 映射（parent[e] = e 的父元素，根自指）。
#'
#'   本版裁剪（契约 §1）：union(a, b) 不在词表，本版不提供——容器退化为
#'   「不相交集的静态观测器」。insert(e) 初始化单元素等价类（parent[e] = e）；
#'   find(e) 返回根代表元（本版无 union，恒返回 e 自身）。
#'
#'   键值域：整数元素；元素唯一（重复 insert 抛 KEY_EXISTS）。
#'
#'   R6 引用语义：`UnionFind$new()` 返回引用语义对象，赋值为别名，不复制；
#'   深拷贝必须显式调用 `$clone()`——复制 parent 映射 + 计数，clone 后两个
#'   对象互不影响。
#'
#'   错误约定（`spec/errors.json`）：重复元素 `insert` 抛 `simpleError`
#'   消息含 `"dslib.KEY_EXISTS"`；不存在元素 `find` 抛 `"dslib.NOT_FOUND"`；
#'   先检查后变更（fail before mutate）。
#'
#'   `SPEC_ID` 为类常量（active binding，只读），取值 `"dslib.unionfind@1"`，
#'   与矩阵文件头 `spec_version` 对账（FORMAT.md §5）。
#'
#'   复杂度（契约 §4）：insert/contains/find O(1)（本版无 union，单元素集合
#'   根即自身）；size/empty O(1)；clear O(1)。
#'
#' @return 构造器 `UnionFind$new()` 返回一个新的 R6 `UnionFind` 对象（引用语义）。
#' @examples
#' uf <- UnionFind$new()
#' uf$insert(1)
#' uf$insert(2)
#' uf$size()        # 2
#' uf$find(1)       # 1
#' uf$contains(3)   # FALSE
#' @export
UnionFind <- R6::R6Class(
  classname = "dslib.UnionFind",
  cloneable = FALSE,
  public = list(
    # 初始化单元素等价类：parent[e] = e（根自指，不变量 3），size 增 1。
    # O(1)。已存在元素抛 simpleError 消息含 "dslib.KEY_EXISTS"
    #（fail before mutate——先查映射再插入，抛错路径映射不变）。
    insert = function(e) {
      key <- as.character(e)
      if (private$parent_$exists(key, inherits = FALSE)) {
        stop("dslib.KEY_EXISTS: insert: element already exists in UnionFind",
             call. = FALSE)
      }
      private$parent_$set(key, e)
      private$count_ <- private$count_ + 1L
      invisible(NULL)
    },
    # 只读返回 e 所属集合的根代表元（沿 parent 链向上至 parent[r] == r）。
    # 本版无 union，恒返回 e 自身（e 即根）。O(1)。
    # e 不存在抛 simpleError 消息含 "dslib.NOT_FOUND"。不改状态。
    find = function(e) {
      key <- as.character(e)
      if (!private$parent_$exists(key, inherits = FALSE)) {
        stop("dslib.NOT_FOUND: find: element not found in UnionFind",
             call. = FALSE)
      }
      cur <- private$parent_$get(key)
      # 沿 parent 链向上至根（本版单元素集合，cur 即根；路径压缩可启用但无效果）
      repeat {
        parent_key <- as.character(cur)
        parent_val <- private$parent_$get(parent_key)
        if (identical(parent_val, cur)) {
          return(cur)
        }
        cur <- parent_val
      }
    },
    # 谓词：元素 e 已初始化返回 TRUE，否则 FALSE；空并查集恒 FALSE。O(1)。
    # 不改状态。
    contains = function(e) {
      private$parent_$exists(as.character(e), inherits = FALSE)
    },
    # 已初始化元素个数。O(1)。只读观测（契约 §2 不变量 4）。
    size = function() private$count_,
    # 空返回 TRUE，否则 FALSE。O(1)。只读观测（契约 §2 不变量 5）。
    empty = function() private$count_ == 0L,
    # 清空全部元素，size == 0。O(1)（parent 置空 environment + 计数清零；
    # 旧 environment 由 GC 回收）。
    clear = function() {
      private$parent_ <- new.env(parent = emptyenv())
      private$count_ <- 0L
      invisible(NULL)
    },
    # 深拷贝（契约 §3 R 条目）：返回全新 R6 对象，clone 后两个对象互不影响。
    # 实现方式：新建 parent environment，逐键复制元素（element 逐项复制——
    # 整数值标量天然深拷贝），计数同步。
    clone = function() {
      fresh <- UnionFind$new()
      keys <- ls(private$parent_, sorted = FALSE)
      for (k in keys) {
        fresh$.__enclos_env__$private$parent_$set(k, private$parent_$get(k))
      }
      fresh$.__enclos_env__$private$count_ <- private$count_
      fresh
    }
  ),
  active = list(
    # 类常量（只读 active binding，契约 §6：与矩阵 spec/tests/unionfind.json
    # 头部 spec_version 对账；无 setter，赋值即报错——只读语义）。
    SPEC_ID = function() private$spec_id_
  ),
  private = list(
    # 父指针映射：environment，键 = as.character(e)，值 = 父元素（根自指 e）。
    parent_ = new.env(parent = emptyenv()),
    # 实际元素个数（O(1) 观测的计数，契约 §2 不变量 4）。
    count_ = 0L,
    # 类常量（active binding SPEC_ID 的后备字段，只读语义由 active 保证）。
    spec_id_ = "dslib.unionfind@1"
  )
)
