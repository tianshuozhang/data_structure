// ds::DoublyLinkList<T> — 双向链表（带头/尾双哨兵结点），dslib 五语言参考实现之 C++ 版。
//
// 教材对应（契约 spec/containers/doublylinklist.md §1）：
//   - 严蔚敏《数据结构（C 语言版）》§2.3 线性表的链式表示和实现——双向链表小节
//     （带头结点、prior/next 双向指针及插入/删除指针修改顺序）。
//   - 王道《数据结构考研复习指导》第 2 章线性表——双链表小节：插入
//     （p->next->prior = s 等四步指针操作）与删除。
//
// 0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
//   教材伪码为 1-based 下标（位序 i 从 1 计），本库公开下标一律 0-based：
//   get_at(0) 即首元素，插入合法范围 0 <= i <= size()（i == size() 等价尾插）。
//
// 复杂度表（与契约 §4 逐条一致；定位类按上界承诺，尾端利用双向性实际 O(1)）：
//   | 方法      | best | avg  | worst | space | 备注                                  |
//   |-----------|------|------|-------|-------|---------------------------------------|
//   | get_at    | O(1) | O(n) | O(n)  | O(1)  | 尾端 i=size()-1 实际 O(1)（回走）    |
//   | set_at    | O(1) | O(n) | O(n)  | O(1)  | 同上                                  |
//   | insert_at | O(1) | O(n) | O(n)  | O(1)  | 定位 O(n)；i=0 / i=size() 实际 O(1)   |
//   | remove_at | O(1) | O(n) | O(n)  | O(1)  | 定位 O(n)；尾端实际 O(1)（王道：双链表找前驱 O(1) 的落点）|
//   | append    | O(1) | O(1) | O(1)  | O(1)  | 持尾哨兵，严格 O(1)（无单链表先走至尾的 O(n)）|
//   | size      | O(1) | O(1) | O(1)  | O(1)  | size_ 字段                           |
//   | empty     | O(1) | O(1) | O(1)  | O(1)  |                                      |
//   | clear     | O(1) | O(n) | O(n)  | O(1)  | 逐结点析构遍历                       |
//   | contains  | O(1) | O(n) | O(n)  | O(1)  | 等值比较（==）                       |
//
// 哨兵设计（头尾双哨兵，教学重点）：
//   教材（严蔚敏 §2.3 / 王道第 2 章）的带头结点双链表只有一个头结点，尾操作与
//   空表插入仍需特判「是否为空 / 是否到尾」。本实现再加一个尾哨兵，头尾两个
//   不存数据的哨兵首尾相接：
//     - 任意「待操作位置」的前驱/后继都恒存在——insert_at/remove_at 不再需要
//       「p 是头结点吗」「p->next 是空吗」的边界特判（消灭了教材中 if 分支）；
//     - 空表即 head_ <-> tail_ 互指，天然满足双向对称性，构造即不变量成立；
//     - append 直接在 tail_ 前插入，严格 O(1)，这是双链表持尾的契约承诺。
//
// 所有权设计（开发文档 §5.5.2：禁止裸 new/delete，RAII 管理）：
//   - 每个结点的 next 用 std::unique_ptr<Node> 持有：所有权沿 next 方向单向传递，
//     head_ 哨兵的 unique_ptr 链在析构时自动递归释放全部结点（含尾哨兵）；
//   - prev 用 Node* 裸指针：只作只读回指（找前驱），不持有所有权——即
//     「unique_ptr 链持有、prev 裸指针只读回指，所有权单向」的教学设计；
//   - clear() 先把尾哨兵所有权移出链暂存，再置 head_->next = nullptr 一次性
//     释放全部元素结点（RAII 递归析构），最后把尾哨兵挂回、头尾重新互指。
//
// 契约：spec/containers/doublylinklist.md @ spec_version 1（SPEC_ID 见类内常量）。

#pragma once

#include <cstddef>    // std::size_t
#include <memory>      // std::unique_ptr
#include <stdexcept>   // std::out_of_range / std::invalid_argument（errors.json 映射）
#include <utility>     // std::move

