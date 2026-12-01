"""dslib —— 教科书级数据结构库（Python 实现）。

定位（三语言共享契约，开发文档 §16.4 语言车道制）：
    本包是 dslib 跨语言实现（C++ / Python / R）的 Python 端。
    三语言不共享代码，只共享同一套 API 契约与测试矩阵：
      - 契约：../../spec/containers/*.md（每 ADT 一份，含签名/复杂度/错误行为）
      - 命名总则：../../spec/00-naming.md（封闭操作词表）
      - 错误码映射：../../spec/errors.json（如 EMPTY -> IndexError）
      - 测试矩阵：../../spec/tests/*.json（跨语言复用）
    总纲见 ../../docs/开发文档.md。

便捷导出（M1 六结构 + M2 三结构 + M3 首批树族三结构 + M3 次批三结构 +
M3 尾批 / M4 / M5 / M6 七结构，契约 spec_version 均 @1）：
    Stack / SeqList / LinkList / DoublyLinkList / Queue / Deque
    （M1）；Str / SparseMatrix / GList（M2）；BinaryTree / BST / Heap
    （M3 首批）；Avl / RbTree / Huffman（M3 次批）；UnionFind / Trie
    （M3 尾批）；Hash（M4）；SkipList / BloomFilter（M5）；Graph（M4）；
    sorting 模块（M6 算法函数库，sort 纯函数 + SPEC_ID）。
    从子模块 import（from dslib import Stack）与从子模块直取
    （from dslib.stack import Stack）等价。
    类名注记：Str 而非 String（PHP 端 String 为保留字，三语言统一取 Str——
    契约 string.md §3；矩阵 adt 名仍为 "string"）。

矩阵 runner（WP-T1，行为对齐 C++/R 版矩阵 runner）：
    run_matrix（from dslib import run_matrix）：读 spec/tests/<adt>.json，
    对注册表内二十二结构执行操作序列（启动对账 + 逐 op 分派 + out 逐位比对 +
    error 断言 + assert_size/assert_items 保留词 + M3 树族的
    assert_preorder/assert_inorder/assert_postorder 遍历断言词）。
    教学子模块直取：from dslib.matrix_runner import Json / JsonParser /
    run_matrix 等。

版本：
    本包版本号遵循 semver，与 pyproject.toml [project] version 保持一致；
    当前 0.0.1（M1 六结构已落地，版本发布节奏由发布流程统一决定）。
"""

from dslib.avl import Avl
from dslib.binarytree import BinaryTree
from dslib.bloomfilter import BloomFilter
from dslib.bst import BST
from dslib.deque import Deque
from dslib.doublylinklist import DoublyLinkList
from dslib.glist import GList
from dslib.graph import Graph
from dslib.hash import Hash
from dslib.heap import Heap
from dslib.huffman import Huffman
from dslib.linklist import LinkList
from dslib.matrix_runner import run_matrix
from dslib.queue import Queue
from dslib.rbtree import RbTree
from dslib.seqlist import SeqList
from dslib.skiplist import SkipList
from dslib.sparsematrix import SparseMatrix
from dslib.stack import Stack
from dslib.string import Str
from dslib.trie import Trie
from dslib.unionfind import UnionFind

__version__ = "0.0.1"

__all__ = [
    "Avl",
    "BST",
    "BinaryTree",
    "BloomFilter",
    "Deque",
    "DoublyLinkList",
    "GList",
    "Graph",
    "Hash",
    "Heap",
    "Huffman",
    "LinkList",
    "Queue",
    "RbTree",
    "SeqList",
    "SkipList",
    "SparseMatrix",
    "Stack",
    "Str",
    "Trie",
    "UnionFind",
    "run_matrix",
]
