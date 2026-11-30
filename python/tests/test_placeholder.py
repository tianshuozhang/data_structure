"""脚手架占位测试：断言 dslib 包可 import 且版本号存在。

按开发文档 §5.5.2，测试文件命名 tests/test_<adt>.py；本文件是 lang-bootstrap
阶段的恒真占位，首个数据结构实现落地后由真实测试取代。
"""

import dslib


def test_package_importable() -> None:
    """dslib 包可 import，且声明了 __version__。"""
    assert dslib is not None
    assert isinstance(dslib.__version__, str)
    assert dslib.__version__ == "0.0.1"


def test_placeholder() -> None:
    """恒真占位：保证 pytest 在空包上有用例可跑（lang-bootstrap DOD）。"""
    assert True
