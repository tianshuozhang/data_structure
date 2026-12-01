// ds::Trie — 字典树（Trie / 前缀树 / 字符树），dslib 五语言参考实现之 C++ 版。
//
// 教材对应（契约 spec/containers/trie.md §1）：
//   - 严蔚敏《数据结构（C 语言版）》未深入覆盖字典树（严著树章 §6 以二叉树
//     为主）——本结构以王道为主要核准口径，实现文件头注明严著不覆盖此结构。
//   - 王道《数据结构考研复习指导》（2026 版）第 5 章树与森林——5.5 树的
//     应用拓展（前缀树/字典树）。408 考纲对字典树的要求较浅，本结构属
//     M3 尾批的教材外补充定位。
//
// 0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
//   字典树无下标公开操作（字符下降式导航，无下标语义）；教材伪码的 1-based
//   下标约定对本类无对应物，故本类不涉及下标换算。
//
// 与教材实现的差异（教学论证）：
//   - 本版裁剪决策（契约 §1）：erase 涉及词终标记清除 + 共享前缀路径回收的
//     语义复杂性，本版不定义不实现；前缀匹配查询（prefix_query / starts_with）
//     不在词表，本版不提供。容器只承载「完整字符串的插入 + 存在性查询」
//     的最小子集。
//   - insert 语义特化（契约 §1）：insert(e) = 沿 e 的字符序列从根下降，逐字符
//     创建/复用子结点，在末字符对应结点标记词终。e 为短字符串（非整数），
//     元素类型为字符串是本结构与 M3 树族的类型差异（FORMAT.md §2 白名单
//     允许短字符串）。
//   - find 返回找到的字符串本身（契约 §1）：与 bst key-only 口径一致——find(e)
//     返回 e 本身；返回值的信息量在「找到 vs 抛错」的二值性。
//   - 字符集限定为小写英文字母 a-z（契约 §1 值域）：避免大小写/Unicode 排序
//     的跨语言差异；空字符串不允许——insert("") 抛 INVALID。
//   - 子结点用 std::map<char, std::unique_ptr<Node>> 存储：map 按字符升序排列，
//     深度优先遍历天然产生字典序（契约 §5 规范顺序）。
//   - contains 对空字符串/非 a-z 字符串返回 false（谓词路径不报参数错），
//     与 insert/find 的参数校验抛 INVALID 区分（契约 §4 补充约定）。
//
// 复杂度表（与契约 §4 逐条一致；|e| = 字符串长度，下降深度支配）：
//   | 方法     | best  | avg  | worst | space | 备注                             |
//   |----------|-------|------|-------|-------|----------------------------------|
//   | insert   | O(|e|)| O(|e|)| O(|e|)| O(|e|)| 沿字符序列下降建/复用路径       |
//   | find     | O(|e|)| O(|e|)| O(|e|)| O(1)  | 只读下降，词终标记校验           |
//   | contains | O(|e|)| O(|e|)| O(|e|)| O(1)  | 与 find 同路径，出口换谓词       |
//   | size     | O(1)  | O(1) | O(1)  | O(1)  | 维护 size_ 字段                  |
//   | empty    | O(1)  | O(1) | O(1)  | O(1)  |                                  |
//   | clear    | O(1)  | O(n) | O(n)  | O(d)  | 递归析构深度 O(d)                |
//
// assert_items 快照口径（契约 §5）：字典序（深度优先按子结点字符序 a-z 升序）。
// 快照不进实现公开 API（00-naming §1.6），由 runner 层观测。
//
// 契约：spec/containers/trie.md @ spec_version 1（SPEC_ID 见类内常量）。

#pragma once

#include <cstddef>    // std::size_t
#include <memory>     // std::unique_ptr / std::make_unique（RAII 结点链）
#include <map>        // std::map（子结点映射，按字符升序）
#include <stdexcept>  // std::invalid_argument / std::out_of_range（errors.json 映射）
#include <string>
#include <utility>    // std::move
#include <vector>     // snapshot_items 返回载体

