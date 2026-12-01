// ds::Bst<T> — 二叉排序树（二叉查找树 BST，纯键集 key-only），dslib 五语言
// 参考实现之 C++ 版。
//
// 教材对应（契约 spec/containers/bst.md §1）：
//   - 严蔚敏《数据结构（C 语言版）》§9.2 动态查找表——§9.2.1 二叉排序树
//     （定义、插入、删除、查找——本契约核准口径：BST 对应严 §9.2.1）。
//   - 王道《数据结构考研复习指导》（2026 版）第 5 章树与二叉树：
//     5.4 树的应用——5.4.1 二叉排序树（定义、查找、插入、删除，含删除的
//     三种情形）。完全二叉树性质基础（5.2.1/5.2.2）由 binarytree/heap 承载。
//
// 0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
//   BST 无下标公开操作（指针式导航，无下标语义）；教材伪码的 1-based 下标
//   约定对本类无对应物，故本类不涉及下标换算。
//
// 与教材实现的差异（教学论证）：
//   - erase 三情形（王道 5.4.1 / 严 §9.2.1 删除算法）：情形 1 叶——直接摘除；
//     情形 2 单孩子——孩子顶替；情形 3 双孩子——以直接前驱（左子树最右
//     结点）的键填入被删结点，再删该前驱（前驱必无右孩子，归约为情形 1/2）。
//     教材另立「直接后继替换」对称路径，本契约核准前驱路径（王道 5.4.1
//     删除算法主口径），矩阵 bst.json case 4 以 assert_preorder 对账该路径。
//   - find 只读返回键本身：本版 BST 为纯键集（key-only，不携带卫星数据，
//     契约 §1 值域），find(e) 返回值恒等于 e——返回值的信息量在「找到 vs
//     抛错」的二值性（未找到抛 NOT_FOUND，哨兵路径以异常承载，00-naming
//     §1.2）。
//   - 中序遍历（BST 有序性的直接呈现）不进公开方法集（00-naming §1.6）：
//     由矩阵保留断言词 assert_inorder（FORMAT.md §3）承载，先/后序快照
//     断言用于删除三情形的树形对账；遍历算法在测试侧统一实现（见下
//     「白盒观测通道」条）。
//   - floor / ceil / range_query 虽在词表 §1.5 但本版契约未定义——禁止实现
//     （首版三语言一致优先，契约 §1 裁剪、§6 登记待回补）。
//
// 存储载体（契约 §1：二叉链表为实现细节，本实现选二叉链表——BST 的教材
// 本体表示）：结点为 struct Node { T key; std::unique_ptr<Node> left, right; }
// （unique_ptr 链持有所有权，禁裸 new/delete，开发文档 §5.5.2 C++ 分则）。
// 选链式而非顺序载体的论证：BST 的形态由插入序列决定（可能退化单枝），
// 顺序载体按最坏 n 结点 × 树高层数预分配无意义；链式结点按需分配、
// 沿 key 下降导航即教材 §9.2.1 的指针写法，教学对应最直接（对照
// binarytree/heap：完全树恒成立，顺序载体最优——三结构载体互补恰是
// M3 的教学对比点）。
//
// 复杂度表（与契约 §4 逐条一致；h = 树高：平衡 ~log n、退化单枝 n——两种
// 形态均点明，树高支配全部导航操作）：
//   | 方法     | best | avg   | worst | space | 备注                             |
//   |----------|------|-------|-------|-------|----------------------------------|
//   | insert   | O(1) | O(h)  | O(h)  | O(1)  | 沿性质下降至空位（重键检查同趟） |
//   | erase    | O(1) | O(h)  | O(h)  | O(1)  | 定位 + 情形 3 的双下降           |
//   | find     | O(1) | O(h)  | O(h)  | O(1)  | 只读导航（best：根即命中）       |
//   | contains | O(1) | O(h)  | O(h)  | O(1)  | 与 find 同一下降路径，出口换谓词 |
//   | min      | O(1) | O(h)  | O(h)  | O(1)  | 沿左链下降                       |
//   | max      | O(1) | O(h)  | O(h)  | O(1)  | 沿右链下降                       |
//   | size     | O(1) | O(1)  | O(1)  | O(1)  | 维护 size_ 字段（O(1) 观测）     |
//   | empty    | O(1) | O(1)  | O(1)  | O(1)  |                                  |
//   | clear    | O(1) | O(n)  | O(n)  | O(d)  | 递归析构深度 O(d)，d = 嵌套深度  |
//
// 白盒观测通道（测试侧专用）：树形态快照（先/中/后序遍历）不走公开 API
//   （契约 §5 / 00-naming §1.6），而树形态在本类的私有载体 root_ 里。
//   R 版走 R6 官方白盒通道 .__enclos_env__$private；C++ 的对应机制是
//   friend——本类前置声明 ds::TreeProbe 并授友元，探针只做只读快照
//   （定义见测试侧 cpp/tests/tree_probe.hpp，runner 与单元测试共用）。
//
// 契约：spec/containers/bst.md @ spec_version 1（SPEC_ID 见类内常量）。

