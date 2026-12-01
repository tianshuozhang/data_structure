// ds::Avl<T> — 平衡二叉树（AVL 树：BST + 平衡因子维护），dslib 五语言
// 参考实现之 C++ 版。
//
// 教材对应（契约 spec/containers/avl.md §1）：
//   - 王道《数据结构考研复习指导》（2026 版）第 5 章树与二叉树：
//     5.4 树的应用——5.4.2 平衡二叉树（AVL 定义、平衡因子、插入的
//     LL/RR/LR/RL 四种调整）。**本契约核准口径：AVL 对应王道 5.4.2**。
//   - 严蔚敏《数据结构（C 语言版）》§9.2 动态查找表——§9.2.1 内的平衡
//     二叉树讨论（严著将 AVL 附于二叉排序树小节，未独立成节；408 备考
//     以王道 5.4.2 为主要参考口径，严著作对照阅读）。
//
// 0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
//   AVL 无下标公开操作（指针式导航，无下标语义）；教材伪码的 1-based 下标
//   约定对本类无对应物，故本类不涉及下标换算。
//
// 与教材实现的差异（教学论证）：
//   - 平衡因子维护方案：本实现选用「高度域」方案——每个结点存储子树高度 h
//     （空子树高度 0、单结点高度 1），平衡因子 BF = h(left) − h(right) 由
//     高度换算。教材用平衡因子域直接存储 BF；两者等价（BF 由高度差定义），
//     高度域方案的优点是插入/删除回溯时只需重算被旋子树的根高度、无须沿
//     整条路径刷新 BF（旋转后局部高度恢复即整树平衡恢复的判定依据），
//     教学上「旋转恢复平衡」的因果链更直观（先选型、再实现，文件头注明）。
//   - LL/RR/LR/RL 四型旋转（王道 5.4.2 教材口径：失衡结点为根的子树旋转）：
//     插入后自下而上找到最小失衡子树根 z，按 z 与较高孩子、较高孙子的三方
//     位置关系判定型别——LL（左-左：右旋 z）/ RR（右-右：左旋 z）/
//     LR（左-右：先左旋孩子再右旋 z）/ RL（右-左：先右旋孩子再左旋 z）。
//     旋转不进公开方法集（00-naming §1.6），实现内部私有辅助。
//   - 删除：按 BST 三情形（叶/单孩/双孩取直接前驱，bst.md §4 同口径）定位
//     删除后，自被删位置沿父链向上逐结点检查平衡——删除可能引发多处失衡
//     （与插入「至多一处失衡」的关键差异，王道 5.4.2 删除讨论），逐层向上
//     处理（实现：erase_node 后递归回溯 rebalance 路径上每一结点）。
//   - erase 三情形与 bst.hpp 同构（前驱路径，王道 5.4.1 主口径）；fail before
//     mutate（先沿树下降定位、重键或空位即抛错，树不动）。
//   - 平衡不变量本身不可由保留断言词直接断言——矩阵只断言中序/先序序列；
//     「全部结点 BF ∈ {-1,0,1}」的白盒校验列为单元测试实现层职责
//     （avl_test.cpp 的 balance_factor 白盒探针，契约 §4 补充约定）。
//   - floor / ceil / range_query 本版不提供（契约 §1 裁剪、§6 登记）。
//
// 存储载体（契约 §1：二叉链表为实现细节，本实现选二叉链表 + 高度域）：
//   结点为 struct Node { T key; int height; std::unique_ptr<Node> left, right; }
//   （unique_ptr 链持有所有权，禁裸 new/delete，开发文档 §5.5.2）。选链式而非
//   顺序载体的论证同 bst.hpp：AVL 形态由插入序列决定（虽然平衡保证高 O(log n)，
//   但结点位置不连续，顺序载体按最坏 2^h 预分配无意义）；链式结点按需分配、
//   沿 key 下降导航即教材指针写法，与 bst.hpp 教学对应。
//
// 复杂度表（与契约 §4 逐条一致；h = 树高，AVL 恒 O(log n)——与 BST 退化 O(n)
// 的关键差异正是 AVL 的存在意义，实现注释必须点明）：
//   | 方法     | best | avg     | worst   | space | 备注                                       |
//   |----------|------|---------|---------|-------|--------------------------------------------|
//   | insert   | O(1) | O(log n)| O(log n)| O(1)  | 下降 + 回溯均 O(log n)；至多一次旋转       |
//   | erase    | O(1) | O(log n)| O(log n)| O(1)  | 下降 + 回溯 O(log n)；删除可能多处旋转     |
//   | find     | O(1) | O(log n)| O(log n)| O(1)  | 只读导航（best：根即命中）                 |
//   | contains | O(1) | O(log n)| O(log n)| O(1)  | 与 find 同一下降路径，出口换谓词           |
//   | min      | O(1) | O(log n)| O(log n)| O(1)  | 沿左链下降                                 |
//   | max      | O(1) | O(log n)| O(log n)| O(1)  | 沿右链下降                                 |
//   | size     | O(1) | O(1)    | O(1)    | O(1)  | 维护 size_ 字段                           |
//   | empty    | O(1) | O(1)    | O(1)    | O(1)  |                                            |
//   | clear    | O(1) | O(n)    | O(n)    | O(d)  | 递归析构深度 O(d)，d = 嵌套深度            |
//
// 白盒观测通道（测试侧专用）：树形态快照（先/中/后序遍历）不走公开 API
//   （契约 §5 / 00-naming §1.6），而树形态在本类的私有载体 root_ 里。
//   C++ 的对应机制是 friend——本类前置声明 ds::TreeProbe 并授友元，探针只做
//   只读快照（定义见测试侧 cpp/tests/tree_probe.hpp，runner 与单元测试共用，
//   本结构与 bst 同为链式结点，探针 dfs_node 沿 key/left/right 字段导航，
//   duck-typed 模板对 AVL 结点同样适用——字段名与 Bst::Node 一致）。
//
// 契约：spec/containers/avl.md @ spec_version 1（SPEC_ID 见类内常量）。

