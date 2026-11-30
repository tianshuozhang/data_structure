// ds::GList — 广义表（递归定义的容器：元素为原子或子表），dslib 五语言
// 参考实现之 C++ 版。
//
// 教材对应（契约 spec/containers/glist.md §1）：
//   - 严蔚敏《数据结构（C 语言版）》§5.4 广义表的定义（LS = (a1, …, an)，
//     表头/表尾/长度/深度）、§5.5 广义表的存储表示（头尾链表/扩展线性链表）。
//   - 王道《数据结构考研复习指导》（2026 版）第 5 章数组和广义表：5.3 广义表
//     （5.3.1 广义表的类型定义、5.3.2 广义表的链式表示及操作实现）。
//
// 0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
//   教材伪码为 1-based 下标（第 i 个元素记 GetTail^{i-1}(LS) 的表头），
//   本库公开方法一律 0-based：合法读/写/删下标为 [0, size-1]，合法插入下标
//   为 [0, size]（i==0 头插、i==size 尾插）。使用教材例题时下标须整体减一。
//
// 递归结构的表示（任务单 DOD #5 自选项）：
//   每个顶层元素用「tag + 成员」的朴素 tagged struct（GListNode）：
//   is_atom 为真时有效成员是 atom（整数原子）；为假时有效成员是 sub
//   （子表：结点数组的共享指针 + 长度）。选「tag + 成员」而不用 std::variant
//   版本：与 runner 的 json::Value 同一教学取向（可读性优先，两个有效成员
//   并排陈列比 variant 的类型代数更接近教材「原子结点/表结点」的图示）。
//
// C++ 端「元素值」的承载（契约 §4 签名「T get_at(int i)」，T = 原子或子表
// 对象——C++ 无和类型语法的直接对应，故元素值用 struct GListElement 承载：
// is_atom 为真时 atom 字段有效，为假时 sub（结点数组的 const 共享视图）有效。
// 「子表对象可继续调用 glist 方法」由类外的值转换原语承担（见文件尾）：
//   atom_element(int)          —— 原子值 → 元素（测试/工厂造原子参数）；
//   to_glist_element(GList)    —— 表 → 子表元素（作为元素插入，按值拷贝）；
//   to_glist(GListElement)     —— 元素 → glist（原子元素 → 仅含该原子的表；
//                                  子表元素 → 该子表的独立深拷贝表）。
// 这三个是自由函数而非成员方法：00-naming 词表封闭的是「容器操作方法名」
// （get_at/…/clear 九方法），「值 ↔ 元素」的类型转换不是对表的操作、无
// 下标/元素语义，不构成契约外方法（教学注释明示此口径）。
//
// 裁剪决策注记（契约 §1「词表缺口与裁剪决策」）：
//   - 顶层按「元素类型为『原子或子表对象』的线性表」处理：get_at(i) 读
//     第 i 个顶层元素；size 即顶层长度（教材「表长」n：只数顶层元素个数，
//     不递归展开——原子计 1、子表整体计 1）；
//   - 表头 GetHead / 表尾 GetTail、深度 depth、递归遍历 traverse、结构相等
//     等方法名均不在 00-naming 词表内，一律不自创，待词表扩展提案（契约 §6）；
//   - contains 只对顶层元素且只对原子生效（子表对象不参与相等比较，
//     恒返回 false——谓词只回答「顶层中是否存在该原子值」，契约 §4 #6）；
//   - 本版原子值域为整数（FORMAT.md §2 白名单；测试矩阵 ops 的元素参数
//     仅允许整数原子，契约 §4 补充约定）。
//   - 矩阵级对账路径：本版矩阵只覆盖纯原子顶层（子表观测属 runner 深度观测
//     扩展后的增强项，契约 §7）；子表的教学演示走单元测试内的嵌套构造
//     （见 glist_test.cpp 的嵌套 case）。
//
// 复杂度表（与契约 §4 逐条一致；n = 顶层长度，m = 涉及子表的结点总数，
// d = 嵌套深度——m/d 相关代价按契约 §4「如实注明」口径另计）：
//   | 方法       | best | avg  | worst | space | 备注                                    |
//   |------------|------|------|-------|-------|-----------------------------------------|
//   | get_at     | O(1) | O(1) | O(1)  | O(1)  | 子表分支返回 const 共享视图（不拷贝）    |
//   | set_at     | O(1) | O(1) | O(1)  | O(1)  | 拷入子表结点深拷贝 O(m) 另计             |
//   | insert_at  | O(1) | O(n) | O(n)  | O(1)  | 移动 size-i 个结点；子表拷入 O(m) 另计   |
//   | remove_at  | O(1) | O(n) | O(n)  | O(1)  | 移动 size-1-i 个结点；被移除子表按值    |
//   |            |      |      |       |       | 深拷贝返回 O(m) 另计                    |
//   | append     | O(1) | O(1) | O(n)  | O(1)  | best/avg 按均摊（倍增扩容摊薄）；子表    |
//   |            |      |      |       |       | 拷入 O(m) 与顶层长度无关，另计           |
//   | contains   | O(1) | O(n) | O(n)  | O(1)  | 顺序扫描（只比较原子，跳过子表项）      |
//   | size       | O(1) | O(1) | O(1)  | O(1)  | 顶层长度（不递归展开）                  |
//   | empty      | O(1) | O(1) | O(1)  | O(1)  |                                         |
//   | clear      | O(1) | O(n) | O(n)  | O(d)  | 递归释放深度 O(d) 的栈空间；载体按结点  |
//   |            |      |      |       |       | 数组整体释放                            |
//
// 契约：spec/containers/glist.md @ spec_version 1（SPEC_ID 见类内常量）。

