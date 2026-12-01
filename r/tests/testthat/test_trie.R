# dslib Trie 测试（testthat）。
#
# 来源：spec/tests/trie.json 矩阵（spec_version 1）手工转写——R 端 JSON
# 矩阵 runner 属 WP-R2，本文件每个 test_that 对应矩阵一个 case（含 error
# case），ops/out 逐条对照转写；另加 $clone 深拷贝用例、SPEC_ID 对账用例
#（DOD #4 白盒校验）。
#
# 辅助快照：snap_items——字典序（深度优先按字符序 a-z 升序）。

snap_items <- function(t) {
  t$.__enclos_env__$private$collect_strings_(
    t$.__enclos_env__$private$root_, ""
  )
}

# ---- 矩阵 case 1（空 Trie 构造）----
test_that("trie matrix case 1: 空容器 size/items/empty", {
  t <- Trie$new()
  expect_equal(t$size(), 0)
  expect_equal(snap_items(t), character(0))
  expect_true(t$empty())
})

# ---- 矩阵 case 2（单字符串插入）----
test_that("trie matrix case 2: 单字符串 insert + find + contains", {
  t <- Trie$new()
  t$insert("cat")
  expect_equal(t$size(), 1)
  expect_equal(snap_items(t), "cat")
  expect_equal(t$find("cat"), "cat")
  expect_true(t$contains("cat"))
  expect_false(t$contains("car"))
  expect_false(t$empty())
})

# ---- 矩阵 case 3（乱序插入 → 字典序有序性）----
test_that("trie matrix case 3: 乱序插入字典序有序性 + find", {
  t <- Trie$new()
  t$insert("dog")
  t$insert("apple")
  t$insert("banana")
  expect_equal(t$size(), 3)
  expect_equal(snap_items(t), c("apple", "banana", "dog"))
  expect_equal(t$find("apple"), "apple")
  expect_equal(t$find("banana"), "banana")
  expect_equal(t$find("dog"), "dog")
  expect_true(t$contains("apple"))
  expect_false(t$contains("cat"))
})

# ---- 矩阵 case 4（共享前缀）----
test_that("trie matrix case 4: 共享前缀 cat/car/card 字典序", {
  t <- Trie$new()
  t$insert("cat")
  t$insert("car")
  t$insert("card")
  expect_equal(t$size(), 3)
  expect_equal(snap_items(t), c("car", "card", "cat"))
  expect_equal(t$find("car"), "car")
  expect_equal(t$find("card"), "card")
  expect_equal(t$find("cat"), "cat")
  # contains 对前缀（非完整字符串）返回 false
  expect_false(t$contains("ca"))
  expect_false(t$contains("cars"))
})

# ---- 矩阵 case 5（共享前缀 a/ab/abc/abcd）----
test_that("trie matrix case 5: 共享前缀 a/ab/abc/abcd 字典序", {
  t <- Trie$new()
  t$insert("ab")
  t$insert("abc")
  t$insert("abcd")
  t$insert("a")
  expect_equal(t$size(), 4)
  expect_equal(snap_items(t), c("a", "ab", "abc", "abcd"))
  expect_equal(t$find("a"), "a")
  expect_equal(t$find("ab"), "ab")
  expect_equal(t$find("abc"), "abc")
  expect_equal(t$find("abcd"), "abcd")
  expect_true(t$contains("a"))
  expect_false(t$contains("abcde"))
})

# ---- 矩阵 case 6（空 Trie contains 恒假）----
test_that("trie matrix case 6: 空 Trie contains 恒假", {
  t <- Trie$new()
  expect_false(t$contains("xyz"))
  expect_true(t$empty())
})

# ---- 矩阵 case 7（clear 后可继续 insert）----
test_that("trie matrix case 7: clear 后继续 insert", {
  t <- Trie$new()
  t$insert("cat")
  t$insert("dog")
  t$clear()
  expect_equal(t$size(), 0)
  expect_equal(snap_items(t), character(0))
  expect_true(t$empty())
  t$insert("ant")
  expect_equal(t$size(), 1)
  expect_equal(snap_items(t), "ant")
  expect_equal(t$find("ant"), "ant")
})