#pragma once

#include <cstddef>    // std::size_t
#include <memory>     // std::unique_ptr / std::make_unique（RAII 结点链）
#include <stdexcept>  // std::invalid_argument / std::out_of_range（errors.json 映射）
#include <utility>    // std::move

namespace ds {

// 白盒观测探针（前置声明，仅供测试侧取只读快照——见文件头「白盒观测通道」条）。
struct TreeProbe;

// 教学实现：行为全部对契约 bst.md §4 九方法；错误码见 spec/errors.json。
// 状态不变量（契约 §2）在本类的对应物：
//   1. BST 性质（判定性，递归）：任意结点的左子树键全 < 根键 < 右子树键
//      （严格不等，递归闭合）——中序遍历严格递增（assert_inorder 可验证的
//      等价形态）；
//   2. 键唯一性：insert 对已存在键抛 KEY_EXISTS（fail before mutate），
//      树中不存在重复键——erase/find/contains 对给定键至多命中一个结点；
//   3. size() == size_（维护字段，O(1) 观测）；
//   4. empty() == (size() == 0)；空树 erase/find 抛 NOT_FOUND、min/max 抛
//      EMPTY；contains 空树恒 false 不抛错；
//   5. 抛错路径不改任何状态（fail before mutate，各方法先检查后变更）。
template <typename T> class Bst {
public:
  // 与测试矩阵 spec/tests/bst.json 头部 spec_version 对账（开发文档 §3.4）。
  static constexpr const char* SPEC_ID = "dslib.bst@1";

  // 构造空树（契约 §3：默认值语义；BST 建树 = 逐个 insert，教材口径）。
  Bst() = default;

  // 拷贝构造：递归深拷贝（copy_tree 逐结点复制——复制后两树无共享结点）。
  Bst(const Bst& other) : root_(copy_tree(other.root_.get())), size_(other.size_) {}

  // 拷贝赋值：递归深拷贝（copy-and-swap：异常安全 + 自赋值正确）。
  Bst& operator=(const Bst& other) {
    if (this != &other) {
      Bst tmp(other);
      swap(tmp);
    }
    return *this;
  }

  // 插入：e 沿 BST 性质下降到空位、作为新叶插入，size 增 1。
  // O(树高)：平衡 ~log n / 退化单枝 n。检查与变更为同一趟下降——沿树
  // 下降先到重键或空位才动状态，抛 KEY_EXISTS 时树未动（fail before mutate）。
  // 前置条件：e 不与树中已有键重复；已存在抛 std::invalid_argument，消息含
  // "dslib.KEY_EXISTS"（errors.json cpp 映射）。
  void insert(const T& e) {
    if (!root_) {  // 空树：新结点即根
      root_ = std::make_unique<Node>(e);
      ++size_;
      return;
    }
    Node* cur = root_.get();
    while (true) {
      if (e == cur->key) {
        throw std::invalid_argument("dslib.KEY_EXISTS: insert: key already exists in BST");
      }
      if (e < cur->key) {
        if (!cur->left) {
          cur->left = std::make_unique<Node>(e);
          ++size_;
          return;
        }
        cur = cur->left.get();
      } else {
        if (!cur->right) {
          cur->right = std::make_unique<Node>(e);
          ++size_;
          return;
        }
        cur = cur->right.get();
      }
    }
  }

  // 按键删除：删除键为 e 的结点，教材三情形（王道 5.4.1 / 严 §9.2.1）：
  //   情形 1 叶——直接摘除；情形 2 单孩子——孩子结点顶替被删结点；
  //   情形 3 双孩子——直接前驱（左子树最右结点）的键填入被删结点，再删
  //   该前驱结点（前驱必无右孩子，归约为情形 1/2）。O(树高)。
  // 前置条件：树非空且存在键 e；否则抛 std::out_of_range，消息含
  // "dslib.NOT_FOUND"；先检查后变更（fail before mutate：沿树下降定位，
  // 下降到空位即抛错，树不动）。
  void erase(const T& e) {
    // 被删结点在其父（或根）处的 unique_ptr 链位——改接 *parent_link 即完成
    // 摘除/顶替，根与中间位置统一处理、无特判（链位式导航）。
    std::unique_ptr<Node>* parent_link = &root_;
    while (*parent_link != nullptr) {
      Node* cur = parent_link->get();
      if (e == cur->key) {
        erase_node(parent_link);  // 定位命中：三情形摘除（下方私有辅助）
        --size_;
        return;
      }
      parent_link = (e < cur->key) ? &cur->left : &cur->right;
    }
    throw std::out_of_range("dslib.NOT_FOUND: erase: key not found in BST");
  }

  // 只读查找：返回键 e 本身（key-only：返回值的信息量在「找到 vs 抛错」
  // 二值性——哨兵路径以异常承载，00-naming §1.2）。O(树高)。不改状态。
  // 前置条件：树非空且存在键 e；否则抛 std::out_of_range，消息含
  // "dslib.NOT_FOUND"。
  T find(const T& e) const {
    const Node* cur = root_.get();
    while (cur != nullptr) {
      if (e == cur->key) {
        return cur->key;  // 纯键集：命中即返回键本身
      }
      cur = (e < cur->key) ? cur->left.get() : cur->right.get();
    }
    throw std::out_of_range("dslib.NOT_FOUND: find: key not found in BST");
  }

  // 谓词：存在键 e 返回真，否则假；空树恒假，不抛错。O(树高)。
  // 与 find 同一下降路径，出口换谓词（不改状态）。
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

  // 只读最小键：最左下结点（沿左链下降）。O(树高)。
  // 前置条件：树非空；空树抛 std::out_of_range，消息含 "dslib.EMPTY"。
  T min() const {
    if (!root_) {
      throw std::out_of_range("dslib.EMPTY: min from empty BST");
    }
    const Node* cur = root_.get();
    while (cur->left) {
      cur = cur->left.get();
    }
    return cur->key;
  }

  // 只读最大键：最右下结点（沿右链下降）。O(树高)。
  // 前置条件：树非空；空树抛 std::out_of_range，消息含 "dslib.EMPTY"。
  T max() const {
    if (!root_) {
      throw std::out_of_range("dslib.EMPTY: max from empty BST");
    }
    const Node* cur = root_.get();
    while (cur->right) {
      cur = cur->right.get();
    }
    return cur->key;
  }

  // 结点个数。O(1)。只读观测，noexcept（契约 §2 不变量 3 的直接对应物）。
  std::size_t size() const noexcept { return size_; }

  // 空返回真，否则假。O(1)。只读观测，noexcept（契约 §2 不变量 4）。
  bool empty() const noexcept { return size_ == 0; }

  // 清空全部结点，size == 0。O(n)：根 unique_ptr 置空即整树随递归析构
  // 释放（RAII 链）；递归析构深度 O(d)，d = 嵌套深度（如实注明）。
  void clear() {
    root_ = nullptr;
    size_ = 0;
  }

private:
  // 二叉链表结点：key 存键，left/right 持有子树所有权（RAII，禁裸 new/delete）。
  struct Node {
    T key;
    std::unique_ptr<Node> left;
    std::unique_ptr<Node> right;
    explicit Node(const T& k) : key(k) {}
  };

  // 根结点（nullptr = 空树）。
  std::unique_ptr<Node> root_;
  // 实际结点个数（O(1) 观测的计数，契约 §2 不变量 3）。
  std::size_t size_ = 0;

  // 白盒观测通道（见文件头注）：友元探针只做只读快照，不改内部状态。
  friend struct TreeProbe;

  // erase 命中后的三情形摘除（教学核心算法，王道 5.4.1）：
  // parent_link 指向「被删结点在父（或根哨兵）处的 unique_ptr 链位」——
  // 改接 *parent_link 即完成摘除/顶替，根与中间位置统一处理、无特判
  //（unique_ptr 所有权转移写法：两步 move，见 linklist.hpp 同款注释）。
  static void erase_node(std::unique_ptr<Node>* parent_link) {
    Node* cur = parent_link->get();
    if (cur->left == nullptr || cur->right == nullptr) {
      // 情形 1 叶（两空：顶替 nullptr 即直接摘除）+ 情形 2 单孩子（孩子顶替）
      // 合并：唯一（或零）孩子整体 move 接管链位，旧结点随 unique_ptr 析构。
      std::unique_ptr<Node> removed = std::move(*parent_link);
      *parent_link = std::move(removed->left ? removed->left : removed->right);
      return;
    }
    // 情形 3 双孩子：直接前驱 = 左子树最右结点（中序前驱，王道 5.4.1 主
    // 口径）。前驱的键填入被删结点，再摘前驱（前驱必无右孩子——左子树
    // 最右，摘除归约为情形 1/2 同款单链改接）。
    std::unique_ptr<Node>* pred_link = &cur->left;  // 前驱在其父处的链位
    while ((*pred_link)->right != nullptr) {
      pred_link = &(*pred_link)->right;
    }
    cur->key = (*pred_link)->key;  // 前驱键填入被删结点（只改键，不改链接）
    std::unique_ptr<Node> removed_pred = std::move(*pred_link);
    *pred_link = std::move(removed_pred->left);  // 前驱至多一左孩子（无右孩子）
  }

  // 递归深拷贝：逐结点复制（键拷值、子树递归），返回新子树根。
  // 递归深度 = 嵌套深度 d（栈空间 O(d)，见文件头复杂度表 clear 行同口径）。
  static std::unique_ptr<Node> copy_tree(const Node* src) {
    if (src == nullptr) {
      return nullptr;
    }
    std::unique_ptr<Node> dst = std::make_unique<Node>(src->key);
    dst->left = copy_tree(src->left.get());
    dst->right = copy_tree(src->right.get());
    return dst;
  }

  // 拷贝赋值的交换原语（copy-and-swap 的一半；只换载体指针与标量）。
  void swap(Bst& other) noexcept {
    root_.swap(other.root_);
    std::size_t tmp = size_;
    size_ = other.size_;
    other.size_ = tmp;
  }
};

}  // namespace ds
