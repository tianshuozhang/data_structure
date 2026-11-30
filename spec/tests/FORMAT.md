# 测试矩阵格式规范（spec/tests/FORMAT.md）

> spec_version: 1
> 本文件定稿所有 `spec/tests/*.json` 矩阵的格式。五语言 runner 对同一份矩阵执行，runner 职责固定为薄层：读 JSON → 顺序执行 → 比对 out / 处理 error / 执行 assert_*（含启动时 spec_version 对账，见 §5）。

## 1. 结果记录规则

- 每个 op 产生**恰好一条** result，取「被观测的返回值」。
- void 操作记 `null`。
- `pop` / `dequeue` / `remove_at`（及 `pop_front` / `pop_back`）定义并实现为**返回被移除的元素**，其 result 即该返回值（写入各结构契约第 4 节）。
- `"out"` 数组长度必须等于 `"ops"` 数组长度，一一对应。

## 2. 值编码表（无损类型白名单）

矩阵只允许以下 JSON 值类型：

| 允许 | 说明 |
|---|---|
| JSON 整数 | 数值比较一律精确 `==`（矩阵禁止含浮点） |
| 短字符串 | |
| 布尔 `true` / `false` | |
| `null` | |
| **同质**数组 | 元素全为上述同类标量 |

禁止：浮点（含 NaN/inf）、混合类型数组、对象键多样性（R list、PHP 关联数组等类型坑在源头关掉）。

各语言 `null` 语义映射：Python `None` / R `NULL` / Ruby `nil` / PHP `null` / C++ 视方法返回类型（void → 记 null）。

## 3. 矩阵格式

```json
{"adt":"stack","spec_version":1,"cases":[
  {"ops":[["push",1],["push",2],["assert_size",2],["assert_items",[2,1]],
          ["pop"],["assert_size",1]],
   "out":[null,null,null,null,2,null]},
  {"ops":[["pop"]],"error":"EMPTY"}
]}
```

字段规则：

- 文件头：`"adt"`（ADT 名，对应 spec/containers/<adt>.md）与 `"spec_version"`（整数，与契约第 6 节 spec_version 一致）。**二者必填**，缺失即 runner 直接判失败。
- 每个 case：`"ops"` 为操作序列，每条 op 是 `[方法名, 参数...]` 数组（无参则仅方法名，如 `["pop"]`）。
- 断言操作 `assert_size` / `assert_items`（及后续 `assert_order`、`assert_preorder` 等）是**保留断言操作词**，各 runner 统一实现；树/图阶段的遍历序列断言靠这一机制承载。断言 op 不调用实现公开 API，其 result 恒记 `null`（断言失败时整个 case 判败，不产生部分 out）。
- `assert_items` 比对「结构内部元素的规范顺序快照」（与 `debug_repr` 共享底层遍历逻辑，迭代顺序按契约第 5 节）。
- `"error"` 字段（case 级）断言「该 case 抛出 `spec/errors.json` 中对应码的异常」，**不比对返回值**；带 `"error"` 的 case 不写 `"out"`。

## 4. 错误断言与错误码门禁

- `"error": "<CODE>"` 中的 `<CODE>` 必须是 `spec/errors.json` 中已定义的码；runner 校验实现抛出的异常携带 `"dslib.<CODE>"` 字符串。
- error 断言必须能区分「真的抛了错」与「返回值碰巧等于预期」——带 `"error"` 的 case 不做任何 out 比对。
- CI 门禁：测试矩阵 error 用例对每种已实现错误码至少各覆盖 1 条，缺码即 fail。

## 5. spec_version 对账（防漂移）

- runner 启动时校验矩阵文件的 `spec_version` 与实现声明（每类常量/属性 `SPEC_ID = "dslib.<adt>@<version>"`）一致，不一致 → CI 直接失败。
- 契约 markdown 变更 → bump spec_version → 矩阵文件头同步 bump → 五语言实现全部同步后 CI 才可能绿。

## 6. 其他约束

- 每条 op 的方法名必须来自 `spec/00-naming.md` 封闭词表或保留断言操作词；矩阵不得测惯用别名（别名不进入一致性验证范围）。
- 矩阵文件名与 `adt` 字段一致：`spec/tests/<adt>.json`。
