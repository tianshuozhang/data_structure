# dslib R 矩阵 runner 测试（testthat）—— spec/tests/*.json 全量六矩阵驱动。
#
# 每个 test_that 块读一个矩阵文件、跑全部 case（spec_version 对账 + 逐 op
# 分派 + out 逐位比对 + error 断言 + assert_*），对应 cpp 端的
# MatrixRunner<Adt> AllMatrixCases（WP-R2 DOD #3）。
#
# 矩阵路径定位（选择写明）：
#   testthat（3e，DESCRIPTION 里 Config/testthat/edition: 3）运行测试的工作
#   目录（wd）在 3.x 的常规行为是 r/tests/testthat——nominal 相对路径为
#   file.path("..", "..", "..", "spec", "tests", "<adt>.json")（testthat →
#   r/tests → r → 仓库根）。本文件不直接拼这个路径：matrix_run 内部自带
#   「从 wd 向上逐级试探 0..6 层」（matrix_read_text），从 testthat 目录、
#   包根、仓库根任一起点都能命中仓库根的 spec/tests/，对 R CMD check /
#   devtools::test / IDE 各运行形态都稳（与 cpp 端 read_matrix_text 的向上
#   试探同思路）。测试断言路径用 expect_error(..., NA)（不抛错即矩阵全过）
#   —— matrix_run 是「只抛错、不返回数据」的薄层入口（见 matrix_run 的
#   roxygen），失败时抛出汇总消息（testthat 自动判失败），故测试侧只看
#   「无错 = 全矩阵通过」，不需要逐 case 逐 op 再拆一层 expect。
#
# 本机无 R 环境：本文件为人工自查落盘（语法与行为逐条对照 cpp 端
# matrix_runner.cpp 与 FORMAT.md；矩阵推演自查见 WP-R2 完成报告）。

test_that("stack 矩阵：全部 case 跑通（对账 + 4 普通 + 2 EMPTY error）", {
  expect_error(matrix_run("stack"), NA)
})

test_that("seqlist 矩阵：全部 case 跑通（对账 + 8 普通 + 3 BOUNDS + 2 INVALID）", {
  expect_error(matrix_run("seqlist"), NA)
})

test_that("linklist 矩阵：全部 case 跑通（对账 + 7 普通 + 6 BOUNDS + 2 INVALID）", {
  expect_error(matrix_run("linklist"), NA)
})

test_that("doublylinklist 矩阵：全部 case 跑通（对账 + 6 普通 + 6 BOUNDS + 1 INVALID）", {
  expect_error(matrix_run("doublylinklist"), NA)
})

test_that("queue 矩阵：全部 case 跑通（对账 + 5 普通 + 4 EMPTY error）", {
  expect_error(matrix_run("queue"), NA)
})

test_that("deque 矩阵：全部 case 跑通（对账 + 4 普通 + 3 EMPTY error）", {
  expect_error(matrix_run("deque"), NA)
})

test_that("string 矩阵：全部 case 跑通（对账 + 7 普通 + 3 BOUNDS + 2 INVALID）", {
  expect_error(matrix_run("string"), NA)
})

test_that("sparsematrix 矩阵：全部 case 跑通（对账 + 7 普通 + 3 BOUNDS + 6 INVALID）", {
  expect_error(matrix_run("sparsematrix"), NA)
})

test_that("glist 矩阵：全部 case 跑通（对账 + 7 普通 + 3 BOUNDS + 2 INVALID）", {
  expect_error(matrix_run("glist"), NA)
})

# ---- M3 树族三矩阵（WP-M3-R）----
# 矩阵缺陷已修复（551af05：bst case 4 前驱替代 + 补 erase 根 case；
# heap case 3 sift-up 层序）——「预期失败」锁解锁，恢复全量 NA 断言。
test_that("binarytree 矩阵：全部 case 跑通（对账 + 11 普通 + 2 NOT_FOUND）", {
  expect_error(matrix_run("binarytree"), NA)
})

test_that("bst 矩阵：全部 case 跑通（对账 + 17 case，含矩阵修复后的前驱替代 case）", {
  expect_error(matrix_run("bst"), NA)
})

test_that("heap 矩阵：全部 case 跑通（对账 + 15 case，含 sift-up 层序修复 case）", {
  expect_error(matrix_run("heap"), NA)
})

