// ds::Huffman<T> — 哈夫曼树（在线归一语义：无参构造 + 逐权值 insert 归一），
// dslib 五语言参考实现之 C++ 版。
//
// 教材对应（契约 spec/containers/huffman.md §1）：
//   - 王道《数据结构考研复习指导》（2026 版）第 5 章树与二叉树：
//     5.5 树与森林——5.5.1 哈夫曼树（带权路径长度、哈夫曼树定义、构造算法、
//     哈夫曼编码）。**本契约核准口径：哈夫曼树对应王道 5.5.1**。
//   - 严蔚敏《数据结构（C 语言版）》§6.3 遍历二叉树之后的应用讨论（哈夫曼
//     树及其应用；部分版次 §6.4/§6.5）——以王道 5.5.1 为核准口径，严著对照。
//
// 0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
//   哈夫曼树无下标公开操作（森林/树指针式导航，无下标语义）；教材伪码的
//   1-based 下标约定对本类无对应物，故本类不涉及下标换算。
//
// 与教材实现的差异（教学论证 + 诚实注记，契约 §1 核心决策记录）：
//   - insert 语义重绑定为「哈夫曼语义」（契约 §4 方法 1，与 bst/avl/rbtree
//     的「单键有序插入」语义分叉——00-naming §1.2 允许结构特化）：
//     `insert(w)` = ① 新建权值 w 的孤儿叶入森林；② 立即归一——森林 ≥ 2 棵
//     时反复合并两棵根权最小树（教材合并规则：新根权 = 两子树根权之和，
//     根权小者为左子树），直至森林恰 1 棵。每次 insert 后森林恒归一（0 或
//     1 棵树），树形快照确定可对账。
//   - **诚实注记（契约 §1 教学定位注记，防误导）**：「立即归一」的**在线**
//     哈夫曼在部分权值序列下**不等于**教材「全部权值就位后一次构造」的最优
//     哈夫曼树（WPL 可能次优）——例如教材例 {5,29,7,8,14,23,3,11} 一次构造
//     的 WPL 最优树以 100 为根，而逐次 insert 的在线归一树以 2749 为根（每步
//     合并把中间和值继续作为可合并对象，产生「和值再入森林」的链化）。本
//     容器承载的是哈夫曼「合并规则」的在线化演示（贪心合并、根权计算、树形
//     演化）；WPL 最优性依赖全部权值就位，属一次性构造语义——待词表扩展提案
//     （构造重载 build / WPL 计算均 §6 登记）。此差异点本身即矩阵的教学对账
//     素材（spec/tests/huffman.json 的 case 即按在线归一语义推演）。
//   - 归一合并不变量（确定性口径，契约 §2 不变量 4）：每轮归一中「取两棵根权
//     最小树」的并列打破规则——根权相同时，先入森林者优先（插入次序早的树
//     优先被取）；左右位分配——两树中根权较小者为左子树，根权并列时后入森林
//     者（较晚进入森林的那棵）为左子树（先入者优先被取作第二棵，即右子树）。
//     教材未规定并列情形（哈夫曼树不唯一），本契约定死该全序规则以保证五
//     语言树形逐位一致（矩阵 assert_preorder 依赖此确定性）。
//   - size() = 全部结点个数（叶 + 内部和值结点，契约 §2 不变量 2——与 bst 的
//     「键个数」语义不同，实现注释点明）；推论 k 次 insert 后 size == 2k-1。
//   - contains 只匹配叶权值（内部和值结点不参与匹配，契约 §4 方法 2 / §2
//     不变量 1）——全树叶扫描 O(n)。
//   - erase / find / min / max 本版不提供（契约 §1 裁剪：哈夫曼树无序，find/
//     min/max 的有序结构语义错位）；WPL 计算、按权值序列一次构造（build）、
//     哈夫曼编码、取叶/取根、深度均待词表扩展提案（§6 登记）。
//   - 深度优先遍历快照（先/中/后序）不进公开方法集（00-naming §1.6）：由矩阵
//     保留断言词承载（FORMAT.md §3），遍历算法在测试侧统一实现（tree_probe.hpp）。
//
// 存储载体（契约 §1：森林数组/二叉链表等为实现细节）：本实现选二叉链表 +
//   森林用 std::vector<std::unique_ptr<Node>> 承载。归一语义下森林至多 2 棵
//   （insert 后立即归一），vector 规模极小（≤2），O(k) 扫描即 O(1)。每轮
//   合并：森林取两棵 → 新根 unique_ptr 持有两子树所有权 → 森林只剩新根。
//   归一后 root_ 指向唯一树（forest_ 为空或单元素——本实现用 forest_[0] 作
//   归一后的根持有，size_ 计全部结点）。
//
// 复杂度表（与契约 §4 逐条一致）：
//   | 方法     | best | avg | worst | space | 备注                                       |
//   |----------|------|-----|-------|-------|--------------------------------------------|
//   | insert   | O(1) | O(1)| O(1)  | O(1)  | 归一循环每轮 O(k)，k ≤ 2 → O(1)；累计     |
//   |          |      |     |       |       | n 次 insert O(n)（对照教材一次性构造       |
//   |          |      |     |       |       | O(n log n)——在线归一的规模上界）           |
//   | contains | O(1) | O(n)| O(n)  | O(1)  | 全树叶扫描；叶数 = insert 次数             |
//   |          |      |     |       |       | ≤ (size+1)/2                                |
//   | size     | O(1) | O(1)| O(1)  | O(1)  | 维护 size_ 字段                           |
//   | empty    | O(1) | O(1)| O(1)  | O(1)  |                                            |
//   | clear    | O(1) | O(n)| O(n)  | O(d)  | 递归析构深度 O(d)                          |
//
// 白盒观测通道（测试侧专用）：树形态快照（层序 + 三种深度优先遍历）不走
//   公开 API（契约 §5 / 00-naming §1.6），而树形态在本类的私有载体 forest_ 里。
//   C++ 的对应机制是 friend——本类前置声明 ds::TreeProbe 并授友元，探针只做
//   只读快照（定义见测试侧 cpp/tests/tree_probe.hpp，runner 与单元测试共用，
//   本结构为链式树结点，探针 dfs_node 沿 key/left/right 字段导航，duck-typed
//   模板对 Huffman 结点同样适用；层序快照由探针的 bfs_node 提供——本结构树
//   非完全二叉树，层序须 BFS 而非数组顺序）。
//
// 契约：spec/containers/huffman.md @ spec_version 1（SPEC_ID 见类内常量）。

