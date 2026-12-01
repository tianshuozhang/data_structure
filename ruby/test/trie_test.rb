# frozen_string_literal: true

# trie 测试：spec/tests/trie.json 矩阵逐 case 转写 + 契约附加用例。
#
# 覆盖（契约 §7）：
#   - 矩阵 case 1~6：空 Trie 构造、单字符串 insert、乱序插入字典序有序性、
#     共享前缀（cat/car/card）、find 返回值、contains 真假（含前缀非完整
#     字符串负 case）、clear 后可继续 insert；
#   - 矩阵 error case 7~12：KEY_EXISTS×2 + NOT_FOUND×2 + INVALID×2
#     （FORMAT.md §4 门禁）；
#   - SPEC_ID 对账（开发文档 §3.4）；
#   - 引用语义（Marshal 深拷贝）；
#   - fail-before-mutate（契约 §2 不变量 6）。
#
# 矩阵文件头对账（spec/tests/trie.json：{"adt":"trie","spec_version":1}）。

require "minitest/autorun"
require_relative "../lib/ds"

# 矩阵 case 1~6 转写。
class TrieMatrixTest < Minitest::Test
  def session_items(t)
    Ds::MatrixSessions.trie_lexicographic_snapshot(t)
  end

  # case 1：空 Trie 构造。
  def test_case_1_empty
    t = Ds::Trie.new
    assert_equal 0, t.size
    assert_empty session_items(t)
    assert t.empty
  end

  # case 2：单字符串 insert。
  def test_case_2_single_insert
    t = Ds::Trie.new
    t.insert("cat")
    assert_equal 1, t.size
    assert_equal ["cat"], session_items(t)
    assert_equal "cat", t.find("cat")
    assert t.contains("cat")
    refute t.contains("car")
    refute t.empty
  end

  # case 3：乱序插入字典序有序性（dog, apple, banana → 字典序）。
  def test_case_3_lexicographic_order
    t = Ds::Trie.new
    t.insert("dog")
    t.insert("apple")
    t.insert("banana")
    assert_equal 3, t.size
    assert_equal ["apple", "banana", "dog"], session_items(t)
    assert_equal "apple", t.find("apple")
    assert_equal "banana", t.find("banana")
    assert_equal "dog", t.find("dog")
    assert t.contains("apple")
    refute t.contains("cat")
  end

  # case 4：共享前缀（cat, car, card → 字典序 car, card, cat）。
  def test_case_4_shared_prefix
    t = Ds::Trie.new
    t.insert("cat")
    t.insert("car")
    t.insert("card")
    assert_equal 3, t.size
    assert_equal ["car", "card", "cat"], session_items(t)
    assert_equal "car", t.find("car")
    assert_equal "card", t.find("card")
    assert_equal "cat", t.find("cat")
    refute t.contains("ca")
    refute t.contains("cars")
  end

  # case 5：嵌套前缀（ab, abc, abcd, a → 字典序 a, ab, abc, abcd）。
  def test_case_5_nested_prefix
    t = Ds::Trie.new
    t.insert("ab")
    t.insert("abc")
    t.insert("abcd")
    t.insert("a")
    assert_equal 4, t.size
    assert_equal ["a", "ab", "abc", "abcd"], session_items(t)
    assert_equal "a", t.find("a")
    assert_equal "ab", t.find("ab")
    assert_equal "abc", t.find("abc")
    assert_equal "abcd", t.find("abcd")
    assert t.contains("a")
    refute t.contains("abcde")
  end

  # case 6：空 Trie contains 恒假。
  def test_case_6_contains_on_empty
    t = Ds::Trie.new
    refute t.contains("xyz")
    assert t.empty
  end

  # case 7：clear 后可继续 insert。
  def test_case_7_clear_then_insert
    t = Ds::Trie.new
    t.insert("cat")
    t.insert("dog")
    t.clear
    assert_equal 0, t.size
    assert_empty session_items(t)
    assert t.empty
    t.insert("ant")
    assert_equal 1, t.size
    assert_equal ["ant"], session_items(t)
    assert_equal "ant", t.find("ant")
  end
