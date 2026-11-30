# dslib（C++ 版）

五语言教科书级数据结构库的 C++ 实现——**五语言的规范参考实现**（开发文档 §5：其他语言对照本目录写）。当前覆盖 M1 六结构：`SeqList` / `LinkList` / `DoublyLinkList` / `Stack` / `Queue` / `Deque`。

## 定位

- **教学验证赛道**：读者画像是 408 备考学生与初学者。每个实现逐行可读（「刚学完该结构理论课的学生」判据），文件头注释含教材对应（严蔚敏/王道章节号）、复杂度表、0-based 与教材 1-based 的差异说明。
- **不与 STL 竞争**（定位红线，开发文档 §1）：不追求工业性能、不做并发/持久化/分布式。价值在于「可读的实现范本 + 可与其他四语言对照的行为一致性」。
- **行为的事实源是 spec/**：本目录每个实现严格对齐 `spec/containers/<adt>.md`（SPEC_ID 与矩阵 spec_version 对账），错误码严格按 `spec/errors.json` 映射。与契约冲突之处一律以契约为准。

## 快速上手（header-only）

全部实现是无源文件头模板（`cpp/include/ds/*.hpp`，C++17，一 ADT 一文件），**无需构建本库**，直接 include：

```cpp
#include "ds/stack.hpp"

int main() {
  ds::Stack<int> s;          // 值语义：拷贝即元素深拷贝（契约 §3）
  s.push(1);
  s.push(2);
  int top = s.top();          // 2（栈顶 = 内部序列末元素）
  int popped = s.pop();      // 2（pop 返回被移除元素）
  // s.pop();                // 再 pop 将抛 std::out_of_range，消息含 "dslib.EMPTY"
  return s.size() == 1 ? 0 : 1;
}
```

编译（`-I` 指到 `cpp/include`，标准不低于 C++17）：

```bash
g++ -std=c++17 -I cpp/include demo.cpp -o demo      # 或 clang++ 同参数
cl /std:c++17 /I cpp\include demo.cpp               # MSVC
```

命名空间 `ds`；每类携带 `SPEC_ID` 常量（如 `ds::Stack<int>::SPEC_ID == "dslib.stack@1"`）。

## 六结构 API 一览

> 以下各表从 spec 契约第 4 节提炼（复杂度为 best/avg/worst/space；「均摊」指顺序载体扩容摊薄）。
> 行为细节以其链接的契约为准；错误码 → C++ 异常映射见 `spec/errors.json`
> （EMPTY / BOUNDS → `std::out_of_range`，INVALID → `std::invalid_argument`，消息均含 `"dslib.<CODE>"` 字符串）。

### Stack（栈，LIFO）— 契约 [spec/containers/stack.md](../spec/containers/stack.md)

实现 `include/ds/stack.hpp`（顺序载体 `std::vector`，栈顶即末元素；迭代顺序：栈底 → 栈顶）。

| 方法 | 语义 | 复杂度 | 错误行为 |
|---|---|---|---|
| `push(e)` | e 成为新栈顶，size 增 1 | O(1)/O(1)/O(1)/O(1)（均摊） | 无 |
| `pop()` | 移除并**返回**栈顶元素 | O(1)/O(1)/O(1)/O(1) | 空栈抛 `dslib.EMPTY`（`std::out_of_range`） |
| `top()` | 只读返回栈顶元素 | O(1)/O(1)/O(1)/O(1) | 空栈抛 `dslib.EMPTY` |
| `size()` | 元素个数 | O(1)/O(1)/O(1)/O(1) | 无 |
| `empty()` | 空谓词 | O(1)/O(1)/O(1)/O(1) | 无 |
| `clear()` | 清空全部元素 | O(1)/O(n)/O(n)/O(1) | 无 |

### SeqList（顺序表）— 契约 [spec/containers/seqlist.md](../spec/containers/seqlist.md)

实现 `include/ds/seqlist.hpp`（连续载体 `std::vector`，下标直接寻址）。下标一律 0-based：读/写/删合法 `i ∈ [0, size-1]`，插入合法 `i ∈ [0, size]`（`i == size` 与 `append` 等价）。

| 方法 | 语义 | 复杂度 | 错误行为 |
|---|---|---|---|
| `get_at(i)` | 只读第 i 个元素 | O(1)/O(1)/O(1)/O(1) | `i > size-1` 抛 `dslib.BOUNDS`；`i < 0` 抛 `dslib.INVALID`（`std::invalid_argument`） |
| `set_at(i, e)` | 替换第 i 个元素，size 不变 | O(1)/O(1)/O(1)/O(1) | 同 `get_at` |
| `insert_at(i, e)` | 插入，原 [i, size-1] 各右移一位 | O(1)/O(n)/O(n)/O(1) | `i > size` 抛 `BOUNDS`；`i < 0` 抛 `INVALID` |
| `remove_at(i)` | 移除并**返回**第 i 个元素，右侧左移 | O(1)/O(n)/O(n)/O(1) | 越界（含空表任何 i）抛 `BOUNDS`；`i < 0` 抛 `INVALID` |
| `append(e)` | 尾部追加 | O(1)均摊/O(1)均摊/O(n)单次/O(1) | 无 |
| `contains(e)` | 按值存在谓词（LocateElem 谓词化） | O(1)/O(n)/O(n)/O(1) | 无（空表恒 false） |
| `size()` / `empty()` | 通用观测 | O(1)/O(1)/O(1)/O(1) | 无 |
| `clear()` | 清空 | O(1)/O(n)/O(n)/O(1) | 无 |

### LinkList（单链表，带头结点）— 契约 [spec/containers/linklist.md](../spec/containers/linklist.md)

实现 `include/ds/linklist.hpp`（哑头结点 + 尾指针缓存，结点由 `std::unique_ptr` 持有所有权；哑头/尾指针是实现细节不外泄）。**行为与 SeqList 逐条同义**，差异仅复杂度：

| 方法 | 语义 | 复杂度 | 错误行为 |
|---|---|---|---|
| `get_at(i)` | 只读第 i 个元素 | O(1)/O(n)/O(n)/O(1)（定位沿 next 遍历） | 同 SeqList（`BOUNDS` / `INVALID`） |
| `set_at(i, e)` | 定位后原位改写 | O(1)/O(n)/O(n)/O(1) | 同上 |
| `insert_at(i, e)` | 改接指针（改链 O(1)） | O(1)/O(n)/O(n)/O(1)（定位 O(n)；`i==0` 头插 best） | 同上 |
| `remove_at(i)` | 移除并**返回**，改接指针 | O(1)/O(n)/O(n)/O(1) | 越界抛 `BOUNDS`（含空表）；`i < 0` 抛 `INVALID` |
| `append(e)` | 尾插（尾指针缓存直达） | O(1)/O(1)/O(1)/O(1) | 无 |
| `contains(e)` | 沿链顺序比较 | O(1)/O(n)/O(n)/O(1) | 无 |
| `size()` / `empty()` | 通用观测（`size_` 字段） | O(1)/O(1)/O(1)/O(1) | 无 |
| `clear()` | 逐结点释放 | O(n)/O(n)/O(n)/O(1) | 无 |

### DoublyLinkList（双向链表，头尾双哨兵）— 契约 [spec/containers/doublylinklist.md](../spec/containers/doublylinklist.md)

实现 `include/ds/doublylinklist.hpp`（头尾双哨兵消灭边界特判；`next` 方向 `unique_ptr` 持有所有权，`prev` 裸指针只读回指）。方法集与 LinkList 完全同构，差异仅复杂度上界的达成方式：

| 方法 | 语义 | 复杂度 | 错误行为 |
|---|---|---|---|
| `get_at(i)` / `set_at(i, e)` | 定位后读/写 | O(1)/O(n)/O(n)/O(1)（上界承诺；尾端利用双向性实际 O(1)） | 同 LinkList |
| `insert_at(i, e)` | 四步指针改接 | O(1)/O(n)/O(n)/O(1) | 同上 |
| `remove_at(i)` | 移除并**返回** | O(1)/O(n)/O(n)/O(1) | 同上 |
| `append(e)` | 尾插（持尾哨兵） | O(1)/O(1)/O(1)/O(1)（严格，无单链表先走至尾的 O(n)） | 无 |
| `contains(e)` / `size()` / `empty()` / `clear()` | 同 LinkList | 同 LinkList（`clear` 为 O(1)/O(n)/O(n)/O(1)） | 无 |

### Queue（队列，FIFO）— 契约 [spec/containers/queue.md](../spec/containers/queue.md)

实现 `include/ds/queue.hpp`（载体 `std::deque`：头删尾插两端 O(1)；教材循环队列留作 example 演示）。迭代顺序：队头 → 队尾。

| 方法 | 语义 | 复杂度 | 错误行为 |
|---|---|---|---|
| `enqueue(e)` | e 成为新队尾 | O(1)/O(1)/O(1)/O(1)（均摊） | 无 |
| `dequeue()` | 移除并**返回**队头元素 | O(1)/O(1)/O(1)/O(1) | 空队列抛 `dslib.EMPTY` |
| `front()` | 只读返回队头元素 | O(1)/O(1)/O(1)/O(1) | 空队列抛 `dslib.EMPTY` |
| `size()` / `empty()` | 通用观测 | O(1)/O(1)/O(1)/O(1) | 无 |
| `clear()` | 清空 | O(1)/O(n)/O(n)/O(1) | 无 |

### Deque（双端队列）— 契约 [spec/containers/deque.md](../spec/containers/deque.md)

实现 `include/ds/deque.hpp`（载体 `std::deque`）。**本版不提供 `front`/`back` 只读观测**（契约 §4 裁定：两端观测语义由 `pop_front`/`pop_back` 返回值承载）。迭代顺序：头 → 尾。

| 方法 | 语义 | 复杂度 | 错误行为 |
|---|---|---|---|
| `push_front(e)` | e 成为规范顺序第一个元素 | O(1)/O(1)/O(1)/O(1)（均摊） | 无 |
| `push_back(e)` | e 成为规范顺序最后一个元素 | O(1)/O(1)/O(1)/O(1)（均摊） | 无 |
| `pop_front()` | 移除并**返回**头端元素 | O(1)/O(1)/O(1)/O(1) | 空队列抛 `dslib.EMPTY` |
| `pop_back()` | 移除并**返回**尾端元素 | O(1)/O(1)/O(1)/O(1) | 空队列抛 `dslib.EMPTY` |
| `size()` / `empty()` | 通用观测 | O(1)/O(1)/O(1)/O(1) | 无 |
| `clear()` | 清空 | O(1)/O(n)/O(n)/O(1) | 无 |

### 通用约定

- 所有抛错点**先检查后变更**（fail before mutate）：抛错路径下 `size()` 与元素序列保持不变。
- 规范方法集封闭（`spec/00-naming.md` 词表）；`peek` 等别名本版不提供。`pop` / `pop_front` / `pop_back` / `dequeue` / `remove_at` 一律**返回被移除元素**。
- C++ 为值语义：拷贝构造/赋值即元素深拷贝（契约 §3 各结构 C++ 条目）。

## 构建与测试

```bash
cmake -S cpp -B cpp/build          # 首次配置经 FetchContent 拉取 googletest（需网络）
cmake --build cpp/build
ctest --test-dir cpp/build         # googletest 单测 + spec/tests/*.json 矩阵 runner
```

测试双轨（`cpp/tests/`）：

- `<adt>_test.cpp`：googletest 单元测试；
- `matrix_runner.cpp`：读仓库级 `spec/tests/*.json` 测试矩阵（相对路径上溯到仓库根），逐 case 逐 op 比对返回值 / 断言错误码 / 执行 `assert_size`/`assert_items`，并校验矩阵 `spec_version` 与实现 `SPEC_ID` 一致（开发文档 §3.4 对账机制）。

构建开关（CMake option，默认均 ON）：

| 开关 | 控制 | 说明 |
|---|---|---|
| `DSLIB_BUILD_EXAMPLES` | `cpp/examples/` 六个教学演示程序 | 逐步演示 + 错误路径 + 教材经典应用（见 [examples/README.md](examples/README.md)） |
| `DSLIB_BUILD_BENCHMARKS` | `cpp/benchmarks/` 教学基准 | 只收集 CSV 不排名（见 [benchmarks/README.md](benchmarks/README.md)） |

examples 与 benchmarks 不进 ctest（演示无断言语义、基准只收集不门禁）。

## 与其他语言实现的关系

五语言彼此零依赖、零引用，只共享 `spec/`（开发文档 §2 耦合规则）：

- 契约与矩阵：[`spec/`](../spec/)（[00-naming.md](../spec/00-naming.md)、[errors.json](../spec/errors.json)、`containers/`、`tests/`）
- R 版（🚧 M1 六结构 R6 类已落盘，矩阵 runner 与 CRAN 流程进行中）：[`r/`](../r/)
- Python 版（🚧 脚手架）：[`python/`](../python/)
- Ruby / PHP：未启动

本目录是参考实现：其他语言实现与 C++ 版跑**同一份** JSON 矩阵、按**同一张** `errors.json` 映射异常，以此达成跨语言行为一致。

## 相关文档

- 开发总纲（含 §16 子 agent 调度手册）：[docs/开发文档.md](../docs/开发文档.md)
- 执行状态注册表（唯一进度事实源）：[docs/EXECUTION_LEDGER.md](../docs/EXECUTION_LEDGER.md)
- 仓库总览与支持矩阵：[README.md](../README.md)
