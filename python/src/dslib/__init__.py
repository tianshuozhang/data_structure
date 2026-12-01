"""dslib —— 教科书级数据结构库（Python 实现）。

定位（五语言共享契约）：
    本包是 dslib 跨语言实现（C++ / Python / R / Ruby / PHP）的 Python 端。
    五语言不共享代码，只共享同一套 API 契约与测试矩阵：
      - 契约：../../spec/containers/*.md（每 ADT 一份，含签名/复杂度/错误行为）
      - 命名总则：../../spec/00-naming.md（封闭操作词表）
      - 错误码映射：../../spec/errors.json（如 EMPTY -> IndexError）
      - 测试矩阵：../../spec/tests/*.json（跨语言复用）
    总纲见 ../../docs/开发文档.md。

便捷导出（M1 六结构，契约 spec_version 均 @1）：
    Stack / SeqList / LinkList / DoublyLinkList / Queue / Deque。
    从子模块 import（from dslib import Stack）与从子模块直取
    （from dslib.stack import Stack）等价。

矩阵 runner（WP-T1，行为对齐 C++/R 版矩阵 runner）：
    run_matrix（from dslib import run_matrix）：读 spec/tests/<adt>.json，
    对注册表内六结构执行操作序列（启动对账 + 逐 op 分派 + out 逐位比对 +
    error 断言 + assert_size/assert_items 保留词）。教学子模块直取：
    from dslib.matrix_runner import Json / JsonParser / run_matrix 等。

版本：
    本包版本号遵循 semver，与 pyproject.toml [project] version 保持一致；
    当前 0.0.1（M1 六结构已落地，版本发布节奏由发布流程统一决定）。
"""

from dslib.deque import Deque
from dslib.doublylinklist import DoublyLinkList
from dslib.linklist import LinkList
from dslib.matrix_runner import run_matrix
from dslib.queue import Queue
from dslib.seqlist import SeqList
from dslib.stack import Stack

__version__ = "0.0.1"

__all__ = [
    "Deque",
    "DoublyLinkList",
    "LinkList",
    "Queue",
    "SeqList",
    "Stack",
    "run_matrix",
]