end

# 矩阵 error case 8~13 转写。
class TrieMatrixErrorTest < Minitest::Test
  # case 8：重复字符串 insert → RuntimeError（dslib.KEY_EXISTS）。
  def test_case_8_error_duplicate_insert
    t = Ds::Trie.new
    t.insert("cat")
    err = assert_raises RuntimeError do
      t.insert("cat")
    end
    assert_match(/dslib\.KEY_EXISTS/, err.message)
  end

  # case 9：多字符串后重复 insert → RuntimeError（dslib.KEY_EXISTS）。
  def test_case_9_error_duplicate_after_others
    t = Ds::Trie.new
    t.insert("cat")
    t.insert("dog")
    err = assert_raises RuntimeError do
      t.insert("cat")
    end
    assert_match(/dslib\.KEY_EXISTS/, err.message)
  end

  # case 10：空 Trie find → KeyError（dslib.NOT_FOUND）。
  def test_case_10_error_find_on_empty
    t = Ds::Trie.new
    err = assert_raises KeyError do
      t.find("cat")
    end
    assert_match(/dslib\.NOT_FOUND/, err.message)
  end

  # case 11：非空 Trie find 不存在字符串 → KeyError（dslib.NOT_FOUND）。
  def test_case_11_error_find_missing
    t = Ds::Trie.new
    t.insert("cat")
    t.insert("dog")
    err = assert_raises KeyError do
      t.find("bird")
    end
    assert_match(/dslib\.NOT_FOUND/, err.message)
  end

  # case 12：insert 空字符串 → ArgumentError（dslib.INVALID）。
  def test_case_12_error_insert_empty_string
    t = Ds::Trie.new
    err = assert_raises ArgumentError do
      t.insert("")
    end
    assert_match(/dslib\.INVALID/, err.message)
  end

  # case 13：find 空字符串 → ArgumentError（dslib.INVALID）。
  def test_case_13_error_find_empty_string
    t = Ds::Trie.new
    t.insert("cat")
    err = assert_raises ArgumentError do
      t.find("")
    end
    assert_match(/dslib\.INVALID/, err.message)
  end
end

# SPEC_ID 对账（契约 §6）。
class TrieSpecIdTest < Minitest::Test
  def test_spec_id
    assert_equal "dslib.trie@1", Ds::Trie::SPEC_ID
  end
end

# 契约附加用例：fail-before-mutate / 引用语义 / contains 谓词路径不报参数错。
class TrieAdditionalTest < Minitest::Test
  # fail-before-mutate：重复 insert 路径下 size 与树结构不变（契约 §2 不变量 6）。
  def test_fail_before_mutate
    t = Ds::Trie.new
    t.insert("cat")
    t.insert("dog")
    assert_raises RuntimeError do
      t.insert("cat")
    end
    assert_equal 2, t.size
    assert_equal ["cat", "dog"], Ds::MatrixSessions.trie_lexicographic_snapshot(t)
  end

  # 引用语义：Marshal 递归深拷贝（含全部子树）独立。
  def test_marshal_deep_copy
    a = Ds::Trie.new
    a.insert("cat")
    a.insert("dog")
    b = Marshal.load(Marshal.dump(a))
    b.insert("ant")
    assert_equal 2, a.size
    assert_equal 3, b.size
  end

  # contains 对空串/非 a-z 返回 false（谓词路径不报参数错，契约 §4 补充约定）。
  def test_contains_returns_false_for_invalid_strings
    t = Ds::Trie.new
    t.insert("cat")
    refute t.contains("")
    refute t.contains("CAT")
    refute t.contains("cat1")
  end

  # 字典序快照确定性（契约 §5）：深度优先按字符序 a-z 升序。
  def test_lexicographic_order_deterministic
    t = Ds::Trie.new
    ["zebra", "apple", "mango", "banana", "cherry"].each { |s| t.insert(s) }
    assert_equal ["apple", "banana", "cherry", "mango", "zebra"],
                 Ds::MatrixSessions.trie_lexicographic_snapshot(t)
  end
end
