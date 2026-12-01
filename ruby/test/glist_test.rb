# frozen_string_literal: true

# glist 测试：spec/tests/glist.json 矩阵逐 case 转写 + 契约附加用例。
#
# 覆盖（契约 §7）：
#   - 矩阵 case 1~7：原子元素的 get_at/set_at/insert_at/remove_at/append
#     正序逐步教学（纯原子顶层快照）；尾插等价性；头插；contains 真假；
#     clear；
#   - 矩阵 error case 8~12：BOUNDS×3 + INVALID×2（errors.json 两码覆盖）；
#   - SPEC_ID 对账（开发文档 §3.4）；
#   - 递归定义：子表以 Ds::GList 实例入表（顶层整体计 1）、get_at 返回子表
#     实例本身（可继续调用 glist 方法）、(()) 不空、contains 只对顶层原子
#     生效、clear 不递归清空子表内部（契约 §2/§4/§5——超出本版矩阵覆盖的
#     教学演示，契约 §4 补充约定的单元测试承载）；
#   - 引用语义（契约 §3 Ruby 条目：子表插入为引用；深拷贝由 Marshal）；
#   - fail-before-mutate（契约 §2 不变量 5）；
#   - Enumerable 派生（include Enumerable + each：顶层正序）。
#
# 矩阵文件头对账（spec/tests/glist.json：{"adt":"glist","spec_version":1}）。

require "minitest/autorun"
require_relative "../lib/ds"

# 矩阵 case 1~7 转写（ops/out 逐 op 对账）。
class GListMatrixTest < Minitest::Test
  # case 1：append×2 → get_at×2 → set_at → items。
  def test_case_1_get_set
    g = Ds::GList.new
    g.append(1)
    g.append(2)
    assert_equal 2, g.size
    assert_equal [1, 2], g.to_a
    assert_equal 1, g.get_at(0)
    assert_equal 2, g.get_at(1)
    g.set_at(1, 9)
    assert_equal [1, 9], g.to_a
  end

  # case 2：头插/中插的右移对账。
  def test_case_2_head_and_middle_insert
    g = Ds::GList.new
    g.insert_at(0, 1)
    assert_equal [1], g.to_a
    g.insert_at(0, 2)
    assert_equal [2, 1], g.to_a
    g.insert_at(1, 3)
    assert_equal [2, 3, 1], g.to_a
    assert_equal 3, g.size
  end

  # case 3：insert_at(3, 4) 尾插（i == size 合法，与 append 等价）。
  def test_case_3_tail_insert_equivalence
    g = Ds::GList.new
    g.append(1)
    g.append(2)
    g.append(3)
    g.insert_at(3, 4)
    assert_equal [1, 2, 3, 4], g.to_a
    assert_equal 4, g.size
  end

  # case 4：插入/移除交替直至空表。
  def test_case_4_remove_to_empty
    g = Ds::GList.new
    g.append(1)
    g.append(2)
    assert_equal 1, g.remove_at(0)
    assert_equal 1, g.size
    assert_equal [2], g.to_a
    assert_equal 2, g.remove_at(0)
    assert_equal 0, g.size
    assert_empty g.to_a
    assert g.empty
  end

  # case 5：contains 真假两分支。
  def test_case_5_contains_both_branches
    g = Ds::GList.new
    g.append(1)
    g.append(2)
    assert g.contains(2)
    refute g.contains(9)
    refute g.empty
  end

  # case 6：空表 contains 恒假，不抛错（契约 §2 不变量 4）。
  def test_case_6_contains_on_empty
    g = Ds::GList.new
    refute g.contains(7)
  end

  # case 7：clear 后 size==0、empty 为真。
  def test_case_7_clear
    g = Ds::GList.new
    g.append(1)
    g.append(2)
    g.clear
    assert_equal 0, g.size
    assert_empty g.to_a
    assert g.empty
  end
end

# 矩阵 error case 8~12 转写（断言异常类型 + 消息含 "dslib.<CODE>"）。
class GListMatrixErrorTest < Minitest::Test
  # case 8：空表 get_at(0) → RuntimeError（dslib.BOUNDS）。
  def test_case_8_error_get_at_out_of_range
    g = Ds::GList.new
    err = assert_raises RuntimeError do
      g.get_at(0)
    end
    assert_match(/dslib\.BOUNDS/, err.message)
  end

  # case 9：remove_at(1) 越界（size==1）→ RuntimeError（dslib.BOUNDS）。
  def test_case_9_error_remove_at_out_of_range
    g = Ds::GList.new
    g.append(1)
    err = assert_raises RuntimeError do
      g.remove_at(1)
    end
    assert_match(/dslib\.BOUNDS/, err.message)
  end

  # case 10：空表 insert_at(2, 1) 越界（i > size）→ RuntimeError。
  def test_case_10_error_insert_at_out_of_range
    g = Ds::GList.new
    err = assert_raises RuntimeError do
      g.insert_at(2, 1)
    end
    assert_match(/dslib\.BOUNDS/, err.message)
  end

  # case 11：get_at(-1) → ArgumentError，消息含 "dslib.INVALID"。
  def test_case_11_error_get_at_negative
    g = Ds::GList.new
    err = assert_raises ArgumentError do
      g.get_at(-1)
    end
    assert_match(/dslib\.INVALID/, err.message)
  end

  # case 12：insert_at(-1, 1) → ArgumentError，消息含 "dslib.INVALID"。
  def test_case_12_error_insert_at_negative
    g = Ds::GList.new
    err = assert_raises ArgumentError do
      g.insert_at(-1, 1)
    end
    assert_match(/dslib\.INVALID/, err.message)
  end
