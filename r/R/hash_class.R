# dslib::Hash —— 哈希表（Hash Table / 散列表，链地址法），dslib 五语言实现之
# R 版。
#
# 契约：spec/containers/hash.md @ spec_version 1（SPEC_ID 见类内 active binding）。
#
# 教材对应（契约 §1）：
#   - 严蔚敏《数据结构（C 语言版）》第 9 章 动态查找表——§9.3 哈希表（哈希表
#     的定义、构造方法、处理冲突的方法——链地址法与开放定址法）。
#   - 王道《数据结构考研复习指导》（2026 版）第 7 章 查找：7.4 散列表
#     （7.4.1 基本概念、7.4.2 散列函数构造、7.4.3 处理冲突方法、7.4.4 查找分析）。
#
# 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
#   教材伪码为 1-based 下标，本库内部一律 0-based；哈希函数、桶数、rehash
#   策略为实现细节，本契约只约束行为。
#
# 链地址法（separate chaining）决策（契约 §1 关键约定）：
#   本版哈希表定死为链地址法——每桶维护一个键链表，哈希到同一桶的键链入该桶。
#   选定理由：erase 语义最清晰（无墓碑问题）、不依赖装填因子严格维护、教学标准实现。
#
# 裁剪决策注记（契约 §1）：
#   - rehash / 装填因子观测 / 桶数观测 / 哈希函数观测：本版不提供（待提案）。
#   - 开放定址法变体、key+data 卫星数据、按初始桶数构造：待提案。
#   - insert(e) = 哈希 e 到桶 h(e)，链入桶链表尾部（插入序记录）。
#   - find(e) 返回找到的键本身（key-only，返回值恒等于 e）。
#   - assert_items 快照口径 = 插入序（按 insert 调用次序排列）。
#
# 状态不变量（契约 §2）：
#   1. 哈希映射不变量：每个已插入键 e 存在于恰好一个桶 buckets[h(e)] 的链表中。
#   2. 键唯一性：insert 对已存在键抛 KEY_EXISTS（fail before mutate）。
#   3. size() == 桶数组中全部链表的键总数。
#   4. empty() == (size() == 0)；空哈希表 erase/find 抛 NOT_FOUND、contains 恒 false。
#   5. 插入序不变量：assert_items = 按 insert 调用次序排列的键序列；erase 后
#      剩余键保持原始插入相对序（不重排）。
#   6. fail before mutate：insert（KEY_EXISTS）与 erase（NOT_FOUND）抛错路径下不变。
#
# 载体（桶数组 + 插入序链表，契约 §1：实现细节）：
#   - buckets：environment 哈希映射，键 = as.character(h(e))，值 = 键链表（list）。
#   - order：插入序记录（list，按 insert 次序存放键；erase 时从中移除——保持
#     剩余键的原始插入相对序，不变量 5）。
#   - 哈希函数：e 的绝对值 mod 桶数（整数哈希；负数取绝对值避免负下标）。
#
# R6 引用语义（契约 §3 R 条目）：
#   Hash$new() 返回引用语义对象；赋值（b <- a）为别名，不复制；
#   深拷贝必须显式调用 $clone()（复制桶数组 + 插入序链表）。
#
# 复杂度（契约 §4）：
#   insert/erase/find/contains O(1) avg / O(n) worst（全部哈希到同一桶）；
#   size/empty O(1)；clear O(1)。