namespace ds {

// 教学实现：行为全部对契约 doublylinklist.md §4 九方法；错误码见 spec/errors.json。
// 状态不变量（契约 §2）在本类的对应物：
//   1. size() == size_（元素结点个数，不含头/尾哨兵，直接对应物）；
//   2. 双向对称性：任意结点 node 满足 node->next->prev == node 且
//      node->prev->next == node；正序（head_ 沿 next）与逆序（tail_ 沿 prev）
//      得到同一元素序列的正序与反序；
//   3. empty() == (size() == 0)，空表即 head_ <-> tail_ 互指，无有效下标，
//      get_at/set_at/remove_at 抛 dslib.BOUNDS、insert_at 负参抛 dslib.INVALID；
//   4. 抛错路径不改任何状态（fail before mutate：所有方法先检查后变更）。
template <typename T> class DoublyLinkList {
private:
  // 结点：数据域 + 双向指针。next 持所有权（沿链单向），prev 只读回指不持有。
  struct Node {
    T value;
    Node* prev = nullptr;              // 裸指针：只读回指（找前驱），无所有权
    std::unique_ptr<Node> next = nullptr;  // unique_ptr：持有后继结点的所有权
    explicit Node(const T& v) : value(v) {}
  };

public:
  // 与测试矩阵 spec/tests/doublylinklist.json 头部 spec_version 对账（开发文档 §3.4）。
  static constexpr const char* SPEC_ID = "dslib.doublylinklist@1";

  // 构造空表（契约 §3：默认值语义；拷贝构造/赋值为元素深拷贝，见下方自写实现）。
  // 空表 = 头尾哨兵互指，天然满足双向对称不变量，无需任何特判。
  DoublyLinkList() : head_(std::make_unique<Node>(T())), tail_(new Node(T())) {
    head_->next.reset(tail_);  // head_ 的 unique_ptr 链接管尾哨兵的所有权
    tail_->prev = head_.get();
  }

  // 拷贝构造：元素深拷贝（契约 §3 值语义）。O(n)。
  // 不能依赖编译器默认生成：unique_ptr 不可拷贝，且 prev 指向必须指向新链。
  DoublyLinkList(const DoublyLinkList& other) : DoublyLinkList() {
    for (Node* p = other.head_->next.get(); p != other.tail_.get(); p = p->next.get()) {
      append(p->value);
    }
  }

  // 拷贝赋值：逐元素深拷贝（copy-and-swap 简化版，先清空再逐个 append）。O(n)。
  DoublyLinkList& operator=(const DoublyLinkList& other) {
    if (this == &other) {
      return *this;  // 自赋值安全：无操作
    }
    clear();
    for (Node* p = other.head_->next.get(); p != other.tail_.get(); p = p->next.get()) {
      append(p->value);
    }
    return *this;
  }

  // 析构：默认即可——head_ 哨兵的 unique_ptr 链析构时递归释放全部结点（含尾哨兵）。
  ~DoublyLinkList() = default;

  // 只读返回下标 i 的元素，不改状态。O(1)/O(n)：定位需沿链行走（尾端实际 O(1)）。
  // 前置条件：0 <= i < size()；越界抛 std::out_of_range，消息含 "dslib.BOUNDS"。
  // 注意：本方法存在抛错路径，故不能标 noexcept（size/empty 才是纯 noexcept 观测）。
  const T& get_at(std::size_t i) const {
    if (i >= size_) {
      throw std::out_of_range("dslib.BOUNDS: get_at index out of range");
    }
    return locate(i)->value;
  }

  // 下标 i 元素被 e 替换，size 不变。O(1)/O(n)（尾端实际 O(1)）。
  // 前置条件：0 <= i < size()；越界抛 std::out_of_range，消息含 "dslib.BOUNDS"。
  void set_at(std::size_t i, const T& e) {
    if (i >= size_) {
      throw std::out_of_range("dslib.BOUNDS: set_at index out of range");
    }
    locate(i)->value = e;
  }

  // 插入：e 位于下标 i，其后元素右移，size 增 1。O(1)/O(n)：定位 O(n)，指针修改恒 O(1)。
  // 前置条件：0 <= i <= size()（i == size() 等价尾部插入）。
  // 错误行为（契约 §4 #3 修正后口径）：i 为负 → INVALID；i > size() → BOUNDS。
  // 注意：签名用 int 承接负数检查（std::size_t 无法表达负下标），检查先于任何变更。
  void insert_at(int i, const T& e) {
    if (i < 0) {
      throw std::invalid_argument("dslib.INVALID: insert_at negative index");
    }
    if (static_cast<std::size_t>(i) > size_) {
      throw std::out_of_range("dslib.BOUNDS: insert_at index out of range");
    }
    // 定位到「新结点的后继」：因有尾哨兵，i == size() 时定位到尾哨兵，尾插无特判。
    Node* succ = locate(static_cast<std::size_t>(i));
    Node* pred = succ->prev;  // 前驱恒存在（头哨兵保证 i=0 无特判，哨兵消灭边界）
    // 王道教材四步指针操作（双链表插入）：先接新结点双指，再两侧回接。
    auto node = std::make_unique<Node>(e);
    node->prev = pred;
    node->next.reset(succ);    // 新结点接管 succ（succ 原由 pred->next 持有）
    succ->prev = node.get();
    pred->next.release();      // 关键：先解除 pred 对 succ 的所有权，否则下方
                               // 移动赋值会先析构旧持有物 succ（unique_ptr 语义）
    pred->next = std::move(node);  // 所有权转移：pred 的链接管新结点
    ++size_;
  }

  // 移除下标 i 元素并「返回被移除元素」，size 减 1。O(1)/O(n)（尾端实际 O(1)）。
  // 前置条件：0 <= i < size()；越界抛 std::out_of_range，消息含 "dslib.BOUNDS"。
  T remove_at(std::size_t i) {
    if (i >= size_) {
      throw std::out_of_range("dslib.BOUNDS: remove_at index out of range");
    }
    Node* node = locate(i);         // 待删结点（哨兵保证其前驱后继恒存在）
    Node* pred = node->prev;
    Node* succ = node->next.get();
    T removed = node->value;        // 先取出被移除元素（值在结点销毁前离开链表）
    pred->next = std::move(node->next);  // 摘链：所有权转移给前驱，待删结点随之销毁
    succ->prev = pred;              // 双向对称性修复：后继回接到前驱
    --size_;
    return removed;
  }

  // 尾插：e 成为尾元素，size 增 1。严格 O(1)（持尾哨兵，契约 §4 #5）。
  // 前置条件：无；错误行为：无。
  void append(const T& e) { insert_at_tail(e); }

  // 元素个数（不含哨兵）。O(1)。只读观测，noexcept（契约 §2 不变量 1 的直接对应物）。
  std::size_t size() const noexcept { return size_; }

  // 空返回真，否则假。O(1)。只读观测，noexcept（契约 §2 不变量 3）。
  bool empty() const noexcept { return size_ == 0; }

  // 清空全部元素，size == 0。O(1)/O(n)：元素结点沿 unique_ptr 链逐个析构。
  // 注意：尾哨兵结点本身由链（最后一个结点的 next）所有，若直接置
  // head_->next 为空会把尾哨兵一并析构、tail_ 变悬垂——必须先把尾哨兵的
  // 所有权移出链暂存，释放元素链后再挂回。
  void clear() {
    // 1) 暂存尾哨兵所有权：tail_->prev 是最后一个结点（空表时即头哨兵），
    //    其 next 持有尾哨兵；move 出链后，元素链末端的 next 为空。
    std::unique_ptr<Node> tail_guard = std::move(tail_->prev->next);
    // 2) 释放全部元素结点：链在最后一个元素处自然终止（其 next 已空）。
    head_->next = nullptr;
    // 3) 尾哨兵挂回头哨兵，头尾重新互指，恢复空表不变量。
    head_->next = std::move(tail_guard);
    tail_->prev = head_.get();
    size_ = 0;
  }

  // 含等于 e 的元素返回真，否则假。O(1)/O(n)：沿 next 链逐结点等值比较（==）。
  bool contains(const T& e) const {
    for (Node* p = head_->next.get(); p != tail_.get(); p = p->next.get()) {
      if (p->value == e) {
        return true;
      }
    }
    return false;
  }

private:
  // 定位：返回「下标 i 的元素结点」；i == size() 时返回尾哨兵（供插入用）。
  // 双向性优化（契约 §4 补充约定）：i 在后半段时从尾哨兵沿 prev 回走，
  // 使尾端定位实际 O(1)——王道「双链表找前驱 O(1)」的落点；上界仍 O(n)。
  // 调用方（读/写/删）已做过 0 <= i <= size_ 的边界检查，此处不再防御。
  Node* locate(std::size_t i) const {
    if (i >= size_) {
      return tail_.get();  // 仅 insert_at 合法触达（i == size_ 尾插定位后继）
    }
    if (i <= size_ / 2) {
      Node* p = head_->next.get();  // 前半段：从头哨兵沿 next 正走
      for (std::size_t k = 0; k < i; ++k) {
        p = p->next.get();
      }
      return p;
    }
    Node* p = tail_;  // 后半段：从尾哨兵沿 prev 回走（i == size()-1 时零步即达）
    for (std::size_t k = size_; k > i; --k) {
      p = p->prev;
    }
    return p;
  }

  // 严格 O(1) 尾插：在尾哨兵之前接线（不经过 locate，直接用 tail_->prev）。
  void insert_at_tail(const T& e) {
    Node* pred = tail_->prev;         // 现尾元素（或空表时的头哨兵）——恒存在
    auto node = std::make_unique<Node>(e);
    node->prev = pred;
    node->next.reset(tail_.get());    // 新结点接管尾哨兵（原由 pred->next 持有）
    tail_->prev = node.get();
    pred->next.release();             // 先解除 pred 对尾哨兵的所有权（同 insert_at）
    pred->next = std::move(node);     // 所有权转移：链接管新尾结点
    ++size_;
  }

  // 头哨兵（不存数据）：其 next 链持有全部结点的所有权（含尾哨兵）。
  std::unique_ptr<Node> head_;
  // 尾哨兵指针（结点本身由 head_ 的链所有）：append O(1) 与尾部定位的支点。
  Node* tail_;
  // 元素个数（不含哨兵）。契约 §2 不变量 1 的直接对应物。
  std::size_t size_ = 0;
};

}  // namespace ds
