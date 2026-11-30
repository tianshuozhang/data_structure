// bench_linear — 顺序表 vs 单链表 教学基准（dslib C++ 教学交付物，开发文档 §7）。
//
// 教学落点（统一测量点对应教材讨论，开发文档 §7）：
//   严蔚敏 §2.2/§2.3 与王道 2.2/2.3 的核心代价分析——
//     ① 顺序表 append（尾插，均摊 O(1)） vs 链表 append（尾指针缓存，严格 O(1)）；
//     ② 顺序表 insert_at(0)（头插，每次搬移全部元素，总代价 O(n²)）
//        vs 链表 insert_at(0)（前驱=哑头，零步定位 + 改链 O(1)，总代价 O(n)）。
//   两 ADT 的曲线对照正是教材「顺序存储 vs 链式存储」插入代价分析的实测落点。
//
// 输出格式（CSV，stdout，列固定，便于汇总 benchmarks/RESULTS.md）：
//   adt,op,n,time_ms
//   adt ∈ {seqlist, linklist}；op ∈ {append, insert_at0}（insert_at0 即 insert_at(0)×N）。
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

#include "ds/linklist.hpp"
#include "ds/seqlist.hpp"

namespace {

// 防优化水槽：容器操作的结果（规模）累加进 volatile 全局——防止编译器把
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

// ── 四个测量体：每轮 lambda 内部新建容器（干净初态），循环结束后读 size() 入水槽 ──

void bench_seqlist_append(std::size_t n) {
  ds::SeqList<int> a;
  for (std::size_t k = 0; k < n; ++k) {
    a.append(static_cast<int>(k));
  }
  g_sink += static_cast<int>(a.size());
}

void bench_seqlist_insert_front(std::size_t n) {
  ds::SeqList<int> a;
  for (std::size_t k = 0; k < n; ++k) {
    a.insert_at(0, static_cast<int>(k));  // 头插：每次全体右移（i==0 最坏情形）
  }
  g_sink += static_cast<int>(a.size());
}

void bench_linklist_append(std::size_t n) {
  ds::LinkList<int> a;
  for (std::size_t k = 0; k < n; ++k) {
    a.append(static_cast<int>(k));
  }
  g_sink += static_cast<int>(a.size());
}

void bench_linklist_insert_front(std::size_t n) {
  ds::LinkList<int> a;
  for (std::size_t k = 0; k < n; ++k) {
    a.insert_at(0, static_cast<int>(k));  // 头插：哑头零步定位 + 改链 O(1)
  }
  g_sink += static_cast<int>(a.size());
}

}  // namespace

int main() {
  // CSV 表头（列固定：adt,op,n,time_ms——便于 benchmarks/RESULTS.md 汇总）
  std::cout << "adt,op,n,time_ms\n";

  // N 多档：从 100 到 100000 逐档 ×100——让曲线形状（常数 vs 线性 vs 平方）肉眼可读。
  // 注：seqlist 的 insert_at(0)×N 总代价 O(n²)，N=100000 档单轮需数秒量级——
  // 这正是教材头插代价分析的实测放大，属预期现象（非程序卡死）。
  const std::size_t sizes[] = {100, 1000, 10000, 100000};

  std::cout.precision(6);
  std::cout << std::fixed;
  for (std::size_t n : sizes) {
    // 每行输出（顺序按 ADT × 操作组织，与教材代价表行列对应）：
    std::cout << "seqlist,append," << n << "," << median_of_3([&] { bench_seqlist_append(n); })
              << "\n";
    std::cout << "seqlist,insert_at0," << n << ","
              << median_of_3([&] { bench_seqlist_insert_front(n); }) << "\n";
    std::cout << "linklist,append," << n << "," << median_of_3([&] { bench_linklist_append(n); })
              << "\n";
    std::cout << "linklist,insert_at0," << n << ","
              << median_of_3([&] { bench_linklist_insert_front(n); }) << "\n";
  }
  return 0;
}