end

# SPEC_ID 对账（契约 §6：与矩阵 spec_version 一致，不一致即 CI 失败）。
class GListSpecIdTest < Minitest::Test
  def test_spec_id
    assert_equal "dslib.glist@1", Ds::GList::SPEC_ID
  end
end

# 递归定义（契约 §2 不变量 1/2、§4、§5——子表教学演示，超出本版矩阵覆盖：
# 矩阵 ops 元素参数仅允许整数原子，嵌套观测属 runner 深度观测扩展后的
# 矩阵增强项，契约 §4 补充约定/§7）。
class GListRecursiveTest < Minitest::Test
  # 子表以 Ds::GList 实例入表，顶层整体计 1（「表长」口径，契约 §4 #7）。
  def test_sublist_counts_one_at_top_level
    g = Ds::GList.new
    g.append(1)
    sub = Ds::GList.new
    sub.append(2)
    sub.append(3)
    g.append(sub)
    g.append(4)
    assert_equal 3, g.size
    refute g.empty
  end

  # get_at 返回子表实例本身：可继续调用 glist 方法（契约 §4 #1）。
  def test_get_at_returns_sublist_instance
    g = Ds::GList.new
    sub = Ds::GList.new
    sub.append(2)
    g.append(1)
    g.append(sub)
    got = g.get_at(1)
    assert_same sub, got
    assert_equal 1, got.size
    assert_equal 2, got.get_at(0)
  end

  # (()) 不空：顶层有 1 个空子表（size == 1，契约 §2 不变量 4）。
  def test_nested_empty_sublist_is_not_empty
    g = Ds::GList.new
    g.append(Ds::GList.new)
    assert_equal 1, g.size
    refute g.empty
  end

  # contains 只对顶层原子生效：子表对象不参与比较、恒 false（契约 §4 #6）。
  def test_contains_only_top_level_atoms
    g = Ds::GList.new
    sub = Ds::GList.new
    sub.append(2)
    g.append(1)
    g.append(sub)
    assert g.contains(1)
    refute g.contains(2)      # 子表内部原子不可见
    refute g.contains(sub)    # 子表对象恒 false
    refute g.contains(Ds::GList.new)
  end

  # remove_at 返回被移除子表实例（该子表对象本身，契约 §4 #4）。
  def test_remove_at_returns_sublist_instance
    g = Ds::GList.new
    sub = Ds::GList.new
    sub.append(9)
    g.append(sub)
    removed = g.remove_at(0)
    assert_same sub, removed
    assert_equal 0, g.size
    assert_equal 1, removed.size
  end

  # 子表以引用入表：插入后外部修改子表对象，表内可见（契约 §3 Ruby 条目）。
  def test_sublist_inserted_by_reference
    g = Ds::GList.new
    sub = Ds::GList.new
    g.append(sub)
    sub.append(7)
    assert_equal 1, g.get_at(0).size
  end

  # clear 不递归清空子表内部（契约 §4 #9：顶层元素整体移除）。
  def test_clear_does_not_clear_sublist_internals
    g = Ds::GList.new
    sub = Ds::GList.new
    sub.append(5)
    g.append(sub)
    g.clear
    assert_equal 0, g.size
    assert_equal 1, sub.size
  end

  # 深拷贝用 Marshal（递归深拷贝，含全部子表；dup 仅浅拷贝——契约 §3
  # Ruby 条目的差异注明）。
  def test_marshal_deep_copy_is_recursive
    g = Ds::GList.new
    sub = Ds::GList.new
    sub.append(1)
    g.append(sub)
    copy = Marshal.load(Marshal.dump(g))
    inner = copy.get_at(0)
    refute_same sub, inner
    inner.append(2)
    assert_equal 1, sub.size
  end

  # 非法元素（第三种形态）在入口即被拒：抛 INVALID，表不变（契约 §2 #1
  # 防御性落地 + 不变量 5）。
  def test_illegal_element_rejected
    g = Ds::GList.new
    ["str", 1.5, nil, [1], Object.new].each do |bad|
      err = assert_raises ArgumentError do
        g.append(bad)
      end
      assert_match(/dslib\.INVALID/, err.message)
    end
    assert_equal 0, g.size
  end
end

# fail-before-mutate（契约 §2 不变量 5：抛错路径下 size 与顶层序列不变）。
class GListFailBeforeMutateTest < Minitest::Test
  def test_error_paths_keep_state
    g = Ds::GList.new
    g.append(1)
    g.append(2)
    assert_raises RuntimeError do
      g.set_at(5, 9)
    end
    assert_raises RuntimeError do
      g.insert_at(3, 9)
    end
    assert_raises ArgumentError do
      g.insert_at(-1, 9)
    end
    assert_raises RuntimeError do
      g.remove_at(2)
    end
    assert_equal 2, g.size
    assert_equal [1, 2], g.to_a
  end
end

# Enumerable 派生（include Enumerable + each：规范顺序 = 顶层下标正序）。
class GListEnumerableTest < Minitest::Test
  def test_each_top_level_order
    g = Ds::GList.new
    g.append(1)
    g.append(Ds::GList.new)
    g.append(3)
    # to_a 产出顶层元素本身：原子即整数、子表即实例（与 get_at 同型口径）。
    assert_equal 3, g.to_a.length
    assert_equal 1, g.to_a[0]
    assert g.to_a[1].is_a?(Ds::GList)
    assert_equal 3, g.to_a[2]
    assert g.map { |e| e.is_a?(Ds::GList) ? 0 : 1 } == [1, 0, 1]
  end
end