# ---- 矩阵 case 8（error: KEY_EXISTS，重复字符串 insert）----
test_that("trie matrix case 8: 重复字符串 insert 抛 dslib.KEY_EXISTS", {
  t <- Trie$new()
  t$insert("cat")
  expect_error(t$insert("cat"), regexp = "dslib.KEY_EXISTS")
})

# ---- 矩阵 case 9（error: KEY_EXISTS，第三字符串重复）----
test_that("trie matrix case 9: 第三字符串重复抛 dslib.KEY_EXISTS", {
  t <- Trie$new()
  t$insert("cat")
  t$insert("dog")
  expect_error(t$insert("cat"), regexp = "dslib.KEY_EXISTS")
})

# ---- 矩阵 case 10（error: NOT_FOUND，空 Trie find）----
test_that("trie matrix case 10: 空 Trie find 抛 dslib.NOT_FOUND", {
  t <- Trie$new()
  expect_error(t$find("cat"), regexp = "dslib.NOT_FOUND")
})

# ---- 矩阵 case 11（error: NOT_FOUND，非空 Trie find 不存在字符串）----
test_that("trie matrix case 11: find 不存在字符串抛 dslib.NOT_FOUND", {
  t <- Trie$new()
  t$insert("cat")
  t$insert("dog")
  expect_error(t$find("bird"), regexp = "dslib.NOT_FOUND")
})

# ---- 矩阵 case 12（error: INVALID，insert 空字符串）----
test_that("trie matrix case 12: insert 空字符串抛 dslib.INVALID", {
  t <- Trie$new()
  expect_error(t$insert(""), regexp = "dslib.INVALID")
})

# ---- 矩阵 case 13（error: INVALID，find 空字符串）----
test_that("trie matrix case 13: find 空字符串抛 dslib.INVALID", {
  t <- Trie$new()
  t$insert("cat")
  expect_error(t$find(""), regexp = "dslib.INVALID")
})

# ---- DOD 附加：contains 对空/非 a-z 返回 false（不抛错）----
test_that("trie contains 对空字符串/非 a-z 返回 false（谓词路径不报参数错）", {
  t <- Trie$new()
  t$insert("cat")
  expect_false(t$contains(""))
  expect_false(t$contains("Cat"))   # 大写非 a-z
  expect_false(t$contains("c4t"))   # 数字非 a-z
})

# ---- DOD 附加：fail before mutate 校验 ----
test_that("trie fail before mutate: KEY_EXISTS 抛错后树不变", {
  t <- Trie$new()
  t$insert("cat")
  t$insert("dog")
  before_size <- t$size()
  expect_error(t$insert("cat"), regexp = "dslib.KEY_EXISTS")
  expect_equal(t$size(), before_size)
  expect_equal(snap_items(t), c("cat", "dog"))
})

# ---- DOD 附加：$clone 深拷贝（引用语义对照 + 独立性）----
test_that("trie clone returns an independent deep copy", {
  a <- Trie$new()
  a$insert("cat")
  a$insert("dog")
  a$insert("car")
  # 引用语义对照：直接赋值是别名，改动互通。
  alias <- a
  alias$insert("ant")
  expect_equal(a$size(), 4)
  # 深拷贝：clone 之后互不影响（含子树——无共享结点）。
  b <- a$clone()
  expect_equal(b$size(), 4)
  expect_equal(snap_items(b), c("ant", "car", "cat", "dog"))
  b$insert("bird")
  expect_equal(b$size(), 5)
  expect_equal(a$size(), 4)  # 原对象不受影响
})

# ---- DOD 附加：SPEC_ID 对账（FORMAT.md §5 防漂移）----
test_that("trie SPEC_ID matches the matrix spec_version (anti-drift)", {
  t <- Trie$new()
  expect_equal(t$SPEC_ID, "dslib.trie@1")
})
