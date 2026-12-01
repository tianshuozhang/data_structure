// ds::Hash<T> — 哈希表（链地址法 separate chaining），dslib 五语言参考实现之
// C++ 版。
//
// 教材对应（契约 spec/containers/hash.md §1）：
//   - 严蔚敏《数据结构（C 语言版）》§9.3 哈希表（哈希表的定义、构造方法、
//     处理冲突的方法——链地址法与开放定址法、哈希表的查找分析）。
//   - 王道《数据结构考研复习指导》（2026 版）第 7 章 查找：7.4 散列表
//     （7.4.1 基本概念、7.4.2 散列函数构造、7.4.3 处理冲突方法、7.4.4 查
//     找及性能分析）。
//
// 0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
//   哈希表无下标公开操作（哈希函数决定桶位，无下标语义）；教材伪码的
//   1-based 下标约定对本类无对应物。桶数组内部 0-based，与 C++ 容器惯例
//   一致。
//
// 与教材实现的差异（教学论证）：
//   - 链地址法（契约 §1 决策）：本版定死为链地址法——erase 语义最清晰
//     （从桶链表摘除结点，无墓碑问题）；不依赖装填因子上界的严格维护；
//     是哈希表的标准教学实现。
//   - insert 语义（契约 §1）：insert(e) = 哈希 e 到桶 h(e)，链入桶链表尾部；
//     键已存在抛 KEY_EXISTS（fail before mutate）。与 bst 的有序插入不同，
//     哈希表是无序结构，插入位置由哈希函数决定。
//   - find 返回找到的键本身（契约 §1）：与 bst key-only 口径一致——find(e)
//     返回 e 本身；返回值的信息量在「找到 vs 抛错」的二值性。
//   - assert_items 快照口径（契约 §5）：插入序（按 insert 调用次序排列）。
//     哈希表是无序结构，无天然排序规范，插入序是唯一不依赖哈希函数/桶序
//     选择的确定性口径。与 bst 的中序有序快照口径根本不同。erase 后保持
//     剩余键的原始插入相对序（不重排）。
//   - 存储载体：桶数组用 std::vector<std::list<T>>，每桶为 std::list<T>
//     链表；另维护插入序链表 std::list<T> order_ 用于 assert_items 快照。
//     哈希函数用 std::hash<T> % bucket_count；桶数固定（本版不 rehash，
//     契约 §1 裁剪：rehash/装填因子观测待提案）。
//
// 复杂度表（与契约 §4 逐条一致；m = 桶数）：
//   | 方法     | best | avg  | worst | space | 备注                                 |
//   |----------|------|------|-------|-------|--------------------------------------|
//   | insert   | O(1) | O(1) | O(n)  | O(1)  | 哈希+链表尾插；最坏全部同桶         |
//   | erase    | O(1) | O(1) | O(n)  | O(1)  | 哈希+链表扫描摘除                    |
//   | find     | O(1) | O(1) | O(n)  | O(1)  | 哈希+链表查找                        |
//   | contains | O(1) | O(1) | O(n)  | O(1)  | 与 find 同路径，出口换谓词           |
//   | size     | O(1) | O(1) | O(1)  | O(1)  | 维护 size_ 字段                      |
//   | empty    | O(1) | O(1) | O(1)  | O(1)  |                                      |
//   | clear    | O(1) | O(n) | O(n)  | O(1)  | 桶链表+插入序链表清空               |
//
// 契约：spec/containers/hash.md @ spec_version 1（SPEC_ID 见类内常量）。

#pragma once

#include <cstddef>    // std::size_t
#include <functional> // std::hash
#include <list>       // std::list（桶链表 + 插入序链表）
#include <stdexcept>  // std::invalid_argument / std::out_of_range（errors.json 映射）
#include <utility>    // std::move
#include <vector>     // std::vector（桶数组）+ snapshot_items 返回载体

