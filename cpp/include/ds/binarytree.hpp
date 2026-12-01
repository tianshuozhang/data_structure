// ds::BinaryTree<T> — 裸二叉树（无键值语义、无排序不变量；本版插入语义为
// 「按完全二叉树层序补位」），dslib 五语言参考实现之 C++ 版。
//
// 教材对应（契约 spec/containers/binarytree.md §1）：
//   - 严蔚敏《数据结构（C 语言版）》§6.1 二叉树的定义（递归定义、五种基本
//     形态）、§6.2 二叉树的性质与存储结构（§6.2.1 性质 1–5、§6.2.2 顺序
//     存储与二叉链表存储）、§6.3 遍历二叉树（先/中/后序递归算法——遍历观测
//     见下「白盒观测通道」条）。
//   - 王道《数据结构考研复习指导》（2026 版）第 5 章树与二叉树：5.2.1
//     二叉树的定义及其主要特性（完全二叉树性质 5）、5.2.2 二叉树的存储
//     结构（顺序/链式）、5.2.3 二叉树的遍历。
//
// 0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1、§2 不变量 4）：
//   教材完全二叉树位序为 1-based（位序 i 的孩子为 2i/2i+1、双亲为
//   floor(i/2)）；本库内部一律 0-based：位序 i 的孩子为 2i+1/2i+2、双亲为
//   (i-1)/2（整数除法下取）。insert 补位即 0-based 位序 size 处尾接，erase
//   层序最末结点即 0-based 位序 size-1。
//
// 与教材实现的差异（契约 §1 词表缺口裁剪决策的落地口径）：
//   - insert 语义定为「按完全二叉树层序补位」（层序遍历遇到的第一个空缺
//     子结点位）：从空树起逐次补位，结点恒填满位序 0..size-1，树恒为完全
//     二叉树——裸树无键值语义，层序补位是唯一不依赖用户指定位置、又
//     确定性的插入规则（选定理由与决策记录见契约 §1）；
//   - erase 按值删除：删层序序列中第一个值为 e 的结点——层序最末结点
//     （完全树中必为叶：位序 n 的孩子位序 2n/2n+1 恒大于 n，故无子树搬移
//     问题，契约 §1 论证）摘下、补入被删位；被删结点恰为层序最末结点则
//     直接摘下；其余结点位序不变，树仍为完全二叉树。教材裸二叉树无标准
//     删除操作，末结点填补是本契约口径（与教材二叉链表「摘链」写法对应
//     的顺序载体版）；
//   - 教材「按先序序列建树」（严 §6.3）不在词表：本版无参构造 + insert
//     逐个补位建树（待词表扩展提案，契约 §6）；
//   - find 本版不提供（无序结构上 find 返回值语义退化，走 contains 谓词，
//     契约 §1 裁剪）；min/max 不提供（裸树无序，极值语义属词表 §1.5 有序
//     结构栏，待提案）；
//   - 遍历（先/中/后序）不进公开方法集（00-naming §1.6）：由矩阵保留
//     断言词 assert_preorder / assert_inorder / assert_postorder
//     （FORMAT.md §3）承载，遍历算法在测试侧统一实现（见下「白盒观测
//     通道」），实现公开面不出现任何遍历方法名。
//
// 存储载体（契约 §1、§4：层序补位 insert 与末结点填补 erase 采用顺序
//（数组）载体最自然——下标即完全二叉树位序，性质 5 的直接应用；契约 §4
// 复杂度表内 O(log n) 为链式载体自根下行/自末位父链上溯的树高口径，本
// 实现为顺序载体，逐方法如实注明）：
//   std::vector<T> items_，items_[i] 即 0-based 位序 i 的结点值；层序
//   序列即载体正序（契约 §5 规范顺序 = assert_items 快照口径）。vector
//   的其他能力不外泄（契约 §4 方法集封闭）。
//
// 复杂度表（契约 §4；顺序载体实测口径）：
//   | 方法     | best | avg  | worst | space | 备注                                  |
//   |----------|------|------|-------|-------|---------------------------------------|
//   | insert   | O(1) | O(1) | O(1)  | O(1)  | 位序直达尾接（vector 均摊；契约链式  |
//   |          |      |      |       |       | 载体口径为 O(树高)=O(log n)）          |
//   | erase    | O(1) | O(n) | O(n)  | O(1)  | 层序扫描定位 O(n) + 末结点填补 O(1)    |
//   | contains | O(1) | O(n) | O(n)  | O(1)  | 全树扫描（best：首结点即命中）        |
//   | size     | O(1) | O(1) | O(1)  | O(1)  |                                      |
//   | empty    | O(1) | O(1) | O(1)  | O(1)  |                                      |
//   | clear    | O(1) | O(n) | O(n)  | O(1)  | 顺序载体：元素析构遍历 O(n)            |
//
// 白盒观测通道（测试侧专用）：树形态快照（层序 + 三种深度优先遍历）不走
//   公开 API（契约 §5 / 00-naming §1.6），而树形态在本类的私有载体
//   items_ 里。R 版走 R6 官方白盒通道 .__enclos_env__$private（R6 FAQ
//   "Accessing private members"）；C++ 的对应机制是 friend——本类前置
//   声明 ds::TreeProbe 并授友元，探针只做只读快照（定义见测试侧
//   cpp/tests/tree_probe.hpp，runner 与单元测试共用）。
//
// 契约：spec/containers/binarytree.md @ spec_version 1（SPEC_ID 见类内常量）。