namespace ds {

// 教学实现：行为全部对契约 trie.md §4 六方法（最小集）；错误码见
// spec/errors.json。
// 状态不变量（契约 §2）在本类的对应物：
//   1. 字典树性质：从根到任意词终结点的路径上的字符序列拼接 = 该结点对应的
//      完整字符串；每个词终结点标记一个已插入字符串。深度优先遍历按子结点
//      字符序 a-z 升序访问产生全部已插入字符串的字典序序列；
//   2. 字符串唯一性：不存在重复字符串；insert 对已存在字符串抛 KEY_EXISTS
//      （fail before mutate）；
//   3. 子结点字符序：每个结点的子结点按字符 a-z 升序排列（std::map 天然保证）；
//   4. size() == size_ == 词终结点个数 == 已插入字符串个数；
//   5. empty() == (size() == 0)；空 Trie find 抛 NOT_FOUND、contains 恒 false；
//   6. 抛错路径不改任何状态（fail before mutate）。
class Trie {
public:
  // 与测试矩阵 spec/tests/trie.json 头部 spec_version 对账（开发文档 §3.4）。
  static constexpr const char* SPEC_ID = "dslib.trie@1";

  // 构造空 Trie（契约 §3：仅根结点，根无词终标记，根对应空串）。
  Trie() : root_(std::make_unique<Node>()) {}

  // 拷贝构造：递归深拷贝（copy_node 逐结点复制，复制后两 Trie 无共享结点）。
  Trie(const Trie& other) : root_(copy_node(other.root_.get())), size_(other.size_) {}

  // 拷贝赋值：copy-and-swap（异常安全 + 自赋值正确）。
  Trie& operator=(const Trie& other) {
    if (this != &other) {
      Trie tmp(other);
      root_ = std::move(tmp.root_);
      size_ = tmp.size_;
    }
    return *this;
  }

  // 插入字符串 e：沿 e 的字符序列从根下降，逐字符创建/复用子结点，在末字符
  // 对应结点标记词终；size 增 1。O(|e|)。
  // 前置条件：e 非空字符串且字符均在 a-z 范围；e 不与 Trie 中已有字符串重复。
  // e 为空或含非 a-z 字符抛 std::invalid_argument，消息含 "dslib.INVALID"
  // （fail before mutate，树不变）；e 已存在抛 std::invalid_argument，消息含
  // "dslib.KEY_EXISTS"（fail before mutate，树不变）。
  void insert(const std::string& e) {
    validate_word(e);  // INVALID 校验（fail before mutate：校验在变更前）
    Node* cur = root_.get();
    for (char c : e) {
      auto it = cur->children.find(c);
      if (it == cur->children.end()) {
        // 创建新子结点（map 按字符升序插入，确定性保证）
        auto node = std::make_unique<Node>();
        Node* raw = node.get();
        cur->children[c] = std::move(node);
        cur = raw;
      } else {
        cur = it->second.get();
      }
    }
    if (cur->is_word) {
      throw std::invalid_argument("dslib.KEY_EXISTS: insert: word already exists in Trie");
    }
    cur->is_word = true;  // 标记词终
    ++size_;
  }

  // 只读返回被找到的字符串本身：沿字符序列下降至末字符结点，词终标记存在
  // 则返回 e，否则抛 NOT_FOUND。O(|e|)。不改状态。
  // 前置条件：e 非空且 a-z（否则抛 INVALID）；Trie 非空且存在字符串 e
  // （否则抛 std::out_of_range，消息含 "dslib.NOT_FOUND"）。
  std::string find(const std::string& e) const {
    validate_word(e);  // INVALID 校验
    const Node* cur = descend(e);
    if (cur == nullptr || !cur->is_word) {
      throw std::out_of_range("dslib.NOT_FOUND: find: word not found in Trie");
    }
    return e;  // key-only：返回字符串本身（契约 §4 #2）
  }

