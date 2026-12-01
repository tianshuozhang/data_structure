# dslib sorting 测试（testthat）。
#
# 来源：spec/tests/sorting.json 矩阵（spec_version 1）手工转写——R 端 JSON
# 矩阵 runner 属 WP-R2，本文件每个 test_that 对应矩阵一个 case（无 error
# case——纯函数不抛错，契约 §4），ops/out 逐条对照转写；另加纯函数不修改
# 输入校验、SPEC_ID 对账用例（DOD #4 白盒校验）。
#
# 矩阵格式适配（契约 §4 补充约定）：sort 的 op 为 ["sort",[乱序数组]]，
# out 为 [有序数组]——直接在 op 参数和 out 中记录数组，不需要 assert_items/
# assert_size 断言。

# ---- 矩阵 case 1（空数组）----
test_that("sorting matrix case 1: sort([]) 返回 []", {
  result <- dslib_sort(integer(0))
  expect_equal(result, integer(0))
  expect_equal(length(result), 0)
})

# ---- 矩阵 case 2（单元素）----
test_that("sorting matrix case 2: sort([42]) 返回 [42]", {
  result <- dslib_sort(42)
  expect_equal(result, 42)
  expect_equal(length(result), 1)
})

# ---- 矩阵 case 3（已序数组）----
test_that("sorting matrix case 3: sort([1,2,3,4,5]) 已序保持不变", {
  result <- dslib_sort(c(1, 2, 3, 4, 5))
  expect_equal(result, c(1, 2, 3, 4, 5))
})

# ---- 矩阵 case 4（逆序数组）----
test_that("sorting matrix case 4: sort([5,4,3,2,1]) 完全逆序翻转", {
  result <- dslib_sort(c(5, 4, 3, 2, 1))
  expect_equal(result, c(1, 2, 3, 4, 5))
})

# ---- 矩阵 case 5（乱序含重复值）----
test_that("sorting matrix case 5: sort([3,1,4,1,5,9,2,6]) 乱序含重复", {
  result <- dslib_sort(c(3, 1, 4, 1, 5, 9, 2, 6))
  expect_equal(result, c(1, 1, 2, 3, 4, 5, 6, 9))
})

# ---- 矩阵 case 6（重复值）----
test_that("sorting matrix case 6: sort([3,3,1,1,2,2]) 重复元素保留", {
  result <- dslib_sort(c(3, 3, 1, 1, 2, 2))
  expect_equal(result, c(1, 1, 2, 2, 3, 3))
})

# ---- 矩阵 case 7（负值）----
test_that("sorting matrix case 7: sort([-3,1,-1,0,2]) 含负整数升序", {
  result <- dslib_sort(c(-3, 1, -1, 0, 2))
  expect_equal(result, c(-3, -1, 0, 1, 2))
})

# ---- 矩阵 case 8（大数组乱序）----
test_that("sorting matrix case 8: sort([7,2,9,4,3,8,1,6,5,0]) 十元素乱序", {
  result <- dslib_sort(c(7, 2, 9, 4, 3, 8, 1, 6, 5, 0))
  expect_equal(result, c(0, 1, 2, 3, 4, 5, 6, 7, 8, 9))
})

# ---- 矩阵 case 9（含正负零混合）----
test_that("sorting matrix case 9: sort([10,-10,5,-5,0]) 正负零混合", {
  result <- dslib_sort(c(10, -10, 5, -5, 0))
  expect_equal(result, c(-10, -5, 0, 5, 10))
})

# ---- 矩阵 case 10（单元素）----
test_that("sorting matrix case 10: sort([1]) 单元素恒有序", {
  result <- dslib_sort(1)
  expect_equal(result, 1)
})

# ---- 矩阵 case 11（全相同元素）----
test_that("sorting matrix case 11: sort([8,8,8,8]) 全相同元素", {
  result <- dslib_sort(c(8, 8, 8, 8))
  expect_equal(result, c(8, 8, 8, 8))
})

# ---- 矩阵 case 12（两元素逆序）----
test_that("sorting matrix case 12: sort([2,1]) 两元素逆序", {
  result <- dslib_sort(c(2, 1))
  expect_equal(result, c(1, 2))
})

# ---- 矩阵 case 13（含大正负数）----
test_that("sorting matrix case 13: sort([100,50,25,75,0,-25]) 含大正负数", {
  result <- dslib_sort(c(100, 50, 25, 75, 0, -25))
  expect_equal(result, c(-25, 0, 25, 50, 75, 100))
})

# ---- DOD 附加：纯函数不修改输入（不变量 3）----
test_that("sorting 纯函数不修改输入数组", {
  input <- c(5, 3, 8, 1, 4)
  input_copy <- input  # R 值语义天然复制
  result <- dslib_sort(input)
  # 输入不被修改（R 值语义保证）
  expect_equal(input, input_copy)
  expect_equal(result, c(1, 3, 4, 5, 8))
})

# ---- DOD 附加：元素守恒不变量（不变量 2）----
test_that("sorting 元素守恒：输出是输入的排列（多重度相同）", {
  input <- c(3, 1, 4, 1, 5, 9, 2, 6, 5, 3, 5)
  result <- dslib_sort(input)
  # 长度相同
  expect_equal(length(result), length(input))
  # 排序后逐元素比较（sorted(input) == result）
  expect_equal(result, sort(input))
  # 多重度相同（table 比较）
  expect_equal(table(result), table(input))
})

# ---- DOD 附加：有序性不变量（不变量 1）----
test_that("sorting 有序性：输出严格非递减（r[i] <= r[i+1]）", {
  for (arr in list(c(5, 3, 8, 1, 4), c(-3, 1, -1, 0, 2),
                   c(8, 8, 8, 8), integer(0), 42)) {
    result <- dslib_sort(arr)
    if (length(result) >= 2L) {
      for (i in 1:(length(result) - 1L)) {
        expect_true(result[[i]] <= result[[i + 1L]],
                    info = paste("not sorted at position", i,
                                 ": result =", paste(result, collapse = ", ")))
      }
    }
  }
})

# ---- DOD 附加：SPEC_ID 对账（FORMAT.md §5 防漂移）----
test_that("sorting SPEC_ID matches the matrix spec_version (anti-drift)", {
  expect_equal(dslib_sorting_spec_id, "dslib.sorting@1")
})