#pragma once

#include <cstddef>    // std::size_t
#include <stdexcept>  // std::out_of_range（errors.json: NOT_FOUND 的 cpp 映射）
#include <utility>    // std::move
#include <vector>     // 顺序载体

namespace ds {

// 白盒观测探针（前置声明，仅供测试侧取只读快照——见文件头「白盒观测通道」条）。
struct TreeProbe;

// 教学实现：行为全部对契约 binarytree.md §4 六方法；错误码见 spec/errors.json。
// 状态不变量（契约 §2）在本类的对应物：
//   1. 二叉树定义不变量：顺序载体按完全二叉树位序解读，每结点至多一左一右
//      孩子（位序 i 的孩子恰为 2i+1/2i+2，若越界则无该孩子）；
//   2. size() == items_.size()（规模即载体长度，直接对应物）；
//   3. empty() == (size() == 0)；空树 erase 抛 NOT_FOUND，contains 恒
//      false 不抛错；
//   4. 完全二叉树形态不变量（本契约核心口径）：非空结点恒占据位序
//      0..size-1，无空洞——insert 逐次尾接 + erase 末结点填补/直接摘下的
//      直接推论；层序序列即载体正序；
//   5. 抛错路径不改任何状态（fail before mutate：erase 先定位、定位失败
//      即抛错，树不动）；
//   6. 无唯一性不变量：允许同值结点并存（insert 不查重、不抛 KEY_EXISTS，
//      与 BST 的 KEY_EXISTS 行为对照）；erase/contains 对同值结点以
//      「层序序列中第一个」（位序最小）为确定口径（不变量 4 推论）。
template <typename T> class BinaryTree {
public:
  // 与测试矩阵 spec/tests/binarytree.json 头部 spec_version 对账（开发文档 §3.4）。
  static constexpr const char* SPEC_ID = "dslib.binarytree@1";

  // 构造空树（契约 §3：默认值语义；拷贝构造/赋值为逐元素深拷贝，由顺序
  // 载体自然获得——复制后两树无共享结点）。
  BinaryTree() = default;

  // 层序补位插入：e 放入位序 size+1（0-based 位序 size）处，size 增 1。
  // 顺序载体下即尾接。O(1)（vector 偶发扩容按均摊）。
  // 前置条件：无（接受任意元素，允许同值结点，不变量 6）；错误行为：无
  //（本版不定义容量上限错误，契约 §4 #1）。
  void insert(const T& e) { items_.push_back(e); }

  // 按值删除：删除层序序列中第一个（位序最小，不变量 4）值为 e 的结点：
  // 层序最末结点摘下、补入被删位；被删结点恰为层序最末结点则直接摘下；
  // 其余结点位序不变，树仍为完全二叉树，size 减 1。定位 O(n) + 填补 O(1)。
  // 前置条件：树非空且存在值为 e 的结点；空树或未含 e 抛 std::out_of_range，
  // 消息含 "dslib.NOT_FOUND"（errors.json cpp 映射）；先检查后变更
  //（fail before mutate：定位失败即抛错，载体未动）。
  void erase(const T& e) {
    const std::size_t n = items_.size();
    if (n == 0) {
      throw std::out_of_range("dslib.NOT_FOUND: erase from empty binary tree");
    }
    std::size_t target = n;  // 0-based 命中位（哨兵 n：合法位序恒 < n，不可能命中）
    for (std::size_t i = 0; i < n; ++i) {
      if (items_[i] == e) {
        target = i;
        break;  // 层序第一个命中即定位（确定口径，不变量 4/6）
      }
    }
    if (target == n) {
      throw std::out_of_range("dslib.NOT_FOUND: erase: value not found in binary tree");
    }
    if (target != n - 1) {
      // 末结点补入被删位（末结点必为叶，无子树搬移问题，契约 §1 论证）。
      items_[target] = std::move(items_[n - 1]);
    }
    items_.pop_back();  // 恰为末结点时即直接摘下（无补位动作）
  }

  // 谓词：树中存在值为 e 的结点返回真，否则假；空树恒假，不抛错。
  // O(1)/O(n)/O(n)：全树扫描；不区分同值结点个数（契约 §4 #3）。
  bool contains(const T& e) const {
    for (const T& item : items_) {
      if (item == e) {
        return true;
      }
    }
    return false;
  }

  // 结点个数。O(1)。只读观测，noexcept（不变量 2 的直接对应物）。
  std::size_t size() const noexcept { return items_.size(); }

  // 空返回真，否则假。O(1)。只读观测，noexcept（不变量 3）。
  bool empty() const noexcept { return items_.empty(); }

  // 清空全部结点，size == 0。O(1)/O(n)：顺序载体按元素析构遍历
  //（契约 §4 #6）。clear 后可继续 insert（回到空树补位，契约 §7）。
  void clear() { items_.clear(); }

private:
  // 顺序载体（契约 §1 载体决策）：items_[i] 即 0-based 位序 i 的结点值；
  // 层序序列即本载体正序（契约 §5 规范顺序）。
  std::vector<T> items_;

  // 白盒观测通道（见文件头注）：友元探针只做只读快照，不改内部状态。
  friend struct TreeProbe;
};

}  // namespace ds
