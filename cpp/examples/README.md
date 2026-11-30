# cpp/examples/ — M1 六结构教学演示程序

> dslib C++ 教学交付物（开发文档 §6 教学规范）。每个程序对应一个 M1 结构，
> 输出「操作 → 结果 → 内部快照」的逐步演示 + 错误路径演示 + 一个教材经典应用。

## 程序清单

| 程序 | 结构 | 教材经典应用 | 错误码演示 |
|---|---|---|---|
| `example_stack` | `ds::Stack` | 数制转换 `(1348)_10 = (2504)_8`（严蔚敏 §3.2） | `dslib.EMPTY` |
| `example_seqlist` | `ds::SeqList` | LocateElem 按值查找（严蔚敏 §2.2） | `dslib.BOUNDS` / `dslib.INVALID` |
| `example_linklist` | `ds::LinkList` | 头插法建表逆序排列（严蔚敏 §2.3） | `dslib.BOUNDS` / `dslib.INVALID` |
| `example_doublylinklist` | `ds::DoublyLinkList` | 双向对称性（正序 vs 逆序，王道双链表） | `dslib.BOUNDS` / `dslib.INVALID` |
| `example_queue` | `ds::Queue` | 杨辉三角逐行生成（王道 3.2） | `dslib.EMPTY` |
| `example_deque` | `ds::Deque` | 回文序列判定（两端同时弹出） | `dslib.EMPTY` |

每个程序三段式：

1. **逐步演示**：每步「操作 → 返回值 → 内部快照 `[a,b,c]`」+ 教学旁白（如顺序表每步
   移动了多少元素、链表定位走了几步）；
2. **错误路径**：`try/catch` 捕获异常并打印消息中的错误码
   （`dslib.EMPTY` / `dslib.BOUNDS` / `dslib.INVALID`，映射见 `spec/errors.json`），
   同时验证 fail before mutate（抛错后状态不变）；
3. **教材经典应用**：每结构选一个最有代表性的教材算例。

## 内部快照说明

六实现目前没有 `debug_repr` 方法（开发文档 §6 双 repr 约定，后续版本补齐）。
演示中的「内部快照」用现有公开 API 组合表达（如值拷贝后 `pop` 序列、循环
`get_at`），由 example 程序自行格式化，O(n)～O(n²)，仅为演示用途，不是库能力。

## 构建与运行

```bash
cmake -S cpp -B cpp/build            # DSLIB_BUILD_EXAMPLES 默认 ON
cmake --build cpp/build
./cpp/build/example_stack            # Windows MSVC: cpp\build\Release\example_stack.exe
```

关闭演示程序构建：`cmake -S cpp -B build -DDSLIB_BUILD_EXAMPLES=OFF`。

examples 不进 ctest（演示程序无断言语义；测试见 `cpp/tests/` 的 googletest +
`spec/tests/*.json` 矩阵 runner）。
