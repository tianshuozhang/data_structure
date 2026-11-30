# frozen_string_literal: true

# 脚手架占位测试：断言 dslib 可 require 且版本号正确。
#
# 按开发文档 §5.5.2 Ruby 分则，测试文件命名 test/<adt>_test.rb（minitest）；
# 本文件是 lang-bootstrap 阶段的恒真占位，首个数据结构实现落地后由
# test/<adt>_test.rb 与矩阵 runner 取代。

require "minitest/autorun"
require_relative "../lib/ds"

# Ds 模块可加载且版本号与 gemspec 声明一致（lang-bootstrap DOD）。
class DsTest < Minitest::Test
  def test_version
    assert_equal "0.1.0", Ds::VERSION
  end
end
