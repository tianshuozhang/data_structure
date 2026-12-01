// ds::TreeProbe — M3 树族白盒观测探针（测试侧专用，不入 ds:: 容器公开 API）。
//
// 职责（对齐 R 版 runner 的白盒观测通道 .__enclos_env__$private，R6 FAQ
// "Accessing private members"——各语言通道机制对照的教学注记）：
//   三结构（binarytree / bst / heap）的树形态快照（层序 + 三种深度优先遍历）
//   是矩阵保留断言词 assert_items / assert_preorder / assert_inorder /
//   assert_postorder（FORMAT.md §3）的观测对象，而树形态在各实现的私有
//   载体（items_ / root_）里——遍历算法不走公开 API（00-naming §1.6：
//   实现公开面不出现遍历方法名）。各实现类为此对本探针授 friend（见
//   binarytree.hpp / bst.hpp / heap.hpp 的「白盒观测通道」条），本探针是
//   「三语言 runner 统一实现遍历断言词」的 C++ 落点：
//     - 层序快照（assert_items 口径，binarytree/heap 契约 §5）：items_ 值拷贝；
//     - 深度优先快照：preorder（根左右）/ inorder（左根右）/ postorder
//       （左右根），对数组载体按完全二叉树位序递归（dfs_array，与 R 版
//       tree_dfs_array 同构）、对 bst 链式结点沿 left/right 递归（dfs_node）。
//   探针只读不改（快照为值拷贝），与「断言 op 只读观测」的 runner 契约一致。
//
// 为什么是测试侧头文件而非各测试文件内嵌：单元测试（*_test.cpp）与
// matrix_runner.cpp 都需要遍历快照（DOD #7：三遍历断言词在 runner 实现 +
// 矩阵 case 转写），单一事实源；且 friend 探针必须全程序唯一定义（ODR——
// 三个树实现前置声明的都是 ds::TreeProbe，定义只能有一份）。
//
// bst 结点递归的类型口径：Bst<T>::Node 是私有嵌套类型——友元可经推导使用
// 而无须命名该类型（duck-typed 模板 dfs_node：按字段名 key/left/right
// 导航，模板参数由实参推导；node->key 等成员本身是 Node 的 public 成员，
// 访问不经过嵌套类型名，无访问问题）。

#pragma once

#include "ds/binarytree.hpp"
#include "ds/bst.hpp"
#include "ds/heap.hpp"

#include <cstddef>   // std::size_t
#include <iterator>  // std::make_move_iterator
#include <utility>   // std::move
#include <vector>

namespace ds {

// 白盒观测探针（定义唯一一份；三个树实现类各自 friend struct TreeProbe）。
struct TreeProbe {
  // 深度优先遍历的分派序（FORMAT.md §3 口径）。
  enum class Order { preorder, inorder, postorder };

  // ---- 层序快照（assert_items 口径：binarytree / heap 契约 §5 规范顺序）----
  template <typename T> static std::vector<T> items(const BinaryTree<T>& tree) {
    return tree.items_;  // 只读值拷贝（friend 授权的私有载体访问）
  }
  template <typename T> static std::vector<T> items(const Heap<T>& heap) {
    return heap.items_;  // 只读值拷贝
  }

  // ---- 数组载体的深度优先遍历（binarytree / heap 共用）----
  // items 为层序（数组顺序）快照，i 为 0-based 位序（孩子 2i+1/2i+2——
  // 教材 1-based 的 0-based 换算，各契约 §1）。完全树无洞：i 越界即空子树。
  template <typename T>
  static std::vector<T> dfs_array(const std::vector<T>& items, std::size_t i, Order order) {
    if (i >= items.size()) {
      return {};  // 越界即空子树（完全树无洞，位序即存在性）
    }
    const std::vector<T> left = dfs_array(items, 2 * i + 1, order);
    const std::vector<T> right = dfs_array(items, 2 * i + 2, order);
    switch (order) {
      case Order::preorder: {  // 根 → 左 → 右
        std::vector<T> out{items[i]};
        append(out, left);
        append(out, right);
        return out;
      }
      case Order::inorder: {  // 左 → 根 → 右
        std::vector<T> out = left;
        out.push_back(items[i]);
        append(out, right);
        return out;
      }
      case Order::postorder: {  // 左 → 右 → 根
        std::vector<T> out = left;
        append(out, right);
        out.push_back(items[i]);
        return out;
      }
    }
    return {};  // 兜底：所有 Order 分支已覆盖
  }

  // ---- bst 链式结点的深度优先遍历 ----
  // 入口：tree.root_（friend 授权的私有载体访问；Node 为私有嵌套类型，
  // 经推导使用、不命名——见文件头「类型口径」条）。
  template <typename T> static std::vector<T> dfs_bst(const Bst<T>& tree, Order order) {
    return dfs_node(tree.root_.get(), order);
  }

 private:
  // 单结点递归（duck-typed）：node 为 bst 结点（字段 key/left/right），
  // nullptr 即空子树。bst 之外无其他链式树结构（本版 M3），不为泛化而泛化。
  // KeyT 用 decay_t 取值类型——declval<Node>().key 的 decltype 是左值引用
  //（T&），vector 不能持有引用，须褪引用。
  template <typename Node>
  static std::vector<std::decay_t<decltype(std::declval<Node>().key)>> dfs_node(
      const Node* node, Order order) {
    using KeyT = std::decay_t<decltype(std::declval<Node>().key)>;
    if (node == nullptr) {
      return {};
    }
    const std::vector<KeyT> left = dfs_node(node->left.get(), order);
    const std::vector<KeyT> right = dfs_node(node->right.get(), order);
    switch (order) {
      case Order::preorder: {  // 根 → 左 → 右
        std::vector<KeyT> out{node->key};
        append(out, left);
        append(out, right);
        return out;
      }
      case Order::inorder: {  // 左 → 根 → 右
        std::vector<KeyT> out = left;
        out.push_back(node->key);
        append(out, right);
        return out;
      }
      case Order::postorder: {  // 左 → 右 → 根
        std::vector<KeyT> out = left;
        append(out, right);
        out.push_back(node->key);
        return out;
      }
    }
    return {};  // 兜底：所有 Order 分支已覆盖
  }

  // 追加搬移（快照拼接的单一写法）。
  template <typename U>
  static void append(std::vector<U>& dst, const std::vector<U>& src) {
    dst.insert(dst.end(), src.begin(), src.end());
  }
};

}  // namespace ds