#pragma once

#include <cstddef>    // std::size_t
#include <memory>     // std::shared_ptr（结点数组载体）
#include <stdexcept>  // std::out_of_range / std::invalid_argument（errors.json 映射）

namespace ds {

class GList;  // 前向声明（GListNode 的子表数组指回本类表示；值转换原语引用）

// 广义表元素结点（教材 §5.5 头尾链表/扩展线性链表的一维数组化对应物）：
// 每个结点或为原子（is_atom == true，有效成员 atom），或为子表
//（is_atom == false，有效成员 sub：结点数组 + 数组长度 sub_len）。
// 「tag + 成员」而非 std::variant：见文件头表示取舍注记。
struct GListNode {
  bool is_atom = true;   // 原子/子表判别 tag（教材的 tag 域）
  int atom = 0;          // is_atom == true 时的原子值（本版整数，契约 §1 值域）
  // is_atom == false 时的子表结点数组（长度 sub_len）。shared_ptr 数组使
  // 递归结构的值语义可实现为「拷贝 = 逐结点新分配」（见 GList::copy_subtree），
  // 且空子表 (()) 不需特例（sub 可为 nullptr + sub_len == 0）。
  std::shared_ptr<GListNode[]> sub;
  std::size_t sub_len = 0;
};

// 「元素值」的公开承载（契约 §4 签名 T 的 C++ 对应物，见文件头承载注记）：
// get_at / remove_at 的返回值、set_at / insert_at / append / contains 的
// 元素参数均用它。原子形态：is_atom == true 且 atom 有效；子表形态：
// is_atom == false 且 sub（结点数组的 const 共享视图）+ sub_len 有效。
struct GListElement {
  bool is_atom = true;  // 原子/子表判别（与 GListNode::is_atom 同义）
  int atom = 0;         // 原子形态的有效成员
  // 子表形态的有效成员：指向结点数组的 const 共享视图（get_at 返回的视图
  // 与在表内的结点共享存储但外部不可变——「只读返回，不改状态」的类型级
  // 保证；作为参数传入时实现按值深拷贝入表，见 node_from）。
  std::shared_ptr<const GListNode[]> sub;
  std::size_t sub_len = 0;  // 子表形态的结点个数（原子形态恒 0）
};

// 广义表（教学实现：行为全部对契约 glist.md §4 九方法；错误码见
// spec/errors.json）。
//
// 状态不变量（契约 §2）在本类的对应物：
//   1. 递归定义不变量：items_ 中每项或为原子结点，或为子表结点数组，
//      且该子表自身满足全部不变量（递归闭合——由 copy_subtree 逐结点
//      复制时的同一构造规则保证）；
//   2. size() == len_（顶层长度：原子计 1、子表整体计 1，不递归展开——
//      教材「表长」口径，len_ 即直接对应物）；
//   3. 对任意合法 i：get_at(i) 返回第 i 个顶层元素；规范顺序即下标正序（§5）；
//   4. empty() == (size() == 0)（空表 ∅；注意 (()) 的 size() == 1——顶层
//      有 1 个空子表，≠ 空表）；空表 get_at/set_at/remove_at 必抛错，
//      contains 恒 false 不抛错；
//   5. 抛错路径不改任何状态（fail before mutate，先检查后变更）；
//   6. 子表作为元素插入按值拷贝（§3 C++ 条目；node_from 深拷贝保证
//      插入后与原对象独立）。
class GList {
public:
  // 与测试矩阵 spec/tests/glist.json 头部 spec_version 对账（开发文档 §3.4）。
  static constexpr const char* SPEC_ID = "dslib.glist@1";

