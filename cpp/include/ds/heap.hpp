// ds::Heap<T> — 小根堆（min-heap：完全二叉树顺序表示 + 堆序性质），
// dslib 五语言参考实现之 C++ 版。
//
// 教材对应（契约 spec/containers/heap.md §1）：
//   - 严蔚敏《数据结构（C 语言版）》§10.4 选择排序——§10.4.2 堆排序
//     （堆定义、完全二叉树顺序表示、HeapAdjust 筛选算法、建堆；堆的插入
//     （上浮至合适位置）与移除极值在应用讨论中给出）。
//   - 王道《数据结构考研复习指导》（2026 版）第 8 章排序：8.4 选择排序——
//     8.4.2 堆排序（建堆、插入与删除的上滤/下滤调整）；完全二叉树性质
//     基础见第 5 章 5.2.1/5.2.2（顺序存储）。
//
// 0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
//   教材（严蔚敏 HeapAdjust）为 1-based 下标（结点 i 的孩子 2i/2i+1、双亲
//   floor(i/2)）；本库内部一律 0-based：结点 i 的孩子 2i+1/2i+2、双亲
//   (i-1)/2（整数除法下取）。
//
// 与教材实现的差异（教学论证）：
//   - 「删除极值（extract-min）」不在词表 → 用 erase(e) 按值删除承载：
//     erase(e) 删除层序（数组顺序）中第一个值为 e 的元素，末位元素补位后
//     下滤为主、必要时上滤恢复堆序——当 e 恰为堆顶值时即教材「删堆顶」
//     路径（删顶、末位补位、下滤，王道 8.4.2），教学上「删除极值」用例
//     写作 erase(堆顶值) 即达成同等覆盖（契约 §1 裁剪方案）。
//   - 上滤后恢复的下/上滤两方向各至多一趟：erase 补位的末位元素与双亲/
//     孩子的大小关系决定唯一调整方向——比双亲小则上滤（填补位在祖先链上
//     的退化情形，王道 8.4.2 删除调整，正确实现必须覆盖），不小于双亲
//     则只需下滤；restore_at 先下滤后上滤各试一趟，至多一个方向真正动作。
//   - 建堆（build-heap，自底向上 O(n)）不在本版：无参构造 + 逐个 insert
//     （尾插上滤，O(n log n)）替代，构造重载待词表提案（契约 §1 裁剪）。
//   - min() 是堆顶只读观测（items_[0]，O(1)）：extract_min 不在词表下的
//     极值观测方案；max() 不提供（小根堆上全局最大是 O(n) 叶层扫描，无
//     堆序算法意义，待 max-heap 变体提案，契约 §1 裁剪）。
//   - 重复值允许多存（堆是多重集语义，与 Python heapq 同口径）：insert
//     不查重、不抛 KEY_EXISTS（与 BST 的键唯一性对照）；erase/contains
//     对重复值按「层序中第一个」的确定口径处理（不变量 4）。
//   - 深度优先遍历快照（先/中/后序）不进公开方法集（00-naming §1.6）：
//     由矩阵保留断言词承载（FORMAT.md §3），遍历算法在测试侧统一实现
//     （见下「白盒观测通道」条）——堆是完全二叉树，三种遍历良定义，
//     用于验证实现「真的以完全二叉树语义在操作」而非仅维护有序数组。
//
// 存储载体（契约 §1：堆是本库唯一契约级固定载体的结构——完全二叉树顺序
// 表示，教材本体）：std::vector<T> items_，items_[i] 即 0-based 位序 i 的
// 结点值；孩子 2i+1/2i+2、双亲 (i-1)/2。层序（数组顺序）即 assert_items
// 快照口径（契约 §5）。vector 的其他能力不外泄（契约 §4 方法集封闭）。
//
// 复杂度表（与契约 §4 逐条一致）：
//   | 方法     | best | avg  | worst | space | 备注                                       |
//   |----------|------|------|-------|-------|--------------------------------------------|
//   | insert   | O(1) | O(h) | O(h)  | O(1)  | h = 完全树高恒 ceiling(log2(n+1))；上滤    |
//   |          |      |      |       |       | 至多树高次交换（vector 均摊）              |
//   | erase    | O(h) | O(n) | O(n)  | O(1)  | best：删堆顶且首命中 O(log n) 定位 + O(h)  |
//   |          |      |      |       |       | 调整；avg/worst 定位层序扫描 O(n) + O(h)    |
//   |          |      |      |       |       | 调整（契约 §4 口径：O(1)定位/O(n)扫描 +    |
//   |          |      |      |       |       | O(log n) 调整）                            |
//   | contains | O(1) | O(n) | O(n)  | O(1)  | 顺序扫描（堆序无查找加速，教材口径：堆不   |
//   |          |      |      |       |       | 支持高效按值查找）                         |
//   | min      | O(1) | O(1) | O(1)  | O(1)  | items_[0] 只读（堆序不变量 1 推论）         |
//   | size     | O(1) | O(1) | O(1)  | O(1)  |                                            |
//   | empty    | O(1) | O(1) | O(1)  | O(1)  |                                            |
//   | clear    | O(1) | O(n) | O(n)  | O(1)  | 顺序载体：元素析构遍历 O(n)                 |
//
// 白盒观测通道（测试侧专用）：树形态快照（层序 = 数组顺序 + 三种深度优先
//   遍历）不走公开 API（契约 §5 / 00-naming §1.6），而树形态在本类的私有
//   载体 items_ 里。R 版走 R6 官方白盒通道 .__enclos_env__$private；C++
//   的对应机制是 friend——本类前置声明 ds::TreeProbe 并授友元，探针只做
//   只读快照（定义见测试侧 cpp/tests/tree_probe.hpp，runner 与单元测试共用）。
//
// 契约：spec/containers/heap.md @ spec_version 1（SPEC_ID 见类内常量）。

