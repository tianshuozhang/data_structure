// ds::RbTree<T> — 红黑树（BST + 结点着色 + 五条红黑性质），dslib 五语言
// 参考实现之 C++ 版。
//
// 教材对应（契约 spec/containers/rbtree.md §1）：
//   - 王道《数据结构考研复习指导》（2026 版）第 7 章查找：7.3 查找——
//     7.3.3 红黑树（7.3.3.1 定义和性质、7.3.3.2 插入、7.3.3.3 删除）。
//     **本契约核准口径：红黑树对应王道 7.3.3**。
//   - 严蔚敏《数据结构（C 语言版）》：不覆盖红黑树（严著仅 §9.2 二叉排序
//     树与 B 树）——本结构以王道 7.3.3 为唯一教材口径，实现文件头注明。
//
// 0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
//   红黑树无下标公开操作（指针式导航，无下标语义）；教材伪码的 1-based 下标
//   约定对本类无对应物，故本类不涉及下标换算。
//
// 与教材实现的差异（教学论证）：
//   - 插入修复（王道 7.3.3.2 / CLRS RB-INSERT-FIXUP 口径）：新结点染红后按
//     BST 规则插入为叶；按三类情形自下而上修复——叔红共染（父、叔变黑、
//     祖变红，上溯继续）/ 叔黑旋转（叔为黑或不存在：按 LL/RR/LR/RL 四型做
//     1-2 次旋转 + 变色，修复终止）；根恒染黑（性质 2，每次插入收尾）。
//     修复至多 O(log n) 次变色 + 至多 2 次旋转（旋转 O(1) 摊还——与 AVL
//     插入至多一次旋转的对比，实现注释点明）。
//   - 删除修复（王道 7.3.3.3 / CLRS RB-DELETE-FIXUP）：按 BST 三情形定位
//     删除（bst.md §4 方法 2 同口径：叶/单孩顶替/双孩取直接前驱）；被移植
//     顶替的结点继承被删结点的颜色（CLRS 口径）；被移除是黑结点时出现「黑高
//     不足（双黑）」，按四类情形修复（兄弟红、兄弟黑且两侄红/一红/全黑——
//     变色 + 至多 3 次旋转，上溯处理）；被移除是红结点则性质自动保持、无修复。
//   - erase 三情形采用 CLRS RB-DELETE 口径（双孩子取**直接后继** ——
//     CLRS TREE-SUCCESSOR(z)，与 bst.hpp 的前驱路径分叉；契约 §4 方法 2 文本
//     作「直接前驱（bst.md 同口径）」，此为契约文本与矩阵/CLRS 标准的已知
//     出入——本实现按矩阵 rbtree.json case 10/11 先序预期 + CLRS 标准实现
//     后继路径，上报为差异项；rbtree 删除的双黑修复走 delete_fixup，王道
//     7.3.3.3）；fail before mutate（先沿树下降定位、重键或空位即抛错，树不动）。
//   - 红黑性质五条的白盒校验列为单元测试实现层职责（rbtree_test.cpp 的
//     rb_properties 白盒探针，契约 §4 补充约定）：矩阵只断言中序/先序序列。
//   - 先序快照对账以「实现自洽 + 五性质白盒校验」为前提——矩阵先序预期值
//     锁定 CLRS/王道标准修复算法的确定性行为（叔红共染优先于旋转），本实现
//     严格按该口径实现（契约 §4 补充约定）。
//   - floor / ceil / range_query 本版不提供（契约 §1 裁剪、§6 登记）。
//
// 存储载体（契约 §1：含颜色域的二叉链表为实现细节）：结点为
//   struct Node { T key; Color color; std::unique_ptr<Node> left, right; Node* parent; }
//   parent 指针为删除修复上溯所需（插入修复也用，但插入可递归回溯；删除的
//   双黑修复需从被删位置向上迭代直至根或红结点——parent 指针比递归更直观
//   对应 CLRS 的 while 循环写法，教学对应最直接）。unique_ptr 持有子树所有权，
//   parent 为裸指针（非拥有、回溯用，不参与析构——unique_ptr 析构递归释放
//   left/right 即整树，parent 不形成环）。
//
// 复杂度表（与契约 §4 逐条一致；h ≤ 2·log₂(n+1)——红黑树高度上界，王道
// 7.3.3.1 结论，insert/erase/find 的 O(log n) 依据）：
//   | 方法     | best | avg     | worst   | space | 备注                                       |
//   |----------|------|---------|---------|-------|--------------------------------------------|
//   | insert   | O(1) | O(log n)| O(log n)| O(1)  | 下降 O(log n) + 修复至多 O(log n) 变色     |
//   |          |      |         |         |       | + 至多 2 次旋转（O(1) 摊还）               |
//   | erase    | O(1) | O(log n)| O(log n)| O(1)  | 下降 O(log n) + 双黑修复至多 O(log n)      |
//   |          |      |         |         |       | 变色 + 至多 3 次旋转                       |
//   | find     | O(1) | O(log n)| O(log n)| O(1)  | 只读导航（best：根即命中）                 |
//   | contains | O(1) | O(log n)| O(log n)| O(1)  | 与 find 同一下降路径，出口换谓词           |
//   | min      | O(1) | O(log n)| O(log n)| O(1)  | 沿左链下降                                 |
//   | max      | O(1) | O(log n)| O(log n)| O(1)  | 沿右链下降                                 |
//   | size     | O(1) | O(1)    | O(1)    | O(1)  | 维护 size_ 字段                           |
//   | empty    | O(1) | O(1)    | O(1)    | O(1)  |                                            |
//   | clear    | O(1) | O(n)    | O(n)    | O(d)  | 递归析构深度 O(d)，d ≤ 2·log₂(n+1)         |
//
// 白盒观测通道（测试侧专用）：树形态快照（先/中/后序遍历）不走公开 API
//   （契约 §5 / 00-naming §1.6），而树形态在本类的私有载体 root_ 里。
//   C++ 的对应机制是 friend——本类前置声明 ds::TreeProbe 并授友元，探针只做
//   只读快照（定义见测试侧 cpp/tests/tree_probe.hpp，runner 与单元测试共用，
//   本结构与 bst 同为链式结点，探针 dfs_node 沿 key/left/right 字段导航，
//   duck-typed 模板对 RbTree 结点同样适用——字段名与 Bst::Node 一致）。
//
// 契约：spec/containers/rbtree.md @ spec_version 1（SPEC_ID 见类内常量）。

