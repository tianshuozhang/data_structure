// ds::LinkList<T> — 单链表（线性表的链式存储实现，带头结点），dslib 五语言参考实现之 C++ 版。
//
// 教材对应（契约 spec/containers/linklist.md §1）：
//   - 严蔚敏《数据结构（C 语言版）》§2.3 线性表的链式表示和实现
//     （单链表：GetElem / ListInsert / ListDelete / 头插法与尾插法建表）。
//   - 王道《数据结构考研复习指导》第 2 章线性表，2.3 线性表的链式表示
//     （单链表基本操作、带头结点单链表）。
//
// 0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
//   教材伪码为 1-based 下标（GetElem(L, i, &e) 的 i 从 1 起；ListInsert
//   先定位「第 i-1 个结点」），本库公开方法一律 0-based：合法读/写/删
//   下标为 [0, size-1]，合法插入下标为 [0, size]（i==0 头插、i==size 尾插）。
//   本实现定位统一改为「找下标 i 的前驱，从哑头沿 next 走 i 步」——与教材
//   「先找第 i-1 个结点」在 0-based 下等价。使用教材例题时下标须整体减一。
//
// 哑头结点说明（与教材写法的差异，契约 §1：带头结点是实现细节，不外泄）：
//   本实现采用带头结点（dummy head）单链表：head_ 指向一个不存数据的哑结点，
//   第一个有效元素在哑结点之后。教材（严蔚敏 §2.3 ListInsert）在 i==1（首位置）
//   需要特判改头指针；哑头使插入/删除永远只改「前驱的 next」，i==0 与
//   中间位置统一处理、无特判——这是教学中更不易出错的写法。王道 2.3
//   亦以带头结点单链表为标准讨论对象。对外可观测的只有下标定位的元素
//   序列（契约 §1），结点/指针/哑头均不外泄。哑结点的 data 字段仅因
//   C++ 结点结构统一而存在，永远不被读写（不构成可观测状态）。
//
// 复杂度表（与契约 §4 逐条一致；链式定位靠遍历）：
//   | 方法       | best | avg  | worst | space | 备注                                          |
//   |------------|------|------|-------|-------|-----------------------------------------------|
//   | get_at     | O(1) | O(n) | O(n)  | O(1)  | 定位沿 next 遍历（i==0 为 best）              |
//   | set_at     | O(1) | O(n) | O(n)  | O(1)  | 定位 O(n) 后原位改写                          |
//   | insert_at  | O(1) | O(n) | O(n)  | O(1)  | 定位 O(n) + 改链 O(1)；i==0 头插为 best       |
//   | remove_at  | O(1) | O(n) | O(n)  | O(1)  | 定位 O(n) + 改链 O(1)；哑头免 i==0 特判       |
//   | append     | O(1) | O(1) | O(1)  | O(1)  | 尾指针缓存 tail_ 直达尾（实现细节，契约 §4 #5 注） |
//   | size       | O(1) | O(1) | O(1)  | O(1)  | 维护 size_ 字段（契约要求 O(1)）              |
//   | empty      | O(1) | O(1) | O(1)  | O(1)  |                                               |
//   | clear      | O(n) | O(n) | O(n)  | O(1)  | 逐结点释放（链头断开即整链析构）              |
//   | contains   | O(1) | O(n) | O(n)  | O(1)  | 沿链顺序比较（LocateElem 谓词化）             |
//
// 内存管理（开发文档 §5.5.2 C++ 分则：禁裸 new/delete）：
//   结点一律由 std::unique_ptr<Node> 持有所有权（std::make_unique 创建）；
//   改接链时用 std::move 转移结点所有权（两步转移写法见 insert_at / remove_at
//   的教学注释）。拷贝为逐结点深拷贝（契约 §3 C++ 值语义）。
//
// 契约：spec/containers/linklist.md @ spec_version 1（SPEC_ID 见类内常量）。

#pragma once

#include <cstddef>    // std::size_t
#include <memory>     // std::unique_ptr / std::make_unique
#include <stdexcept>  // std::out_of_range / std::invalid_argument（errors.json 映射）
#include <utility>    // std::move

