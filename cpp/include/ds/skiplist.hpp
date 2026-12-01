// ds::SkipList<T> — 跳表（Skip List，概率性多层索引有序链表），dslib 五语言
// 参考实现之 C++ 版。
//
// 教材对应（契约 spec/containers/skiplist.md §1）：
//   - 严蔚敏《数据结构（C 语言版）》不覆盖跳表（严著动态查找表 §9.2 以
//     二叉排序树/B 树为主）——本结构以王道/教材外补充为核准口径。
//   - 王道《数据结构考研复习指导》（2026 版）跳表属教材外补充（王道查找
//     章第 7 章以散列表为结尾，跳表未进入正文）。408 考纲对跳表无要求，
//     本结构属 M5 教材外补充定位。
//
// 0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
//   跳表无下标公开操作（键值下降式导航，无下标语义）；教材伪码的 1-based
//   下标约定对本类无对应物，故本类不涉及下标换算。
//
// 与教材实现的差异（教学论证）：
//   - 跳表是平衡树的概率替代方案（无需旋转，实现简洁）。底层 L0 为完整
//     有序链表，L1..Lmax 为稀疏索引层（每层约一半结点向上提升），查找时
//     从最高层下降、逐层缩小范围。
//   - insert 语义（契约 §1）：insert(e) = 在底层链表正确有序位置插入 e，
//     按概率（p = 1/2 抛硬币）决定提升层数；键已存在抛 KEY_EXISTS
//     （fail before mutate）。与 bst 的有序插入 + 旋转平衡不同，跳表靠
//     概率（随机层数）平衡。
//   - find 返回找到的键本身（契约 §1）：与 bst key-only 口径一致。
//   - min/max（契约 §1.5 有序结构栏）：min = 底层链表最左结点，max = 最右。
//   - assert_items 快照口径（契约 §5）：升序（底层有序链表顺序）。跳表的
//     有序性是确定性的（不依赖概率层数——层数只影响查找效率，不影响底层
//     链表的有序顺序）。概率层数的跨语言不一致问题不影响 assert_items
//     （底层链表有序序列唯一确定）。
//   - 存储载体：多层链表，每结点含 forward 指针数组（各层前进指针）。
//     头结点（head_）含所有层的 forward 指针，指向各层第一个结点。
//   - 随机层数生成：用 std::mt19937 + p=1/2 抛硬币。跨语言随机数序列不同
//     → 树形/多层结构快照跨语言不一致——但 assert_items 升序快照不依赖
//     索引层结构，跨语言一致。
//   - floor / ceil / range_query 虽在词表 §1.5 但本版契约未定义——禁止实现
//     （首版一致优先，契约 §1 裁剪、§6 登记待回补）。
//
// 复杂度表（与契约 §4 逐条一致）：
//   | 方法     | best | avg    | worst | space  | 备注                             |
//   |----------|------|--------|-------|--------|----------------------------------|
//   | insert   | O(1) | O(logn)| O(n)  | O(logn)| 概率平衡；最坏退化至单层链表     |
//   | erase    | O(1) | O(logn)| O(n)  | O(1)   | 从最高层下降定位，逐层摘除       |
//   | find     | O(1) | O(logn)| O(n)  | O(1)   | 从最高层下降查找                 |
//   | contains | O(1) | O(logn)| O(n)  | O(1)   | 与 find 同路径，出口换谓词       |
//   | min      | O(1) | O(1)   | O(1)  | O(1)   | 头结点后继直接访问               |
//   | max      | O(1) | O(logn)| O(n)  | O(1)   | 从最高层下降至尾                 |
//   | size     | O(1) | O(1)   | O(1)  | O(1)   | 维护 size_ 字段                  |
//   | empty    | O(1) | O(1)   | O(1)  | O(1)   |                                  |
//   | clear    | O(1) | O(n)   | O(n)  | O(1)   | 多层链表逐结点释放               |
//
// assert_items 快照口径（契约 §5）：升序（底层有序链表顺序）。快照不进实现
// 公开 API（00-naming §1.6），由 runner 层观测。
//
// 契约：spec/containers/skiplist.md @ spec_version 1（SPEC_ID 见类内常量）。

#pragma once

#include <cstddef>    // std::size_t
#include <random>     // std::mt19937 / std::bernoulli_distribution（概率层数）
#include <stdexcept>  // std::invalid_argument / std::out_of_range（errors.json 映射）
#include <utility>    // std::move
#include <vector>     // std::vector（forward 指针数组 + snapshot_items 载体）

