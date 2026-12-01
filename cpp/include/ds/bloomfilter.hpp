// ds::BloomFilter<T> — 布隆过滤器（Bloom Filter，概率性数据结构），dslib 五语言
// 参考实现之 C++ 版。
//
// 教材对应（契约 spec/containers/bloomfilter.md §1）：
//   - 严蔚敏《数据结构（C 语言版）》不覆盖布隆过滤器（严著查找章 §9 以
//     二叉排序树/B 树/哈希表为主）——本结构以教材外补充为核准口径。
//   - 王道《数据结构考研复习指导》（2026 版）布隆过滤器属教材外补充（王道
//     查找章第 7 章以散列表为结尾，布隆过滤器未进入正文）。408 考纲对
//     布隆过滤器无要求，本结构属 M5 教材外补充定位。
//
// 0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
//   布隆过滤器无下标公开操作（位数组位级操作，无下标语义）；教材伪码无
//   1-based 下标问题，本库内部一律 0-based（位数组索引 0..m-1）。
//
// 与教材实现的差异（教学论证，契约 §1 诚实注记）：
//   - 布隆过滤器是概率性数据结构：用位数组 + 多个哈希函数实现空间高效的
//     集合存在性查询。核心特性：可能有假阳性（未插入元素被报告为「可能
//     存在」），但绝无假阴性（已插入元素恒报告为「存在」）。
//   - insert 语义特化（契约 §1）：insert(e) = 将 e 经 k 个哈希函数映射到
//     位数组的 k 个位置，全部置 1（幂等置位，已为 1 的位保持 1）。
//     与 bst/hash 的 KEY_EXISTS 不同——布隆过滤器不查重（幂等 insert，
//     不抛 KEY_EXISTS）。
//   - size 语义（契约 §1 关键决策）：size() = insert 操作总次数（含幂等
//     重复），而非位数组中 1 的个数或精确元素数。布隆过滤器无法精确知道
//     有多少不同元素已插入。教学上 size 是「操作计数」而非「精确元素数」。
//   - contains 语义（契约 §1 核心诚实注记）：返回布尔值，但存在假阳性
//     （false positive）。e 已 insert → 恒返回 true（无假阴性，核心保证）；
//     e 未 insert → 可能返回 true（假阳性）或 false（真阴性）。true 不保证
//     元素存在，false 保证元素不存在。
//   - assert_items 快照口径（契约 §5）：恒为空数组 []（不适用）——布隆过滤
//     器不存储元素本身，只存位标记，无法产出元素序列快照。
//   - erase / find / min / max 本版不提供（契约 §1 裁剪）：erase 需计数
//     布隆过滤器变体；find 的「返回元素」语义与布隆过滤器不符（不存储
//     元素）；min/max 对无序结构语义错位。
//   - 存储载体：std::vector<bool> 位数组（空间高效，每位 1 bit）。哈希函数
//     用双重哈希策略：h_i(e) = (h1(e) + i * h2(e)) % m，i = 0..k-1
//     （k 个哈希函数，h1/h2 用 std::hash 的两个变体）。位数组大小 m 与
//     哈希函数个数 k 为实现选择常数（本版固定 m=1000, k=3）。
//
// 复杂度表（与契约 §4 逐条一致；k = 哈希函数个数，m = 位数组大小）：
//   | 方法     | best | avg | worst | space | 备注                             |
//   |----------|------|-----|-------|-------|----------------------------------|
//   | insert   | O(k) | O(k)| O(k)  | O(m)  | k 次哈希 + k 位置 1              |
//   | contains | O(k) | O(k)| O(k)  | O(1)  | k 次哈希 + k 位检查              |
//   | size     | O(1) | O(1)| O(1)  | O(1)  | 维护 size_ 字段（操作计数）      |
//   | empty    | O(1) | O(1)| O(1)  | O(1)  |                                  |
//   | clear    | O(1) | O(m)| O(m)  | O(1)  | 位数组清零 O(m)                  |
//
// assert_items 快照口径（契约 §5）：恒为 []（不适用）。快照不进实现公开 API
// （00-naming §1.6），由 runner 层观测。
//
// 契约：spec/containers/bloomfilter.md @ spec_version 1（SPEC_ID 见类内常量）。

#pragma once

#include <algorithm>  // std::fill（clear 位数组清零）
#include <cstddef>    // std::size_t
#include <functional> // std::hash
#include <utility>    // std::move
#include <vector>     // std::vector<bool>（位数组）+ snapshot_items 返回载体