# ---- M3 次批三矩阵（WP-LANE-R-M3b）----
# avl 矩阵：全部 case 跑通（对账 + 26 case，含四型旋转 + 删除再平衡）。
test_that("avl 矩阵：全部 case 跑通（对账 + 26 case，含四型旋转 + 删除再平衡）", {
  expect_error(matrix_run("avl"), NA)
})

# rbtree 矩阵：case 11 差异已修复（24dac14：矩阵 preorder [10,25,20,30] 修正为
# [25,10,20,30]——CLRS delete-fixup 情形 4 旋转上升确定行为；契约 §4 #2 改后继口径）。
# 「预期失败」锁解锁，恢复全量 NA 断言。
test_that("rbtree 矩阵：全部 case 跑通（对账 + 24 case，含 CLRS 后继/双黑修复）", {
  expect_error(matrix_run("rbtree"), NA)
})

# huffman 矩阵：全部 case 跑通（对账 + 9 case，无 error case——本结构无
# 抛错方法，契约 §4）。矩阵 case 4/5 的根权已按修正后契约（并列打破全序
# 规则）更新。
test_that("huffman 矩阵：全部 case 跑通（对账 + 9 case，无 error case）", {
  expect_error(matrix_run("huffman"), NA)
})

# ---- M3 尾批 + M5 + M6 七矩阵（WP-LANE-R-REMAINING）----

# unionfind 矩阵：全部 case 跑通（对账 + 6 普通 + 2 KEY_EXISTS + 2 NOT_FOUND）。
test_that("unionfind 矩阵：全部 case 跑通（对账 + 6 普通 + 4 error）", {
  expect_error(matrix_run("unionfind"), NA)
})

# trie 矩阵：全部 case 跑通（对账 + 7 普通 + 2 KEY_EXISTS + 2 NOT_FOUND + 2 INVALID）。
test_that("trie 矩阵：全部 case 跑通（对账 + 7 普通 + 6 error）", {
  expect_error(matrix_run("trie"), NA)
})

# hash 矩阵：全部 case 跑通（对账 + 6 普通 + 2 KEY_EXISTS + 4 NOT_FOUND）。
test_that("hash 矩阵：全部 case 跑通（对账 + 6 普通 + 6 error）", {
  expect_error(matrix_run("hash"), NA)
})

# skiplist 矩阵：全部 case 跑通（对账 + 9 普通 + 2 KEY_EXISTS + 3 NOT_FOUND + 2 EMPTY）。
test_that("skiplist 矩阵：全部 case 跑通（对账 + 9 普通 + 7 error）", {
  expect_error(matrix_run("skiplist"), NA)
})

# bloomfilter 矩阵：全部 case 跑通（对账 + 7 普通，无 error case——本结构无抛错方法）。
test_that("bloomfilter 矩阵：全部 case 跑通（对账 + 7 case，无 error case）", {
  expect_error(matrix_run("bloomfilter"), NA)
})

# graph 矩阵：全部 case 跑通（对账 + 5 普通 + 2 KEY_EXISTS）。
test_that("graph 矩阵：全部 case 跑通（对账 + 5 普通 + 2 KEY_EXISTS）", {
  expect_error(matrix_run("graph"), NA)
})

# sorting 矩阵：全部 case 跑通（对账 + 13 case，无 error case——纯函数不抛错）。
test_that("sorting 矩阵：全部 case 跑通（对账 + 13 case，无 error case）", {
  expect_error(matrix_run("sorting"), NA)
})

# ---- 自检面（runner 行为契约的定向验证，对齐 cpp 版的 SpecVersionReconciliation）----

test_that("对账：矩阵 spec_version 与实现 SPEC_ID 一致（FORMAT.md §5）", {
  # 逐矩阵核验 runner 的启动对账逻辑真实生效（不因恰好全过而掩盖）。
  for (adt in c("stack", "seqlist", "linklist",
                "doublylinklist", "queue", "deque",
                "string", "sparsematrix", "glist",
                "binarytree", "bst", "heap",
                "avl", "rbtree", "huffman",
                "unionfind", "trie", "hash", "skiplist",
                "bloomfilter", "graph", "sorting")) {
    registry <- dslib:::matrix_registry()
    session <- registry[[adt]]()
    root <- dslib:::matrix_load(adt)
    expect_true(dslib:::matrix_check_spec_version(root, session, adt),
                info = paste(adt, "spec_version reconciliation"))
  }
})