namespace ds {

// 教学实现：行为全部对契约 skiplist.md §4 九方法；错误码见 spec/errors.json。
// 状态不变量（契约 §2）在本类的对应物：
//   1. 有序性不变量：底层链表 L0 的结点按键值严格递增排列（严格不等）；
//      assert_items 快照为严格递增序列；
//   2. 键唯一性（由严格不等保证）：不存在重复键；insert 对已存在键抛
//      KEY_EXISTS（fail before mutate）；
//   3. 索引层不变量：每层索引 Lk 的结点是 L(k-1) 层结点的子集，按键值升序
//      排列；索引层结构依赖随机数（概率性提升），跨语言不一致——但底层 L0
//      链表有序序列唯一确定（不依赖索引层），assert_items 跨语言一致；
//   4. size() == size_ == 底层链表 L0 的结点个数 == 键个数；
//   5. empty() == (size() == 0)；空跳表 erase/find 抛 NOT_FOUND、min/max 抛
//      EMPTY；contains 空跳表恒 false（不抛错）；
//   6. 抛错路径不改任何状态（fail before mutate）。
template <typename T> class SkipList {
public:
  // 与测试矩阵 spec/tests/skiplist.json 头部 spec_version 对账（开发文档 §3.4）。
  static constexpr const char* SPEC_ID = "dslib.skiplist@1";

  // 构造空跳表（契约 §3：仅头结点 + 空底层链表）。
  SkipList() : head_(std::make_unique<Node>(T{}, kMaxLevel)) {
    // head_ 的 forward 数组全 nullptr（空跳表）
  }

  // 拷贝构造：递归深拷贝（逐结点复制，复制后两跳表无共享结点；拷贝层数
  // 与原一致——不重新掷随机数，契约 §3 C++ 条目）。
  SkipList(const SkipList& other)
      : head_(std::make_unique<Node>(T{}, kMaxLevel)),
        size_(other.size_),
        max_level_(other.max_level_) {
    copy_list(*other.head_);
  }

  // 拷贝赋值：先 clear 释放旧链表结点（裸指针管理——unique_ptr 只释放头结点
  // 哨兵，不级联释放 forward 链的结点），再拷贝构造临时对象并转移所有权。
  SkipList& operator=(const SkipList& other) {
    if (this != &other) {
      clear();  // 释放旧链表全部结点（裸指针 forward 链，不能靠 unique_ptr 析构）
      SkipList tmp(other);
      head_ = std::move(tmp.head_);
      size_ = tmp.size_;
      max_level_ = tmp.max_level_;
    }
    return *this;
  }

  // 插入键 e：在底层链表正确有序位置插入，按概率决定提升层数。size 增 1。
  // O(1)/O(log n)/O(n)。前置条件：e 不与已有键重复；已存在抛
  // std::invalid_argument，消息含 "dslib.KEY_EXISTS"（fail before mutate）。
  void insert(const T& e) {
    // update[i] = 插入位置在第 i 层的前驱结点（从最高层下降定位）
    std::vector<Node*> update(kMaxLevel, nullptr);
    Node* cur = head_.get();
    // 从最高层下降定位插入位置
    for (int i = static_cast<int>(max_level_) - 1; i >= 0; --i) {
      while (cur->forward[i] != nullptr && cur->forward[i]->key < e) {
        cur = cur->forward[i];
      }
      update[static_cast<std::size_t>(i)] = cur;
    }
    // 检查键是否已存在（fail before mutate：检查在变更前）
    Node* next = cur->forward[0];
    if (next != nullptr && next->key == e) {
      throw std::invalid_argument("dslib.KEY_EXISTS: insert: key already exists in SkipList");
    }
    // 决定新结点的层数（p = 1/2 抛硬币）
    std::size_t level = random_level();
    if (level > max_level_) {
      // 新层的前驱补为 head_
      for (std::size_t i = max_level_; i < level; ++i) {
        update[i] = head_.get();
      }
      max_level_ = level;
    }
    // 创建新结点并插入各层链表。
    // 所有权策略（与 Node 定义注释一致）：forward 为裸指针数组，底层链表
    // forward[0] 形成主链（insert 分配、erase/clear 释放），索引层
    // forward[1..] 为观测指针。new_node 释放 unique_ptr 所有权后，结点
    // 由 update[0]->forward[0] 指向它的主链管理（无 unique_ptr 链式持有，
    // 析构靠 clear() 手动释放——与 bst 的 unique_ptr 链不同但行为契约一致）。
    auto new_node = std::make_unique<Node>(e, level);
    Node* raw = new_node.get();
    for (std::size_t i = 0; i < level; ++i) {
      new_node->forward[i] = update[i]->forward[i];
      update[i]->forward[i] = raw;
    }
    new_node.release();  // 所有权转移至链表（裸指针主链管理）
    ++size_;
  }

  // 按键删除：从最高层下降定位，逐层摘除。size 减 1。O(1)/O(log n)/O(n)。
  // 前置条件：跳表非空且存在键 e；否则抛 std::out_of_range，消息含
  // "dslib.NOT_FOUND"；fail before mutate。
  void erase(const T& e) {
    std::vector<Node*> update(kMaxLevel, nullptr);
    Node* cur = head_.get();
    for (int i = static_cast<int>(max_level_) - 1; i >= 0; --i) {
      while (cur->forward[i] != nullptr && cur->forward[i]->key < e) {
        cur = cur->forward[i];
      }
      update[static_cast<std::size_t>(i)] = cur;
    }
    Node* target = cur->forward[0];
    if (target == nullptr || target->key != e) {
      throw std::out_of_range("dslib.NOT_FOUND: erase: key not found in SkipList");
    }
    // 逐层摘除（update[i]->forward[i] == target 的层）
    for (std::size_t i = 0; i < target->level; ++i) {
      if (update[i]->forward[i] == target) {
        update[i]->forward[i] = target->forward[i];
      }
    }
    // 释放结点（底层链表所有权由 head_ 链持有）
    delete target;  // 裸指针管理（见 Node 定义注释）
    --size_;
    // 更新 max_level_（如果最高层变空）
    while (max_level_ > 1 && head_->forward[max_level_ - 1] == nullptr) {
      --max_level_;
    }
  }

  // 只读返回被找到的键本身：从最高层下降查找 e，命中则返回 e。O(1)/O(log n)/O(n)。
  // 不改状态。前置条件：跳表非空且存在键 e；否则抛 std::out_of_range，消息含
  // "dslib.NOT_FOUND"。
  T find(const T& e) const {
    const Node* cur = head_.get();
    for (int i = static_cast<int>(max_level_) - 1; i >= 0; --i) {
      while (cur->forward[i] != nullptr && cur->forward[i]->key < e) {
        cur = cur->forward[i];
      }
    }
    const Node* found = cur->forward[0];
    if (found != nullptr && found->key == e) {
      return found->key;  // key-only：返回键本身（契约 §4 #3）
    }
    throw std::out_of_range("dslib.NOT_FOUND: find: key not found in SkipList");
  }

  // 谓词：存在键 e 返回真，否则假；空跳表恒假，不抛错。O(1)/O(log n)/O(n)。
  bool contains(const T& e) const noexcept {
    const Node* cur = head_.get();
    for (int i = static_cast<int>(max_level_) - 1; i >= 0; --i) {
      while (cur->forward[i] != nullptr && cur->forward[i]->key < e) {
        cur = cur->forward[i];
      }
    }
    const Node* found = cur->forward[0];
    return found != nullptr && found->key == e;
  }

  // 只读返回最小键：底层链表头结点的后继（最左结点）。O(1)。
  // 前置条件：跳表非空；空跳表抛 std::out_of_range，消息含 "dslib.EMPTY"。
  T min() const {
    if (size_ == 0) {
      throw std::out_of_range("dslib.EMPTY: min from empty SkipList");
    }
    return head_->forward[0]->key;
  }

  // 只读返回最大键：底层链表尾结点（最右结点）。从最高层下降至尾。
  // O(1)/O(log n)/O(n)。前置条件：跳表非空；空跳表抛 std::out_of_range，
  // 消息含 "dslib.EMPTY"。
  T max() const {
    if (size_ == 0) {
      throw std::out_of_range("dslib.EMPTY: max from empty SkipList");
    }
    const Node* cur = head_.get();
    for (int i = static_cast<int>(max_level_) - 1; i >= 0; --i) {
      while (cur->forward[i] != nullptr) {
        cur = cur->forward[i];
      }
    }
    return cur->key;
  }

  // 键个数。O(1)。只读观测，noexcept（契约 §2 不变量 4）。
  std::size_t size() const noexcept { return size_; }

  // 空返回真，否则假。O(1)。只读观测，noexcept（契约 §2 不变量 5）。
  bool empty() const noexcept { return size_ == 0; }

  // 清空全部结点，size == 0。O(n)：逐结点释放底层链表。
  // head_ 可能在移动赋值后被置空（moved-from 状态），此时 clear 为空操作。
  void clear() {
    if (head_) {
      Node* cur = head_->forward[0];
      while (cur != nullptr) {
        Node* next = cur->forward[0];
        delete cur;
        cur = next;
      }
      for (std::size_t i = 0; i < kMaxLevel; ++i) {
        head_->forward[i] = nullptr;
      }
    }
    max_level_ = 1;
    size_ = 0;
  }

  // ---- runner 层快照观测通道（不进公开 API，00-naming §1.6）----
  // assert_items 快照口径（契约 §5）：升序（底层有序链表顺序）。
  // 底层链表 forward[0] 天然按键值严格递增。
  std::vector<T> snapshot_items() const {
    std::vector<T> items;
    const Node* cur = head_->forward[0];
    while (cur != nullptr) {
      items.push_back(cur->key);
      cur = cur->forward[0];
    }
    return items;
  }

  ~SkipList() { clear(); }

private:
  // 最大允许层数（教学规模：16 层足以演示概率索引结构）。
  static constexpr std::size_t kMaxLevel = 16;

  // 跳表结点：key 存键，forward 为各层前进指针数组（裸指针）。
  // 所有权管理：底层链表 forward[0] 的裸指针由跳表手动管理（insert 分配、
  // erase/clear 释放）。索引层 forward[1..] 为观测指针（不持有所有权）。
  // 裸指针选择理由：跳表结点的多层 forward 指针无法用 unique_ptr 数组
  // 简洁表达（各层 forward 指向不同结点，非父子所有权关系）；RAII 退化为
  // 析构函数 clear() 释放——与 bst 的 unique_ptr 链式所有权不同，但
  // 行为契约一致（无内存泄漏）。
  struct Node {
    T key;
    std::vector<Node*> forward;  // 各层前进指针（level = forward.size()）
    std::size_t level;
    explicit Node(const T& k, std::size_t lvl)
        : key(k), forward(lvl, nullptr), level(lvl) {}
  };

  // 头结点（哨兵，forward 数组覆盖全部层，指向各层第一个结点）。
  std::unique_ptr<Node> head_;
  // 键个数（O(1) 观测的计数，契约 §2 不变量 4）。
  std::size_t size_ = 0;
  // 当前最高层（动态调整，insert 时可能增高，erase 时可能降低）。
  std::size_t max_level_ = 1;

  // 概率层数生成：p = 1/2 抛硬币，最高 kMaxLevel 层。
  // 使用静态局部 mt19937——每次 insert 调用，跨运行不一致但 assert_items
  // 不依赖随机数（底层链表有序序列唯一确定，契约 §5）。
  std::size_t random_level() {
    static std::mt19937 rng{std::random_device{}()};
    std::bernoulli_distribution coin(0.5);
    std::size_t level = 1;
    while (level < kMaxLevel && coin(rng)) {
      ++level;
    }
    return level;
  }

  // 拷贝辅助：逐结点复制底层链表 + 重建索引层（拷贝层数与原一致）。
  // 实现策略：先复制底层链表，再为每个结点按原层数重建索引指针。
  void copy_list(const Node& src_head) {
    // 收集原跳表的底层结点（key + level）
    struct NodeInfo {
      T key;
      std::size_t level;
    };
    std::vector<NodeInfo> nodes;
    const Node* src = src_head.forward[0];
    while (src != nullptr) {
      nodes.push_back({src->key, src->level});
      src = src->forward[0];
    }
    if (nodes.empty()) {
      return;
    }
    // 创建底层链表结点
    std::vector<Node*> created;
    created.reserve(nodes.size());
    for (const auto& info : nodes) {
      Node* n = new Node(info.key, info.level);
      created.push_back(n);
    }
    // 逐层链接（从最高层到底层）
    for (std::size_t lvl = 0; lvl < max_level_; ++lvl) {
      Node* prev = head_.get();
      for (std::size_t i = 0; i < created.size(); ++i) {
        if (created[i]->level > lvl) {
          prev->forward[lvl] = created[i];
          prev = created[i];
        }
      }
    }
  }
};

}  // namespace ds
