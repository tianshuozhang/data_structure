// bench_queue — 队列 vs 双端队列 教学基准（dslib C++ 教学交付物，开发文档 §7）。
//
// 教学落点（统一测量点对应教材讨论，开发文档 §7）：
//   严蔚敏 §3.4 与王道 3.2 的队列代价讨论——
//     ① queue 的 enqueue×N / dequeue×N（FIFO，队尾入、队头出）；
//     ② deque 的 push_back+pop_front×N（同一 FIFO 模式，验证双端队列两端
//        操作同为 O(1)）、deque 的 push_front×N + pop_back×N（对称模式）。
//   queue 的行为契约与「push_back+pop_front 模式的 deque」等价（契约 §1 载体
//   为实现细节——本实现 queue 载体恰为 std::deque），本基准实测两端 O(1)
//   承诺在不同规模下的表现。
//
// 输出格式（CSV，stdout，列固定，便于汇总 benchmarks/RESULTS.md）：
//   adt,op,n,time_ms
//   adt ∈ {queue, deque}；op ∈ {enqueue_dequeue, pushback_popfront, pushfront_popback}。
//
// 测量规范（开发文档 §7）：
//   - 计时用 std::chrono::steady_clock（单调时钟，不受系统墙钟调整影响）；
//   - 每组合跑 3 次取中位数——单次计时易受操作系统调度/时钟中断等偶发抖动污染，
//     中位数对「单次离群值」稳健（比均值不易被一次偶发慢跑拉偏），教学基准的标准做法；
//   - 只收集数据，不输出结论、不排名（开发文档 §7 红线：CI 只收集不门禁）。
//
// 本程序不引入第三方基准库（开发文档 §5：教学优先，chrono 足矣）。

#include <algorithm>  // std::sort（三次计时取中位数）
#include <chrono>
#include <cstddef>  // std::size_t
#include <iostream>

#include "ds/deque.hpp"
#include "ds/queue.hpp"

namespace {

// 防优化水槽：容器操作的结果（累计出队和）累加进 volatile 全局——防止编译器把
// 「构造后从未读取」的容器操作整体优化删除。教学注释：这不是业务状态，只是基准技巧。
volatile int g_sink = 0;

// 计时并返回毫秒（double）。fn 需自带「全新容器」的构造（每轮从零建，避免上轮残留影响）。
template <typename F> double time_ms(F&& fn) {
  const auto start = std::chrono::steady_clock::now();
  fn();
  const auto end = std::chrono::steady_clock::now();
  return std::chrono::duration<double, std::milli>(end - start).count();
}

// 每组合跑 3 次取中位数（教学注释见文件头「测量规范」）。
template <typename F> double median_of_3(F&& fn) {
  double t[3] = {time_ms(fn), time_ms(fn), time_ms(fn)};
  std::sort(t, t + 3);
  return t[1];  // 三个值排序后取中间者
}

// ── 测量体：每轮 lambda 内部新建容器（干净初态），出队元素累加入水槽 ──
// 出队与入队计时合在同一测量体（enqueue_dequeue 等 op 名）——教材讨论的
// 队列操作代价是「一进一出」的完整循环，单测入队不是完整队列用法。

void bench_queue_enqueue_dequeue(std::size_t n) {
  ds::Queue<int> q;
  long long sum = 0;
  for (std::size_t k = 0; k < n; ++k) {
    q.enqueue(static_cast<int>(k));
  }
  while (!q.empty()) {
    sum += q.dequeue();  // 出队顺序 = 入队顺序（FIFO），元素累加读走（防优化删除）
  }
  g_sink += static_cast<int>(sum % 2);
}

void bench_deque_pushback_popfront(std::size_t n) {
  ds::Deque<int> d;
  long long sum = 0;
  for (std::size_t k = 0; k < n; ++k) {
    d.push_back(static_cast<int>(k));
  }
  while (!d.empty()) {
    sum += d.pop_front();  // 头出：与 queue 同一 FIFO 模式
  }
  g_sink += static_cast<int>(sum % 2);
}

void bench_deque_pushfront_popback(std::size_t n) {
  ds::Deque<int> d;
  long long sum = 0;
  for (std::size_t k = 0; k < n; ++k) {
    d.push_front(static_cast<int>(k));  // 头入尾出：对称模式（结果序列等价逆序处理）
  }
  while (!d.empty()) {
    sum += d.pop_back();
  }
  g_sink += static_cast<int>(sum % 2);
}

}  // namespace

int main() {
  // CSV 表头（列固定：adt,op,n,time_ms——便于 benchmarks/RESULTS.md 汇总）
  std::cout << "adt,op,n,time_ms\n";

  // N 多档：从 100 到 100000 逐档 ×100——两端 O(1) 操作的每档耗时
  // 应近似同数量级（近线性由元素总量主导），曲线对照可读。
  const std::size_t sizes[] = {100, 1000, 10000, 100000};

  std::cout.precision(6);
  std::cout << std::fixed;
  for (std::size_t n : sizes) {
    std::cout << "queue,enqueue_dequeue," << n << ","
              << median_of_3([&] { bench_queue_enqueue_dequeue(n); }) << "\n";
    std::cout << "deque,pushback_popfront," << n << ","
              << median_of_3([&] { bench_deque_pushback_popfront(n); }) << "\n";
    std::cout << "deque,pushfront_popback," << n << ","
              << median_of_3([&] { bench_deque_pushfront_popback(n); }) << "\n";
  }
  return 0;
}
