# dslib::Graph —— 图（Graph，顶点集管理最小子集），dslib 五语言实现之 R 版。
#
# 契约：spec/containers/graph.md @ spec_version 1（SPEC_ID 见类内 active binding）。
#
# 教材对应（契约 §1）：
#   - 严蔚敏《数据结构（C 语言版）》第 7 章 图：§7.1 定义和术语、§7.2 存储
#     结构（邻接矩阵 §7.2.1、邻接表 §7.2.2 等）、§7.3 遍历（DFS/BFS）、
#     §7.4 最小生成树、§7.5 有向无环图、§7.6 最短路径。
#   - 王道《数据结构考研复习指导》（2026 版）第 6 章 图：6.1 基本概念、
#     6.2 存储、6.3 遍历、6.4 应用。
#
# 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
#   教材伪码为 1-based 顶点编号 1..n，本库内部一律 0-based；存储载体
#   （邻接矩阵/邻接表）为实现细节，本契约只约束行为。
#
# 裁剪决策注记（契约 §1，任务单方案复核论证后定稿）：
#   - 图是全库词表契合度最低的结构：边操作（add_edge/remove_edge/has_edge/
#     neighbors/degree）全部不在词表 → 本版不提供任何边操作。
#   - 容器退化为「顶点集管理器」——教学上仅可演示顶点集初始化 + 存在性查询。
#   - insert(e) = 添加孤立顶点（初始无邻接边，本版无边操作）。
#   - contains(e) = 顶点是否存在。
#   - find / erase / min / max 本版不提供（图无序，语义错位 / 待提案）。
#   - BFS/DFS/最短路/MST/拓扑排序 = 算法函数库（归 M6，非容器契约）。
#   - assert_items 快照口径 = 顶点编号升序序列。
#
# 状态不变量（契约 §2）：
#   1. 顶点唯一性：顶点集中不存在重复顶点编号。insert 对已存在顶点抛
#      KEY_EXISTS（fail before mutate）。
#   2. 顶点编号非负：每个顶点编号 ≥ 0（非负整数）。
#   3. size() == 顶点集中实际顶点个数。
#   4. empty() == (size() == 0)；空图 contains 恒 false。
#   5. fail before mutate：insert（KEY_EXISTS）抛错路径下顶点集不变。
#
# 载体（顶点集 environment 映射，契约 §1：实现细节）：
#   vertices 为 environment，键 = as.character(e)，值 = e（顶点编号）。
#   本版无边操作，邻接结构为预留空位，实现只维护顶点集。
#
# R6 引用语义（契约 §3 R 条目）：
#   Graph$new() 返回引用语义对象；赋值（b <- a）为别名，不复制；
#   深拷贝必须显式调用 $clone()（复制顶点集映射 + 计数）。
#
# 复杂度（契约 §4）：
#   insert/contains O(1)（哈希映射插入/查找）；size/empty O(1)；clear O(1)。

#' dslib Graph: Graph vertex-set manager (R6 class)
#'
#' @description R6 类实现的图（Graph，顶点集管理最小子集），行为完全对齐三语言
#'   共享契约 `spec/containers/graph.md`（spec_version 1）。方法集：
#'   `insert / contains / size / empty / clear`。
#'
#' @details 教材对应：严蔚敏第 7 章 图、王道第 6 章 图。
#'
#'   本版裁剪（契约 §1）：边操作全部不在词表 → 不提供任何边操作。容器退化
#'   为「顶点集管理器」——仅可演示顶点集初始化 + 存在性查询。完整图结构
#'   待词表扩展提案。
#'
#'   载体：顶点集 environment 映射（无邻接结构，本版无边操作）。
#'
#'   顶点编号为非负整数（≥ 0）。
#'
#'   R6 引用语义：`Graph$new()` 返回引用语义对象，赋值为别名，不复制；
#'   深拷贝必须显式调用 `$clone()`——复制顶点集映射 + 计数。
#'
#'   错误约定（`spec/errors.json`）：重复顶点 insert 抛 `"dslib.KEY_EXISTS"`；
#'   先检查后变更（fail before mutate）。
#'
#'   `SPEC_ID` 为类常量（active binding，只读），取值 `"dslib.graph@1"`。
#'
#' @return 构造器 `Graph$new()` 返回一个新的 R6 `Graph` 对象（引用语义）。
#' @examples
#' g <- Graph$new()
#' g$insert(3)
#' g$insert(1)
#' g$insert(2)
#' g$size()        # 3
#' g$contains(1)   # TRUE
#' g$contains(5)   # FALSE
#' @export
Graph <- R6::R6Class(
  classname = "dslib.Graph",
  cloneable = FALSE,
  public = list(
    # 添加孤立顶点 e（在顶点集中预留该顶点位置，初始无邻接边——本版无边
    # 操作）。size 增 1。O(1)。e 已存在抛 simpleError 消息含 "dslib.KEY_EXISTS"
    #（fail before mutate——先查映射再插入，抛错路径顶点集不变）。
    insert = function(e) {
      key <- as.character(e)
      if (private$vertices_$exists(key, inherits = FALSE)) {
        stop("dslib.KEY_EXISTS: insert: vertex already exists in Graph",
             call. = FALSE)
      }
      private$vertices_$set(key, e)
      private$count_ <- private$count_ + 1L
      invisible(NULL)
    },
    # 谓词：顶点 e 存在返回 TRUE，否则 FALSE；空图恒 FALSE。O(1)。不抛错。
    contains = function(e) {
      private$vertices_$exists(as.character(e), inherits = FALSE)
    },
    # 顶点个数。O(1)。只读观测（契约 §2 不变量 3）。
    size = function() private$count_,
    # 空返回 TRUE，否则 FALSE。O(1)。只读观测（契约 §2 不变量 4）。
    empty = function() private$count_ == 0L,
    # 清空全部顶点，size == 0。O(1)（vertices 置空 environment + 计数清零；
    # 旧 environment 由 GC 回收）。
    clear = function() {
      private$vertices_ <- new.env(parent = emptyenv())
      private$count_ <- 0L
      invisible(NULL)
    },
    # 深拷贝（契约 §3 R 条目）：返回全新 R6 对象，clone 后两个对象互不影响。
    # 实现方式：新建 vertices environment，逐键复制顶点编号，计数同步。
    clone = function() {
      fresh <- Graph$new()
      keys <- ls(private$vertices_, sorted = FALSE)
      for (k in keys) {
        fresh$.__enclos_env__$private$vertices_$set(k, private$vertices_$get(k))
      }
      fresh$.__enclos_env__$private$count_ <- private$count_
      fresh
    }
  ),
  active = list(
    # 类常量（只读 active binding，契约 §6：与矩阵 spec/tests/graph.json
    # 头部 spec_version 对账；无 setter，赋值即报错——只读语义）。
    SPEC_ID = function() private$spec_id_
  ),
  private = list(
    # 顶点集映射：environment，键 = as.character(e)，值 = e（顶点编号）。
    vertices_ = new.env(parent = emptyenv()),
    # 实际顶点个数（O(1) 观测的计数，契约 §2 不变量 3）。
    count_ = 0L,
    # 类常量（active binding SPEC_ID 的后备字段，只读语义由 active 保证）。
    spec_id_ = "dslib.graph@1"
  )
)