#pragma once

#include <cstddef>    // std::size_t
#include <memory>     // std::unique_ptr / std::make_unique（RAII 结点链）
#include <stdexcept>  // std::invalid_argument / std::out_of_range（errors.json 映射）
#include <utility>    // std::move

namespace ds {

// 白盒观测探针（前置声明，仅供测试侧取只读快照——见文件头「白盒观测通道」条）。
struct TreeProbe;

// 教学实现：行为全部对契约 avl.md §4 九方法；错误码见 spec/errors.json。
// 状态不变量（契约 §2）在本类的对应物：
//   1. BST 性质（继承 bst.md §2 不变量 1）：左子树键全 < 根键 < 右子树键
//      （严格不等，递归闭合）——中序遍历严格递增；
//   2. 平衡不变量（本结构判定性，王道 5.4.2）：对任意结点 BF = h(left) -
//      h(right) ∈ {-1, 0, 1}；推论 n 结点 AVL 高度 O(log n)；
//   3. 键唯一性：insert 对已存在键抛 KEY_EXISTS（fail before mutate）；
//   4. size() == size_（维护字段，O(1) 观测）；
//   5. empty() == (size() == 0)；空树 erase/find 抛 NOT_FOUND、min/max 抛
//      EMPTY；contains 空树恒 false 不抛错；
//   6. 抛错路径不改任何状态（fail before mutate：各方法先检查后变更）。
template <typename T> class Avl {
public:
  // 与测试矩阵 spec/tests/avl.json 头部 spec_version 对账（开发文档 §3.4）。
  static constexpr const char* SPEC_ID = "dslib.avl@1";

  // 构造空树（契约 §3：默认值语义；AVL 建树 = 逐个 insert，教材口径）。
  Avl() = default;

  // 拷贝构造：递归深拷贝（copy_tree 逐结点复制键与高度——复制后两树无共享结点）。
  Avl(const Avl& other) : root_(copy_tree(other.root_.get())), size_(other.size_) {}

  // 拷贝赋值：递归深拷贝（copy-and-swap：异常安全 + 自赋值正确）。
  Avl& operator=(const Avl& other) {
    if (this != &other) {
      Avl tmp(other);
      swap(tmp);
    }
    return *this;
  }

  // 插入：先按 BST 规则下降到空位作新叶（bst.md §4 方法 1 同口径），再自下
  // 而上检查平衡——最小失衡子树按 LL/RR/LR/RL 四型旋转恢复（王道 5.4.2）。
  // O(log n)：AVL 高恒 O(log n)，下降 + 回溯均 O(log n)；至多一次旋转
  //（与红黑树删除的多处回溯对照）。检查与变更在同一趟下降：沿树下降先到
  // 重键或空位才动状态，抛 KEY_EXISTS 时树未动（fail before mutate）。
  // 前置条件：e 不与树中已有键重复；已存在抛 std::invalid_argument，消息含
  // "dslib.KEY_EXISTS"（errors.json cpp 映射）。
  void insert(const T& e) {
    if (!root_) {  // 空树：新结点即根，无需平衡（单结点高度 1，BF = 0）
      root_ = std::make_unique<Node>(e);
      ++size_;
      return;
    }
    insert_rec(root_, e);  // 递归下降 + 回溯平衡（fail before mutate：递归内在
    // 抛 KEY_EXISTS 时整趟调用栈未对 root_ 子树做任何改接——insert_rec 在
    // 下降到重键时即抛、未执行任何 unique_ptr 改接；下降到空位时才 make_unique）
  }

  // 按键删除：先按 BST 三情形定位删除（bst.md §4 方法 2 同口径：叶 / 单孩
  //   顶替 / 双孩取直接前驱），再自被删位置沿父链向上逐结点检查平衡——删除
  //   可能引发多处失衡，逐层向上处理（王道 5.4.2 删除讨论，与插入「至多一处
  //   失衡」的关键差异）。O(log n)。
  // 前置条件：树非空且存在键 e；否则抛 std::out_of_range，消息含
  // "dslib.NOT_FOUND"；先检查后变更（fail before mutate：沿树下降定位，下降
  // 到空位即抛错，树不动）。
  void erase(const T& e) {
    erase_rec(root_, e);  // 递归下降定位 + 删除 + 回溯平衡；命中时 erase_rec
    // 内部 --size_（未命中抛 NOT_FOUND 不扣减，fail before mutate）
  }

  // 只读查找：返回键 e 本身（key-only：返回值的信息量在「找到 vs 抛错」
  // 二值性，bst.md §4 方法 3 同口径）。O(log n)。不改状态。
  // 前置条件：树非空且存在键 e；否则抛 std::out_of_range，消息含
  // "dslib.NOT_FOUND"。
  T find(const T& e) const {
    const Node* cur = root_.get();
    while (cur != nullptr) {
      if (e == cur->key) {
        return cur->key;
      }
      cur = (e < cur->key) ? cur->left.get() : cur->right.get();
    }
    throw std::out_of_range("dslib.NOT_FOUND: find: key not found in AVL");
  }

  // 谓词：存在键 e 返回真，否则假；空树恒假，不抛错。O(log n)。
  bool contains(const T& e) const {
    const Node* cur = root_.get();
    while (cur != nullptr) {
      if (e == cur->key) {
        return true;
      }
      cur = (e < cur->key) ? cur->left.get() : cur->right.get();
    }
    return false;
  }

  // 只读最小键：最左下结点（沿左链下降）。O(log n)。
  // 前置条件：树非空；空树抛 std::out_of_range，消息含 "dslib.EMPTY"。
  T min() const {
    if (!root_) {
      throw std::out_of_range("dslib.EMPTY: min from empty AVL");
    }
    const Node* cur = root_.get();
    while (cur->left) {
      cur = cur->left.get();
    }
    return cur->key;
  }

  // 只读最大键：最右下结点（沿右链下降）。O(log n)。
  // 前置条件：树非空；空树抛 std::out_of_range，消息含 "dslib.EMPTY"。
  T max() const {
    if (!root_) {
      throw std::out_of_range("dslib.EMPTY: max from empty AVL");
    }
    const Node* cur = root_.get();
    while (cur->right) {
      cur = cur->right.get();
    }
    return cur->key;
  }

  // 结点个数。O(1)。只读观测，noexcept（契约 §2 不变量 4 的直接对应物）。
  std::size_t size() const noexcept { return size_; }

  // 空返回真，否则假。O(1)。只读观测，noexcept（契约 §2 不变量 5）。
  bool empty() const noexcept { return size_ == 0; }

  // 清空全部结点，size == 0。O(n)：根 unique_ptr 置空即整树随递归析构
  // 释放（RAII 链）；递归析构深度 O(d)，d = 嵌套深度（AVL 高 O(log n)，
  // 退化栈深优于 BST 的 O(n)）。
  void clear() {
    root_ = nullptr;
    size_ = 0;
  }

private:
  // 二叉链表结点 + 高度域（本实现选高度域方案，文件头「差异说明」条）。
  struct Node {
    T key;
    int height = 1;  // 子树高度（空树 0，单结点 1）；BF 由高度差换算
    std::unique_ptr<Node> left;
    std::unique_ptr<Node> right;
    explicit Node(const T& k) : key(k) {}
  };

  // 根结点（nullptr = 空树）。
  std::unique_ptr<Node> root_;
  // 实际结点个数（O(1) 观测的计数，契约 §2 不变量 4）。
  std::size_t size_ = 0;

  // 白盒观测通道（见文件头注）：友元探针只做只读快照，不改内部状态。
  friend struct TreeProbe;

  // ---- 高度与平衡因子辅助（高度域方案的 BF 换算）----
  static int height(const Node* n) { return n ? n->height : 0; }

  // BF = 左子树高 - 右子树高（王道 5.4.2 定义）。空结点 BF = 0。
  static int balance_factor(const Node* n) {
    return n ? height(n->left.get()) - height(n->right.get()) : 0;
  }

  // 重算结点高度（取两子树较高者 + 1）——旋转后局部高度恢复的判定依据。
  static void update_height(Node* n) {
    n->height = 1 + (height(n->left.get()) > height(n->right.get())
                         ? height(n->left.get())
                         : height(n->right.get()));
  }

  // ---- 四型旋转（王道 5.4.2 教材口径：失衡结点为根的子树旋转）----
  // 右旋（LL 型修复）：左孩子上升为新根，原子根下沉为左孩子的右子树。
  // 图示：  z                  y
  //        / \                / \
  //       y   T4   →        x   z
  //      / \                / \ / \
  //     x  T3             T1 T2 T3 T4
  //    / \
  //   T1 T2
  static std::unique_ptr<Node> rotate_right(std::unique_ptr<Node> z) {
    std::unique_ptr<Node> y = std::move(z->left);
    z->left = std::move(y->right);
    update_height(z.get());  // z 现在以 T3/T4 为子树，先重算
    y->right = std::move(z);
    update_height(y.get());  // y 为新根，重算
    return y;
  }

  // 左旋（RR 型修复）：右孩子上升为新根，原子根下沉为右孩子的左子树。
  // 图示：  z                  y
  //        / \                / \
  //       T1  y     →        z   x
  //          / \            / \ / \
  //         T2  x          T1 T2 T3 T4
  //            / \
  //           T3 T4
  static std::unique_ptr<Node> rotate_left(std::unique_ptr<Node> z) {
    std::unique_ptr<Node> y = std::move(z->right);
    z->right = std::move(y->left);
    update_height(z.get());
    y->left = std::move(z);
    update_height(y.get());
    return y;
  }

  // 回溯平衡：对子树根 link 检查 BF，按四型旋转恢复（王道 5.4.2 四情形）。
  // 命中型别：|BF|>1 且较高孩子在插入侧——LL（BF>1 且 e 偏左孩子的左）/ RR
  //（BF<-1 且 e 偏右孩子的右）/ LR（BF>1 且 e 偏左孩子的右）/ RL（BF<-1 且
  // e 偏右孩子的左）。插入至多一处失衡、删除可能多处——本辅助被 insert/
  // erase 的回溯路径每结点调用一次，逐层处理。
  static void rebalance(std::unique_ptr<Node>& link) {
    Node* n = link.get();
    update_height(n);
    int bf = balance_factor(n);
    if (bf > 1) {  // 左子树更高
      // LL（左孩子的左子树更高）vs LR（左孩子的右子树更高）
      if (balance_factor(n->left.get()) < 0) {
        n->left = rotate_left(std::move(n->left));  // LR：先左旋孩子
      }
      link = rotate_right(std::move(link));  // LL / LR 第二旋：右旋 z
    } else if (bf < -1) {  // 右子树更高
      // RR（右孩子的右子树更高）vs RL（右孩子的左子树更高）
      if (balance_factor(n->right.get()) > 0) {
        n->right = rotate_right(std::move(n->right));  // RL：先右旋孩子
      }
      link = rotate_left(std::move(link));  // RR / RL 第二旋：左旋 z
    }
    // |BF| <= 1：本结点平衡，仅 update_height 已完成（高度可能不变）
  }

  // 递归插入：沿 key 下降到空位 make_unique 新叶，回溯逐层 rebalance。
  // fail before mutate：下降到重键即抛、未改接任何子树。
  void insert_rec(std::unique_ptr<Node>& link, const T& e) {
    if (!link) {
      link = std::make_unique<Node>(e);
      ++size_;
      return;  // 新叶高度 1，父链回溯时 rebalance 自然处理
    }
    if (e == link->key) {
      throw std::invalid_argument("dslib.KEY_EXISTS: insert: key already exists in AVL");
    }
    if (e < link->key) {
      insert_rec(link->left, e);
    } else {
      insert_rec(link->right, e);
    }
    rebalance(link);  // 回溯：本层高度更新 + 失衡旋转
  }

  // 递归删除：沿 key 下降定位命中，命中走 BST 三情形（叶/单孩/双孩前驱），
  // 回溯逐层 rebalance（删除可能多处失衡）。命中时 --size_；未命中抛
  // NOT_FOUND（fail before mutate，树不动）。
  bool erase_rec(std::unique_ptr<Node>& link, const T& e) {
    if (!link) {
      throw std::out_of_range("dslib.NOT_FOUND: erase: key not found in AVL");
    }
    if (e == link->key) {
      if (!link->left || !link->right) {
        // 情形 1 叶 + 情形 2 单孩：唯一（或零）孩子整体 move 接管链位。
        std::unique_ptr<Node> removed = std::move(link);
        link = std::move(removed->left ? removed->left : removed->right);
        --size_;
        return true;
      }
      // 情形 3 双孩：直接前驱 = 左子树最右结点（中序前驱，王道 5.4.1 主口径）。
      // 前驱键填入被删结点，再从前驱位置递归删除前驱键（递归回溯自然从前驱
      // 原位向上逐层 rebalance——AVL 删除多处失衡的处理路径）。
      const T& pred_key = find_max_key(link->left.get());
      link->key = pred_key;  // 前驱键填入（只改键，不改链接/高度）
      erase_pred(link->left, pred_key);  // 递归删前驱（左子树内，回溯 rebalance）
      --size_;
    } else if (e < link->key) {
      erase_rec(link->left, e);
    } else {
      erase_rec(link->right, e);
    }
    rebalance(link);  // 回溯：本层高度更新 + 失衡旋转（删除多处失衡逐层处理）
    return true;
  }

  // 取子树最右结点的键（直接前驱，左子树最右——中序前驱，王道 5.4.1）。
  static const T& find_max_key(const Node* n) {
    while (n->right) {
      n = n->right.get();
    }
    return n->key;
  }

  // 从子树中删除键 e（前驱删除专用：已知 e 在子树内，沿右链下降定位）。
  // 与 erase_rec 同构但无 NOT_FOUND 抛错（前驱必在左子树内）。回溯 rebalance。
  void erase_pred(std::unique_ptr<Node>& link, const T& e) {
    if (e == link->key) {
      if (!link->left || !link->right) {
        std::unique_ptr<Node> removed = std::move(link);
        link = std::move(removed->left ? removed->left : removed->right);
        return;
      }
      // 前驱有双孩（不可能：前驱是左子树最右，必无右孩子。此分支不可达，
      // 保留为口径完备性兜底）。
      const T& pred_key = find_max_key(link->left.get());
      link->key = pred_key;
      erase_pred(link->left, pred_key);
    } else if (e < link->key) {
      erase_pred(link->left, e);
    } else {
      erase_pred(link->right, e);
    }
    rebalance(link);
  }

  // 递归深拷贝：逐结点复制（键 + 高度 + 子树递归），返回新子树根。
  static std::unique_ptr<Node> copy_tree(const Node* src) {
    if (src == nullptr) {
      return nullptr;
    }
    std::unique_ptr<Node> dst = std::make_unique<Node>(src->key);
    dst->height = src->height;  // 高度一并复制（平衡态与原树一致）
    dst->left = copy_tree(src->left.get());
    dst->right = copy_tree(src->right.get());
    return dst;
  }

  // 拷贝赋值的交换原语（copy-and-swap 的一半；只换载体指针与标量）。
  void swap(Avl& other) noexcept {
    root_.swap(other.root_);
    std::size_t tmp = size_;
    size_ = other.size_;
    other.size_ = tmp;
  }
};

}  // namespace ds
