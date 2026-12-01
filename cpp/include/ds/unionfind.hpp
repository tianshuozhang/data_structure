// ds::UnionFind<T> — 并查集（Union-Find / DSU / 等价类关系管理），dslib 五语言
// 参考实现之 C++ 版。
//
// 教材对应（契约 spec/containers/unionfind.md §1）：
//   - 严蔚敏《数据结构（C 语言版）》§6.2 树和森林——等价类问题（MFSet 集合
//     表示：树形表示、find/union 操作、路径压缩与按秩合并优化）。
//   - 王道《数据结构考研复习指导》（2026 版）第 5 章树与二叉树：
//     5.5 树与森林——5.5.2 并查集（定义、find、union，路径压缩与
//     Union-by-rank 优化）。
//
// 0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
//   教材伪码为 1-based 下标（元素编号 1..n），本库内部一律 0-based——元素值
//   即元素标识（整数 key，非数组下标语义），父指针存于哈希映射而非数组下标，
//   故无下标换算。教材数组式实现 parent[1..n] 的 1-based 约定对本类无对应物。
//
// 与教材实现的差异（教学论证）：
//   - 本版裁剪决策（契约 §1）：union(a, b) 不在 00-naming.md 词表内，本版
//     不提供 union 操作——容器退化为「不相交集的静态观测器」。教学上
//     可演示「每个元素初始自成一类」的初始化形态与 find 的根返回，但无法
//     演示合并演化（教学核心动态受限，契约 §1 诚实注记此限制）。
//   - insert 语义特化（契约 §1）：insert(e) = 初始化单元素等价类
//     （parent[e] = e，根自指），与 bst/avl/rbtree 的有序插入语义不同。
//   - find 返回根代表元（契约 §1）：沿 parent 链向上至 parent[r] == r，
//     返回 r。本版无 union，故 find(e) 恒返回 e 自身（e 即根）——但 find
//     语义定义为根返回以备 union 提案后一致。
//   - 路径压缩：find 实现可启用路径压缩，但本版单元素集合下无优化效果
//     （根即自身）；优化不改变 find 返回值语义。
//   - 存储载体选哈希映射（std::map<T, T>）而非数组：元素值域不连续
//     （可为任意整数），数组式实现需预知值域范围；哈希映射按需插入，
//     与「逐个 insert 初始化」的构造模式对齐。
//
// 复杂度表（与契约 §4 逐条一致；本版无 union，find 退化至 O(1)）：
//   | 方法     | best | avg | worst | space | 备注                                 |
//   |----------|------|-----|-------|-------|--------------------------------------|
//   | insert   | O(1) | O(1)| O(1)  | O(1)  | 哈希映射插入（单元素等价类初始化）   |
//   | find     | O(1) | O(α)| O(α)  | O(1)  | 路径压缩+按秩合并下近似常数；本版O(1)|
//   | contains | O(1) | O(1)| O(1)  | O(1)  | 哈希映射查找                         |
//   | size     | O(1) | O(1)| O(1)  | O(1)  | 维护 size_ 字段（O(1) 观测）         |
//   | empty    | O(1) | O(1)| O(1)  | O(1)  |                                      |
//   | clear    | O(1) | O(n)| O(n)  | O(1)  | 映射清空 O(n)                        |
//
// assert_items 快照口径（契约 §5）：元素值升序，每元素对应其 find(e) 根代表元。
// 本版无 union，快照恒等于元素值的升序列表（每元素 find 返回自身）。
// 快照不进实现公开 API（00-naming §1.6），由 runner 层观测。
//
// 契约：spec/containers/unionfind.md @ spec_version 1（SPEC_ID 见类内常量）。

#pragma once

#include <cstddef>    // std::size_t
#include <map>        // std::map（父指针映射载体）
#include <stdexcept>  // std::invalid_argument / std::out_of_range（errors.json 映射）
#include <utility>    // std::move
#include <vector>     // snapshot_items 返回载体

