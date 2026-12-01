# frozen_string_literal: true

# sparsematrix 测试：spec/tests/sparsematrix.json 矩阵逐 case 转写 + 契约
# 附加用例。
#
# 覆盖（契约 §7）：
#   - 矩阵 case 1~7：三元组顺序表快照对账（行序为主序）、一维下标操作
#     （含 remove_at 返回值）、尾插等价性、contains 真假、clear 后可继续
#     append；
#   - 矩阵 error case 8~16：BOUNDS×3 + INVALID×6（含矩阵特有 INVALID：
#     重复坐标 / 零值 / 乱序 / set_at 零值——契约 §7 门禁全覆盖）；
#   - SPEC_ID 对账（开发文档 §3.4）；
#   - 引用语义（契约 §3 Ruby 条目）；
#   - fail-before-mutate（契约 §2 不变量 5）；
#   - Enumerable 派生（include Enumerable + each：规范顺序 = 字典序）；
#   - 子表/嵌套相关不适用（本结构为矩阵）；Triple Struct 语义（== 逐成员）。
#
# 矩阵文件头对账（spec/tests/sparsematrix.json：
# {"adt":"sparsematrix","spec_version":1}）。

require "minitest/autorun"
require_relative "../lib/ds"

# 矩阵 case 1~7 转写（ops/out 逐 op 对账；triple 辅助构造与 R 版 c(r,c,v)
# 同位）。
class SparseMatrixMatrixTest < Minitest::Test
  def triple(r, c, v)
    Ds::SparseMatrix::Triple.new(r, c, v)
  end

  # case 1：构造 + append×2 的快照对账（行序为主序）。
  def test_case_1_snapshot
    m = Ds::SparseMatrix.new
    assert_equal 0, m.size
    assert_empty m.to_a
    assert m.empty
    m.append(triple(0, 1, 5))
    assert_equal 1, m.size
    assert_equal [triple(0, 1, 5)], m.to_a
    m.append(triple(2, 0, 3))
    assert_equal 2, m.size
    assert_equal [triple(0, 1, 5), triple(2, 0, 3)], m.to_a
  end

  # case 2：get_at×2 + set_at 的快照对账。
  def test_case_2_get_set
    m = Ds::SparseMatrix.new
    m.append(triple(0, 1, 5))
    m.append(triple(2, 0, 3))
    assert_equal triple(0, 1, 5), m.get_at(0)
    assert_equal triple(2, 0, 3), m.get_at(1)
    m.set_at(1, triple(2, 2, 7))
    assert_equal [triple(0, 1, 5), triple(2, 2, 7)], m.to_a
  end

  # case 3：insert_at 中插 + remove_at 返回值对账。
  def test_case_3_insert_remove
    m = Ds::SparseMatrix.new
    m.append(triple(0, 1, 5))
    m.append(triple(2, 2, 7))
    m.insert_at(1, triple(1, 0, 2))
    assert_equal [triple(0, 1, 5), triple(1, 0, 2), triple(2, 2, 7)], m.to_a
    assert_equal triple(1, 0, 2), m.remove_at(1)
    assert_equal [triple(0, 1, 5), triple(2, 2, 7)], m.to_a
    assert_equal 2, m.size
  end

  # case 4：insert_at(1, e) 与 append(e) 等价性（合法表尾追加）。
  def test_case_4_tail_insert_equivalence
    m = Ds::SparseMatrix.new
    m.append(triple(0, 0, 1))
    m.insert_at(1, triple(1, 1, 2))
    assert_equal 2, m.size
    assert_equal [triple(0, 0, 1), triple(1, 1, 2)], m.to_a
  end

  # case 5：contains 真假两分支（三者皆等才真）。
  def test_case_5_contains_both_branches
    m = Ds::SparseMatrix.new
    m.append(triple(0, 0, 1))
    m.append(triple(0, 2, 3))
    assert m.contains(triple(0, 2, 3))
    refute m.contains(triple(0, 2, 9)) # 值不同
    refute m.contains(triple(1, 0, 1))  # 坐标不同
    refute m.empty
  end

  # case 6：空表 contains 恒假，不抛错（契约 §2 不变量 4）。
  def test_case_6_contains_on_empty
    m = Ds::SparseMatrix.new
    refute m.contains(triple(0, 0, 1))
  end

  # case 7：clear 后 size==0、可继续 append（回到空表重建）。
  def test_case_7_clear
    m = Ds::SparseMatrix.new
    m.append(triple(0, 0, 1))
    m.append(triple(1, 1, 2))
    m.clear
    assert_equal 0, m.size
    assert_empty m.to_a
    assert m.empty
    m.append(triple(0, 0, 9))
    assert_equal 1, m.size
    assert_equal [triple(0, 0, 9)], m.to_a
  end
end

