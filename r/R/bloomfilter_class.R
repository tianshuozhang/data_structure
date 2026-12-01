# dslib::BloomFilter —— 布隆过滤器（Bloom Filter，概率性数据结构），dslib
# 五语言实现之 R 版。
#
# 契约：spec/containers/bloomfilter.md @ spec_version 1（SPEC_ID 见类内 active binding）。
#
# 教材对应（契约 §1）：
#   - 严蔚敏《数据结构（C 语言版）》不覆盖布隆过滤器——教材外补充。
#   - 王道《数据结构考研复习指导》（2026 版）布隆过滤器属教材外补充（王道
#     查找章第 7 章以散列表为结尾，布隆过滤器未进入正文）。408 考纲无要求，
#     M5 教材外补充定位。
#
# 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
#   教材伪码无 1-based 下标问题（位数组为位级操作），本库内部一律 0-based；
#   哈希函数、位数组大小、哈希函数个数 k 为实现细节。
#
# 裁剪决策注记（契约 §1，任务单方案复核论证后定稿）：
#   - erase / find / min / max 本版不提供（erase 需计数布隆过滤器变体；
#     find 的「返回元素」语义与布隆过滤器不符；min/max 对无序结构语义错位）。
#   - insert(e) 幂等置位（不查重——与 bst/hash 的 KEY_EXISTS 口径不同）。
#   - contains(e) 假阳性语义：e 已 insert 恒返回 true（无假阴性）；e 未
#     insert 可能返回 true（假阳性）或 false（真阴性）。
#   - size() = insert 操作总次数（含幂等重复，非精确元素数，非位数组中 1 的个数）。
#   - assert_items 快照口径 = 恒为空数组 []（布隆过滤器不存储元素本身）。
#
# 状态不变量（契约 §2）：
#   1. 无假阴性不变量（核心保证）：对任意已 insert 的元素 e，contains(e)
#      恒返回 true。
#   2. 幂等置位不变量：同一元素多次 insert，位数组状态与单次相同；但 size
#      每次增 1。
#   3. 位数组单调性：insert 只置 1 不清零 → 1 的个数单调不减（clear 除外）。
#   4. size() == insert 操作总次数（含幂等重复）。
#   5. empty() == (size() == 0)；空布隆过滤器 contains 恒 false。
#   6. fail before mutate：本结构无抛错方法。
#
# 载体（位数组 + 哈希函数，契约 §1：实现细节）：
#   - bits：raw 向量（位数组，R 的 raw 向量每字节 8 位，m 位 = m/8 字节）。
#   - 哈希函数：k 个独立哈希函数，实现用「基础哈希 h1(e) = abs(e) mod m」+
#     「h2(e) = abs(e*31+17) mod m」的线性组合 h_i(e) = (h1 + i*h2) mod m
#     （双哈希线性组合，教材标准双哈希法）。
#   - 位数组大小 m = 256 位（32 字节，实现细节）；哈希函数个数 k = 3（实现细节）。
#
# R6 引用语义（契约 §3 R 条目）：
#   BloomFilter$new() 返回引用语义对象；赋值（b <- a）为别名，不复制；
#   深拷贝必须显式调用 $clone()（复制位数组 + 计数）。
#
# 复杂度（契约 §4）：
#   insert/contains O(k)（k = 哈希函数个数，常数）；
#   size/empty O(1)；clear O(m)。