test_that("error 断言：runner 对「无错抛出」的 case 报「no exception」", {
  # error case 的兜底分支：一个 error case 若整程没抛错，runner 必须报失败
  #（FORMAT.md §4「error 断言必须能区分真的抛了错」——正向验证：正常 case
  # 不会误报）。构造方式：拿 stack 的「无错 case」冒充 error 语义跑 runner
  # 内部的 error 执行器，期望它抛「no exception was thrown」。
  root <- dslib:::matrix_load("stack")
  registry <- dslib:::matrix_registry()
  session <- registry$stack()
  ops <- dslib:::json_find(
    dslib:::json_find(root, "cases")$a[[1]], "ops")  # case 1 全程无错
  expect_error(
    dslib:::matrix_run_error_case(ops, session, "EMPTY", 999L),
    regexp = "no exception was thrown"
  )
})

test_that("error 断言：捕获实现的 stop() 且消息含 dslib.<CODE>", {
  # 正向分支定向验证：EMPTY error case 通过 error 执行器（非整矩阵）。
  root <- dslib:::matrix_load("stack")
  registry <- dslib:::matrix_registry()
  session <- registry$stack()
  ops <- dslib:::json_find(
    dslib:::json_find(root, "cases")$a[[5]], "ops")  # case 5: pop 空栈
  expect_error(
    dslib:::matrix_run_error_case(ops, session, "EMPTY", 5L),
    NA
  )
})

test_that("浮点拒绝：JSON 词法层直接报错（FORMAT.md §2 禁止浮点）", {
  expect_error(dslib:::json_parse("{\"x\": 1.5}"),
               regexp = "floating-point numbers are not allowed")
  expect_error(dslib:::json_parse("[2e3]"),
               regexp = "floating-point numbers are not allowed")
})

test_that("NULL 与 NA 区分：矩阵 null 恒映射 R 的 NULL（类型敏感比对）", {
  # out 比对的类型敏感自检：null → R NULL；整数 1 vs 逻辑 TRUE 等 kind 混淆
  # 必须判不等（json_equal 对 kind 与载荷双重 identical 严格比对）。
  expect_true(dslib:::json_equal(dslib:::json_value_null(),
                                 dslib:::json_value_null()))
  expect_false(dslib:::json_equal(dslib:::json_value_null(),
                                  dslib:::json_value_int(1L)))
  expect_false(dslib:::json_equal(dslib:::json_value_int(1L),
                                  dslib:::json_value_bool(TRUE)))
  expect_false(dslib:::json_equal(dslib:::json_value_str("a"),
                                  dslib:::json_value_str("b")))
  # 矩阵 null（R NULL）与 NA 类缺值的区分：kind/载荷不同即不等（NA_integer_
  # 提升为 json int 后载荷是 NA 而非 NULL——identical 严格区分）。
  na_as_int <- dslib:::json_value_int(NA_integer_)
  expect_false(dslib:::json_equal(dslib:::json_value_null(), na_as_int))
})

test_that("注册表：二十二结构全部注册（每结构一个 session 工厂）", {
  registry <- dslib:::matrix_registry()
  expected <- c("stack", "seqlist", "linklist",
                "doublylinklist", "queue", "deque",
                "string", "sparsematrix", "glist",
                "binarytree", "bst", "heap",
                "avl", "rbtree", "huffman",
                "unionfind", "trie", "hash", "skiplist",
                "bloomfilter", "graph", "sorting")
  for (adt in expected) {
    expect_true(is.function(registry[[adt]]),
                info = paste(adt, "session factory should be registered"))
  }
  # 每个 case 新实例：工厂两次调用的会话持有不同实现实例（case 间状态独立）。
  s1 <- registry$stack()
  s2 <- registry$stack()
  expect_false(identical(s1, s2))
  # M3 树族结构：会话提供遍历观测入口（树遍历断言词的 runner 侧对应物）。
  for (adt in c("binarytree", "bst", "heap", "avl", "rbtree", "huffman")) {
    session <- registry[[adt]]()
    expect_true(is.function(session$traverse),
                info = paste(adt, "session should expose traverse()"))
  }
})

test_that("参数个数校验：op 带错参数个数时 runner 报错（词表封闭）", {
  registry <- dslib:::matrix_registry()
  session <- registry$stack()
  expect_error(session$call("push", list()),
               regexp = "expected 1 argument")
  expect_error(session$call("pop", dslib:::json_value_int(1L)),
               regexp = "expected 0 argument")
  expect_error(session$call("unknown_method", list()),
               regexp = "not in the matrix word list")
})
