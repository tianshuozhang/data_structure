# Legacy 代码存档

本目录存放项目早期（408 备考时代）的 C++ 实现，**仅作历史保留，不维护不使用**。

## 文件清单

| 文件 | 结构 |
|---|---|
| `SeqList.h` / `SeqList.cpp` | 顺序表 |
| `LinkList.h` / `LinkList.cpp` | 单链表 |
| `DoublyLinkList.h` / `DoublyLinkList.cpp` | 双链表 |
| `SqStack.h` / `SqStack.cpp` | 顺序栈 |
| `LiStack.h` / `LiStack.cpp` | 链栈 |
| `SqQueue.h` / `SqQueue.cpp` | 循环队列 |
| `LinkQueue.h` / `LinkQueue.cpp` | 链队列 |

## 说明

已知问题：模板与 .cpp 分离编译会导致链接错误、`InitList` 为私有、构造函数未定义等。

**现行实现**见 `cpp/include/ds/`（header-only，C++17，严格对齐 `spec/containers/` 契约）。

禁止照本目录代码修改或参照——新实现一律以 spec 契约为唯一行为依据。