#' dslib Hash: Hash table with separate chaining (R6 class)
#'
#' @description R6 类实现的哈希表（链地址法 separate chaining），行为完全对齐
#'   三语言共享契约 `spec/containers/hash.md`（spec_version 1）。方法集：
#'   `insert / erase / find / contains / size / empty / clear`。
#'
#' @details 教材对应：严蔚敏 §9.3 哈希表、王道 7.4 散列表。
#'
#'   载体：桶数组（environment 哈希映射）+ 插入序链表（list）。
#'
#'   assert_items 快照口径 = 插入序（按 insert 调用次序排列，非升序——
#'   哈希表是无序结构）。
#'
#'   键值域：整数纯键集（key-only，不携带卫星数据）。
#'
#'   R6 引用语义：`Hash$new()` 返回引用语义对象，赋值为别名，不复制；
#'   深拷贝必须显式调用 `$clone()`——复制桶数组 + 插入序链表。
#'
#'   错误约定（`spec/errors.json`）：重复键 insert 抛 `"dslib.KEY_EXISTS"`；
#'   空哈希表或键不存在 erase/find 抛 `"dslib.NOT_FOUND"`；先检查后变更
#'   （fail before mutate）。
#'
#'   `SPEC_ID` 为类常量（active binding，只读），取值 `"dslib.hash@1"`。
#'
#' @return 构造器 `Hash$new()` 返回一个新的 R6 `Hash` 对象（引用语义）。
#' @examples
#' h <- Hash$new()
#' h$insert(5)
#' h$insert(3)
#' h$size()         # 2
#' h$find(5)        # 5
#' h$contains(3)    # TRUE
#' h$erase(3)
#' h$size()         # 1
#' @export
Hash <- R6::R6Class(
  classname = "dslib.Hash",
  cloneable = FALSE,
  public = list(
    # 插入键 e：哈希到桶 h(e)，链入桶链表尾部（插入序记录）。O(1) avg。
    # 已存在键抛 simpleError 消息含 "dslib.KEY_EXISTS"
    #（fail before mutate——先遍历桶链表查重，再插入）。
    insert = function(e) {
      bucket_key <- private$bucket_key_(e)
      chain <- private$buckets_$get(bucket_key)
      if (is.null(chain)) {
        chain <- list()
      }
      # 查重：遍历桶链表
      for (i in seq_along(chain)) {
        if (identical(chain[[i]], e)) {
          stop("dslib.KEY_EXISTS: insert: key already exists in Hash",
               call. = FALSE)
        }
      }
      # 插入桶链表尾部 + 记录插入序
      chain <- c(chain, list(e))
      private$buckets_$set(bucket_key, chain)
      private$order_ <- c(private$order_, list(e))
      private$count_ <- private$count_ + 1L
      invisible(NULL)
    },
    # 按键删除：哈希到桶 h(e)，在桶链表中找到 e 并摘除。O(1) avg。
    # 空哈希表或键不存在抛 simpleError 消息含 "dslib.NOT_FOUND"
    #（fail before mutate——先查找定位，命中后才变更）。
    erase = function(e) {
      bucket_key <- private$bucket_key_(e)
      chain <- private$buckets_$get(bucket_key)
      if (is.null(chain)) {
        stop("dslib.NOT_FOUND: erase: key not found in Hash", call. = FALSE)
      }
      found_idx <- 0L
      for (i in seq_along(chain)) {
        if (identical(chain[[i]], e)) {
          found_idx <- i
          break
        }
      }
      if (found_idx == 0L) {
        stop("dslib.NOT_FOUND: erase: key not found in Hash", call. = FALSE)
      }
      # 摘除：桶链表移除 + 插入序链表移除
      if (length(chain) == 1L) {
        private$buckets_$set(bucket_key, NULL)
      } else {
        new_chain <- chain[-found_idx]
        private$buckets_$set(bucket_key, new_chain)
      }
      # 插入序链表中移除 e（保持剩余键原始插入相对序，不变量 5）
      for (i in seq_along(private$order_)) {
        if (identical(private$order_[[i]], e)) {
          private$order_ <- private$order_[-i]
          break
        }
      }
      private$count_ <- private$count_ - 1L
      invisible(NULL)
    },
    # 只读返回被找到的键（key-only，返回值恒等于 e）。O(1) avg。
    # 空哈希表或键不存在抛 "dslib.NOT_FOUND"。不改状态。
    find = function(e) {
      bucket_key <- private$bucket_key_(e)
      chain <- private$buckets_$get(bucket_key)
      if (!is.null(chain)) {
        for (i in seq_along(chain)) {
          if (identical(chain[[i]], e)) {
            return(e)
          }
        }
      }
      stop("dslib.NOT_FOUND: find: key not found in Hash", call. = FALSE)
    },
    # 谓词：存在键 e 返回 TRUE，否则 FALSE；空哈希表恒 FALSE。O(1) avg。
    contains = function(e) {
      bucket_key <- private$bucket_key_(e)
      chain <- private$buckets_$get(bucket_key)
      if (is.null(chain)) {
        return(FALSE)
      }
      for (i in seq_along(chain)) {
        if (identical(chain[[i]], e)) {
          return(TRUE)
        }
      }
      FALSE
    },
    # 键个数。O(1)。只读观测（契约 §2 不变量 3）。
    size = function() private$count_,
    # 空返回 TRUE，否则 FALSE。O(1)。只读观测（契约 §2 不变量 4）。
    empty = function() private$count_ == 0L,
    # 清空全部桶链表，size == 0。O(1)（buckets 置空 environment + order 清空 +
    # 计数清零；旧 environment 由 GC 回收）。
    clear = function() {
      private$buckets_ <- new.env(parent = emptyenv())
      private$order_ <- list()
      private$count_ <- 0L
      invisible(NULL)
    },
    # 深拷贝（契约 §3 R 条目）：返回全新 R6 对象，clone 后两个对象互不影响。
    # 实现方式：按插入序逐键 insert 重放（保证桶链表结构 + 插入序一致）。
    clone = function() {
      fresh <- Hash$new()
      for (i in seq_along(private$order_)) {
        fresh$insert(private$order_[[i]])
      }
      fresh
    }
  ),
  active = list(
    # 类常量（只读 active binding，契约 §6：与矩阵 spec/tests/hash.json
    # 头部 spec_version 对账；无 setter，赋值即报错——只读语义）。
    SPEC_ID = function() private$spec_id_
  ),
  private = list(
    # 桶数组：environment 哈希映射，键 = bucket_key，值 = 键链表（list）。
    buckets_ = new.env(parent = emptyenv()),
    # 插入序链表：按 insert 调用次序存放键（assert_items 快照口径，不变量 5）。
    order_ = list(),
    # 实际键个数（O(1) 观测的计数，契约 §2 不变量 3）。
    count_ = 0L,
    # 桶数（哈希函数模数；实现细节，固定 16 桶）。
    bucket_count_ = 16L,
    # 类常量（active binding SPEC_ID 的后备字段，只读语义由 active 保证）。
    spec_id_ = "dslib.hash@1",
    # 哈希函数：e 的绝对值 mod 桶数（整数哈希；负数取绝对值避免负下标）。
    # 返回 environment 的键字符串（as.character）。
    bucket_key_ = function(e) {
      h <- abs(as.integer(e)) %% private$bucket_count_
      as.character(h)
    }
  )
)
