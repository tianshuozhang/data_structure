<div align="center">

# 📚 dslib

**Textbook-grade data structures in five languages, one shared contract**

![C++](https://img.shields.io/badge/C++-✅-00599C?style=flat-square&logo=cplusplus&logoColor=white)
![Python](https://img.shields.io/badge/Python-✅-3776AB?style=flat-square&logo=python&logoColor=white)
![R](https://img.shields.io/badge/R-✅-276DC3?style=flat-square&logo=r&logoColor=white)
![Ruby](https://img.shields.io/badge/Ruby-✅-CC342D?style=flat-square&logo=ruby&logoColor=white)
![PHP](https://img.shields.io/badge/PHP-🚧-777BB4?style=flat-square&logo=php&logoColor=white)
![License](https://img.shields.io/badge/License-MIT-success?style=flat-square)

</div>

---

## English

### What is dslib?

A textbook-grade data structure library covering the 408 / Yan Weimin
curriculum — linear lists, stacks, queues, trees, graphs, searching and
sorting — implemented in **C++, Python, R, Ruby and PHP**.

All five languages share **one API contract** and **one JSON test-matrix
suite**: same method names, same parameters, same error behavior. Learn
one language's API and you know them all.

### Positioning

- **Teaching-first**: every implementation is readable line by line by a
  student who just finished the corresponding theory chapter. File-header
  comments cite the textbook section (Yan Weimin / Wangdao), complexity
  tables (best / avg / worst / space), and 0-based vs textbook 1-based
  differences.
- **Filling ecosystem gaps**: Python lacks a unified ADT "全家桶"; R has
  almost no stack / queue / heap / ordered structures; Ruby's algorithms
  gem is unmaintained. dslib fills these in one consistent package.
- **Cross-language consistency**: five implementations run the **same JSON
  test matrix** — behavior parity is verified by machine, not by promise.

**Not competing with**: STL, Boost, sortedcontainers, or any industrial
library. No concurrency, no persistence, no distributed structures.

### Features

| Category | Structures |
|---|---|
| Linear list | seqlist, linklist (dummy head), doublylinklist (sentinel) |
| Restricted | stack, queue, deque |
| String | string (character linear list) |
| Array | sparsematrix (triples + lexicographic invariant) |
| Generalized list | glist (recursive) |
| Tree | binarytree, bst, avl, rbtree, heap, huffman |
| Graph | graph (vertex-set manager; edge ops planned) |
| Searching | hash (chaining), skiplist, bloomfilter, trie, unionfind |
| Sorting | sort (pure function, merge sort) |

Unified API: `insert / erase / find / contains / size / empty / clear`
plus per-family methods (`push / pop / top` for stack, `enqueue / dequeue /
front` for queue, etc.). Errors carry machine-readable codes
(`dslib.EMPTY / dslib.BOUNDS / dslib.INVALID`) mapped to each language's
native exceptions.

### Usage

**C++** (header-only, no build needed):

```cpp
#include "ds/stack.hpp"

int main() {
  ds::Stack<int> s;
  s.push(1);
  s.push(2);
  s.pop();   // → 2
}
```

```bash
g++ -std=c++17 -I cpp/include demo.cpp -o demo
```

**Python**:

```python
from dslib import Stack

s: Stack[int] = Stack()
s.push(1)
s.push(2)
s.pop()   # → 2
```

**R** (R6 classes, reference semantics, `$clone()` for deep copy):

```r
library(dslib)   # or: source("r/R/stack_class.R")
s <- Stack$new()
s$push(1L)
s$push(2L)
s$pop()   # → 2
```

**Ruby**:

```ruby
require "ds"
s = Ds::Stack.new
s.push(1)
s.push(2)
s.pop   # → 2
```

### Documentation

- `spec/` — API contracts, closed vocabulary, error-code mapping, test
  matrices (the single source of truth for all five languages)
- `cpp/README.md` · `python/README.md` · `r/README.md` — per-language
  details
- `docs/` — research report and development guide

### License

MIT

---

## 中文

### dslib 是什么？

一套以 408 / 严蔚敏教材结构为范围底版的**教科书级数据结构库**——线性表、栈队列、树、图、查找、排序——提供 **C++ / Python / R / Ruby / PHP** 五种语言实现。

五语言不共享代码，但共享**同一 API 契约**与**同一测试矩阵**：同名方法、同参数、同错误行为。学会一门即可无缝切换。

### 定位

- **教学优先**：每个实现逐行可被「刚学完该结构理论课的学生」读懂。文件头注释标教材章节（严蔚敏 / 王道）、每方法复杂度表（best / avg / worst / space）、与教材 1-based 下标的差异说明。
- **补全生态缺口**：Python 缺统一全套 ADT 的「全家桶」；R 的栈 / 队列 / 堆 / 有序结构近乎真空；Ruby 的 algorithms gem 已停更。dslib 一次补齐。
- **跨语言行为一致性**：五语言实现跑**同一份 JSON 测试矩阵**，行为对账靠机器而非口头约定。

**不做**：工业性能竞争（C++ 不替代 STL、Python 极致性能建议 sortedcontainers）、并发安全、持久化 / 分布式结构。

### 功能

| 分类 | 结构 |
|---|---|
| 线性表 | 顺序表、单链表（带头结点）、双链表（双哨兵） |
| 受限线性表 | 栈、队列、双端队列 |
| 串 | 字符线性表 |
| 数组 | 稀疏矩阵（三元组 + 字典序不变量） |
| 广义表 | 递归结构 |
| 树 | 二叉树、二叉排序树、AVL、红黑树、堆、哈夫曼树 |
| 图 | 顶点集管理（边操作规划中） |
| 查找 | 哈希表（链地址法）、跳表、布隆过滤器、字典树、并查集 |
| 排序 | 排序纯函数（归并排序） |

统一 API：`insert / erase / find / contains / size / empty / clear`，加上各结构特有方法（栈 `push / pop / top`，队列 `enqueue / dequeue / front` 等）。错误行为统一错误码（`dslib.EMPTY / dslib.BOUNDS / dslib.INVALID`），映射为各语言原生异常。

### 用法

**C++**（header-only，无需构建）：

```cpp
#include "ds/stack.hpp"

int main() {
  ds::Stack<int> s;
  s.push(1);
  s.push(2);
  s.pop();   // → 2
}
```

```bash
g++ -std=c++17 -I cpp/include demo.cpp -o demo
```

**Python**：

```python
from dslib import Stack

s: Stack[int] = Stack()
s.push(1)
s.push(2)
s.pop()   # → 2
```

**R**（R6 类，引用语义，`$clone()` 深拷贝）：

```r
library(dslib)   # 或：source("r/R/stack_class.R")
s <- Stack$new()
s$push(1L)
s$push(2L)
s$pop()   # → 2
```

**Ruby**：

```ruby
require "ds"
s = Ds::Stack.new
s.push(1)
s.push(2)
s.pop   # → 2
```

### 文档

- `spec/` — API 契约、封闭词表、错误码映射、测试矩阵（五语言的唯一事实源）
- `cpp/README.md` · `python/README.md` · `r/README.md` — 各语言详细说明
- `docs/` — 调研报告与开发文档

### 开源协议

MIT