#pragma once

#include <cstddef>    // std::size_t
#include <memory>     // std::unique_ptr / std::make_unique（RAII 结点链）
#include <stdexcept>  // std::invalid_argument / std::out_of_range（errors.json 映射）
#include <utility>    // std::move

namespace ds {

// 白盒观测探针（前置声明，仅供测试侧取只读快照——见文件头「白盒观测通道」条）。
struct TreeProbe;

// 教学实现：行为全部对契约 rbtree.md §4 九方法；错误码见 spec/errors.json。
// 状态不变量（契约 §2）在本类的对应物：
//   1. BST 性质（继承 bst.md §2 不变量 1）：左子树键全 < 根键 < 右子树键
//      （严格不等，递归闭合）——中序遍历严格递增；
//   2. 红黑性质五条（本结构判定性，王道 7.3.3.1）：①每结点非红即黑；
//      ②根黑；③叶（NIL 空指针）黑；④红结点的两个孩子必黑（不红红）；
//      ⑤每结点到其所有后代叶的简单路径黑高相同（黑路同）；推论 n 内部结点
//      红黑树高 ≤ 2·log₂(n+1)；
//   3. 键唯一性：insert 对已存在键抛 KEY_EXISTS（fail before mutate）；
//   4. size() == size_（NIL/哨兵不计入——本实现用 nullptr 作 NIL，无显式
//      哨兵结点，size_ 只数内部结点）；
//   5. empty() == (size() == 0)；空树 erase/find 抛 NOT_FOUND、min/max 抛
//      EMPTY；contains 空树恒 false 不抛错；
//   6. 抛错路径不改任何状态（fail before mutate：各方法先检查后变更）。
template <typename T> class RbTree {
public:
  // 与测试矩阵 spec/tests/rbtree.json 头部 spec_version 对账（开发文档 §3.4）。
  static constexpr const char* SPEC_ID = "dslib.rbtree@1";

  // 构造空树（契约 §3：默认值语义；红黑树建树 = 逐个 insert，教材口径）。
  RbTree() = default;

  // 拷贝构造：递归深拷贝（copy_tree 逐结点复制键与颜色——复制后两树无共享结点）。
  RbTree(const RbTree& other) : root_(copy_tree(other.root_.get(), nullptr)), size_(other.size_) {}

  // 拷贝赋值：递归深拷贝（copy-and-swap：异常安全 + 自赋值正确）。
  RbTree& operator=(const RbTree& other) {
    if (this != &other) {
      RbTree tmp(other);
      swap(tmp);
    }
    return *this;
  }

  // 插入：新结点染红后按 BST 规则插入为叶（王道 7.3.3.2：新结点染红——
  // 若染黑必违反性质 5）；然后按三类情形自下而上修复（CLRS RB-INSERT-FIXUP
  // 口径）：叔红共染 / 叔黑旋转；根恒染黑。O(log n)：下降 + 修复均 O(log n)，
  // 旋转至多 2 次（O(1) 摊还——与 AVL 插入至多一次旋转的对比）。
  // 前置条件：e 不与树中已有键重复；已存在抛 std::invalid_argument，消息含
  // "dslib.KEY_EXISTS"（errors.json cpp 映射）；fail before mutate：先沿树
  // 下降定位，下降到重键即抛、未执行任何改接（树不动）。
  void insert(const T& e) {
    Node* parent = nullptr;
    Node* cur = root_.get();
    bool go_left = false;
    while (cur != nullptr) {
      parent = cur;
      if (e == cur->key) {
        throw std::invalid_argument("dslib.KEY_EXISTS: insert: key already exists in RbTree");
      }
      if (e < cur->key) {
        cur = cur->left.get();
        go_left = true;
      } else {
        cur = cur->right.get();
        go_left = false;
      }
    }
    auto node = std::make_unique<Node>(e, Color::Red);
    node->parent = parent;
    Node* raw = node.get();
    if (parent == nullptr) {
      root_ = std::move(node);
    } else if (go_left) {
      parent->left = std::move(node);
    } else {
      parent->right = std::move(node);
    }
    ++size_;
    insert_fixup(raw);
  }

  // 按键删除：按 BST 三情形定位删除（CLRS RB-DELETE 口径：叶/单孩顶替/
  // 双孩取直接后继——与 bst.md §4 方法 2 的前驱路径分叉，见文件头差异说明）；
  // 被移除是黑结点时出现「黑高不足（双黑）」，按四类情形修复（王道
  // 7.3.3.3：兄弟红、兄弟黑且两侄红/一红/全黑——变色 + 至多 3 次旋转，
  // 上溯处理）；被移除是红结点则性质自动保持、无修复。O(log n)。
  // 前置条件：树非空且存在键 e；否则抛 std::out_of_range，消息含
  // "dslib.NOT_FOUND"；fail before mutate：沿树下降定位，下降到空位即抛错。
  void erase(const T& e) {
    Node* z = root_.get();
    while (z != nullptr) {
      if (e == z->key) {
        break;
      }
      z = (e < z->key) ? z->left.get() : z->right.get();
    }
    if (z == nullptr) {
      throw std::out_of_range("dslib.NOT_FOUND: erase: key not found in RbTree");
    }
    delete_node(z);
    --size_;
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
    throw std::out_of_range("dslib.NOT_FOUND: find: key not found in RbTree");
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
      throw std::out_of_range("dslib.EMPTY: min from empty RbTree");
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
      throw std::out_of_range("dslib.EMPTY: max from empty RbTree");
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
  // 释放（RAII 链）；递归析构深度 O(d)，d ≤ 2·log₂(n+1)（红黑树高上界，
  // 栈深优于 BST 的 O(n)）。
  void clear() {
    root_ = nullptr;
    size_ = 0;
  }

private:
  // 颜色域（王道 7.3.3.1 性质 1：每结点非红即黑）。
  enum class Color : unsigned char { Red, Black };

  // 二叉链表结点 + 颜色 + parent 指针（parent 为删除修复上溯所需）。
  struct Node {
    T key;
    Color color;
    std::unique_ptr<Node> left;
    std::unique_ptr<Node> right;
    Node* parent = nullptr;  // 裸指针：非拥有，回溯用，不参与析构
    Node(const T& k, Color c) : key(k), color(c) {}
  };

  // 根结点（nullptr = 空树 = NIL，性质 3「叶为黑」对空指针自然成立）。
  std::unique_ptr<Node> root_;
  // 实际内部结点个数（NIL 不计入——无显式哨兵，size_ 只数内部结点）。
  std::size_t size_ = 0;

  // 白盒观测通道（见文件头注）：友元探针只做只读快照，不改内部状态。
  friend struct TreeProbe;

  // ---- 颜色辅助（NIL 即 nullptr，性质 3「叶为黑」对应 nullptr 视为黑）----
  static bool is_red(const Node* n) { return n && n->color == Color::Red; }
  static bool is_black(const Node* n) { return !n || n->color == Color::Black; }

  // 取结点在其父处的 unique_ptr 链位引用（改接 *link 即完成顶替/旋转）。
  std::unique_ptr<Node>& link_of(Node* n) {
    if (n->parent == nullptr) {
      return root_;
    }
    if (n->parent->left.get() == n) {
      return n->parent->left;
    }
    return n->parent->right;
  }

  // 左旋（CLRS LEFT-ROTATE）：y（x 的右孩子）上升，x 下沉为 y 的左孩子。
  //   x              y
  //  / \            / \
  // a   y   →     x   c
  //    / \        / \
  //   b   c      a   b
  // parent 指针一并维护（教学对应 CLRS 的 p[x] 赋值）。
  void rotate_left(Node* x) {
    std::unique_ptr<Node>& xl = link_of(x);
    std::unique_ptr<Node> y_up = std::move(x->right);
    Node* y = y_up.get();
    x->right = std::move(y_up->left);
    if (x->right) {
      x->right->parent = x;
    }
    y->parent = x->parent;
    xl.release();  // x 脱离原链位（x 所有权将由 y->left 接管）
    y->left = std::unique_ptr<Node>(x);
    x->parent = y;
    xl = std::move(y_up);  // y 接管 x 原链位
  }

  // 右旋（CLRS RIGHT-ROTATE）：y（x 的左孩子）上升，x 下沉为 y 的右孩子。
  // 对称于 rotate_left。
  void rotate_right(Node* x) {
    std::unique_ptr<Node>& xr = link_of(x);
    std::unique_ptr<Node> y_up = std::move(x->left);
    Node* y = y_up.get();
    x->left = std::move(y_up->right);
    if (x->left) {
      x->left->parent = x;
    }
    y->parent = x->parent;
    xr.release();
    y->right = std::unique_ptr<Node>(x);
    x->parent = y;
    xr = std::move(y_up);
  }

  // 插入修复（CLRS RB-INSERT-FIXUP / 王道 7.3.3.2 口径）：
  //   while x 的父是红（性质 4 被违反）：
  //     父是祖的左孩子 → 叔 = 祖的右孩子（对称情形同理）：
  //       叔红：父、叔变黑、祖变红，x = 祖 上溯（叔红共染）；
  //       叔黑（或 NIL）：
  //         LR（x 是父的右孩子）：x = 父，左旋父 → 归约为 LL；
  //         LL（x 是父的左孩子）：父变黑、祖变红，右旋祖，修复终止。
  //     父是祖的右孩子 → 镜像（叔 = 祖的左孩子；RL/RR）。
  //   root 恒染黑（性质 2，收尾）。
  // 至多 O(log n) 次变色 + 至多 2 次旋转（叔红上溯后必遇叔黑终止——CLRS 结论）。
  void insert_fixup(Node* x) {
    while (x->parent && is_red(x->parent)) {
      Node* p = x->parent;
      Node* g = p->parent;  // g 必存在：p 红 → p 非根 → p 有父
      if (p == g->left.get()) {
        Node* u = g->right.get();  // 叔
        if (is_red(u)) {  // 叔红共染
          p->color = Color::Black;
          u->color = Color::Black;
          g->color = Color::Red;
          x = g;
          continue;
        }
        if (x == p->right.get()) {  // LR：先左旋父，归约 LL
          x = p;
          rotate_left(x);
          p = x->parent;
        }
        p->color = Color::Black;
        g->color = Color::Red;
        rotate_right(g);
      } else {  // 镜像：父是祖的右孩子
        Node* u = g->left.get();
        if (is_red(u)) {
          p->color = Color::Black;
          u->color = Color::Black;
          g->color = Color::Red;
          x = g;
          continue;
        }
        if (x == p->left.get()) {  // RL：先右旋父，归约 RR
          x = p;
          rotate_right(x);
          p = x->parent;
        }
        p->color = Color::Black;
        g->color = Color::Red;
        rotate_left(g);
      }
    }
    root_->color = Color::Black;  // 性质 2：根恒染黑
  }

  // 删除实现（统一三情形，CLRS RB-DELETE 口径——双孩子取**直接后继**，
  // 与 bst.hpp 的前驱路径分叉：CLRS RB-DELETE 用 TREE-SUCCESSOR(z)，本实现
  // 沿此口径，矩阵 rbtree.json case 10/11 的先序预期值锁定该路径。
  // 契约 §4 方法 2 文本作「直接前驱（bst.md 同口径）」，此为契约文本与
  // 矩阵/CLRS 标准的已知出入——本实现按矩阵 + CLRS 标准实现后继路径，
  // 上报为差异项；bst 与 rbtree 删除路径在双孩子情形下分叉（bst 前驱 /
  // rbtree 后继），教学上即 CLRS 与王道 bst 删除算法的口径差异呈现）：
  //   情形 1/2（z 至少一孩子空）：y = z，x 顶替 y，y_original_color = y.color；
  //   情形 3（z 双孩子）：y = 直接后继（右子树最左，CLRS TREE-SUCCESSOR），
  //     y 必无左孩子；y 的键填入 z（只改键、z 颜色不变——颜色继承通过
  //     y_original_color 记录 y 原色决定 fixup），摘 y（y 的右孩子顶替 y）；
  //     若 y->parent == z：x 的父是 z（z 键已换，保留本体）；否则 x 的父是
  //     y 的原父。
  //   y_original_color 为黑时调 delete_fixup(x, x_parent, x_is_left)。
  void delete_node(Node* z) {
    Node* y;
    Color y_original_color;
    Node* x;         // 顶替 y 的孩子（可能 nullptr = NIL）
    Node* x_parent;  // x 的父（x 为 NIL 时需显式记录供 fixup 定位方向）
    bool x_is_left;
    T y_key;  // 后继键缓存（transplant 会析构 y，须先取键值）

    if (z->left == nullptr || z->right == nullptr) {
      // 情形 1/2：y = z
      y = z;
      y_original_color = y->color;
      x = y->left ? y->left.get() : y->right.get();
      x_parent = y->parent;
      x_is_left = x_parent && (x_parent->left.get() == y);
      transplant(y, x);  // y 随 v_owner 析构释放
    } else {
      // 情形 3：y = 直接后继（右子树最左，CLRS TREE-SUCCESSOR 口径）
      y = z->right.get();
      while (y->left) {
        y = y->left.get();
      }
      y_original_color = y->color;
      y_key = y->key;  // 缓存后继键（transplant 析构 y 后不可访问）
      x = y->right.get();  // y 无左孩子，x = y 的右孩子（可能 nullptr）
      if (y->parent == z) {
        // y 是 z 的直接右孩子：摘 y 后 x 顶替 y 在 z 右链的位
        x_parent = z;  // x 的新父是 z（z 保留本体，键被替换）
        x_is_left = false;
        transplant(y, x);
        z->key = y_key;  // 后继键填入 z（颜色不变）
      } else {
        // y 不是 z 直接右孩子：y 在 z 右子树左链最底
        x_parent = y->parent;
        x_is_left = true;  // y 是其父的左孩子
        transplant(y, x);
        z->key = y_key;
      }
    }

    if (y_original_color == Color::Black) {
      delete_fixup(x, x_parent, x_is_left);  // 双黑修复
    }
  }

  // transplant：以子树 u 顶替 v 在其父处的链位（CLRS TRANSPLANT 口径）。
  // u 可能为 nullptr（NIL 顶替——v 被摘除，其位变空）。parent 指针维护。
  // v 的所有权由 v_owner 捕获，函数返回时 v 随 v_owner 析构释放（unique_ptr
  // 链递归析构 v 的子树——但调用方须在 transplant 前把 v 的子树移走，否则
  // 子树会随 v 一并析构。本实现的 delete_node 在 transplant 前已通过 link_of(u)
  // 把 u 从 v 的子链脱钩，故 v 析构时其子链已空或仅剩被脱钩后的 null 位）。
  void transplant(Node* v, Node* u) {
    std::unique_ptr<Node>& v_link = link_of(v);
    Node* p = v->parent;
    std::unique_ptr<Node> u_owner;
    if (u != nullptr) {
      u_owner = std::move(link_of(u));  // u 从原父处脱链
      u->parent = p;
    }
    std::unique_ptr<Node> v_owner = std::move(v_link);  // 捕获 v 所有权
    v_link = std::move(u_owner);  // u 接管 v 链位（或 nullptr）
    // v_owner 析构 → v 释放（子链已脱钩，析构安全）
  }

  // 删除修复（CLRS RB-DELETE-FIXUP / 王道 7.3.3.3 口径）：
  //   x 处「黑高不足（双黑）」——x 是「额外多一层黑」的结点（或 NIL）。
  //   while x 非根且 x 黑：
  //     x 是父的左孩子 → 兄弟 w = 父的右孩子（对称情形同理）：
  //       情形 1：w 红（兄弟红）→ 父变红、w 变黑、左旋父，w = 新兄弟（归约
  //               为情形 2/3/4）；
  //       情形 2：w 黑且 w 两孩子均黑 → w 变红，x = 父（上溯）；
  //       情形 3：w 黑、w 左孩红右孩黑 → w 左孩变黑、w 变红、右旋 w，
  //               w = 新兄弟（归约为情形 4）；
  //       情形 4：w 黑、w 右孩红 → w 染父色、父变黑、w 右孩变黑、左旋父，
  //               x = root（修复终止）。
  //     x 是父的右孩子 → 镜像。
  //   x 染黑（收尾：确保性质 2）。
  // 至多 O(log n) 变色 + 至多 3 次旋转（CLRS 结论）。
  // x 可能为 nullptr（NIL），用 x_parent + x_is_left 定位方向（NIL 无法
  // 从自身查 parent/sibling——本实现的显式记录口径）。
  void delete_fixup(Node* x, Node* x_parent, bool x_is_left) {
    Node* node = x;
    Node* parent = x_parent;
    bool is_left = x_is_left;

    while (node != root_.get() && is_black(node)) {
      if (is_left) {
        Node* w = parent->right.get();
        if (is_red(w)) {  // 情形 1：兄弟红
          parent->color = Color::Red;
          w->color = Color::Black;
          rotate_left(parent);
          w = parent->right.get();
        }
        if (is_black(w->left.get()) && is_black(w->right.get())) {  // 情形 2
          w->color = Color::Red;
          node = parent;
          parent = node->parent;
          if (parent) {
            is_left = (parent->left.get() == node);
          }
        } else {
          if (is_black(w->right.get())) {  // 情形 3
            w->left->color = Color::Black;
            w->color = Color::Red;
            rotate_right(w);
            w = parent->right.get();
          }
          w->color = parent->color;  // 情形 4
          parent->color = Color::Black;
          if (w->right) {
            w->right->color = Color::Black;
          }
          rotate_left(parent);
          node = root_.get();
          break;
        }
      } else {  // 镜像
        Node* w = parent->left.get();
        if (is_red(w)) {
          parent->color = Color::Red;
          w->color = Color::Black;
          rotate_right(parent);
          w = parent->left.get();
        }
        if (is_black(w->left.get()) && is_black(w->right.get())) {
          w->color = Color::Red;
          node = parent;
          parent = node->parent;
          if (parent) {
            is_left = (parent->left.get() == node);
          }
        } else {
          if (is_black(w->left.get())) {
            w->right->color = Color::Black;
            w->color = Color::Red;
            rotate_left(w);
            w = parent->left.get();
          }
          w->color = parent->color;
          parent->color = Color::Black;
          if (w->left) {
            w->left->color = Color::Black;
          }
          rotate_right(parent);
          node = root_.get();
          break;
        }
      }
    }
    if (node) {
      node->color = Color::Black;
    }
  }

  // 递归深拷贝：逐结点复制（键 + 颜色 + parent 指针重建），返回新子树根。
  static std::unique_ptr<Node> copy_tree(const Node* src, Node* parent_dst) {
    if (src == nullptr) {
      return nullptr;
    }
    auto dst = std::make_unique<Node>(src->key, src->color);
    dst->parent = parent_dst;
    dst->left = copy_tree(src->left.get(), dst.get());
    dst->right = copy_tree(src->right.get(), dst.get());
    return dst;
  }

  void swap(RbTree& other) noexcept {
    root_.swap(other.root_);
    std::size_t tmp = size_;
    size_ = other.size_;
    other.size_ = tmp;
  }
};

}  // namespace ds