# 矩阵 error case 8~16 转写（断言异常类型 + 消息含 "dslib.<CODE>"）。
class SparseMatrixMatrixErrorTest < Minitest::Test
  def triple(r, c, v)
    Ds::SparseMatrix::Triple.new(r, c, v)
  end

  # case 8：空表 get_at(0) → RuntimeError（dslib.BOUNDS）。
  def test_case_8_error_get_at_out_of_range
    m = Ds::SparseMatrix.new
    err = assert_raises RuntimeError do
      m.get_at(0)
    end
    assert_match(/dslib\.BOUNDS/, err.message)
  end

  # case 9：remove_at(1) 越界（size==1）→ RuntimeError（dslib.BOUNDS）。
  def test_case_9_error_remove_at_out_of_range
    m = Ds::SparseMatrix.new
    m.append(triple(0, 0, 1))
    err = assert_raises RuntimeError do
      m.remove_at(1)
    end
    assert_match(/dslib\.BOUNDS/, err.message)
  end

  # case 10：空表 insert_at(2, e) 越界（i > size）→ RuntimeError。
  def test_case_10_error_insert_at_out_of_range
    m = Ds::SparseMatrix.new
    err = assert_raises RuntimeError do
      m.insert_at(2, triple(0, 0, 1))
    end
    assert_match(/dslib\.BOUNDS/, err.message)
  end

  # case 11：get_at(-1) → ArgumentError，消息含 "dslib.INVALID"。
  def test_case_11_error_get_at_negative
    m = Ds::SparseMatrix.new
    err = assert_raises ArgumentError do
      m.get_at(-1)
    end
    assert_match(/dslib\.INVALID/, err.message)
  end

  # case 12：insert_at(-1, e) → ArgumentError，消息含 "dslib.INVALID"。
  def test_case_12_error_insert_at_negative
    m = Ds::SparseMatrix.new
    err = assert_raises ArgumentError do
      m.insert_at(-1, triple(0, 0, 1))
    end
    assert_match(/dslib\.INVALID/, err.message)
  end

  # case 13：append 重复坐标 → ArgumentError（dslib.INVALID，矩阵特有）。
  def test_case_13_error_append_duplicate
    m = Ds::SparseMatrix.new
    m.append(triple(0, 0, 1))
    err = assert_raises ArgumentError do
      m.append(triple(0, 0, 2))
    end
    assert_match(/dslib\.INVALID/, err.message)
  end

  # case 14：append 零值 → ArgumentError（dslib.INVALID，零元不进三元组表）。
  def test_case_14_error_append_zero_value
    m = Ds::SparseMatrix.new
    m.append(triple(0, 0, 1))
    err = assert_raises ArgumentError do
      m.append(triple(0, 0, 0))
    end
    assert_match(/dslib\.INVALID/, err.message)
  end

  # case 15：append 乱序（不大于表尾）→ ArgumentError（dslib.INVALID）。
  def test_case_15_error_append_out_of_order
    m = Ds::SparseMatrix.new
    m.append(triple(1, 1, 5))
    err = assert_raises ArgumentError do
      m.append(triple(0, 2, 3))
    end
    assert_match(/dslib\.INVALID/, err.message)
  end

  # case 16：set_at 零值 → ArgumentError（dslib.INVALID）。
  def test_case_16_error_set_at_zero_value
    m = Ds::SparseMatrix.new
    m.append(triple(0, 0, 1))
    err = assert_raises ArgumentError do
      m.set_at(0, triple(0, 0, 0))
    end
    assert_match(/dslib\.INVALID/, err.message)
  end
end

# SPEC_ID 对账（契约 §6：与矩阵 spec_version 一致，不一致即 CI 失败）。
class SparseMatrixSpecIdTest < Minitest::Test
  def test_spec_id
    assert_equal "dslib.sparsematrix@1", Ds::SparseMatrix::SPEC_ID
  end
end

# 契约附加用例：Triple Struct 语义 / 引用语义 / fail-before-mutate /
# Enumerable 派生。
class SparseMatrixAdditionalTest < Minitest::Test
  def triple(r, c, v)
    Ds::SparseMatrix::Triple.new(r, c, v)
  end

  # Triple 的 == 逐成员比较（contains「三者皆等」的语义基础）。
  def test_triple_equality
    assert_equal triple(1, 2, 3), triple(1, 2, 3)
    refute_equal triple(1, 2, 3), triple(1, 2, 4)
  end

  # 引用语义：b = a 为别名；Marshal 深拷贝独立（契约 §3 Ruby 条目）。
  def test_reference_semantics
    a = Ds::SparseMatrix.new
    b = a
    b.append(triple(0, 0, 1))
    assert_equal 1, a.size
    assert_same a, b

    c = Marshal.load(Marshal.dump(a))
    c.append(triple(1, 1, 2))
    assert_equal 1, a.size
    assert_equal 2, c.size
  end

  # fail-before-mutate：非法 append/set_at/insert_at 抛错路径下表不变
  # （契约 §2 不变量 5）。
  def test_fail_before_mutate
    m = Ds::SparseMatrix.new
    m.append(triple(0, 0, 1))
    m.append(triple(1, 1, 2))
    assert_raises ArgumentError do
      m.append(triple(0, 0, 9)) # 重复坐标（不大于表尾）
    end
    assert_raises ArgumentError do
      m.append(triple(2, 0, 0)) # 零值
    end
    assert_raises ArgumentError do
      m.set_at(0, triple(5, 5, 9)) # 破坏字典序（大于后继 [1,1,2]）
    end
    assert_raises ArgumentError do
      m.insert_at(0, triple(9, 9, 9)) # 破坏字典序（大于后继）
    end
    assert_raises ArgumentError do
      m.insert_at(2, triple(0, 0, 3)) # 破坏字典序（小于前驱 [1,1,2]）
    end
    assert_equal 2, m.size
    assert_equal [triple(0, 0, 1), triple(1, 1, 2)], m.to_a
  end

  # Enumerable 派生：规范顺序 = (row, col) 字典序（契约 §5）。
  def test_each_lexicographic_order
    m = Ds::SparseMatrix.new
    m.append(triple(0, 1, 5))
    m.append(triple(2, 0, 3))
    assert_equal [triple(0, 1, 5), triple(2, 0, 3)], m.to_a
    assert_equal [[0, 1, 5], [2, 0, 3]], m.map { |t| [t.row, t.col, t.value] }
    assert m.include?(triple(0, 1, 5))
    refute m.include?(triple(9, 9, 9))
  end
end
