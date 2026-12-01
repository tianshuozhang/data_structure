"""dslib.glist — 广义表（递归定义的容器：元素为原子或子表），dslib 三语言实现之 Python 版。

教材对应（契约 glist.md §1）：
  - 严蔚敏《数据结构（C 语言版）》§5.4 广义表的定义（LS = (a1, …, an)，
    表头/表尾/长度/深度）、§5.5 广义表的存储表示（头尾链表/扩展线性链表）。
  - 王道《数据结构考研复习指导》（2026 版）第 5 章数组和广义表：5.3 广义表
    （5.3.1 广义表的类型定义、5.3.2 广义表的链式表示及操作实现）。

0-based 与教材 1-based 差异说明（开发文档 §6 / 契约 §1）：
  教材伪码为 1-based 下标（第 i 个元素记 GetTail^{i-1}(LS) 的表头），
  本库公开方法一律 0-based：合法读/写/删下标为 [0, size-1]，插入合法下标
  为 [0, size]（i==0 头插、i==size 尾插）。

递归定义与元素承载（契约 §2 不变量 1 / §4 签名 T）：
  顶层元素或为原子（Python 端承载为 int 标量），或为子表（承载为 GList
  实例——可继续调用 glist 方法的容器对象本身，引用语义）。判别原语即
  isinstance(e, GList)（对照 R 版的 is.list 判别）。

子表插入/返回语义（契约 §3 Python 条目——引用语义，与 C++ 值拷贝不同，
契约 §2 #6 留给各语言）：
  - 作为元素插入的子表对象为**引用**（插入后外部修改子表对象，表内可见）；
  - get_at/remove_at 的子表分支返回表内那个 GList 实例本身（不重新包装、
    不拷贝）——「子表返回该子表对象」在引用语义下的最直接承载；
  - 递归深拷贝唯一保证在 copy.deepcopy（契约 §3 Python 条目）。

裁剪决策（契约 §1「词表缺口与裁剪决策」）：
  - 顶层按「元素类型为『原子或子表对象』的线性表」处理；size 即顶层长度
    （教材「表长」n：只数顶层元素个数，不递归展开——原子计 1、子表整体计 1）；
  - 表头 GetHead / 表尾 GetTail、深度 depth、递归遍历 traverse、结构相等
    等方法名均不在 00-naming 词表内，一律不自创，待词表扩展提案（契约 §6）；
  - contains 只对顶层元素且只对原子生效（子表对象不参与相等比较，恒返回
    False——谓词只回答「顶层中是否存在该原子值」，契约 §4 #6）；
  - 本版原子值域为整数（FORMAT.md §2 白名单；测试矩阵 ops 的元素参数仅
    允许整数原子，契约 §4 补充约定）。

复杂度表（契约 §4；n = 顶层长度）：
  | 方法       | best | avg  | worst  | space | 备注                                  |
  |------------|------|------|--------|-------|---------------------------------------|
  | get_at     | O(1) | O(1) | O(1)   | O(1)  | 子表分支返回实例本身（引用，不拷贝）  |
  | set_at     | O(1) | O(1) | O(1)   | O(1)  |                                       |
  | insert_at  | O(1) | O(n) | O(n)   | O(1)  | 移动 size-i 个元素                    |
  | remove_at  | O(1) | O(n) | O(n)   | O(1)  | 移动 size-1-i 个元素                  |
  | append     | O(1) | O(1) | O(n)   | O(1)  | best/avg 按均摊（list 扩容摊薄）      |
  | contains   | O(1) | O(n) | O(n)   | O(1)  | 顺序扫描（只比较原子，跳过子表项）    |
  | size       | O(1) | O(1) | O(1)   | O(1)  | 顶层长度（不递归展开）                 |
  | empty      | O(1) | O(1) | O(1)   | O(1)  |                                       |
  | clear      | O(1) | O(n) | O(n)   | O(1)  | list.clear 逐元素释放 O(n)            |

存储载体（实现自由度）：内部用 list 作顶层顺序载体，每项或为 int 原子或为
GList 实例（Python 递归结构的天然形态——对照 R 版「嵌套 list 的元素 =
标量或环境」机制）。

引用语义（契约 §3 Python 条目）：
  Python 对象默认引用语义：赋值（b = a）为别名，不复制；深拷贝须显式
  copy.deepcopy(a)（递归复制子表）。

契约：spec/containers/glist.md @ spec_version 1（SPEC_ID 见类内常量）。
"""

from collections.abc import Iterator
from typing import ClassVar

# 顶层元素类型（契约 §4 签名 T 的 Python 承载）：原子（int）或子表（GList 实例）。
Atom = int


