"""trie 测试：spec/tests/trie.json 矩阵逐 case 转写 + 契约附加用例。

覆盖（契约 §7）：
  - 矩阵 case 1~7：空 Trie 构造、单字符串 insert、乱序插入 → 字典序、共享前缀
    （cat/car/card）、渐长前缀（a/ab/abc/abcd）、contains 真假（含前缀非完整
    字符串的负 case）、clear 后可继续 insert；
  - 矩阵 error case 8~13：KEY_EXISTS×2 + NOT_FOUND×2 + INVALID×2
    （FORMAT.md §4 门禁：本结构三码全覆盖）；
  - SPEC_ID 对账；引用语义；fail-before-mutate。
"""

import copy

import pytest

from dslib.trie import Trie

ADT = "trie"
SPEC_VERSION = 1


def lexicographic(t: Trie) -> list[str]:
    """字典序快照（契约 §5 规范顺序，assert_items 口径）——__iter__ 即字典序。"""
    return list(t)


class TestTrieMatrix:
    """矩阵 case 逐个转写。"""

    def test_case_1_empty(self) -> None:
        """case 1：空 Trie 构造 + assert_size/assert_items([]) + empty。"""
        t = Trie()
        assert t.size() == 0
        assert lexicographic(t) == []
        assert t.empty() is True

    def test_case_2_single_insert(self) -> None:
        """case 2：单字符串 insert "cat"（size=1，assert_items ["cat"]，find 返回 "cat"，
        contains 真假两分支）。"""
        t = Trie()
        t.insert("cat")
        assert t.size() == 1
        assert lexicographic(t) == ["cat"]
        assert t.find("cat") == "cat"
        assert t.contains("cat") is True
        assert t.contains("car") is False  # 前缀但非完整字符串
        assert t.empty() is False

    def test_case_3_three_inserts_lexicographic(self) -> None:
        """case 3：乱序插入 dog/apple/banana（size=3，assert_items 字典序
        ["apple","banana","dog"]，find 各返回自身）。"""
        t = Trie()
        t.insert("dog")
        t.insert("apple")
        t.insert("banana")
        assert t.size() == 3
        assert lexicographic(t) == ["apple", "banana", "dog"]
        assert t.find("apple") == "apple"
        assert t.find("banana") == "banana"
        assert t.find("dog") == "dog"
        assert t.contains("apple") is True
        assert t.contains("cat") is False

    def test_case_4_shared_prefix(self) -> None:
        """case 4：共享前缀 cat/car/card（size=3，assert_items ["car","card","cat"]，
        find 各返回自身，contains "ca" 为 false（前缀非完整字符串））。"""
        t = Trie()
        t.insert("cat")
        t.insert("car")
        t.insert("card")
        assert t.size() == 3
        assert lexicographic(t) == ["car", "card", "cat"]
        assert t.find("car") == "car"
        assert t.find("card") == "card"
        assert t.find("cat") == "cat"
        assert t.contains("ca") is False  # 前缀非完整字符串
        assert t.contains("cars") is False  # 超出最长字符串

    def test_case_5_growing_prefixes(self) -> None:
        """case 5：渐长前缀 ab/abc/abcd/a（size=4，assert_items ["a","ab","abc","abcd"]，
        find 各返回自身，contains "abcde" 为 false）。"""
        t = Trie()
        t.insert("ab")
        t.insert("abc")
        t.insert("abcd")
        t.insert("a")
        assert t.size() == 4
        assert lexicographic(t) == ["a", "ab", "abc", "abcd"]
        assert t.find("a") == "a"
        assert t.find("ab") == "ab"
        assert t.find("abc") == "abc"
        assert t.find("abcd") == "abcd"
        assert t.contains("a") is True
        assert t.contains("abcde") is False  # 超出最长字符串

    def test_case_6_contains_empty(self) -> None:
        """case 6：空 Trie contains 恒假 + empty 真。"""
        t = Trie()
        assert t.contains("xyz") is False
        assert t.empty() is True

    def test_case_7_clear_and_reinsert(self) -> None:
        """case 7：clear 后可继续 insert（回到空 Trie 重新插入）。"""
        t = Trie()
        t.insert("cat")
        t.insert("dog")
        t.clear()
        assert t.size() == 0
        assert lexicographic(t) == []
        assert t.empty() is True
        t.insert("ant")
        assert t.size() == 1
        assert lexicographic(t) == ["ant"]
        assert t.find("ant") == "ant"

    def test_case_8_error_key_exists(self) -> None:
        """case 8：重复字符串 insert → ValueError（dslib.KEY_EXISTS）。"""
        t = Trie()
        t.insert("cat")
        with pytest.raises(ValueError, match="dslib.KEY_EXISTS"):
            t.insert("cat")
        assert t.size() == 1  # fail before mutate

    def test_case_9_error_key_exists_after_other(self) -> None:
        """case 9：insert cat/dog 后再 insert cat → ValueError（dslib.KEY_EXISTS）。"""
        t = Trie()
        t.insert("cat")
        t.insert("dog")
        with pytest.raises(ValueError, match="dslib.KEY_EXISTS"):
            t.insert("cat")
        assert t.size() == 2  # fail before mutate

    def test_case_10_error_find_not_found_empty(self) -> None:
        """case 10：空 Trie find → KeyError（dslib.NOT_FOUND）。"""
        t = Trie()
        with pytest.raises(KeyError, match="dslib.NOT_FOUND"):
            t.find("cat")

    def test_case_11_error_find_not_found_nonempty(self) -> None:
        """case 11：非空 Trie find 不存在字符串 → KeyError（dslib.NOT_FOUND）。"""
        t = Trie()
        t.insert("cat")
        t.insert("dog")
        with pytest.raises(KeyError, match="dslib.NOT_FOUND"):
            t.find("bird")

    def test_case_12_error_invalid_empty_string(self) -> None:
        """case 12：insert 空字符串 → ValueError（dslib.INVALID）。"""
        t = Trie()
        with pytest.raises(ValueError, match="dslib.INVALID"):
            t.insert("")

    def test_case_13_error_invalid_find_empty(self) -> None:
        """case 13：find 空字符串 → ValueError（dslib.INVALID）。"""
        t = Trie()
        t.insert("cat")
        with pytest.raises(ValueError, match="dslib.INVALID"):
            t.find("")