namespace ds {

// 教学实现：行为全部对契约 bloomfilter.md §4 五方法（最小集）；无错误码
// （本结构无抛错方法，契约 §4）。
// 状态不变量（契约 §2）在本类的对应物：
//   1. 无假阴性不变量（核心保证）：对任意已执行 insert(e) 的元素 e，
//      contains(e) 恒返回 true（e 的 k 个哈希位在 insert 时全部置 1，
//      contains 检查时这些位恒为 1——无清除操作）。contains(e) 返回
//      false ⟹ e 从未 insert（真阴性）；
//   2. 幂等置位不变量：对同一元素 e 多次 insert(e)，位数组状态与单次
//      insert 相同（已置 1 的位保持 1，幂等）；但 size 每次增 1；
//   3. 位数组单调性不变量：insert 只置 1 不清零 → 位数组中 1 的个数单调
//      不减（clear 除外）。假阳性率随 insert 次数增加而上升；
//   4. size() == size_ == insert 操作总次数（含幂等重复）；
//   5. empty() == (size() == 0)；空布隆过滤器 contains 对任意 e 恒 false
//      （无位置 1，真阴性）；
//   6. 无抛错方法（insert 幂等置位不查重；无 erase/find/min/max）。
template <typename T> class BloomFilter {
public:
  // 与测试矩阵 spec/tests/bloomfilter.json 头部 spec_version 对账（开发文档 §3.4）。
  static constexpr const char* SPEC_ID = "dslib.bloomfilter@1";

  // 构造空布隆过滤器（全零位数组，契约 §3）。
  BloomFilter() : bits_(kBitArraySize, false) {}

  // 拷贝构造/赋值：深拷贝（位数组逐位复制，由载体自然获得）。
  BloomFilter(const BloomFilter&) = default;
  BloomFilter& operator=(const BloomFilter&) = default;

  // 插入元素 e：经 k 个哈希函数映射到位数组的 k 个位置，全部置 1（幂等）。
  // size 增 1（insert 操作计数，含重复——契约 §1 size 语义决策）。
  // O(k)。无前置条件、不抛错（幂等置位不查重，与 bst/hash 的 KEY_EXISTS
  // 口径不同，契约 §4 #1）。
  void insert(const T& e) {
    for (std::size_t i = 0; i < kHashCount; ++i) {
      bits_[hash_at(e, i)] = true;
    }
    ++size_;
  }

  // 存在性查询（含假阳性语义，契约 §1 核心诚实注记）：
  //   e 已 insert → 恒返回 true（无假阴性，核心保证）；
  //   e 未 insert → 可能返回 true（假阳性——哈希位碰撞）或 false（真阴性）。
  //   true 不保证元素存在，false 保证元素不存在。
  // 空布隆过滤器对任意 e 恒 false（无位置 1，真阴性）。O(k)。不抛错。
  bool contains(const T& e) const noexcept {
    for (std::size_t i = 0; i < kHashCount; ++i) {
      if (!bits_[hash_at(e, i)]) {
        return false;  // 任一位为 0 → 真阴性（e 从未 insert）
      }
    }
    return true;  // 全部位为 1 → 可能存在（假阳性或真阳性）
  }

  // insert 操作总次数（含幂等重复，契约 §1 size 语义决策——非精确元素数，
  // 非位数组中 1 的个数）。O(1)。只读观测，noexcept（契约 §2 不变量 4）。
  std::size_t size() const noexcept { return size_; }

  // 空返回真（size == 0），否则假。O(1)。只读观测，noexcept（契约 §2 不变量 5）。
  bool empty() const noexcept { return size_ == 0; }

  // 清零位数组，size == 0。O(m)：位数组全部清零（回到全零初始状态）。
  void clear() {
    std::fill(bits_.begin(), bits_.end(), false);
    size_ = 0;
  }

  // ---- runner 层快照观测通道（不进公开 API，00-naming §1.6）----
  // assert_items 快照口径（契约 §5）：恒为空数组 []（不适用——布隆过滤器
  // 不存储元素本身，无法产出元素序列快照）。
  // 返回空 vector，与矩阵 assert_items([]) 比对恒通过。
  std::vector<T> snapshot_items() const {
    return std::vector<T>{};  // 恒为空（契约 §5）
  }

private:
  // 位数组大小（实现选择常数，教学规模：1000 位足以演示概率数据结构）。
  // 假阳性率 ≈ (1 - e^(-kn/m))^k，m=1000, k=3, n=教学规模 < 50 → 低假阳性。
  static constexpr std::size_t kBitArraySize = 1000;
  // 哈希函数个数（实现选择常数，k=3 是布隆过滤器的常用教学选择）。
  static constexpr std::size_t kHashCount = 3;

  // 位数组（std::vector<bool> 空间高效，每位 1 bit）。
  std::vector<bool> bits_;
  // insert 操作总次数（含幂等重复，契约 §1 size 语义决策）。
  std::size_t size_ = 0;

  // 双重哈希策略：h_i(e) = (h1(e) + i * h2(e)) % m，i = 0..k-1。
  // h1 = std::hash<T> 直接取值；h2 = h1 右移 1 位异或原值（第二个独立哈希）。
  // 双重哈希是布隆过滤器的标准教学实现（减少独立哈希函数的实现开销）。
  std::size_t hash_at(const T& e, std::size_t i) const {
    std::size_t h1 = std::hash<T>{}(e);
    std::size_t h2 = (h1 >> 1) ^ (h1 << 17) ^ h1;  // 第二哈希（位运算派生）
    return (h1 + i * h2) % kBitArraySize;
  }
};

}  // namespace ds