  // 构造空表（契约 §3：默认值语义；本版不提供带初始元素的构造重载，
  // 顶层元素用 append/insert_at 逐个构建，子表元素先构造子表对象再插入）。
  GList() = default;

  // 拷贝构造：递归深拷贝（原子逐个复制、子表递归复制——copy_subtree
  // 逐结点新分配，复制后两表无共享结点；契约 §3 C++ 条目）。
  GList(const GList& other)
      : items_(copy_subtree(other.items_, other.len_)), len_(other.len_),
        capacity_(other.len_) {}

  // 拷贝赋值：同为递归深拷贝（copy-and-swap：异常安全 + 自赋值正确）。
  GList& operator=(const GList& other) {
    if (this != &other) {
      GList tmp(other);
      swap(tmp);
    }
    return *this;
  }

  // 只读返回第 i 个顶层元素：原子返回原子值（GListElement 原子形态），
  // 子表返回该子表对象（GListElement 子表形态：const 共享视图，经
  // to_glist 可得可继续调用 glist 方法的独立拷贝——契约 §4 #1「子表返回
  // 该子表对象」的 C++ 值语义承载）。O(1)。
  // 前置条件：i ∈ [0, size-1]；i > size-1 抛 std::out_of_range（dslib.BOUNDS）、
  // i < 0 抛 std::invalid_argument（dslib.INVALID），消息含对应错误码字符串。
  GListElement get_at(int i) const {
    check_read_index(i);
    // 结点 → 元素视图（原子拷值；子表共享 const 视图 + 引用计数，O(1)）。
    return element_view(items_[static_cast<std::size_t>(i)]);
  }

  // 下标 i 的顶层元素被 e 替换，size 不变。O(1)（子表结点深拷贝 O(m) 另计）。
  // 前置条件：i ∈ [0, size-1]；e 为原子或子表元素。
  // 下标非法同 get_at（越界 BOUNDS、负数 INVALID）；先检查后变更。
  void set_at(int i, const GListElement& e) {
    check_read_index(i);
    // 新结点：原子/子表取自 e 的对应成员（node_from 深拷贝，无共享结点）。
    items_[static_cast<std::size_t>(i)] = node_from(e);
  }

  // 插入：e 成为新下标 i 的顶层元素，原 [i, size-1] 各右移一位，size 增 1。
  // O(1)/O(n)/O(n)：移动 size-i 个结点（新载体分配 + 逐项搬移；子表结点
  // 深拷贝 O(m) 另计）。i == len_ 时搬移 0 项，即表尾追加（契约 §4 #3）。
  // 前置条件：i ∈ [0, size]（含两端：i==0 头插、i==size 尾插）；
  // i > size 抛 BOUNDS、i < 0 抛 INVALID；先检查后变更（fail before mutate）。
  void insert_at(int i, const GListElement& e) {
    check_insert_index(i);
    const std::size_t pos = static_cast<std::size_t>(i);
    // 教学实现：一次到位分配 size+1 长度的新数组，逐项搬移并把新结点写入
    // 位置 pos。
    std::shared_ptr<GListNode[]> new_items = make_nodes(len_ + 1);
    for (std::size_t k = 0; k < pos; ++k) {
      new_items[k] = items_[k];
    }
    new_items[pos] = node_from(e);
    for (std::size_t k = pos; k < len_; ++k) {
      new_items[k + 1] = items_[k];
    }
    items_.swap(new_items);
    len_ = len_ + 1;
    capacity_ = len_;
  }

