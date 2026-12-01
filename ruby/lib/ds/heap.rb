# frozen_string_literal: true

# Ds::Heap —— 小根堆（min-heap：完全二叉树顺序表示 + 堆序性质），dslib
# 实现之 Ruby 版。
#
# 契约：spec/containers/heap.md @ spec_version 1（SPEC_ID 见类内常量）。
#
# 教材对应（契约 §1）：
#   - 严蔚敏《数据结构（C 语言版）》§10.4 选择排序——§10.4.2 堆排序（堆的
#     定义、完全二叉树顺序表示、HeapAdjust 筛选算法、建堆；插入上浮与
#     移除极值在应用讨论中给出）。
#   - 王道《数据结构考研复习指导》第 8 章排序：8.4.2 堆排序（建堆、插入
#     与删除的上滤/下滤调整）；完全二叉树性质基础见第 5 章 5.2.1/5.2.2。
#
# 0-based 与教材 1-based 差异说明（契约 §1 / 开发文档 §6）：
#   教材（严 HeapAdjust）为 1-based 下标（结点 i 的孩子 2i/2i+1、双亲
#   floor(i/2)）；本库内部一律 0-based：结点 i 的孩子 2i+1/2i+2、双亲
#   (i-1)/2（整除下取）。
#
# min-heap 全局决策（契约 §1「本版关键约定」）：
#   本库堆统一定为小根堆（min-heap，堆顶即最小元），不提供 max-heap 变体
#   开关（变体开关/独立类名均待词表扩展提案；教学上「取大根堆」用取负
#   映射即可演示）。取极值走词表内只读观测 min()（O(1)，堆顶）。
#
# 裁剪决策注记（契约 §1「词表缺口与裁剪决策」）：
#   - peek_top / extract / replace / build-heap 构造重载均不在词表内，一律
#     不自创：「删除极值」教学场景 = erase(堆顶值)（删顶、末位补位、下滤
#     ——末位补位 + 下滤/上滤恢复堆序）；建堆 = 无参构造 + 逐个 insert
#     （上滤，O(n log n)；O(n) 自底向上建堆重载待提案）；
#   - find 不提供（谓词 contains 足够）；max() 不提供（小根堆上全局最大是
#     O(n) 叶层扫描，无堆序算法意义，待 max-heap 变体提案一并裁）；
#   - 重复值允许多存（堆是多重集语义，优先队列允许同优先级多元素，Python
#     heapq 同口径）：insert 不查重、不抛 KEY_EXISTS（与 BST 对照）；
#     erase(e) 删除位确定性 = 层序（数组顺序）中第一个 e（不变量 4）；
#   - 遍历观测：assert_items 层序快照（= 数组顺序本身）；assert_preorder /
#     assert_inorder / assert_postorder（FORMAT.md §3）验证实现「真的以
#     完全二叉树语义在操作」（runner 统一实现，不入公开 API）。
#
# 载体（契约 §1：堆是本库唯一契约级固定载体的结构——完全二叉树顺序表示）：
#   @items 数组，下标 i 即 0-based 位序（孩子 2i+1/2i+2、双亲 (i-1)/2）——
#   层序快照即数组本身（不变量 4），insert 尾插上滤 / erase 末位补位下滤
#   为主必要时上滤（王道 8.4.2 删除调整的退化情形，正确实现必须覆盖）。
#
# 复杂度表（契约 §4；h = 树高 = ⌈log2(n+1)⌉，完全树恒成立）：
#   | 方法     | best   | avg  | worst | space | 备注                                |
#   |----------|--------|------|-------|-------|-------------------------------------|
#   | insert   | O(1)   | O(h) | O(h)  | O(1)  | 尾插 + 上滤至多树高次交换          |
#   | erase    | O(log n)| O(n) | O(n)  | O(1)  | 定位层序扫描 O(n) + 调整 O(log n)  |
#   | contains | O(1)   | O(n) | O(n)  | O(1)  | 堆序无查找加速，顺序扫描           |
#   | min      | O(1)   | O(1) | O(1)  | O(1)  | 堆顶 items[0]（堆序推论）          |
#   | size     | O(1)   | O(1) | O(1)  | O(1)  |                                     |
#   | empty    | O(1)   | O(1) | O(1)  | O(1)  |                                     |
#   | clear    | O(1)   | O(n) | O(n)  | O(1)  | Array#clear 逐项释放 O(n)           |
#
# 引用语义（契约 §3 三语言分立口径下随 Ruby 惯例）：Ds::Heap.new 返回引用
#   语义对象；赋值为别名；深拷贝由使用方自行 Marshal / dup。
#
# 方法级错误约定（契约 §4，errors.json ruby 列）：
#   - insert(e)：尾插 + 上滤，无错误路径（允许重复值，堆序靠 <= 成立）。
#   - erase(e)：删层序第一个值为 e 的元素（末位补位 + 恢复堆序）。空堆或
#     层序中不存在 e 抛 KeyError（dslib.NOT_FOUND）；先检查后变更
#     （fail before mutate，契约 §2 不变量 6）。
#   - contains(e)：空堆恒假，无错误路径。
#   - min：只读堆顶最小元。空堆抛 RuntimeError（dslib.EMPTY）。
module Ds
  # 小根堆。规范顺序为层序（数组顺序，契约 §5）；错误码见 spec/errors.json。
  class Heap
    include Enumerable

    # 与矩阵文件头 spec_version 对账的版本标识（契约 §6 / FORMAT.md §5）。
    SPEC_ID = "dslib.heap@1"

    # 构造空堆（契约 §3：不接受参数；元素用 insert 逐个插入（上滤）构建）。
    def initialize
      @items = []
    end

    # 插入：e 追加到数组末尾（完全二叉树新补位），上滤（sift-up）至堆序
    # 恢复：与祖先逐对比较，违反 parent <= child 则交换。O(树高)。
    # 无错误路径（允许重复值，契约 §2 不变量 1 靠 <= 成立）。
    def insert(e)
      @items.push(e)
      sift_up(@items.length - 1)
      nil
    end

    # 按值删除：删层序中第一个值为 e 的元素（确定口径，契约 §2 不变量 4）
    # ——数组末位元素移入该位，size 减 1；随后下滤为主、必要时上滤恢复堆序
    # （末位元素比移位后的新祖先小时上滤——填补位在祖先链上的退化情形，
    # 王道 8.4.2 删除调整，正确实现必须覆盖）。「删堆顶」教学场景即
    # erase(堆顶值)。定位 O(n) + 调整 O(log n)。
    # 空堆或层序中不存在 e 抛 KeyError（dslib.NOT_FOUND）；先检查后变更
    # （fail before mutate，抛错路径下 size 与数组内容不变）。
    def erase(e)
      target = @items.index(e)
      raise KeyError, "dslib.NOT_FOUND: value not found in heap" if target.nil?

      last = @items.pop # 末位摘下（size 先减 1）
      if target < @items.length # 恰为末位：直接摘下，无补位无调整
        @items[target] = last   # 末位元素移入被删位
        restore_at(target)      # 下滤为主、必要时上滤（两方向唯一方向动作）
      end
      nil
    end

    # 谓词：层序中存在值为 e 的元素返回真，否则假；空堆恒假。O(n) 顺序扫描
    # （堆序无查找加速，教材口径：堆不支持高效按值查找）。无错误路径。
    def contains(e)
      @items.include?(e)
    end

    # 只读堆顶最小元（items[0]，堆序不变量 1 推论；extract_min 不在词表下
    # 的极值只读观测方案，契约 §1 裁剪）。O(1)。空堆抛 RuntimeError
    # （dslib.EMPTY）。
    def min
      raise RuntimeError, "dslib.EMPTY: min from empty heap" if @items.empty?

      @items[0]
    end

    # 元素个数。O(1)。契约 §2 不变量 3 的直接对应物（载体长度）。
    def size
      @items.length
    end

    # 空堆返回真，否则假。O(1)。契约 §2 不变量 5。
    def empty
      @items.empty?
    end

    # 清空全部元素，size == 0（clear 后可继续 insert）。O(n)。
    def clear
      @items.clear
      nil
    end

    # 只读迭代（Enumerable 入口）：按规范顺序（层序 = 数组顺序，契约 §5）
    # 逐元素交给块并返回 self；不暴露可变内部状态。
    def each
      @items.each { |e| yield e }
      self
    end

    private

    # 0-based 位序换算（教材 1-based → 本库 0-based，契约 §1）：
    # 左孩子 2i+1、右孩子 2i+2、双亲 (i-1)/2（整除下取）。
    def parent_of(i)
      (i - 1) / 2
    end

    # 上滤（sift-up，教材「堆的插入」调整）：位序 i 起与祖先逐对比较，
    # 违反 parent <= child 则交换、直至堆序恢复。O(树高)。
    def sift_up(i)
      until i.zero?
        p = parent_of(i)
        break if @items[p] <= @items[i]

        @items[p], @items[i] = @items[i], @items[p]
        i = p
      end
    end

    # 下滤（sift-down，HeapAdjust 同构）：位序 i 起与左右孩子较小者交换
    # 下沉，直至堆序恢复。O(树高)。
    def sift_down(i)
      n = @items.length
      loop do
        l = (2 * i) + 1
        r = (2 * i) + 2
        smallest = i
        smallest = l if l < n && @items[l] < @items[smallest]
        smallest = r if r < n && @items[r] < @items[smallest]
        break if smallest == i

        @items[i], @items[smallest] = @items[smallest], @items[i]
        i = smallest
      end
    end

    # erase 补位后的恢复：下滤为主、必要时上滤（王道 8.4.2 删除调整——
    # 补位元素比移位后的新祖先小时必须上滤，退化情形正确实现必须覆盖，
    # 契约 §4 #2）。两方向各至多一趟、至多一个方向真正动作（补位元素与
    # 双亲/孩子的大小关系决定唯一方向）。
    def restore_at(i)
      sift_down(i)
      sift_up(i)
    end
  end
end