namespace ds {

// 教学实现：行为全部对契约 linklist.md §4 九方法；错误码见 spec/errors.json。
// 状态不变量（契约 §2）在本类的对应物：
//   1. size() == size_（维护字段数，契约 §4 #6 要求 size() O(1)）；
//   2. 元素的逻辑下标 == 沿哑头 next 顺序枚举的次序（prev_node 定位保证，契约 §5）；
//   3. empty() == (size() == 0)；空表无任何有效下标；
//   4. 抛错路径不改任何状态（fail before mutate，各方法先检查后变更）。
template <typename T> class LinkList {
public:
  // 与测试矩阵 spec/tests/linklist.json 头部 spec_version 对账（开发文档 §3.4）。
  static constexpr const char* SPEC_ID = "dslib.linklist@1";

  // 构造空链表（契约 §3：默认值语义；哑头结点就位，尾指针指向哑头）。
  LinkList() : head_(std::make_unique<Node>()), tail_(head_.get()), size_(0) {}

  // 拷贝构造：逐结点深拷贝（契约 §3 C++：值语义，非指针共享）。
  LinkList(const LinkList& other)
      : head_(std::make_unique<Node>()), tail_(head_.get()), size_(0) {
    copy_from(other);
  }

  // 拷贝赋值：逐结点深拷贝（先 clear 再逐结点复制，教学可读优先）。
  LinkList& operator=(const LinkList& other) {
    if (this != &other) {
      clear();
      copy_from(other);
    }
    return *this;
  }

  // 只读返回下标 i 的元素，不改状态。O(1)/O(n)/O(n)。
  // 前置条件：i ∈ [0, size-1]；i > size-1 抛 std::out_of_range（dslib.BOUNDS）、
  // i < 0 抛 std::invalid_argument（dslib.INVALID），消息含对应错误码字符串。
  const T& get_at(int i) const {
    check_read_index(i);
    return prev_node(static_cast<std::size_t>(i))->next->data;
  }

  // 下标 i 的元素替换为 e，size 不变。定位 O(n) 后原位改写。
  // 前置条件与错误行为同 get_at；先检查后改写（fail before mutate）。
  void set_at(int i, const T& e) {
    check_read_index(i);
    prev_node(static_cast<std::size_t>(i))->next->data = e;
  }

  // 插入：e 成为新下标 i 的元素，原 i 及其后元素右移（链上即改接指针），size 增 1。
  // 定位 O(n) + 改链 O(1)；i == 0 头插为 best（前驱=哑头，无需遍历）。
  // 前置条件：i ∈ [0, size]（含两端：i==0 头插、i==size 尾插，与 append 等价）；
  // i > size 抛 BOUNDS、i < 0 抛 INVALID；先检查后变更。
  void insert_at(int i, const T& e) {
    check_insert_index(i);
    Node* prev = prev_node(static_cast<std::size_t>(i));
    // unique_ptr 所有权转移写法（教学要点，开发文档 §5.5.2：禁裸 new/delete）：
    //   结点只能整体 move、不能拷贝。两步——
    //   1) 新结点的 next 用 std::move「接管」prev 原后继的所有权；
    //   2) prev->next 再用 std::move「接管」新结点。
    //   两步 move 后所有权链闭合：无裸 new/delete，无悬垂（prev 自身只被
    //   只读使用，其 next 的旧所有权已被第 1 步安全转移）。
    std::unique_ptr<Node> fresh = std::make_unique<Node>(e);
    fresh->next = std::move(prev->next);
    prev->next = std::move(fresh);
    if (prev == tail_) {
      tail_ = prev->next.get();  // 插在尾部（i==size）：尾指针缓存后移
    }
    ++size_;
  }

  // 删除：移除下标 i 的元素并「返回被移除元素」，其后元素左移（改接指针），size 减 1。
  // 定位 O(n) + 改链 O(1)；哑头保证 i==0 无需特判。
  // 前置条件：i ∈ [0, size-1]；越界（含空表任何 i）抛 BOUNDS、i < 0 抛 INVALID；
  // 先检查后变更（fail before mutate）。
  T remove_at(int i) {
    check_read_index(i);
    Node* prev = prev_node(static_cast<std::size_t>(i));  // 待删结点的前驱
    Node* target = prev->next.get();  // 待删结点（check 已保证存在）
    T e = target->data;  // 先取出元素（元素在结点析构前离开链表）
    // 摘链（unique_ptr 所有权转移，开发文档 §5.5.3 对照一的好例写法）：
    //   先整体接管待删结点所有权（防提前析构出悬垂），再把其后继的所有权
    //   接回前驱；removed 离开作用域时自动析构被删结点（RAII，无裸 delete）。
    std::unique_ptr<Node> removed = std::move(prev->next);
    prev->next = std::move(removed->next);
    if (tail_ == target) {         // 删的是尾元素（对比指针，不比较元素值）
      tail_ = prev;                 // 尾指针缓存回退到前驱（删空时 prev==哑头，自愈）
    }
    --size_;
    return e;
  }

  // 追加：e 成为新的尾部元素，size 增 1。O(1)：尾指针缓存 tail_ 直达尾结点
  // （尾指针缓存是实现细节不外泄，契约 §4 #5 注）。
  // 前置条件：无；错误行为：无（链式无容量概念，契约 §3）。
  // 与 insert_at(size(), e) 语义等价（契约 §4 补充约定）。
  void append(const T& e) {
    // 空表时 tail_ == 哑头（构造/clear 保证），空/非空统一为「插在 tail_ 之后」。
    tail_->next = std::make_unique<Node>(e);
    tail_ = tail_->next.get();
    ++size_;
  }

  // 元素个数。O(1)。只读观测，noexcept（契约 §2 不变量 1 的直接对应物）。
  std::size_t size() const noexcept { return size_; }

  // 空返回真，否则假。O(1)。只读观测，noexcept（契约 §2 不变量 3）。
  bool empty() const noexcept { return size_ == 0; }

  // 清空全部元素，size == 0。O(n)：逐结点释放（哑头断链，整链随 unique_ptr
  // 析构自动释放）；尾指针缓存同步回退到哑头（不变量：空表时 tail_ 指哑头）。
  void clear() {
    head_->next = nullptr;  // 断链：后继链所有权整条移交给空指针，旧链整体析构
    tail_ = head_.get();
    size_ = 0;
  }

  // 按值查找（LocateElem 的谓词化）：序列中存在等于 e 的元素返回真，否则假。
  // O(1)/O(n)/O(n)：沿链顺序比较；空表恒 false，不抛错。
  bool contains(const T& e) const {
    for (Node* cur = head_->next.get(); cur != nullptr; cur = cur->next.get()) {
      if (cur->data == e) {
        return true;
      }
    }
    return false;
  }

private:
  // 链结点：data 存元素，next 持有后继结点所有权（RAII，禁裸 new/delete）。
  // 默认构造仅供哑头使用（哑头不存数据，data 字段永远不被读写）。
  struct Node {
    T data;
    std::unique_ptr<Node> next;
    Node() = default;  // 哑头结点：默认构造（T 须可默认构造——仅哑头一个结点的代价）
    explicit Node(const T& e) : data(e), next(nullptr) {}
  };

  // 定位辅助：返回「下标 i 元素的前驱」（哑头吸收 i==0 特判的关键）。
  // 循环不变量：走 k 步后 prev 指向下标 k-1 的结点（k==0 时即哑头），
  // 故走 i 步后 prev->next 即下标 i 的结点。仅供内部定位使用
  // （合法性已由调用方的 check_* 保证）。
  Node* prev_node(std::size_t i) const {
    Node* prev = head_.get();
    for (std::size_t k = 0; k < i; ++k) {
      prev = prev->next.get();
    }
    return prev;
  }

  // 读/写/删类合法下标 [0, size-1] 的统一前置检查（fail before mutate 的入口）。
  // 越界（i > size-1，含空表任何 i）→ BOUNDS（std::out_of_range）；
  // 负参数 → INVALID（std::invalid_argument）；消息含 "dslib.<CODE>"（errors.json）。
  void check_read_index(int i) const {
    if (i < 0) {
      throw std::invalid_argument("dslib.INVALID: negative index in LinkList");
    }
    if (i >= static_cast<int>(size_)) {
      throw std::out_of_range("dslib.BOUNDS: index out of range in LinkList");
    }
  }

  // 插入类合法下标 [0, size] 的统一前置检查（i == size 合法：尾插）。
  void check_insert_index(int i) const {
    if (i < 0) {
      throw std::invalid_argument("dslib.INVALID: negative index in LinkList");
    }
    if (i > static_cast<int>(size_)) {
      throw std::out_of_range("dslib.BOUNDS: index out of range in LinkList");
    }
  }

  // 深拷贝辅助（拷贝构造/拷贝赋值共用）：逐结点复制 other 的元素序列。
  // 尾指针缓存使逐结点拷贝为 O(1) 追加，总代价 O(n)。
  void copy_from(const LinkList& other) {
    for (Node* cur = other.head_->next.get(); cur != nullptr; cur = cur->next.get()) {
      append(cur->data);
    }
  }

  // 哑头结点：不存数据，next 持有首元结点所有权；空表时 next == nullptr。
  std::unique_ptr<Node> head_;
  // 尾指针缓存（实现细节，不外泄）：指向最后一个有效结点；空表时指向哑头。
  Node* tail_ = nullptr;
  // 实际元素个数（契约 §2 不变量 1 的 size_ 字段对应物）。
  std::size_t size_ = 0;
};

}  // namespace ds