class TestTrieContract:
    """契约附加用例。"""

    def test_spec_id(self) -> None:
        """SPEC_ID 对账（契约 §6）。"""
        assert Trie.SPEC_ID == f"dslib.{ADT}@{SPEC_VERSION}"

    def test_contains_invalid_chars_returns_false(self) -> None:
        """契约 §4 #3：contains 对非 a-z 字符串返回 False（不抛错——谓词路径）。"""
        t = Trie()
        t.insert("cat")
        assert t.contains("Cat") is False  # 大写 C 非 a-z
        assert t.contains("cat1") is False  # 数字非 a-z
        assert t.contains("") is False  # 空字符串

    def test_insert_invalid_chars_raises(self) -> None:
        """契约 §4 #1：insert 对非 a-z 字符串抛 INVALID。"""
        t = Trie()
        with pytest.raises(ValueError, match="dslib.INVALID"):
            t.insert("Cat")
        with pytest.raises(ValueError, match="dslib.INVALID"):
            t.insert("cat1")
        assert t.size() == 0  # fail before mutate

    def test_find_prefix_only_raises_not_found(self) -> None:
        """契约 §4 #2：find 前缀但非词终（如插入 cat 后 find "ca"）→ NOT_FOUND。"""
        t = Trie()
        t.insert("cat")
        with pytest.raises(KeyError, match="dslib.NOT_FOUND"):
            t.find("ca")

    def test_fail_before_mutate_key_exists(self) -> None:
        """契约 §2 不变量 6：KEY_EXISTS 抛错后树结构不变。"""
        t = Trie()
        t.insert("cat")
        t.insert("dog")
        before = lexicographic(t)
        with pytest.raises(ValueError, match="dslib.KEY_EXISTS"):
            t.insert("cat")
        assert t.size() == 2
        assert lexicographic(t) == before


class TestTrieReferenceSemantics:
    """引用语义（契约 §3 Python 条目）。"""

    def test_alias_is_reference(self) -> None:
        t = Trie()
        b = t
        b.insert("cat")
        assert t.size() == 1
        assert t is b

    def test_deepcopy_is_independent(self) -> None:
        t = Trie()
        t.insert("cat")
        t.insert("dog")
        b = copy.deepcopy(t)
        assert b is not t
        assert b.size() == 2
        b.insert("ant")
        assert t.size() == 2  # 原对象不受影响
        assert b.size() == 3

    def test_initial_state(self) -> None:
        t = Trie()
        assert t.size() == 0
        assert t.empty() is True
