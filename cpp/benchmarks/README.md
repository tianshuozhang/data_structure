# cpp/benchmarks/ — M1 教学基准程序

> dslib C++ 教学交付物（开发文档 §7 性能基准规范）。教学型基准：统一测量点
> 对应教材讨论的代价分析，**只收集数据，不输出结论、不排名**（开发文档 §7 红线：
> CI 只收集不门禁；跨语言性能比较与排名属定位红线禁止项，见 §1）。

## 程序清单

| 程序 | 测量点 | 教材落点 |
|---|---|---|
| `bench_linear` | seqlist vs linklist 的 `append×N` 与 `insert_at(0)×N` | 严蔚敏 §2.2/§2.3、王道 2.2/2.3「顺序 vs 链式」插入代价分析：顺序表头插每次全体搬移（总 O(n²)），链表头插哑头零步定位（总 O(n)）；尾插两者 O(1)（均摊 vs 尾指针缓存严格） |
| `bench_queue` | queue vs deque 的 `enqueue/dequeue×N`（及 deque 对称模式 `push_front+pop_back×N`） | 严蔚敏 §3.4、王道 3.2 队列两端 O(1) 代价讨论：FIFO 模式（尾入头出）与双端对称模式 |

## 输出格式

CSV 到 stdout，列固定，便于汇总到仓库根 `benchmarks/RESULTS.md`：

```
adt,op,n,time_ms
seqlist,append,100,0.001
seqlist,insert_at0,100,0.012
...
```

- `adt`：`seqlist` / `linklist` / `queue` / `deque`
- `op`：`append` / `insert_at0` / `enqueue_dequeue` / `pushback_popfront` / `pushfront_popback`
- `n`：操作规模档位（100 / 1000 / 10000 / 100000）
- `time_ms`：该组合耗时毫秒数

## 测量规范

- 计时 `std::chrono::steady_clock`（单调时钟，不受系统墙钟调整影响）；不引第三方基准库。
- **每组合跑 3 次取中位数**：单次计时易受操作系统调度/时钟中断等偶发抖动污染，
  中位数对单次离群值稳健（比均值不易被一次偶发慢跑拉偏）。
- 每轮测量体内新建容器（干净初态）；规模/累计和读入 volatile 水槽防编译器优化删除。
- 注意：`seqlist` 的 `insert_at(0)×N` 总代价 O(n²)，`n=100000` 档单轮需秒级——
  这是教材头插代价分析的实测放大，属预期现象。

## 构建与运行

```bash
cmake -S cpp -B cpp/build            # DSLIB_BUILD_BENCHMARKS 默认 ON
cmake --build cpp/build
./cpp/build/bench_linear             # CSV 输出到 stdout
./cpp/build/bench_linear > results.csv
```

关闭基准程序构建：`cmake -S cpp -B build -DDSLIB_BUILD_BENCHMARKS=OFF`。

benchmarks 不进 ctest（只收集不门禁）。
