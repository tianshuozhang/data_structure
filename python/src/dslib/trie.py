"""dslib.trie — 字典树（Trie / 前缀树 / 字符树），dslib 五语言实现之 Python 版。

教材对应（契约 trie.md §1）：
  - 严蔚敏《数据结构（C 语言版）》不覆盖字典树（严著树章 §6 以二叉树为主）。
  - 王道《数据结构考研复习指导》（2026 版）第 5 章树与森林——树的应用拓展中
    提及字典树/前缀树。**本契约核准口径：字典树对应王道第 5 章树的应用拓展，
    严著不覆盖此结构，以王道为唯一教材口径。** 408 考纲对字典树要求较浅，
    本结构属 M3 尾批的教材外补充定位。

词表契合度注记（本结构词表契合度中等）：
  字典树的 insert/contains/find 在词表内（§1.2），元素类型为短字符串（FORMAT.md
  §2 白名单允许）。本版裁剪：erase 不提供（词终标记清除 + 共享前缀路径回收的
  语义复杂性）；前缀匹配查询不在词表，不提供。本版最小集：
  insert / find / contains / size / empty / clear。

insert 语义：insert(e) = 沿 e 的字符序列从根下降，逐字符创建/复用子结点
（子结点按 a-z 升序，不变量 3），末字符结点标记词终。e 已存在抛 KEY_EXISTS。
字符集限定为小写英文字母 a-z（跨语言确定性），空字符串不允许（抛 INVALID）。

0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
  教材伪码无显著 1-based 下标问题（多叉树字符导航），本库内部一律 0-based；
  字典树用多叉链表（子结点映射），不存在数组下标。

状态不变量（契约 §2，本类的对应物）：
  1. 字典树性质：从根到任意词终结点的路径字符序列拼接 = 该结点对应的完整字符串；
     深度优先遍历按子结点字符序 a-z 升序产生全部已插入字符串的字典序序列。
  2. 字符串唯一性：insert 对已存在字符串抛 KEY_EXISTS（fail before mutate）。
  3. 子结点字符序不变量：每结点的子结点按 a-z 升序（确定性快照保证）。
  4. size() == 词终结点个数 == 已插入字符串个数。
  5. empty() == (size() == 0)；空 Trie 上 find 抛 NOT_FOUND、contains 恒 False。
  6. fail before mutate：insert（KEY_EXISTS / INVALID）抛错路径下树不变。

存储载体（契约 §1：存储载体为实现细节，本实现选多叉链表 + 子结点 dict）：
  结点为 _Node(children: dict[str, _Node], is_end: bool)；根对应空串。
  assert_items 快照 = 深度优先按字符序 a-z 的字典序字符串序列。

复杂度表（契约 §4；|e| = 字符串长度）：
  | 方法     | best    | avg     | worst   | space  | 备注                            |
  |----------|---------|---------|---------|--------|---------------------------------|
  | insert   | O(|e|)  | O(|e|)  | O(|e|)  | O(|e|) | 下降深度支配                    |
  | find     | O(|e|)  | O(|e|)  | O(|e|)  | O(1)   | 下降 + 词终判定                 |
  | contains | O(|e|)  | O(|e|)  | O(|e|)  | O(1)   | 同 find，出口换谓词             |
  | size     | O(1)    | O(1)    | O(1)    | O(1)   | _size 字段                      |
  | empty    | O(1)    | O(1)    | O(1)    | O(1)   |                                 |
  | clear    | O(1)    | O(n)    | O(n)    | O(1)   | 根重置（GC 回收子树 O(n)）      |

引用语义（契约 §3 Python 条目）：
  Python 对象默认引用语义：赋值（b = a）为别名，不复制；深拷贝须显式
  copy.deepcopy(a)（递归复制子树）。

契约：spec/containers/trie.md @ spec_version 1（SPEC_ID 见类内常量）。
"""

from collections.abc import Iterator
from typing import ClassVar


class _Node:
    """内部结点（子结点映射 + 词终标记）：多叉链表存储载体，非公开 API（契约 §1）。

    children 按 a-z 字符序维护（dict 在 Python 3.7+ 保持插入序，但遍历时
    按 sorted(children.keys()) 保证 a-z 升序——确定性口径，不变量 3）。
    """

    __slots__ = ("children", "is_end")

    def __init__(self) -> None:
        self.children: dict[str, _Node] = {}
        self.is_end: bool = False


