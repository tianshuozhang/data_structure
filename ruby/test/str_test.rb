# frozen_string_literal: true

# str 测试：spec/tests/string.json 矩阵逐 case 转写 + 契约附加用例。
#
# 覆盖（契约 §7）：
#   - 矩阵 case 1~7：append/get_at/set_at/insert_at/remove_at/contains/
#     clear 逐步教学（含尾插等价性、头插、空串 contains 恒假）；
#   - 矩阵 error case 8~12：BOUNDS×3 + INVALID×2（errors.json 两码覆盖）；
#   - SPEC_ID 对账（开发文档 §3.4）；
#   - 引用语义（契约 §3 Ruby 条目）；
#   - fail-before-mutate（契约 §2 不变量 4）；
#   - Enumerable 派生（include Enumerable + each：规范顺序 = 字符正序）。
#
# 矩阵文件头对账（spec/tests/string.json：{"adt":"string","spec_version":1}）。

require "minitest/autorun"
require_relative "../lib/ds"

# 矩阵 case 1~7 转写（ops/out 逐 op 对账）。
class StrMatrixTest < Minitest::Test
  # case 1：append×2 → get_at×2 → set_at → items。
  def test_case_1_get_set
    s = Ds::Str.new
    s.append("d")
    s.append("s")
    assert_equal 2, s.size
    assert_equal %w[d s], s.to_a
    assert_equal "d", s.get_at(0)
    assert_equal "s", s.get_at(1)
    s.set_at(1, "b")
    assert_equal %w[d b], s.to_a
  end

  # case 2：头插/中插的右移对账。
  def test_case_2_head_and_middle_insert
    s = Ds::Str.new
    s.insert_at(0, "b")
    assert_equal ["b"], s.to_a
    s.insert_at(0, "a")
    assert_equal %w[a b], s.to_a
    s.insert_at(1, "c")
    assert_equal %w[a c b], s.to_a
    assert_equal 3, s.size
  end

  # case 3：insert_at(3, "d") 尾插（i == size 合法，与 append 等价）。
  def test_case_3_tail_insert_equivalence
    s = Ds::Str.new
    s.append("a")
    s.append("b")
    s.append("c")
    s.insert_at(3, "d")
    assert_equal %w[a b c d], s.to_a
    assert_equal 4, s.size
  end

  # case 4：插入/移除交替直至空串。
  def test_case_4_remove_to_empty
    s = Ds::Str.new
    s.append("a")
    s.append("b")
    assert_equal "a", s.remove_at(0)
    assert_equal 1, s.size
    assert_equal %w[b], s.to_a
    assert_equal "b", s.remove_at(0)
    assert_equal 0, s.size
    assert_empty s.to_a
    assert s.empty
  end

  # case 5：contains 真假两分支。
  def test_case_5_contains_both_branches
    s = Ds::Str.new
    s.append("a")
    s.append("b")
    assert s.contains("b")
    refute s.contains("z")
    refute s.empty
  end

  # case 6：空串 contains 恒假，不抛错（契约 §2 不变量 3）。
  def test_case_6_contains_on_empty
    s = Ds::Str.new
    refute s.contains("a")
  end

  # case 7：clear 后 size==0、items==[]、empty 为真。
  def test_case_7_clear
    s = Ds::Str.new
    s.append("x")
    s.append("y")
    s.clear
    assert_equal 0, s.size
    assert_empty s.to_a
    assert s.empty
  end
end

