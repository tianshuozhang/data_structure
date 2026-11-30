# frozen_string_literal: true

require "ds/version"
require "ds/stack"
require "ds/seqlist"
require "ds/linklist"
require "ds/doublylinklist"
require "ds/queue"
require "ds/deque"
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
module Ds
end