  // 删除：移除第 i 个顶层元素并「返回被移除元素」（原子即原子值；子表即
  // 该子表对象——按值深拷贝返回，与原表残余无共享），size 减 1。
  // O(1)/O(n)/O(n)：搬移 size-1-i 个结点（被移除子表深拷贝 O(m) 另计）。
  // 前置条件：i ∈ [0, size-1]；越界（含空表任何 i）抛 BOUNDS、负数抛
  // INVALID；先检查后变更（fail before mutate）。
  GListElement remove_at(int i) {
    check_read_index(i);
    const std::size_t pos = static_cast<std::size_t>(i);
    // 先构造被移除元素的返回值（对子表做深拷贝，返回对象独立于原表后续
    // 状态——fail before mutate 的语义在「被移除元素」上同样成立），
    // 再搬移收缩。
    GListElement removed = element_take(items_[pos]);
    std::shared_ptr<GListNode[]> new_items = make_nodes(len_ - 1);
    for (std::size_t k = 0; k < pos; ++k) {
      new_items[k] = items_[k];
    }
    for (std::size_t k = pos + 1; k < len_; ++k) {
      new_items[k - 1] = items_[k];
    }
    items_.swap(new_items);
    len_ = len_ - 1;
    capacity_ = len_;
    return removed;
  }

  // 追加：e 成为新末尾顶层元素，size 增 1。O(1)/O(1)/O(n)：best/avg 按均摊
  //（倍增扩容策略：容量不足时分配 max(2*cap, 8) 的新数组整体搬移，摊薄为
  // 均摊 O(1)；单次扩容最坏 O(n)；子表结点深拷贝 O(m) 与顶层长度无关、
  // 如实另计——契约 §4 #5）。无错误行为。
  // 与 insert_at(size, e) 语义等价（契约 §4 补充约定）。
  void append(const GListElement& e) {
    if (len_ == capacity_) {
      const std::size_t new_cap = (capacity_ == 0) ? 8 : capacity_ * 2;
      std::shared_ptr<GListNode[]> new_items = make_nodes(new_cap);
      for (std::size_t k = 0; k < len_; ++k) {
        new_items[k] = items_[k];
      }
      items_.swap(new_items);
      capacity_ = new_cap;
    }
    items_[len_++] = node_from(e);
  }

  // 按值查找（只对顶层原子生效）：顶层元素中存在与 e 相等的原子返回真，
  // 否则假。O(1)/O(n)/O(n)：顺序扫描，子表项不参与比较、直接跳过；
  // 空表恒 false，不抛错（契约 §2 #4）。e 为子表形态（is_atom == false）
  // 时恒返回 false——子表对象不参与相等比较（本版不定义结构相等，§1 裁剪；
  // 契约 §4 #6 的子表入参分支）。
  bool contains(const GListElement& e) const {
    if (!e.is_atom) {
      return false;
    }
    for (std::size_t k = 0; k < len_; ++k) {
      const GListNode& node = items_[k];
      if (node.is_atom && node.atom == e.atom) {
        return true;
      }
    }
    return false;
  }

  // 顶层长度（教材「表长」n 口径：原子与子表各计 1，不递归展开——
  // 这是本契约的明确口径，契约 §4 #7）。O(1)。noexcept（§2 #2）。
  std::size_t size() const noexcept { return len_; }

  // 空表返回真，否则假（(()) 不空：顶层有 1 个空子表，契约 §4 #8）。
  // O(1)。noexcept（§2 #4）。
  bool empty() const noexcept { return len_ == 0; }

