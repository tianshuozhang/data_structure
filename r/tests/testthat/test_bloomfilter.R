# dslib BloomFilter 测试（testthat）。
#
# 来源：spec/tests/bloomfilter.json 矩阵（spec_version 1）手工转写——R 端 JSON
# 矩阵 runner 属 WP-R2，本文件每个 test_that 对应矩阵一个 case（无 error
# case——本结构无抛错方法，契约 §4），ops/out 逐条对照转写；另加 $clone
# 深拷贝用例、SPEC_ID 对账用例（DOD #4 白盒校验）。
#
# 辅助快照：snap_items——恒为空 list（布隆过滤器不存储元素本身，assert_items
# 恒为 []——契约 §5）。

snap_items <- function(bf) {
  list()  # 恒为空（布隆过滤器不存储元素）
}

# ---- 矩阵 case 1（空布隆过滤器构造 + contains 恒 false）----
test_that("bloomfilter matrix case 1: 空容器 size/items/empty/contains", {
  bf <- BloomFilter$new()
  expect_equal(bf$size(), 0)
  expect_equal(snap_items(bf), list())
  expect_true(bf$empty())
  expect_false(bf$contains(7))  # 空过滤器 contains 恒 false（真阴性）
})

# ---- 矩阵 case 2（单元素 insert + contains 无假阴性）----
test_that("bloomfilter matrix case 2: 单元素 insert + contains 无假阴性", {
  bf <- BloomFilter$new()
  bf$insert(5)
  expect_equal(bf$size(), 1)
  expect_equal(snap_items(bf), list())  # assert_items 恒空
  expect_true(bf$contains(5))           # 已 insert 元素恒 true（无假阴性）
  expect_false(bf$empty())
})

# ---- 矩阵 case 3（成体系多元素 insert + 逐元素 contains 无假阴性）----
test_that("bloomfilter matrix case 3: 多元素 insert 逐元素 contains 无假阴性", {
  bf <- BloomFilter$new()
  bf$insert(5)
  bf$insert(3)
  bf$insert(8)
  bf$insert(1)
  expect_equal(bf$size(), 4)
  expect_equal(snap_items(bf), list())
  expect_true(bf$contains(5))
  expect_true(bf$contains(3))
  expect_true(bf$contains(8))
  expect_true(bf$contains(1))
})

# ---- 矩阵 case 4（幂等 insert：同元素多次 insert + size 每次增 1）----
test_that("bloomfilter matrix case 4: 幂等 insert 不查重 size 每次增 1", {
  bf <- BloomFilter$new()
  bf$insert(7)
  bf$insert(7)
  bf$insert(7)
  expect_equal(bf$size(), 3)  # size = insert 操作次数（含重复）
  expect_equal(snap_items(bf), list())
  expect_true(bf$contains(7))  # 恒 true（无假阴性）
})

# ---- 矩阵 case 5（多元素 insert + contains 无假阴性）----
test_that("bloomfilter matrix case 5: 多元素 insert + contains 无假阴性", {
  bf <- BloomFilter$new()
  bf$insert(10)
  bf$insert(20)
  bf$insert(30)
  expect_true(bf$contains(10))
  expect_true(bf$contains(20))
  expect_true(bf$contains(30))
})

# ---- 矩阵 case 6（clear 后可继续 insert）----
test_that("bloomfilter matrix case 6: clear 后继续 insert", {
  bf <- BloomFilter$new()
  bf$insert(5)
  bf$insert(3)
  bf$clear()
  expect_equal(bf$size(), 0)
  expect_equal(snap_items(bf), list())
  expect_true(bf$empty())
  bf$insert(7)
  expect_equal(bf$size(), 1)
  expect_true(bf$contains(7))  # 无假阴性
})

# ---- 矩阵 case 7（五元素 insert + 逐元素 contains + empty）----
test_that("bloomfilter matrix case 7: 五元素 insert 逐元素 contains 无假阴性", {
  bf <- BloomFilter$new()
  bf$insert(1)
  bf$insert(2)
  bf$insert(3)
  bf$insert(4)
  bf$insert(5)
  expect_equal(bf$size(), 5)
  expect_true(bf$contains(1))
  expect_true(bf$contains(2))
  expect_true(bf$contains(3))
  expect_true(bf$contains(4))
  expect_true(bf$contains(5))
  expect_false(bf$empty())
})

# ---- DOD 附加：空布隆过滤器 contains 对任意元素恒 false（真阴性）----
test_that("bloomfilter 空过滤器 contains 恒 false（无位置 1，真阴性）", {
  bf <- BloomFilter$new()
  for (e in c(-100, -1, 0, 1, 50, 100, 999)) {
    expect_false(bf$contains(e),
                 info = paste("empty filter contains", e, "should be FALSE"))
  }
})

# ---- DOD 附加：$clone 深拷贝（引用语义对照 + 独立性）----
test_that("bloomfilter clone returns an independent deep copy", {
  a <- BloomFilter$new()
  a$insert(5)
  a$insert(3)
  a$insert(8)
  # 引用语义对照：直接赋值是别名，改动互通。
  alias <- a
  alias$insert(1)
  expect_equal(a$size(), 4)
  # 深拷贝：clone 之后互不影响。
  b <- a$clone()
  expect_equal(b$size(), 4)
  # clone 后的副本 contains 已 insert 的元素仍 true（位数组复制一致）
  expect_true(b$contains(5))
  expect_true(b$contains(3))
  expect_true(b$contains(8))
  expect_true(b$contains(1))
  b$insert(100)
  expect_equal(b$size(), 5)
  expect_equal(a$size(), 4)  # 原对象不受影响
})

# ---- DOD 附加：SPEC_ID 对账（FORMAT.md §5 防漂移）----
test_that("bloomfilter SPEC_ID matches the matrix spec_version (anti-drift)", {
  bf <- BloomFilter$new()
  expect_equal(bf$SPEC_ID, "dslib.bloomfilter@1")
})
