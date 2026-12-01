# frozen_string_literal: true

require "ds/version"
require "ds/stack"
require "ds/seqlist"
require "ds/linklist"
require "ds/doublylinklist"
require "ds/queue"
require "ds/deque"
require "ds/str"
require "ds/sparsematrix"
require "ds/glist"
require "ds/binarytree"
require "ds/bst"
require "ds/heap"
require "ds/avl"
require "ds/rbtree"
require "ds/huffman"
require "ds/unionfind"
require "ds/trie"
require "ds/hash"
require "ds/skiplist"
require "ds/bloomfilter"
require "ds/graph"
require "ds/sorting"
require "ds/matrix_runner"

# dslib —— 教科书级数据结构库（Ruby 实现）。
#
# 定位（五语言共享契约）：
#   本 gem 是 dslib 跨语言实现（C++ / Python / R / Ruby / PHP）的 Ruby 端，
#   命名空间 Ds（如 Ds::Stack）。五语言不共享代码，只共享同一套 API 契约
#   与测试矩阵：
#     - 契约：../../spec/containers/*.md（每 ADT 一份，含签名/复杂度/错误行为）
#     - 命名总则：../../spec/00-naming.md（封闭操作词表）
#     - 错误码映射：../../spec/errors.json（如 EMPTY -> RuntimeError）
#     - 测试矩阵：../../spec/tests/*.json（跨语言复用）
#   总纲见 ../../docs/开发文档.md。
#
# 版本：
#   本 gem 版本号遵循 semver；当前 0.1.0（M1 六结构已实现，见 lib/ds/）。
#
# M1 容器六结构（WP-RB1，契约 @ spec_version 1）：
#   Ds::Stack / Ds::SeqList / Ds::LinkList / Ds::DoublyLinkList /
#   Ds::Queue / Ds::Deque
#
# M2 三结构（WP-RB-M2，契约 @ spec_version 1）：
#   Ds::Str（矩阵 adt 名 "string"）/ Ds::SparseMatrix / Ds::GList
#
# M3 首批三结构（WP-T4a spec 就绪后实现，契约 @ spec_version 1）：
#   Ds::BinaryTree / Ds::BST / Ds::Heap
#
# M3 次批三结构（LANE-RB-M3b，契约 @ spec_version 1）：
#   Ds::Avl / Ds::RbTree / Ds::Huffman
#
# M3 尾批 + M4 + M5 + M6 七结构（LANE-RB-REMAINING，契约 @ spec_version 1）：
#   Ds::UnionFind（M3 尾批）/ Ds::Trie（M3 尾批）/ Ds::Hash（M4）/
#   Ds::SkipList（M5）/ Ds::BloomFilter（M5）/ Ds::Graph（M5）/
#   Ds::Sorting（M6 算法函数库，非容器）
module Ds
  module_function

  # 排序模块函数入口（委托 Ds::Sorting.sort）：输入整数数组，返回升序新数组
  #（纯函数，不修改输入）。例：Ds.sort([3,1,2]) → [1,2,3]
  def sort(arr)
    Sorting.sort(arr)
  end
end