  // 清空：size == 0，顶层元素全部移除（子表元素整体移除，不递归清空子表
  // 内部——子表结点数组由 shared_ptr 引用计数按归属自然释放，被移除的
  // 子表对象按 §3 语义生死；契约 §4 #9）。O(1)/O(n)：载体按结点释放；
  // 递归释放深度 O(d)（d = 嵌套深度，如实注明）。
  void clear() {
    items_.reset();  // 顶层结点数组释放（嵌套子表随引用计数递归释放）
    capacity_ = 0;
    len_ = 0;
  }

private:
  // 顶层载体：结点数组 + 长度 + 容量（与 GListNode::sub 的子表数组同构）。
  std::shared_ptr<GListNode[]> items_;
  std::size_t len_ = 0;       // 顶层长度（size() 的直接对应物，§2 #2）
  std::size_t capacity_ = 0;  // 已分配容量（append 倍增扩容用；0 = 无分配）

  // 值转换原语的授权（文件头注记的自由函数需要私有构造/拷贝路径；
  // atom_element 无私有访问，不需要授权）。
  friend GListElement to_glist_element(const GList& g);
  friend GList to_glist(const GListElement& e);

  // 结点数组载体的统一构造入口（本文件单一事实源）。
  static std::shared_ptr<GListNode[]> make_nodes(std::size_t n) {
    if (n == 0) {
      return nullptr;  // 空表 / 空子表：不分配
    }
    return std::shared_ptr<GListNode[]>(new GListNode[n]);
  }

  // 读/写/删类合法下标 [0, size-1] 的统一前置检查（fail before mutate 入口）。
  // 越界（i > size-1，含空表任何 i）→ BOUNDS（std::out_of_range）；
  // 负参数 → INVALID（std::invalid_argument）；消息含 "dslib.<CODE>"（errors.json）。
  void check_read_index(int i) const {
    if (i < 0) {
      throw std::invalid_argument("dslib.INVALID: negative index in GList");
    }
    if (i >= static_cast<int>(len_)) {
      throw std::out_of_range("dslib.BOUNDS: index out of range in GList");
    }
  }

  // 插入类合法下标 [0, size] 的统一前置检查（i == size 合法：尾插）。
  void check_insert_index(int i) const {
    if (i < 0) {
      throw std::invalid_argument("dslib.INVALID: negative index in GList");
    }
    if (i > static_cast<int>(len_)) {
      throw std::out_of_range("dslib.BOUNDS: index out of range in GList");
    }
  }

  // 递归深拷贝的核心：把「结点数组 + 长度」表示的表整体复制为无共享结点
  // 的新数组——原子逐项复制，子表递归 copy_subtree（递归深度 = 嵌套深度 d，
  // 栈空间 O(d)，见文件头复杂度表）。
  static std::shared_ptr<GListNode[]> copy_subtree(const std::shared_ptr<GListNode[]>& src,
                                                   std::size_t n) {
    if (n == 0) {
      return nullptr;
    }
    std::shared_ptr<GListNode[]> dst = make_nodes(n);
    for (std::size_t k = 0; k < n; ++k) {
      dst[k] = copy_node(src[k]);
    }
    return dst;
  }

  // 单结点深拷贝：原子直接复制值；子表递归拷贝结点数组（递归闭合——
  // 契约 §2 不变量 1「子表自身满足全部不变量」的构造侧保证）。
  static GListNode copy_node(const GListNode& src) {
    GListNode dst;
    dst.is_atom = src.is_atom;
    dst.atom = src.atom;
    dst.sub_len = src.sub_len;
    if (!src.is_atom && src.sub_len > 0) {
      dst.sub = copy_subtree(src.sub, src.sub_len);
    }
    return dst;
  }

  // 元素（原子或子表）→ 新结点：子表成员按结点深拷贝（无共享，§3 值语义：
  // 「作为元素插入的子表按值拷贝入表，插入后与原对象独立」——即使传入的
  // 元素视图共享着别的存储，入表结点也是独立深拷贝）。
  static GListNode node_from(const GListElement& e) {
    GListNode node;
    node.is_atom = e.is_atom;
    node.atom = e.atom;
    node.sub_len = e.sub_len;
    if (!e.is_atom && e.sub_len > 0) {
      node.sub = copy_subtree_const(e.sub, e.sub_len);
    }
    return node;
  }