# 矩阵 error case 8~12 转写（断言异常类型 + 消息含 "dslib.<CODE>"）。
class StrMatrixErrorTest < Minitest::Test
  # case 8：空串 get_at(0) → RuntimeError，消息含 "dslib.BOUNDS"。
  def test_case_8_error_get_at_out_of_range
    s = Ds::Str.new
    err = assert_raises RuntimeError do
      s.get_at(0)
    end
    assert_match(/dslib\.BOUNDS/, err.message)
  end

  # case 9：remove_at(1) 越界（size==1）→ RuntimeError（dslib.BOUNDS）。
  def test_case_9_error_remove_at_out_of_range
    s = Ds::Str.new
    s.append("a")
    err = assert_raises RuntimeError do
      s.remove_at(1)
    end
    assert_match(/dslib\.BOUNDS/, err.message)
  end

  # case 10：空串 insert_at(2, "a") 越界（i > size）→ RuntimeError。
  def test_case_10_error_insert_at_out_of_range
    s = Ds::Str.new
    err = assert_raises RuntimeError do
      s.insert_at(2, "a")
    end
    assert_match(/dslib\.BOUNDS/, err.message)
  end

  # case 11：get_at(-1) → ArgumentError，消息含 "dslib.INVALID"。
  def test_case_11_error_get_at_negative
    s = Ds::Str.new
    err = assert_raises ArgumentError do
      s.get_at(-1)
    end
    assert_match(/dslib\.INVALID/, err.message)
  end

  # case 12：insert_at(-1, "a") → ArgumentError，消息含 "dslib.INVALID"。
  def test_case_12_error_insert_at_negative
    s = Ds::Str.new
    err = assert_raises ArgumentError do
      s.insert_at(-1, "a")
    end
    assert_match(/dslib\.INVALID/, err.message)
  end
end

# SPEC_ID 对账（契约 §6：与矩阵 spec_version 一致，不一致即 CI 失败）。
class StrSpecIdTest < Minitest::Test
  def test_spec_id
    assert_equal "dslib.string@1", Ds::Str::SPEC_ID
  end
end

# 契约附加用例：载体校验（一元一字符）与引用语义。
class StrAdditionalTest < Minitest::Test
  # 元素载体：只接受长度 1 的 String（契约 §4「一元一字符」）；多字符与
  # 非字符串抛 INVALID（fail before mutate：串状态不受影响）。
  def test_non_single_character_rejected
    s = Ds::Str.new
    err = assert_raises ArgumentError do
      s.append("ab")
    end
    assert_match(/dslib\.INVALID/, err.message)
    assert_equal 0, s.size

    s.append("a") # 合法单字符（下标 0 合法化，单独校验非法元素）
    assert_raises ArgumentError do
      s.set_at(0, 1)
    end
    assert_raises ArgumentError do
      s.insert_at(0, :a)
    end
    assert_raises ArgumentError do
      s.append("multi")
    end
    assert_equal 1, s.size # fail before mutate：非法元素不改变串状态
    assert_equal ["a"], s.to_a
  end

  # 引用语义：b = a 为别名；Marshal 深拷贝独立（契约 §3 Ruby 条目）。
  def test_reference_semantics
    a = Ds::Str.new
    b = a
    b.append("a")
    assert_equal 1, a.size
    assert_same a, b

    c = Marshal.load(Marshal.dump(a))
    c.append("z")
    assert_equal 1, a.size
    assert_equal 2, c.size
  end

  # fail-before-mutate：抛错路径下 size 与字符序列不变（契约 §2 不变量 4）。
  def test_fail_before_mutate
    s = Ds::Str.new
    s.append("a")
    s.append("b")
    assert_raises RuntimeError do
      s.set_at(5, "x")
    end
    assert_raises ArgumentError do
      s.insert_at(-1, "x")
    end
    assert_raises ArgumentError do
      s.append("multi")
    end
    assert_equal 2, s.size
    assert_equal %w[a b], s.to_a
  end

  # Enumerable 派生：规范顺序 = 字符正序（契约 §5）。
  def test_each_index_order
    s = Ds::Str.new
    s.append("a")
    s.append("b")
    s.append("c")
    assert_equal %w[a b c], s.to_a
    assert_equal %w[A B C], s.map(&:upcase)
    assert s.include?("b")
    refute s.include?("z")
  end
end
