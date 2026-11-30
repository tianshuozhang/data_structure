"""dslib —— 教科书级数据结构库（Python 实现）。

定位（五语言共享契约）：
    本包是 dslib 跨语言实现（C++ / Python / R / Ruby / PHP）的 Python 端。
    五语言不共享代码，只共享同一套 API 契约与测试矩阵：
      - 契约：../../spec/containers/*.md（每 ADT 一份，含签名/复杂度/错误行为）
      - 命名总则：../../spec/00-naming.md（封闭操作词表）
      - 错误码映射：../../spec/errors.json（如 EMPTY -> IndexError）
      - 测试矩阵：../../spec/tests/*.json（跨语言复用）
    总纲见 ../../docs/开发文档.md。

版本：
    本包版本号遵循 semver；当前 0.0.1 为脚手架阶段（无任何结构实现）。
"""

__version__ = "0.0.1"

# 数据结构实现占位：按里程碑（开发文档 §9）逐个新增 src/dslib/<adt>.py，
# 并在本文件按需挂出便捷导出。当前刻意不 import 任何结构模块。
