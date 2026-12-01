"""queue 测试：spec/tests/queue.json 矩阵逐 case 转写 + 契约附加用例。

覆盖（契约 §7）：
  - 矩阵 case 1~5：enqueue/dequeue/front 逐步教学（体现 FIFO 次序）；
  - 矩阵 error case 6~9："error":"EMPTY"×4（dequeue on empty、front on empty、
    clear 后 front、dequeue 取空后再 dequeue——errors.json EMPTY 码全覆盖）；
  - SPEC_ID 对账（开发文档 §3.4）；
  - 引用语义（契约 §3 Python 条目：别名/深拷贝）；
  - fail-before-mutate（契约 §2 不变量 4）；
  - 惯用别名（§3.1：非矩阵核心断言的加分用例）。
"""

import copy

import pytest

from dslib.queue import Queue

# 矩阵文件头对账（spec/tests/queue.json：{"adt":"queue","spec_version":1}）。
ADT = "queue"
SPEC_VERSION = 1


class TestQueueMatrix:
    """矩阵 case 逐个转写（ops/out 逐 op 对账；error case 断言异常类型与消息）。"""

    def test_case_1_basic_lifecycle(self) -> None:
        """case 1：empty→enqueue→size→enqueue→items→front→dequeue→…→empty。"""
        q: Queue[int] = Queue()
        assert q.empty() is True
        q.enqueue(1)
        assert q.size() == 1
        q.enqueue(2)
        assert list(q) == [1, 2]  # assert_items：规范顺序 = 队头→队尾
        assert q.front() == 1
        assert q.dequeue() == 1
        assert q.size() == 1
        assert list(q) == [2]
        assert q.dequeue() == 2
        assert q.empty() is True

    def test_case_2_three_enqueues_fifo(self) -> None:
        """case 2：三次入队后 FIFO 出队（10→20→30）。"""
        q: Queue[int] = Queue()
        q.enqueue(10)
        q.enqueue(20)
        q.enqueue(30)
        assert q.size() == 3
        assert list(q) == [10, 20, 30]
        assert q.front() == 10
        assert q.dequeue() == 10
        assert q.dequeue() == 20
        assert q.dequeue() == 30
        assert q.size() == 0

    def test_case_3_interleaved_fifo(self) -> None:
        """case 3：入/出交替的 FIFO 次序对账。"""
        q: Queue[int] = Queue()
        q.enqueue(1)
        assert q.dequeue() == 1
        q.enqueue(2)
        q.enqueue(3)
        assert q.dequeue() == 2
        assert q.front() == 3
        assert list(q) == [3]
        assert q.size() == 1

    def test_case_4_string_elements(self) -> None:
        """case 4：字符串元素（元素类型泛化）。"""
        q: Queue[str] = Queue()
        q.enqueue("a")
        q.enqueue("b")
        assert list(q) == ["a", "b"]
        assert q.front() == "a"
        assert q.dequeue() == "a"
        assert q.size() == 1

    def test_case_5_clear(self) -> None:
        """case 5：clear 后 size==0 且 empty 为真。"""
        q: Queue[int] = Queue()
        q.enqueue(3)
        q.enqueue(4)
        q.clear()
        assert q.size() == 0
        assert q.empty() is True

    def test_case_6_error_dequeue_on_empty(self) -> None:
        """case 6：空队列 dequeue → IndexError，消息含 "dslib.EMPTY"。"""
        q: Queue[int] = Queue()
        with pytest.raises(IndexError, match="dslib.EMPTY"):
            q.dequeue()

    def test_case_7_error_front_on_empty(self) -> None:
        """case 7：空队列 front → IndexError，消息含 "dslib.EMPTY"。"""
        q: Queue[int] = Queue()
        with pytest.raises(IndexError, match="dslib.EMPTY"):
            q.front()

    def test_case_8_error_front_after_clear(self) -> None:
        """case 8：enqueue 后 clear 再 front → IndexError（dslib.EMPTY）。"""
        q: Queue[int] = Queue()
        q.enqueue(7)
        q.clear()
        with pytest.raises(IndexError, match="dslib.EMPTY"):
            q.front()

    def test_case_9_error_dequeue_after_drain(self) -> None:
        """case 9：enqueue→dequeue 取空后再 dequeue → IndexError（dslib.EMPTY）。"""
        q: Queue[int] = Queue()
        q.enqueue(5)
        assert q.dequeue() == 5
        with pytest.raises(IndexError, match="dslib.EMPTY"):
            q.dequeue()


class TestQueueSpecId:
    """SPEC_ID 对账（契约 §6：与矩阵 spec_version 一致，不一致即 CI 失败）。"""

    def test_spec_id(self) -> None:
        assert Queue.SPEC_ID == f"dslib.{ADT}@{SPEC_VERSION}"


class TestQueueReferenceSemantics:
    """引用语义（契约 §3 Python 条目：默认引用；深拷贝须显式 copy.deepcopy）。"""

    def test_alias_is_reference(self) -> None:
        """b = a 为别名：对 b 的操作对 a 可见（非拷贝）。"""
        a: Queue[int] = Queue()
        b = a
        b.enqueue(1)
        assert a.size() == 1
        assert a.front() == 1
        assert a is b

    def test_deepcopy_is_independent(self) -> None:
        """copy.deepcopy(a) 得独立副本：互不影响。"""
        a: Queue[int] = Queue()
        a.enqueue(1)
        a.enqueue(2)
        b = copy.deepcopy(a)
        assert b is not a
        assert b.size() == 2
        assert list(b) == [1, 2]
        b.enqueue(3)
        assert a.size() == 2
        assert a.front() == 1
        a.dequeue()
        assert b.size() == 3


class TestQueueFailBeforeMutate:
    """fail-before-mutate（契约 §2 不变量 4：抛错路径下 size 与元素序列不变）。"""

    def test_dequeue_on_empty_keeps_state(self) -> None:
        q: Queue[int] = Queue()
        with pytest.raises(IndexError):
            q.dequeue()
        assert q.size() == 0
        assert list(q) == []

    def test_front_on_empty_keeps_state(self) -> None:
        q: Queue[int] = Queue()
        with pytest.raises(IndexError):
            q.front()
        assert q.size() == 0
        assert list(q) == []


class TestQueueIdiomaticAliases:
    """惯用别名（§3.1：允许但不进矩阵等价测试核心断言——此处为加分用例）。"""

    def test_len_alias(self) -> None:
        q: Queue[int] = Queue()
        assert len(q) == 0
        q.enqueue(1)
        assert len(q) == q.size() == 1

    def test_iter_readonly_front_to_back(self) -> None:
        """__iter__ 按规范顺序（队头→队尾）只读产出，不暴露可变内部状态。"""
        q: Queue[int] = Queue()
        q.enqueue(1)
        q.enqueue(2)
        q.enqueue(3)
        assert [e for e in q] == [1, 2, 3]
        q.enqueue(4)
        assert q.size() == 4  # 迭代未改变状态