namespace ds {

// 教学实现：行为全部对契约 unionfind.md §4 六方法（最小集）；错误码见
// spec/errors.json。
// 状态不变量（契约 §2）在本类的对应物：
//   1. 森林不变量：每个已 insert 的元素 e 存在于 parent_ 映射中；从 e 沿
//      parent 链向上追溯有限步必到达根 r 满足 parent_[r] == r（无环、无悬挂）；
//   2. 元素唯一性：parent_ 映射键集无重复；insert 对已存在元素抛 KEY_EXISTS
//      （fail before mutate）；
//   3. 根自身父指针：根 r 满足 parent_[r] == r；非根元素 x 满足 parent_[x] != x；
//   4. size() == size_ == parent_ 映射中元素个数 == 已初始化元素个数；
//   5. empty() == (size() == 0)；空并查集 find 抛 NOT_FOUND、contains 返回 false；
//   6. 抛错路径不改任何状态（fail before mutate）。
template <typename T> class UnionFind {
public:
  // 与测试矩阵 spec/tests/unionfind.json 头部 spec_version 对账（开发文档 §3.4）。
  static constexpr const char* SPEC_ID = "dslib.unionfind@1";

  // 构造空并查集（契约 §3：默认值语义；parent_ 映射初始为空）。
  UnionFind() = default;

  // 拷贝构造/赋值：深拷贝（map 逐项复制，由载体自然获得）。
  UnionFind(const UnionFind&) = default;
  UnionFind& operator=(const UnionFind&) = default;

  // 初始化单元素等价类：parent_[e] = e（根自指），size 增 1。
  // O(1)。契约 §1 insert 语义特化：与 bst 的有序插入不同，并查集 insert
  // 是「初始化单元素等价类」——元素自成一类，无合并则 find(e) 恒返回 e 自身。
  // 前置条件：e 未在并查集中初始化；已存在抛 std::invalid_argument，消息含
  // "dslib.KEY_EXISTS"（errors.json cpp 映射）；fail before mutate（映射不变）。
  void insert(const T& e) {
    if (parent_.find(e) != parent_.end()) {
      throw std::invalid_argument("dslib.KEY_EXISTS: insert: element already exists in UnionFind");
    }
    parent_[e] = e;  // 根自指（不变量 3）
    ++size_;
  }

  // 只读返回 e 所属集合的根代表元：沿 parent 链向上至 parent_[r] == r，返回 r。
  // 本版无 union 故恒返回 e 自身（e 即根，不变量 3）。可启用路径压缩但不改变
  // 根返回语义——本版单元素集合下无优化效果。O(1)（本版退化）。
  // 前置条件：e 已在并查集中初始化；不存在抛 std::out_of_range，消息含
  // "dslib.NOT_FOUND"（errors.json cpp 映射）。
  T find(const T& e) const {
    auto it = parent_.find(e);
    if (it == parent_.end()) {
      throw std::out_of_range("dslib.NOT_FOUND: find: element not found in UnionFind");
    }
    // 沿 parent 链向上至根（parent_[r] == r）。本版无 union，根即 e 自身，
    // 循环首次即终止。路径压缩为只读优化（const 版不启用写压缩，语义不变）。
    T root = it->second;
    while (parent_.at(root) != root) {
      root = parent_.at(root);
    }
    return root;
  }

  // 谓词：e 已初始化返回真，否则假；空并查集恒假，不抛错。O(1)。
  bool contains(const T& e) const noexcept {
    return parent_.find(e) != parent_.end();
  }

  // 已初始化元素个数。O(1)。只读观测，noexcept（契约 §2 不变量 4）。
  std::size_t size() const noexcept { return size_; }

  // 空返回真，否则假。O(1)。只读观测，noexcept（契约 §2 不变量 5）。
  bool empty() const noexcept { return size_ == 0; }

  // 清空全部元素，size == 0。O(n)：map 清空 O(n)。
  void clear() {
    parent_.clear();
    size_ = 0;
  }

  // ---- runner 层快照观测通道（不进公开 API，00-naming §1.6）----
  // assert_items 快照口径（契约 §5）：元素值升序，每元素对应其 find(e) 根代表元。
  // std::map 按键升序遍历天然产生升序序列；每元素 find 返回根代表元。
  // 本版无 union，快照恒等于元素值的升序列表。
  std::vector<T> snapshot_items() const {
    std::vector<T> items;
    for (const auto& kv : parent_) {
      items.push_back(find(kv.first));  // 根代表元（本版 = kv.first 自身）
    }
    return items;
  }

private:
  // 父指针映射：parent_[e] = e 的父元素（根满足 parent_[e] == e）。
  // std::map 按键升序排列——assert_items 升序快照的直接载体（契约 §5）。
  std::map<T, T> parent_;
  // 已初始化元素个数（O(1) 观测的计数，契约 §2 不变量 4）。
  std::size_t size_ = 0;
};

}  // namespace ds