  // copy_subtree 的 const 视图重载（元素参数的 sub 是 const 共享视图，
  // 深拷贝语义与非 const 版本相同）。
  static std::shared_ptr<GListNode[]> copy_subtree_const(
      const std::shared_ptr<const GListNode[]>& src, std::size_t n) {
    if (n == 0) {
      return nullptr;
    }
    std::shared_ptr<GListNode[]> dst = make_nodes(n);
    for (std::size_t k = 0; k < n; ++k) {
      dst[k] = copy_node(src[k]);
    }
    return dst;
  }

  // 单结点 → 元素（只读观测视图）：原子拷值；子表共享 const 结点数组
  //（外部不可变，「只读返回，不改状态」的类型级保证）。get_at 用。
  static GListElement element_view(const GListNode& node) {
    GListElement e;
    e.is_atom = node.is_atom;
    e.atom = node.atom;
    e.sub = node.sub;  // const 共享视图（引用计数保活，不改内部）
    e.sub_len = node.sub_len;
    return e;
  }

  // 单结点 → 元素（独立值拷贝）：原子拷值；子表递归深拷贝（返回对象与
  // 原表无共享结点）。remove_at 的返回值用——被移除元素离开原表后仍完整。
  static GListElement element_take(const GListNode& node) {
    GListElement e;
    e.is_atom = node.is_atom;
    e.atom = node.atom;
    e.sub_len = node.sub_len;
    if (!node.is_atom && node.sub_len > 0) {
      e.sub = copy_subtree(node.sub, node.sub_len);
    }
    return e;
  }

  // 内部构造：由「结点数组 + 长度」直接构表（值转换原语 to_glist 的公共
  // 路径；私有——不进入公开 API，公开面只有无参构造，契约 §3）。
  explicit GList(std::shared_ptr<GListNode[]> items, std::size_t len)
      : items_(std::move(items)), len_(len), capacity_(len) {}

  // 拷贝赋值的交换原语（copy-and-swap 的一半；只换载体指针与标量）。
  void swap(GList& other) noexcept {
    items_.swap(other.items_);
    std::size_t tmp = len_;
    len_ = other.len_;
    other.len_ = tmp;
    tmp = capacity_;
    capacity_ = other.capacity_;
    other.capacity_ = tmp;
  }
};

// ---- 值转换原语（自由函数而非成员方法：00-naming 词表封闭的是容器操作
// 方法名，「值 ↔ 元素」的类型转换不是对表的操作——见文件头承载注记）----

// 原子值 → 元素（原子形态）。测试侧与 runner 工厂造原子参数用。
inline GListElement atom_element(int atom) {
  GListElement e;
  e.is_atom = true;
  e.atom = atom;
  return e;
}

// 表 → 子表元素：作为元素插入的子表的「值拷贝」入口（契约 §3 C++ 条目：
// 「作为元素插入的子表按值拷贝入表，插入后与原对象独立」——本原语对 g
// 做递归深拷贝，插入路径 node_from 再深拷贝一次，保证入表结点无任何
// 外部共享）。
inline GListElement to_glist_element(const GList& g) {
  GListElement e;
  e.is_atom = false;
  e.sub_len = g.size();
  if (e.sub_len > 0) {
    // 单次递归深拷贝（friend 授权访问私有 copy_subtree）：元素的子表视图
    // 与 g 无共享结点，值语义从本入口即成立。
    e.sub = GList::copy_subtree(g.items_, g.len_);
  }
  return e;
}

// 元素 → glist：原子元素 → 仅含该原子的表 (a)；子表元素 → 该子表的独立
// 深拷贝表（「get_at 返回的子表对象可继续调用 glist 方法」的承载：
// to_glist(g.get_at(i)) 即该子表的 glist 视图，可继续 get_at/append/…）。
inline GList to_glist(const GListElement& e) {
  if (e.is_atom) {
    std::shared_ptr<GListNode[]> items = GList::make_nodes(1);
    GListNode& node = items[0];
    node.is_atom = true;
    node.atom = e.atom;
    return GList(std::move(items), 1);
  }
  return GList(GList::copy_subtree_const(e.sub, e.sub_len), e.sub_len);
}

}  // namespace ds
