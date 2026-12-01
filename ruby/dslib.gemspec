# frozen_string_literal: true

# dslib（Ruby 版）包配置
# 定位见 docs/开发文档.md §2（仓库结构）、§5（Ruby 条目）、§5.5.2（Ruby 分则）、§5.5.5（CI 门禁表）。
# 零运行时依赖（开发依赖仅 minitest / rubocop 系）；命名空间 Ds（Ds::Stack）。

Gem::Specification.new do |spec|
  spec.name = "dslib"
  spec.version = "0.1.0"
  spec.authors = ["dslib maintainers"]
  spec.email = ["dslib@example.com"]

  spec.summary = "教科书级数据结构库（Ruby 实现）：五语言共享同一 API 契约"
  spec.description = "dslib 的 Ruby 实现（命名空间 Ds）。五语言（C++/Python/R/Ruby/PHP）" \
                    "不共享代码，只共享同一套 API 契约（spec/containers）与测试矩阵（spec/tests）。"
  spec.homepage = "https://github.com/zhangtianshuo/data_structure"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.2"

  # 简单 Dir glob：只打包 lib/ 下的源码，排除测试与开发配置。
  spec.files = Dir["lib/**/*.rb"].sort

  spec.require_paths = ["lib"]

  # 零运行时依赖（红线：定位见开发文档 §1；教学可读性优先）。
  spec.metadata["allowed_push_host"] = "https://rubygems.org"

  spec.add_development_dependency "minitest", "~> 5.0"
  # rubocop 下界 1.72：.rubocop.yml 用 plugins: 语法加载 rubocop-minitest（≥1.72
  # 的现代插件机制），下界收紧到支持 plugins 的版本（验收裁定，见 EXECUTION_LEDGER）。
  spec.add_development_dependency "rubocop", "~> 1.72"
  spec.add_development_dependency "rubocop-minitest", "~> 0.35"
end
