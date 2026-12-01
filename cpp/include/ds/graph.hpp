// ds::Graph<T> — 图（顶点集管理最小集），dslib 五语言参考实现之 C++ 版。
//
// 教材对应（契约 spec/containers/graph.md §1）：
//   - 严蔚敏《数据结构（C 语言版）》第 7 章 图：§7.1 图的定义和术语、
//     §7.2 图的存储结构（邻接矩阵/邻接表等）、§7.3 图的遍历、§7.4 最小
//     生成树、§7.5 有向无环图及应用、§7.6 最短路径。
//   - 王道《数据结构考研复习指导》（2026 版）第 6 章 图：6.1 基本概念、
//     6.2 存储及基本操作、6.3 遍历、6.4 应用。
//
// 0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
//   教材伪码为 1-based 顶点编号 1..n，本库内部一律 0-based——但本版顶点编号
//   即元素值（非负整数 key，非数组下标语义），顶点集存于哈希映射而非数组
//   下标，故无下标换算。教材数组式实现 vertex[1..n] 的 1-based 约定对本类
//   无对应物。
//
// 与教材实现的差异（教学论证，契约 §1 诚实注记）：
//   - 本版裁剪决策（契约 §1）：图的核心操作——边集管理（add_edge/remove_edge/
//     has_edge/neighbors/degree）全部不在 00-naming.md 词表内，本版诚实裁剪：
//     不提供任何边操作。容器退化为「顶点集管理器」——图的教材核心（边集、
//     邻接关系、遍历、算法）全部不在本版契约范围内。教学上仅可用于演示
//     「顶点集初始化 + 存在性查询」的最小形态。完整图结构待词表扩展提案。
//   - insert 语义特化（契约 §1）：insert(e) = 添加孤立顶点（顶点无邻接边，
//     本版无边操作，度为 0）。与 bst 的有序插入、并查集的等价类初始化不同。
//   - 存储载体选 std::set<T>（顶点集）：set 按升序排列——assert_items 升序
//     快照的直接载体（契约 §5）；元素查找/插入 O(log n)。邻接结构为预留
//     空位（本版无边操作，不实例化邻接矩阵/邻接表）。
//   - find / erase / min / max 本版不提供（契约 §1 裁剪）：图无序，min/max
//     语义错位；find 返回值语义待词表提案；erase 涉及顶点删除后的边级联
//     处理，待边操作提案一并裁。
//
// 复杂度表（与契约 §4 逐条一致）：
//   | 方法     | best | avg  | worst | space | 备注                             |
//   |----------|------|------|-------|-------|----------------------------------|
//   | insert   | O(1) | O(1) | O(1)  | O(1)  | 顶点集插入（set O(log n)）       |
//   | contains | O(1) | O(1) | O(1)  | O(1)  | 顶点集查找                       |
//   | size     | O(1) | O(1) | O(1)  | O(1)  | 维护 size_ 字段                  |
//   | empty    | O(1) | O(1) | O(1)  | O(1)  |                                  |
//   | clear    | O(1) | O(n) | O(n)  | O(1)  | set 清空 O(n)                    |
//
// assert_items 快照口径（契约 §5）：顶点编号升序。本版无边操作，快照即顶点
// 编号升序列表。快照不进实现公开 API（00-naming §1.6），由 runner 层观测。
//
// 契约：spec/containers/graph.md @ spec_version 1（SPEC_ID 见类内常量）。

#pragma once

#include <cstddef>    // std::size_t
#include <set>        // std::set（顶点集，按升序排列）
#include <stdexcept>  // std::invalid_argument（errors.json 映射）
#include <utility>    // std::move
#include <vector>     // snapshot_items 返回载体

namespace ds {

// 教学实现：行为全部对契约 graph.md §4 五方法（最小集）；错误码见
// spec/errors.json。
// 状态不变量（契约 §2）在本类的对应物：
//   1. 顶点唯一性：顶点集中不存在重复顶点编号；insert 对已存在顶点抛
//      KEY_EXISTS（fail before mutate）；
//   2. 顶点编号非负：每个顶点编号 >= 0（非负整数，契约 §1 值域）；
//   3. size() == size_ == 顶点集中实际顶点个数；
//   4. empty() == (size() == 0)；空图 contains 对任意 e 恒 false（不抛错）；
//   5. 抛错路径不改任何状态（fail before mutate）。
template <typename T> class Graph {
public:
  // 与测试矩阵 spec/tests/graph.json 头部 spec_version 对账（开发文档 §3.4）。
  static constexpr const char* SPEC_ID = "dslib.graph@1";

  // 构造空图（契约 §3：默认值语义；空顶点集）。
  Graph() = default;

  // 拷贝构造/赋值：深拷贝（set 逐项复制，由载体自然获得）。
  Graph(const Graph&) = default;
  Graph& operator=(const Graph&) = default;

  // 添加孤立顶点 e（顶点无邻接边，本版无边操作）。size 增 1。O(log n)。
  // 契约 §1 insert 语义特化：与 bst 的有序插入不同，图的 insert 是「添加
  // 孤立顶点」——教学上呈现「顶点集构建」的初始形态。
  // 前置条件：e 为非负整数且不在顶点集中；已存在抛 std::invalid_argument，
  // 消息含 "dslib.KEY_EXISTS"（errors.json cpp 映射）；fail before mutate
  // （顶点集不变）。注意：本版不校验 e 的非负性（顶点编号约定 >= 0，
  // 契约 §1 值域——负值属矩阵缺陷，实现层不额外抛 INVALID，与契约 §4
  // 无 INVALID 错码行为一致）。
  void insert(const T& e) {
    if (vertices_.find(e) != vertices_.end()) {
      throw std::invalid_argument("dslib.KEY_EXISTS: insert: vertex already exists in Graph");
    }
    vertices_.insert(e);
    ++size_;
  }

  // 谓词：顶点 e 存在返回真，否则假；空图恒假，不抛错。O(log n)。
  bool contains(const T& e) const noexcept {
    return vertices_.find(e) != vertices_.end();
  }

  // 顶点个数。O(1)。只读观测，noexcept（契约 §2 不变量 3）。
  std::size_t size() const noexcept { return size_; }

  // 空返回真，否则假。O(1)。只读观测，noexcept（契约 §2 不变量 4）。
  bool empty() const noexcept { return size_ == 0; }

  // 清空顶点集与邻接结构，size == 0。O(n)：set 清空 O(n)。
  void clear() {
    vertices_.clear();
    size_ = 0;
  }

  // ---- runner 层快照观测通道（不进公开 API，00-naming §1.6）----
  // assert_items 快照口径（契约 §5）：顶点编号升序。
  // std::set 按升序遍历天然产生升序序列。
  std::vector<T> snapshot_items() const {
    return std::vector<T>(vertices_.begin(), vertices_.end());
  }

private:
  // 顶点集（std::set 按升序排列——assert_items 升序快照的直接载体，契约 §5）。
  // 本版无边操作，邻接结构为预留空位（不实例化邻接矩阵/邻接表）。
  std::set<T> vertices_;
  // 顶点个数（O(1) 观测的计数，契约 §2 不变量 3）。
  std::size_t size_ = 0;
};

}  // namespace ds