class Trie:
    """字典树（前缀树，字符串唯一集）。

    规范顺序为字典序（深度优先按字符序 a-z 升序）；错误码见 spec/errors.json。
    字符集限定为小写英文字母 a-z；空字符串不允许（insert/find 抛 INVALID）。
    """

    SPEC_ID: ClassVar[str] = "dslib.trie@1"

    def __init__(self) -> None:
        """构造空 Trie（仅根结点，根无词终标记，根对应空串），不接受参数（§3）。"""
        self._root: _Node = _Node()
        self._size: int = 0

    def _check_str(self, e: str) -> None:
        """参数校验：e 非空且字符均在 a-z 范围，否则抛 ValueError（dslib.INVALID）。

        fail before mutate 入口校验——insert/find 的前置检查（§4 #1/#2）。
        contains 不调用此方法（谓词路径不报参数错，返回 False——§4 #3 补充约定）。
        """
        if not e:
            raise ValueError("dslib.INVALID: empty string not allowed in trie")
        for ch in e:
            if ch < "a" or ch > "z":
                raise ValueError(
                    f"dslib.INVALID: character '{ch}' not in a-z range"
                )

    def insert(self, e: str) -> None:
        """沿 e 的字符序列从根下降，逐字符创建/复用子结点，末字符结点标记词终。

        O(|e|)。e 为空或含非 a-z 字符抛 ValueError（dslib.INVALID）；e 已存在
        （词终标记已存在）抛 ValueError（dslib.KEY_EXISTS）；fail before mutate
        （树不变——契约 §2 不变量 6）。
        """
        self._check_str(e)  # INVALID 前置检查（fail before mutate）
        node = self._root
        for ch in e:
            nxt = node.children.get(ch)
            if nxt is None:
                nxt = _Node()
                node.children[ch] = nxt
            node = nxt
        if node.is_end:
            raise ValueError(f"dslib.KEY_EXISTS: string '{e}' already in trie")
        node.is_end = True  # 标记词终
        self._size += 1

    def find(self, e: str) -> str:
        """只读返回被找到的字符串本身（key-only 口径，返回值恒等于 e）。

        O(|e|)。沿字符序列下降至末字符结点，词终标记存在则返回 e；否则抛
        KeyError（dslib.NOT_FOUND）。e 为空或非 a-z 抛 ValueError（dslib.INVALID）。
        不改状态。
        """
        self._check_str(e)  # INVALID 前置检查
        node = self._root
        for ch in e:
            nxt = node.children.get(ch)
            if nxt is None:
                raise KeyError(f"dslib.NOT_FOUND: string '{e}' not in trie")
            node = nxt
        if not node.is_end:
            raise KeyError(f"dslib.NOT_FOUND: string '{e}' not in trie (prefix only)")
        return e

    def contains(self, e: str) -> bool:
        """存在字符串 e（词终标记存在）返回真，否则假；空 Trie 恒假。

        O(|e|)。e 为空或非 a-z 返回 False（谓词路径不报参数错——§4 #3 补充约定，
        与 insert/find 的参数校验抛 INVALID 区分：contains 是只读谓词，对任意
        输入返回布尔值是更安全的契约）。
        """
        if not e:
            return False
        for ch in e:
            if ch < "a" or ch > "z":
                return False
        node = self._root
        for ch in e:
            nxt = node.children.get(ch)
            if nxt is None:
                return False
            node = nxt
        return node.is_end

    def size(self) -> int:
        """已插入字符串个数（词终结点数）。O(1)。契约 §2 不变量 4。"""
        return self._size

    def empty(self) -> bool:
        """空返回真，否则假。O(1)。契约 §2 不变量 5。"""
        return self._size == 0

    def clear(self) -> None:
        """清空全部结点（回到仅根结点的空 Trie 状态），size == 0。

        O(n)（根重置，GC 回收子树 O(n)——契约 §4 #6）。
        """
        self._root = _Node()
        self._size = 0

    # ---- 惯用别名（契约 §3.1 别名规则：不进入矩阵等价测试的核心断言） ----

    def __iter__(self) -> Iterator[str]:
        """只读迭代：按字典序（深度优先 a-z 升序）产出已插入字符串（契约 §5）。

        深度优先遍历按子结点字符序 a-z 升序，天然产生字典序序列（契约 §5）。
        """
        result: list[str] = []
        self._dfs_collect(self._root, "", result)
        return iter(result)

    def _dfs_collect(self, node: _Node, prefix: str, out: list[str]) -> None:
        """深度优先收集所有词终字符串到 out（按字符序 a-z 升序 = 字典序）。

        递归按 sorted(children.keys()) 保证 a-z 升序（不变量 3，确定性快照）。
        """
        if node.is_end:
            out.append(prefix)
        for ch in sorted(node.children.keys()):
            self._dfs_collect(node.children[ch], prefix + ch, out)

    def __len__(self) -> int:
        """惯用别名：len(t) == t.size()（§3.1，非矩阵规范方法）。"""
        return self._size