  // 谓词：存在字符串 e（词终标记存在）返回真，否则假；空 Trie 恒假。
  // e 为空或非 a-z 返回 false（不抛错——谓词路径不报参数错，契约 §4 补充）。
  // O(|e|)。
  bool contains(const std::string& e) const noexcept {
    if (!is_valid_word(e)) {
      return false;
    }
    const Node* cur = descend(e);
    return cur != nullptr && cur->is_word;
  }

  // 已插入字符串个数（词终结点数）。O(1)。只读观测，noexcept（契约 §2 不变量 4）。
  std::size_t size() const noexcept { return size_; }

  // 空返回真，否则假。O(1)。只读观测，noexcept（契约 §2 不变量 5）。
  bool empty() const noexcept { return size_ == 0; }

  // 清空全部结点，size == 0。O(n)：根 unique_ptr 重置即整树随递归析构释放。
  void clear() {
    root_ = std::make_unique<Node>();  // 回到仅根结点的空 Trie 状态
    size_ = 0;
  }

  // ---- runner 层快照观测通道（不进公开 API，00-naming §1.6）----
  // assert_items 快照口径（契约 §5）：字典序（深度优先按子结点字符序 a-z 升序）。
  // std::map 按字符升序遍历，DFS 天然产生字典序。
  std::vector<std::string> snapshot_items() const {
    std::vector<std::string> items;
    std::string prefix;
    dfs_collect(root_.get(), prefix, items);
    return items;
  }

private:
  // 多叉树结点：子结点映射（map 按字符升序）+ 词终标记。
  struct Node {
    std::map<char, std::unique_ptr<Node>> children;
    bool is_word = false;
  };

  // 根结点（对应空串，根无词终标记）。
  std::unique_ptr<Node> root_;
  // 已插入字符串个数（O(1) 观测的计数，契约 §2 不变量 4）。
  std::size_t size_ = 0;

  // 字符集校验：e 非空且字符均在 a-z 范围。
  static bool is_valid_word(const std::string& e) {
    if (e.empty()) {
      return false;
    }
    for (char c : e) {
      if (c < 'a' || c > 'z') {
        return false;
      }
    }
    return true;
  }

  // 参数校验（抛 INVALID）：e 非空且 a-z，否则抛 std::invalid_argument。
  // 消息含 "dslib.INVALID"（errors.json cpp 映射）。
  static void validate_word(const std::string& e) {
    if (!is_valid_word(e)) {
      throw std::invalid_argument("dslib.INVALID: word must be non-empty and contain only a-z");
    }
  }

  // 沿字符序列下降：返回末字符对应结点指针（路径断裂返回 nullptr）。
  // 只读导航，不改状态。
  const Node* descend(const std::string& e) const {
    const Node* cur = root_.get();
    for (char c : e) {
      auto it = cur->children.find(c);
      if (it == cur->children.end()) {
        return nullptr;  // 路径断裂
      }
      cur = it->second.get();
    }
    return cur;
  }

  // 深度优先遍历收集字典序字符串序列（契约 §5 规范顺序）。
  // std::map 按字符升序遍历天然产生字典序。
  static void dfs_collect(const Node* node, std::string& prefix,
                          std::vector<std::string>& items) {
    if (node == nullptr) {
      return;
    }
    if (node->is_word) {
      items.push_back(prefix);
    }
    for (const auto& kv : node->children) {
      prefix.push_back(kv.first);
      dfs_collect(kv.second.get(), prefix, items);
      prefix.pop_back();
    }
  }

  // 递归深拷贝：逐结点复制（子结点映射逐项递归复制），返回新子树根。
  static std::unique_ptr<Node> copy_node(const Node* src) {
    if (src == nullptr) {
      return nullptr;
    }
    auto dst = std::make_unique<Node>();
    dst->is_word = src->is_word;
    for (const auto& kv : src->children) {
      dst->children[kv.first] = copy_node(kv.second.get());
    }
    return dst;
  }
};

}  // namespace ds