namespace ds {

// 教学实现：行为全部对契约 hash.md §4 七方法；错误码见 spec/errors.json。
// 状态不变量（契约 §2）在本类的对应物：
//   1. 哈希映射不变量：每个已插入键 e 存在于恰好一个桶 buckets_[h(e)] 的
//      链表中；find/contains/erase 对给定键至多命中一个桶的一个结点；
//   2. 键唯一性：桶数组中不存在重复键；insert 对已存在键抛 KEY_EXISTS
//      （fail before mutate）；
//   3. size() == size_ == 桶数组中全部链表的键总数；
//   4. empty() == (size() == 0)；空哈希表 erase/find 抛 NOT_FOUND、contains
//      恒 false（不抛错）；
//   5. 插入序不变量：assert_items 快照 = 按 insert 调用次序排列的键序列；
//      erase 后序列保持剩余键的原始插入相对序（不重排）；
//   6. 抛错路径不改任何状态（fail before mutate）。
template <typename T> class Hash {
public:
  // 与测试矩阵 spec/tests/hash.json 头部 spec_version 对账（开发文档 §3.4）。
  static constexpr const char* SPEC_ID = "dslib.hash@1";

  // 构造空哈希表（契约 §3：默认值语义；初始桶数 kBucketCount）。
  Hash() : buckets_(kBucketCount) {}

  // 拷贝构造/赋值：深拷贝（桶数组 + 链表逐项复制，由载体自然获得）。
  Hash(const Hash&) = default;
  Hash& operator=(const Hash&) = default;

  // 插入键 e：哈希到桶 h(e)，链入桶链表尾部；插入序链表记录 e；size 增 1。
  // O(1)/O(n)。前置条件：e 不与已有键重复；已存在抛 std::invalid_argument，
  // 消息含 "dslib.KEY_EXISTS"（errors.json cpp 映射）；fail before mutate
  // （桶数组不变）。
  void insert(const T& e) {
    std::list<T>& bucket = bucket_of(e);
    if (list_contains(bucket, e)) {
      throw std::invalid_argument("dslib.KEY_EXISTS: insert: key already exists in Hash");
    }
    bucket.push_back(e);      // 桶链表尾插
    order_.push_back(e);      // 插入序记录（不变量 5）
    ++size_;
  }

  // 按键删除：哈希到桶 h(e)，在桶链表中找到 e 并摘除；插入序链表中 e 移除
  // （保持剩余键原始插入相对序）；size 减 1。O(1)/O(n)。
  // 前置条件：哈希表非空且存在键 e；否则抛 std::out_of_range，消息含
  // "dslib.NOT_FOUND"；fail before mutate。
  void erase(const T& e) {
    std::list<T>& bucket = bucket_of(e);
    for (auto it = bucket.begin(); it != bucket.end(); ++it) {
      if (*it == e) {
        bucket.erase(it);          // 桶链表摘除
        order_.remove(e);           // 插入序链表移除（保持剩余相对序，不变量 5）
        --size_;
        return;
      }
    }
    throw std::out_of_range("dslib.NOT_FOUND: erase: key not found in Hash");
  }

  // 只读返回被找到的键本身：哈希到桶 h(e)，在桶链表中查找 e，命中则返回 e。
  // O(1)/O(n)。不改状态。
  // 前置条件：哈希表非空且存在键 e；否则抛 std::out_of_range，消息含
  // "dslib.NOT_FOUND"。
  T find(const T& e) const {
    const std::list<T>& bucket = bucket_of(e);
    for (const auto& key : bucket) {
      if (key == e) {
        return key;  // key-only：返回键本身（契约 §4 #3）
      }
    }
    throw std::out_of_range("dslib.NOT_FOUND: find: key not found in Hash");
  }

  // 谓词：存在键 e 返回真，否则假；空哈希表恒假，不抛错。O(1)/O(n)。
  bool contains(const T& e) const noexcept {
    return list_contains(bucket_of(e), e);
  }

  // 键个数。O(1)。只读观测，noexcept（契约 §2 不变量 3）。
  std::size_t size() const noexcept { return size_; }

  // 空返回真，否则假。O(1)。只读观测，noexcept（契约 §2 不变量 4）。
  bool empty() const noexcept { return size_ == 0; }

  // 清空全部桶链表与插入序链表，size == 0。O(n)。
  void clear() {
    for (auto& bucket : buckets_) {
      bucket.clear();
    }
    order_.clear();
    size_ = 0;
  }

  // ---- runner 层快照观测通道（不进公开 API，00-naming §1.6）----
  // assert_items 快照口径（契约 §5）：插入序（按 insert 调用次序）。
  // order_ 链表天然按插入序排列；erase 后保持剩余键原始插入相对序（不重排）。
  std::vector<T> snapshot_items() const {
    return std::vector<T>(order_.begin(), order_.end());
  }

private:
  // 桶数（固定，本版不 rehash——契约 §1 裁剪：rehash 待提案）。
  // 教学规模：16 桶足以演示链地址法的桶链表结构。
  static constexpr std::size_t kBucketCount = 16;

  // 桶数组：每桶为键链表（链地址法，契约 §1 决策）。
  std::vector<std::list<T>> buckets_;
  // 插入序链表：按 insert 调用次序记录键（assert_items 快照载体，契约 §5）。
  std::list<T> order_;
  // 键个数（O(1) 观测的计数，契约 §2 不变量 3）。
  std::size_t size_ = 0;

  // 哈希函数：std::hash<T> % kBucketCount。
  std::size_t hash_of(const T& e) const {
    return std::hash<T>{}(e) % kBucketCount;
  }

  // 桶引用（const 版）。
  const std::list<T>& bucket_of(const T& e) const {
    return buckets_[hash_of(e)];
  }

  // 桶引用（mutable 版）。
  std::list<T>& bucket_of(const T& e) {
    return buckets_[hash_of(e)];
  }

  // 链表包含检查（桶链表查找的共用辅助）。
  static bool list_contains(const std::list<T>& lst, const T& e) {
    for (const auto& key : lst) {
      if (key == e) {
        return true;
      }
    }
    return false;
  }
};

}  // namespace ds