#pragma once

#include <cstddef>    // std::size_t
#include <stdexcept>  // std::out_of_range（errors.json: NOT_FOUND/EMPTY 的 cpp 映射）
#include <utility>    // std::move
#include <vector>     // 顺序载体（契约级固定）

namespace ds {

// 白盒观测探针（前置声明，仅供测试侧取只读快照——见文件头「白盒观测通道」条）。
struct TreeProbe;

// 教学实现：行为全部对契约 heap.md §4 七方法；错误码见 spec/errors.json。
// 状态不变量（契约 §2）在本类的对应物：
//   1. 堆序不变量（min-heap，判定性）：对任意 i，若孩子 j ∈ {2i+1, 2i+2}
//      且 j < size，则 items_[i] <= items_[j]——推论 items_[0] 即最小元
//      （min() 的 O(1) 依据）；
//   2. 完全二叉树形状不变量：数组按完全二叉树顺序表示解读、无空洞——
//      insert 尾插、erase 末位填补均保持；
//   3. size() == items_.size()：规模即载体长度；
//   4. 层序（数组顺序）不变量：assert_items 快照即 items_ 本身；erase(e)
//      删除目标恒为层序中第一个值为 e 的元素（重复值下删除位唯一确定）；
//   5. empty() == (size() == 0)；空堆 erase 抛 NOT_FOUND、min 抛 EMPTY；
//      contains 空堆恒 false 不抛错；
//   6. 抛错路径不改任何状态（fail before mutate：erase 先定位、定位失败
//      即抛错，载体未动）。
template <typename T> class Heap {
public:
  // 与测试矩阵 spec/tests/heap.json 头部 spec_version 对账（开发文档 §3.4）。
  static constexpr const char* SPEC_ID = "dslib.heap@1";

  // 构造空堆（契约 §3：默认值语义；拷贝构造/赋值为数组深拷贝，由顺序载体
  // 自然获得——值拷贝，顺序载体无结点共享问题）。
  Heap() = default;

  // 插入：e 追加到数组末尾（完全二叉树新补位），上滤（sift-up）至堆序恢复
  //（与祖先逐对比较，违反 items_[parent] <= items_[i] 则交换、直至恢复）。
  // O(1)/O(h)/O(h)：上滤至多树高次交换（h = ceiling(log2(n+1)) 恒对数，
  // vector 尾接均摊）。前置条件：无（允许重复值，堆序靠 <= 成立）；
  // 错误行为：无。
  void insert(const T& e) {
    items_.push_back(e);
    sift_up(items_.size() - 1);
  }

  // 按值删除：删除层序中第一个值为 e 的结点（确定口径，不变量 4）——
  // 数组末位元素移入该位，size 减 1；然后下滤为主、必要时上滤恢复堆序
  //（restore_at：末位元素比移位后的新祖先小则上滤——填补位在祖先链上
  // 的退化情形，王道 8.4.2 删除调整；比孩子大则下滤）。「删堆顶」教学场景
  // 即 erase(堆顶值)（文件头差异条）。
  // O(log n) 定位首命中 + 调整 / avg O(n) 层序扫描定位 + O(h) 调整。
  // 前置条件：堆非空且层序中存在值为 e 的元素；否则抛 std::out_of_range，
  // 消息含 "dslib.NOT_FOUND"（fail before mutate：定位失败即抛错，载体未动）。
  void erase(const T& e) {
    const std::size_t n = items_.size();
    if (n == 0) {
      throw std::out_of_range("dslib.NOT_FOUND: erase from empty heap");
    }
    std::size_t target = n;  // 0-based 命中位（哨兵 n：合法位序恒 < n，不可能命中）
    for (std::size_t i = 0; i < n; ++i) {
      if (items_[i] == e) {
        target = i;
        break;  // 层序第一个命中即定位（确定口径，不变量 4）
      }
    }
    if (target == n) {
      throw std::out_of_range("dslib.NOT_FOUND: erase: value not found in heap");
    }
    if (target != n - 1) {
      // 末位元素移入被删位，再调整（末位摘除先行——size 先减 1，恢复至多一趟）。
      items_[target] = std::move(items_[n - 1]);
      items_.pop_back();
      restore_at(target);
    } else {
      items_.pop_back();  // 恰为末位元素：直接摘除，其余相对位序不变（无需调整）
    }
  }

  // 谓词：层序中存在值为 e 的元素返回真，否则假；空堆恒假，不抛错。
  // O(1)/O(n)/O(n)：顺序扫描（堆序无查找加速，教材口径）。
  bool contains(const T& e) const {
    for (const T& item : items_) {
      if (item == e) {
        return true;
      }
    }
    return false;
  }

  // 只读堆顶最小元：items_[0]（堆序不变量 1 推论，extract_min 不在词表下
  // 的极值只读观测方案，契约 §1 裁剪）。O(1)。不改状态。
  // 前置条件：堆非空；空堆抛 std::out_of_range，消息含 "dslib.EMPTY"。
  T min() const {
    if (items_.empty()) {
      throw std::out_of_range("dslib.EMPTY: min from empty heap");
    }
    return items_[0];
  }

  // 元素个数。O(1)。只读观测，noexcept（不变量 3 的直接对应物）。
  std::size_t size() const noexcept { return items_.size(); }

  // 空返回真，否则假。O(1)。只读观测，noexcept（不变量 5）。
  bool empty() const noexcept { return items_.empty(); }

  // 清空全部元素，size == 0。O(1)/O(n)：顺序载体按元素析构遍历
  //（契约 §4 #7）。clear 后可继续 insert（契约 §7）。
  void clear() { items_.clear(); }

private:
  // 顺序载体（契约级固定）：完全二叉树数组顺序。items_[i] 即 0-based
  // 位序 i 的结点值；层序快照即本载体正序（契约 §5）。
  std::vector<T> items_;

  // 白盒观测通道（见文件头注）：友元探针只做只读快照，不改内部状态。
  friend struct TreeProbe;

  // ---- 0-based 位序换算（教材 1-based → 本库 0-based，契约 §1）----
  static std::size_t parent_of(std::size_t i) { return (i - 1) / 2; }
  static std::size_t left_of(std::size_t i) { return 2 * i + 1; }
  static std::size_t right_of(std::size_t i) { return 2 * i + 2; }

  // 交换位序 a、b 两元素（std::swap 由 <utility> 提供，move 语义）。
  void swap_at(std::size_t a, std::size_t b) { std::swap(items_[a], items_[b]); }

  // 上滤（sift-up，教材「堆的插入」调整，严 §10.4.2 应用讨论）：0-based
  // 位序 i 起与祖先逐对比较，违反 items_[parent] <= items_[i] 则交换、
  // 直至堆序恢复（i == 0 即到根，无祖先）。O(树高)。
  // 比较只用 operator<（min-heap 的堆序 parent <= child 等价于 NOT child < parent）。
  void sift_up(std::size_t i) {
    while (i != 0) {
      const std::size_t p = parent_of(i);
      if (!(items_[i] < items_[p])) {
        break;  // items_[p] <= items_[i]：堆序已恢复（min-heap）
      }
      swap_at(p, i);
      i = p;
    }
  }

  // 下滤（sift-down，严蔚敏 HeapAdjust 同构、0-based 换算）：0-based 位序
  // i 起与左右孩子较小者交换下沉，直至堆序恢复（不大于任何孩子即止）。
  // O(树高)。
  void sift_down(std::size_t i) {
    const std::size_t n = items_.size();
    while (true) {
      const std::size_t l = left_of(i);
      const std::size_t r = right_of(i);
      std::size_t smallest = i;
      if (l < n && items_[l] < items_[smallest]) {
        smallest = l;
      }
      if (r < n && items_[r] < items_[smallest]) {
        smallest = r;
      }
      if (smallest == i) {
        break;  // 不大于任何孩子：堆序已恢复
      }
      swap_at(i, smallest);
      i = smallest;
    }
  }

  // erase 补位后的恢复：下滤为主、必要时上滤（王道 8.4.2 删除调整——
  // 补位元素比移位后的新祖先小时必须上滤，退化情形正确实现必须覆盖，
  // 契约 §4 #2）。两方向各至多一趟、至多一个方向真正动作：补位元素与
  // 双亲/孩子的大小关系决定唯一调整方向（比双亲小 → 上滤；不小于双亲 →
  // 只需检查下滤）。先下滤后上滤两趟各试，未满足方向的趟为空转。
  void restore_at(std::size_t i) {
    sift_down(i);
    sift_up(i);
  }
};

}  // namespace ds