#pragma once

#include <cstddef>    // std::size_t
#include <memory>     // std::unique_ptr / std::make_unique（RAII 结点链）
#include <utility>    // std::move
#include <vector>     // 森林载体（归一语义下规模 ≤ 2）

namespace ds {

// 白盒观测探针（前置声明，仅供测试侧取只读快照——见文件头「白盒观测通道」条）。
struct TreeProbe;

// 教学实现：行为全部对契约 huffman.md §4 五方法（最小集）；无错误码（本版
// 无抛错方法，§4 / §2 不变量 6）。
// 状态不变量（契约 §2）在本类的对应物：
//   1. 哈夫曼形态不变量：森林中每棵树为二叉树；非空且已归一（size() > 0 时
//      森林恰 1 棵树）——insert 步骤 ② 的直接结果。叶 = 历次 insert 的权值叶
//      （叶值 = 用户插入的权值，允许同值）；内部结点 = 合并产生的和值结点
//      （非用户数据，contains 不匹配，§4 方法 2）；
//   2. 结点计数不变量（本结构特有口径）：size() == 树中全部结点个数（叶 +
//      内部和值结点——与 bst 的「键个数」语义不同）；推论 k 次 insert 后
//      size == 2k-1；
//   3. 父权和不变量（合并正确性，判定性）：每个内部结点 x.key == x.left 子树
//      根权 + x.right 子树根权（白盒校验职责见 §4 补充约定）；
//   4. 归一合并不变量（确定性口径）：取两棵根权最小树，根权相同时先入森林者
//      优先；左右位——根权较小者为左，并列时后入森林者为左（全序规则保证
//      五语言树形逐位一致）；
//   5. empty() == (size() == 0)；contains 空容器恒 false 不抛错；
//   6. 无抛错方法（insert 不查重——权值允许重复；无 erase/find/min/max），
//      不变量以「insert 的归一循环原子完成」为口径：任何公开方法不产生
//      半归一状态。
template <typename T> class Huffman {
public:
  // 与测试矩阵 spec/tests/huffman.json 头部 spec_version 对账（开发文档 §3.4）。
  static constexpr const char* SPEC_ID = "dslib.huffman@1";

  // 构造空容器（契约 §3：默认值语义；森林为空，权值用 insert 逐个插入构建）。
  Huffman() = default;

  // 拷贝构造：递归深拷贝（copy_tree 逐结点复制——复制后两树无共享结点）。
  Huffman(const Huffman& other)
      : forest_(copy_forest(other.forest_)), size_(other.size_), seq_(other.seq_) {}

  // 拷贝赋值：递归深拷贝（copy-and-swap：异常安全 + 自赋值正确）。
  Huffman& operator=(const Huffman& other) {
    if (this != &other) {
      Huffman tmp(other);
      swap(tmp);
    }
    return *this;
  }

  // 插入（哈夫曼语义重绑定，契约 §4 方法 1）：
  //   ① 新建权值 e 的孤儿叶入森林（seq_ 记入森林次序——并列打破规则用）；
  //   ② 归一：森林 ≥ 2 棵时反复合并两棵根权最小树（并列与左右位全序规则
  //      见不变量 4：根权小者为左子树，并列时后入森林者为左），新内部结点
  //      权 = 两子树根权之和（不变量 3），至森林恰 1 棵。
  //   size 增量 = 1（此前森林为空）或 2（新叶 + 新内部结点）。
  //   前置条件：e 为正整数（值域 §1；允许重复权值，无 KEY_EXISTS 检查）；
  //   错误行为：无（本版不定义非正权值错误码——非正参数行为未定义，待提案；
  //   实现不得擅自抛词表外异常）。
  void insert(const T& e) {
    // 孤儿叶入森林（seq_ 单调递增，保证并列打破规则的确定口径）。
    forest_.push_back(std::make_unique<Node>(e, true, seq_++));
    size_ += 1;  // 新叶计入全部结点个数（不变量 2）
    // 归一：森林 ≥ 2 棵时反复合并。
    while (forest_.size() >= 2) {
      merge_two_min();
    }
  }

  // 谓词（按叶权值匹配，契约 §4 方法 2）：存在值为 e 的**叶**返回真，否则假；
  // 内部和值结点不参与匹配（不变量 1）。空容器恒假，不抛错。
  // O(n)：全树叶扫描；叶数 = insert 次数 ≤ (size+1)/2。
  bool contains(const T& e) const {
    if (forest_.empty()) {
      return false;
    }
    return contains_rec(forest_[0].get(), e);
  }

  // 全部结点个数（叶 + 内部和值结点，契约 §4 方法 3——与 bst 的「键个数」
  // 语义不同）。O(1)。只读观测，noexcept（不变量 2 的直接对应物）。
  std::size_t size() const noexcept { return size_; }

  // 空返回真，否则假。O(1)。只读观测，noexcept（不变量 5）。
  bool empty() const noexcept { return size_ == 0; }

  // 清空全部结点，森林清空。O(n)：forest_ 置空即整树随递归析构释放（RAII）。
  // clear 后可继续 insert（回到空容器重新归一，契约 §7）。
  void clear() {
    forest_.clear();
    size_ = 0;
    seq_ = 0;  // 入森林次序归零（clear 后重新从 0 计，确保并列打破规则口径一致）
  }

private:
  // 二叉链表结点：key 存权值（叶 = 用户权值，内部 = 和值），is_leaf 区分
  //（contains 只匹配叶），seq 存入森林次序（并列打破规则用——内部结点入
  // 森林的次序 = 创建时刻）。
  struct Node {
    T key;
    bool is_leaf;
    std::size_t seq;  // 入森林次序（并列打破：先入 seq 小者优先被取）
    std::unique_ptr<Node> left;
    std::unique_ptr<Node> right;
    Node(const T& k, bool leaf, std::size_t s) : key(k), is_leaf(leaf), seq(s) {}
  };

  // 森林（归一语义下规模 ≤ 2：insert 后立即归一）。forest_[0] 即归一后的
  // 唯一树根（size() > 0 时）；空容器时 forest_ 为空。
  std::vector<std::unique_ptr<Node>> forest_;
  // 全部结点个数（叶 + 内部和值，不变量 2）。
  std::size_t size_ = 0;
  // 入森林次序计数器（clear 归零；每次新叶/新内部入森林时取值后自增）。
  std::size_t seq_ = 0;

  // 白盒观测通道（见文件头注）：友元探针只做只读快照，不改内部状态。
  friend struct TreeProbe;

  // 取森林中根权最小的两棵树（并列打破规则，不变量 4）：
  //   排序 key = (root_weight, seq_ascending)——根权相同时先入森林者
  //   （seq 小者）优先被取。返回两棵树在 forest_ 中的下标（first = 最小，
  //   second = 次小；first 的 (weight, seq) <= second 的）。
  void pick_two_min(std::size_t& first, std::size_t& second) const {
    // forest_.size() == 2（归一语义下至多 2，insert 后 ≥ 2 即归一到 1）。
    // 简化：两棵比较即可（规模恒 2）。
    const Node* a = forest_[0].get();
    const Node* b = forest_[1].get();
    // 排序 key：(weight, seq)，先入（seq 小）者优先。
    bool a_first = (a->key < b->key) ||
                   (a->key == b->key && a->seq < b->seq);
    first = a_first ? 0 : 1;
    second = a_first ? 1 : 0;
  }

  // 合并森林中两棵根权最小树（不变量 3 + 4）：
  //   取两棵最小树 t1（first，(weight,seq) 较小者）、t2（second）；
  //   左右位：根权较小者为左；根权并列时后入森林者（seq 较大者）为左。
  //   即：t1.weight < t2.weight → left=t1, right=t2；
  //       t1.weight == t2.weight → left=t2（后入，seq 大），right=t1（先入）。
  //   新根权 = t1.weight + t2.weight；新根 seq = seq_++（入森林次序）。
  //   forest_ 移除两棵、加入新根（规模从 2 → 1）。
  void merge_two_min() {
    std::size_t first, second;
    pick_two_min(first, second);
    std::unique_ptr<Node> t1 = std::move(forest_[first]);
    std::unique_ptr<Node> t2 = std::move(forest_[second]);
    // 先移除下标较大者，避免下标偏移。
    std::size_t hi = (first > second) ? first : second;
    std::size_t lo = (first < second) ? first : second;
    forest_.erase(forest_.begin() + static_cast<std::ptrdiff_t>(hi));
    forest_.erase(forest_.begin() + static_cast<std::ptrdiff_t>(lo));

    // 左右位分配（不变量 4）。
    std::unique_ptr<Node> left_node;
    std::unique_ptr<Node> right_node;
    if (t1->key < t2->key) {
      left_node = std::move(t1);   // 根权较小者为左
      right_node = std::move(t2);
    } else if (t2->key < t1->key) {
      left_node = std::move(t2);
      right_node = std::move(t1);
    } else {  // 根权并列：后入森林者（seq 较大者）为左
      if (t1->seq > t2->seq) {  // t1 后入（seq 大）→ 左
        left_node = std::move(t1);
        right_node = std::move(t2);
      } else {
        left_node = std::move(t2);
        right_node = std::move(t1);
      }
    }
    T new_weight = left_node->key + right_node->key;
    auto root = std::make_unique<Node>(new_weight, false, seq_++);
    root->left = std::move(left_node);
    root->right = std::move(right_node);
    size_ += 1;  // 新内部结点（叶已在 insert 时 +1 计入）
    forest_.push_back(std::move(root));
  }

  // contains 递归：只匹配叶权值（内部和值不参与，不变量 1）。
  static bool contains_rec(const Node* n, const T& e) {
    if (n == nullptr) {
      return false;
    }
    if (n->is_leaf) {
      return n->key == e;  // 叶：匹配权值
    }
    // 内部结点：不匹配，递归两子树。
    return contains_rec(n->left.get(), e) || contains_rec(n->right.get(), e);
  }

  // 递归深拷贝单棵子树。
  static std::unique_ptr<Node> copy_tree(const Node* src) {
    if (src == nullptr) {
      return nullptr;
    }
    auto dst = std::make_unique<Node>(src->key, src->is_leaf, src->seq);
    dst->left = copy_tree(src->left.get());
    dst->right = copy_tree(src->right.get());
    return dst;
  }

  // 森林深拷贝（归一语义下 forest_ 规模 ≤ 1，逐棵 copy_tree）。
  static std::vector<std::unique_ptr<Node>> copy_forest(
      const std::vector<std::unique_ptr<Node>>& src) {
    std::vector<std::unique_ptr<Node>> dst;
    dst.reserve(src.size());
    for (const auto& n : src) {
      dst.push_back(copy_tree(n.get()));
    }
    return dst;
  }

  void swap(Huffman& other) noexcept {
    forest_.swap(other.forest_);
    std::size_t tmp = size_;
    size_ = other.size_;
    other.size_ = tmp;
    std::size_t tmp_seq = seq_;
    seq_ = other.seq_;
    other.seq_ = tmp_seq;
  }
};

}  // namespace ds