#' dslib BloomFilter: Bloom filter (R6 class)
#'
#' @description R6 类实现的布隆过滤器（Bloom Filter，概率性数据结构），行为
#'   完全对齐三语言共享契约 `spec/containers/bloomfilter.md`（spec_version 1）。
#'   方法集：`insert / contains / size / empty / clear`。
#'
#' @details 教材对应：王道第 7 章查找的教材外补充（概率数据结构），严著不覆盖。
#'
#'   核心特性：可能有假阳性（未插入的元素被报告为「可能存在」），但绝无假
#'   阴性（已插入的元素恒报告为「存在」）。contains 的 true 不保证元素真的
#'   存在，false 保证元素不存在。
#'
#'   载体：位数组（raw 向量）+ k 个哈希函数（双哈希线性组合）。
#'
#'   size() = insert 操作总次数（含幂等重复，非精确元素数）。
#'
#'   insert 幂等置位（不查重——与 bst/hash 的 KEY_EXISTS 口径不同）。
#'
#'   R6 引用语义：`BloomFilter$new()` 返回引用语义对象，赋值为别名，不复制；
#'   深拷贝必须显式调用 `$clone()`——复制位数组 + 计数。
#'
#'   本结构无抛错方法（insert 对任意整数幂等置位，contains 谓词路径不抛错）。
#'
#'   `SPEC_ID` 为类常量（active binding，只读），取值 `"dslib.bloomfilter@1"`。
#'
#' @return 构造器 `BloomFilter$new()` 返回一个新的 R6 `BloomFilter` 对象。
#' @examples
#' bf <- BloomFilter$new()
#' bf$insert(5)
#' bf$insert(3)
#' bf$size()         # 2
#' bf$contains(5)    # TRUE
#' bf$contains(7)    # FALSE or TRUE (false positive possible)
#' @export
BloomFilter <- R6::R6Class(
  classname = "dslib.BloomFilter",
  cloneable = FALSE,
  public = list(
    # 构造：初始化全零位数组（raw 向量，每字节 8 位）。契约 §3：new 构造
    # 空布隆过滤器（全零位数组），不接受参数。
    initialize = function() {
      private$bits_ <- raw(private$num_bytes_)
      private$count_ <- 0L
      invisible(NULL)
    },
    # 插入元素 e：经 k 个哈希函数映射到位数组的 k 个位置，全部置 1（幂等，
    # 已为 1 的位保持 1）。size 增 1（insert 操作计数，含重复）。
    # O(k)。无抛错（对任意整数幂等置位）。
    insert = function(e) {
      positions <- private$hash_positions_(e)
      for (i in seq_along(positions)) {
        private$set_bit_(positions[[i]])
      }
      private$count_ <- private$count_ + 1L
      invisible(NULL)
    },
    # 存在性查询（含假阳性语义）：e 已 insert → 恒返回 TRUE（无假阴性）；
    # e 未 insert → 可能 TRUE（假阳性）或 FALSE（真阴性）。
    # 空布隆过滤器对任意 e 恒 FALSE（无位置 1）。O(k)。不抛错。
    contains = function(e) {
      positions <- private$hash_positions_(e)
      for (i in seq_along(positions)) {
        if (!private$get_bit_(positions[[i]])) {
          return(FALSE)
        }
      }
      TRUE
    },
    # insert 操作总次数（含幂等重复，非精确元素数，非位数组中 1 的个数）。
    # O(1)。只读观测（契约 §2 不变量 4）。
    size = function() private$count_,
    # 空返回 TRUE（size == 0），否则 FALSE。O(1)。只读观测（不变量 5）。
    empty = function() private$count_ == 0L,
    # 清零位数组，size == 0。O(m)。回到全零初始状态。
    clear = function() {
      private$bits_ <- raw(private$num_bytes_)
      private$count_ <- 0L
      invisible(NULL)
    },
    # 深拷贝（契约 §3 R 条目）：返回全新 R6 对象，clone 后两个对象互不影响。
    # 实现方式：复制位数组（raw 向量值语义天然深拷贝）+ 计数同步。
    clone = function() {
      fresh <- BloomFilter$new()
      fresh$.__enclos_env__$private$bits_ <- private$bits_
      fresh$.__enclos_env__$private$count_ <- private$count_
      fresh
    }
  ),
  active = list(
    # 类常量（只读 active binding，契约 §6：与矩阵 spec/tests/bloomfilter.json
    # 头部 spec_version 对账；无 setter，赋值即报错——只读语义）。
    SPEC_ID = function() private$spec_id_
  ),
  private = list(
    # 位数组（raw 向量，每字节 8 位）。
    bits_ = NULL,
    # insert 操作总次数（含幂等重复，契约 §1 size 语义决策）。
    count_ = 0L,
    # 位数组大小（位数），实现细节。
    bit_size_ = 256L,
    # 位数组字节数（bit_size_ / 8），实现细节。
    num_bytes_ = 32L,
    # 哈希函数个数 k，实现细节。
    num_hashes_ = 3L,
    # 类常量（active binding SPEC_ID 的后备字段，只读语义由 active 保证）。
    spec_id_ = "dslib.bloomfilter@1",
    # 基础哈希函数 h1：abs(e) mod bit_size_（整数哈希）。
    h1_ = function(e) {
      abs(as.integer(e)) %% private$bit_size_
    },
    # 基础哈希函数 h2：abs(e*31+17) mod bit_size_（双哈希的第二函数）。
    # 用 as.numeric 避免 31*integer 溢出（R 的 integer 溢出转 NA）。
    h2_ = function(e) {
      val <- abs(as.numeric(e) * 31 + 17)
      as.integer(val %% private$bit_size_)
    },
    # k 个哈希位置：h_i(e) = (h1 + i*h2) mod bit_size_（双哈希线性组合，
    # 教材标准双哈希法）。返回长度 num_hashes_ 的整数向量。
    hash_positions_ = function(e) {
      a <- private$h1_(e)
      b <- private$h2_(e)
      if (b == 0L) b <- 1L  # 避免 h2=0 时所有位置相同
      positions <- integer(private$num_hashes_)
      for (i in 0:(private$num_hashes_ - 1L)) {
        positions[[i + 1L]] <- (a + i * b) %% private$bit_size_
      }
      positions
    },
    # 置位：将位数组的第 pos 位（0-based）置 1。
    # byte = pos %/% 8，bit = pos %% 8；raw 向量的位操作用 bitwOr（R 内置）。
    set_bit_ = function(pos) {
      byte_idx <- pos %/% 8L + 1L  # R 1-based
      bit_mask <- bitwShiftL(1L, pos %% 8L)
      cur <- as.integer(private$bits_[byte_idx])
      private$bits_[byte_idx] <- as.raw(bitwOr(cur, bit_mask))
      invisible(NULL)
    },
    # 取位：返回位数组第 pos 位（0-based）是否为 1。
    get_bit_ = function(pos) {
      byte_idx <- pos %/% 8L + 1L  # R 1-based
      bit_mask <- bitwShiftL(1L, pos %% 8L)
      bitwAnd(as.integer(private$bits_[byte_idx]), bit_mask) != 0L
    }
  )
)
