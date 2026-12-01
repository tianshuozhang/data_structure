<div align="center">

# 📚 dslib — 教科书级数据结构库

**Textbook-grade data structures in five languages, one shared contract**
**五语言共享同一契约的教科书级数据结构库**

![C++](https://img.shields.io/badge/C++-✅-00599C?style=flat-square&logo=cplusplus&logoColor=white)
![Python](https://img.shields.io/badge/Python-✅-3776AB?style=flat-square&logo=python&logoColor=white)
![R](https://img.shields.io/badge/R-✅-276DC3?style=flat-square&logo=r&logoColor=white)
![Ruby](https://img.shields.io/badge/Ruby-✅-CC342D?style=flat-square&logo=ruby&logoColor=white)
![PHP](https://img.shields.io/badge/PHP-🚧-777BB4?style=flat-square&logo=php&logoColor=white)
![License](https://img.shields.io/badge/License-MIT-success?style=flat-square)

</div>

---

## 📖 简介

**English** — A textbook-grade data structure library covering the 408 / Yan Weimin curriculum, implemented in C++, Python, R, Ruby and PHP. All five share one API contract and one JSON test-matrix suite, so behavior stays consistent across languages. Teaching-first: every implementation is readable line by line.

**中文** — 一套以 408 / 严蔚敏教材结构为范围底版的**教科书级数据结构库**（教学验证赛道），提供 **C++ / Python / R / Ruby / PHP** 五种语言实现。五语言不共享代码，但共享**同一 API 契约**与**同一测试矩阵**——同名方法、同参数、同错误行为，学会一门即可无缝切换。

三重价值：

1. **学习/教学范本**——可读性优先：每个实现逐行可被「刚学完该结构理论课的学生」读懂；文件头注释标教材章节（严蔚敏/王道）、每方法复杂度表（best/avg/worst/space）、与教材 1-based 下标的差异说明。
2. **补全语言生态缺口**——Python 缺统一全套 ADT 的「全家桶」，R 的栈/队列/堆/有序结构近乎真空；本库一次补齐。
3. **跨语言行为一致性**——五语言实现跑**同一份 JSON 测试矩阵**，行为对账靠机器而非口头约定。

**定位红线**：不做工业性能竞争（C++ 不替代 STL、Python 极致性能建议 sortedcontainers）、不做并发安全、不做持久化/分布式结构。

## 🧩 功能

- **线性表**：顺序表（seqlist）、单链表（linklist，带头结点）、双链表（doublylinklist，头尾双哨兵）
- **受限线性表**：栈（stack）、队列（queue）、双端队列（deque）
- **串**（string，字符线性表）
- **数组**：稀疏矩阵（sparsematrix，三元组 + 字典序不变量）
- **广义表**（glist，递归结构）
- 持续扩展中：树、堆、并查集、Trie、图、查找、排序

统一 API：`get_at / set_at / insert_at / remove_at / append / size / empty / clear / contains`（线性表族）；`push / pop / top`（栈）；`enqueue / dequeue / front`（队列）。错误行为统一错误码（`dslib.EMPTY / dslib.BOUNDS / dslib.INVALID`，映射为各语言原生异常）。

## 🚀 安装与使用

### C++（header-only，无需构建）

```cpp
#include "ds/stack.hpp"

int main() {
  ds::Stack<int> s;
  s.push(1);
  s.push(2);
  int popped = s.pop();   // 2 —— pop 返回被移除元素
  // s.pop();             // 空栈抛 std::out_of_range，消息含 "dslib.EMPTY"
}
```

```bash
g++ -std=c++17 -I cpp/include demo.cpp -o demo
```

### Python

```python
from dslib import Stack

s: Stack[int] = Stack()
s.push(1)
s.push(2)
top = s.top()          # 2
popped = s.pop()       # 2（pop 返回被移除元素）
# s.pop()              # 空栈抛 IndexError，消息含 "dslib.EMPTY"
```

全量类型注解（py.typed），`pip install -e python/` 后配合 mypy --strict 使用。

### R（R6 类）

```r
source("r/R/stack_class.R")   # 或安装包后 library(dslib)
s <- Stack$new()
s$push(1L)
s$push(2L)
s$top()     # 2
s$pop()     # 2（返回被移除元素）
# s$pop()   # 空栈 stop()，消息含 "dslib.EMPTY"
```

R6 引用语义，深拷贝用 `$clone()`。

## 🧪 一致性保证

- **契约**：每个结构一份七节契约（`spec/containers/*.md`）——教材对应、状态不变量、五语言复制语义、方法签名与复杂度、迭代顺序、演进规则、矩阵引用。
- **测试矩阵**：`spec/tests/*.json` 同一份操作序列在五语言执行同一断言；`assert_items` 校验内部状态快照，error case 校验异常类型与错误码。
- **SPEC_ID 对账**：每个实现类携带 `SPEC_ID = "dslib.<adt>@<version>"`，与矩阵版本对账防漂移。

## 📄 文档

| 文档 | 内容 |
|---|---|
| [spec/](spec/) | API 契约、封闭词表、错误码映射、测试矩阵 |
| [cpp/README.md](cpp/README.md) · [python/README.md](python/README.md) · [r/README.md](r/README.md) | 各语言详细使用说明 |
| [docs/调研报告.md](docs/调研报告.md) | 立项调研：各语言生态缺口与定位依据 |
| [docs/开发文档.md](docs/开发文档.md) | 贡献与开发规范（契约模板、代码规范、CI 门禁） |

## 🗃 legacy 代码说明

仓库根的 `线性表/` 与 `栈、队列和数组/` 是项目早期（408 备考时代）的 C++ 实现存档，仅作历史保留，不维护不使用；现行实现见 `cpp/include/ds/`。

## License

MIT