class GList:
    """广义表（递归定义：元素为原子或子表）。

    规范顺序为顶层下标正序；错误码见 spec/errors.json。状态不变量
    （契约 §2）：每项或为原子或为 GList 实例（递归闭合）、size() == 顶层
    元素个数（子表整体计 1，不递归展开）、(()) 不空（size() == 1）。
    """

    SPEC_ID: ClassVar[str] = "dslib.glist@1"

    def __init__(self) -> None:
        """构造空表（契约 §3：不接受参数；顶层元素用 append/insert_at 逐个
        构建，子表元素先构造子表对象再插入）。
        """
        self._items: list[Atom | GList] = []

    def get_at(self, i: int) -> Atom | GList:
        """只读返回第 i 个顶层元素：原子返回整数；子表返回该子表对象本身
        （引用，可继续调用 glist 方法，契约 §4 #1）。O(1)。

        i < 0 抛 ValueError（dslib.INVALID）；i > size-1 抛 IndexError
        （dslib.BOUNDS）。不改状态。
        """
        if i < 0:
            raise ValueError("dslib.INVALID: negative index in GList")
        if i >= len(self._items):
            raise IndexError("dslib.BOUNDS: index out of range in GList")
        return self._items[i]

    def set_at(self, i: int, e: Atom | GList) -> None:
        """下标 i 的顶层元素被 e 替换，size 不变。O(1)。

        前置条件：i ∈ [0, size-1]；e 为原子或 GList 实例（非法抛
        ValueError / dslib.INVALID——契约 §2 #1「不存在第三种形态」的
        防御性落地）。下标非法同 get_at（越界 BOUNDS、负数 INVALID）；
        先检查后变更（fail before mutate）。
        """
        if i < 0:
            raise ValueError("dslib.INVALID: negative index in GList")
        if i >= len(self._items):
            raise IndexError("dslib.BOUNDS: index out of range in GList")
        self._check_element(e)
        self._items[i] = e

    def insert_at(self, i: int, e: Atom | GList) -> None:
        """e 成为新下标 i 的顶层元素，原 [i, size-1] 各右移一位，size 增 1。

        avg/worst O(n)（移动 size-i 个元素）；i==size 为 0 次移动（等价
        尾插，契约 §4 #3）。i > size 抛 IndexError（dslib.BOUNDS）；i < 0
        或 e 非法抛 ValueError（dslib.INVALID）；先检查后变更。
        """
        if i < 0:
            raise ValueError("dslib.INVALID: negative index in GList")
        if i > len(self._items):
            raise IndexError("dslib.BOUNDS: index out of range in GList")
        self._check_element(e)
        self._items.insert(i, e)

    def remove_at(self, i: int) -> Atom | GList:
        """移除第 i 个顶层元素并返回被移除元素（原子即整数；子表即该子表
        对象——引用语义下与表内曾持有的同一实例），size 减 1。

        avg/worst O(n)（移动 size-1-i 个元素）；i < 0 抛 ValueError
        （dslib.INVALID），其余越界（含空表任何 i）抛 IndexError
        （dslib.BOUNDS）；先检查后变更。
        """
        if i < 0:
            raise ValueError("dslib.INVALID: negative index in GList")
        if i >= len(self._items):
            raise IndexError("dslib.BOUNDS: index out of range in GList")
        return self._items.pop(i)

    def append(self, e: Atom | GList) -> None:
        """e 成为新末尾顶层元素，size 增 1。均摊 O(1)；e 非法抛
        ValueError（dslib.INVALID）。与 insert_at(size, e) 语义等价
        （契约 §4 补充约定）。
        """
        self._check_element(e)
        self._items.append(e)

    def contains(self, e: Atom | GList) -> bool:
        """按值查找（只对顶层原子生效）：顶层元素中存在与 e 相等的原子返回真，
        否则假；空表恒假，不抛错（契约 §2 #4）。O(n)（顺序扫描）。

        e 为子表对象时恒返回 False——子表不参与相等比较（本版不定义结构
        相等，§1 裁剪；契约 §4 #6 的子表入参分支）。
        """
        if isinstance(e, GList):
            return False  # 子表不参与相等比较（契约 §4 #6）
        return any(not isinstance(x, GList) and x == e for x in self._items)

    def size(self) -> int:
        """顶层长度（教材「表长」n 口径：原子与子表各计 1，不递归展开——
        契约 §2 #2 的明确口径）。O(1)。
        """
        return len(self._items)

    def empty(self) -> bool:
        """空表返回真，否则假（(()) 不空：顶层有 1 个空子表，契约 §4 #8）。
        O(1)。
        """
        return not self._items

    def clear(self) -> None:
        """清空：size == 0，顶层元素全部移除（子表元素整体移除，不递归清空
        子表内部——被移除的子表对象按引用语义随外部持有者生死，契约 §4 #9）。
        O(n)（list.clear 逐元素释放）。
        """
        self._items.clear()

    @staticmethod
    def _check_element(e: Atom | GList) -> None:
        """元素合法性的统一前置检查（契约 §2 #1「不存在第三种形态」的防御性
        落地）：e 必须为 int 原子（排除 bool——True == 1 的坑与 json 比对同源，
        且矩阵值域内 bool 非 int 原子形态）或 GList 实例（子表，递归闭合由
        本类构造规则保证）。非法（第三种形态：字符串/浮点/bool/裸 list 等）
        抛 ValueError（dslib.INVALID）——fail before mutate：非法元素在入口
        即被拒，表状态不受影响。
        """
        if isinstance(e, GList):
            return  # 子表形态：合法
        if isinstance(e, int) and not isinstance(e, bool):
            return  # 原子形态：合法（本版值域为整数，契约 §1）
        raise ValueError(
            "dslib.INVALID: element must be an integer atom or a GList in GList"
        )

    # ---- 惯用别名（契约 §3.1 别名规则：不进入矩阵等价测试的核心断言） ----

    def __iter__(self) -> Iterator[Atom | GList]:
        """只读迭代：按规范顺序（顶层下标 0..size-1）产出顶层元素（契约 §5）。

        原子产出整数值；子表产出该 GList 实例（与 get_at 同口径）。
        本版不承诺递归/深度优先展开迭代（待词表提案，契约 §5）。
        """
        return iter(list(self._items))

    def __len__(self) -> int:
        """惯用别名：len(g) == g.size()（§3.1，非矩阵规范方法）。"""
        return len(self._items)
