# WP-T4b 矩阵预期值独立模拟器（PowerShell 5.1）
# AVL / RBTREE / HUFFMAN 三模拟器，与契约语义独立推演后对账矩阵 JSON。
# 用法: powershell -NoProfile -File simulate.ps1 <avl|rbtree|huffman> <matrix.json>

param(
    [Parameter(Mandatory=$true)][string]$Adt,
    [Parameter(Mandatory=$true)][string]$MatrixPath
)

$ErrorActionPreference = 'Stop'

# ---------- 通用树工具 ----------
function New-Node([int]$key) {
    return @{ key = $key; left = $null; right = $null; h = 1; color = 'R' }  # color 仅 rbtree 用
}
function Get-H([object]$n) { if ($null -eq $n) { return 0 } else { return $n.h } }
function Calc-H([object]$n) {
    if ($null -eq $n) { return 0 }
    $l = Get-H $n.left; $r = Get-H $n.right
    if ($l -ge $r) { return $l + 1 } else { return $r + 1 }
}
function Get-BF([object]$n) { if ($null -eq $n) { return 0 }; return (Get-H $n.left) - (Get-H $n.right) }

function Traverse([object]$n, [string]$order) {
    if ($null -eq $n) { return @() }
    $l = @(); $r = @()
    if ($n.left)  { $l = @(Traverse $n.left $order) }
    if ($n.right) { $r = @(Traverse $n.right $order) }
    switch ($order) {
        'in'    { return @($l) + @($n.key) + @($r) }
        'pre'   { return @($n.key) + @($l) + @($r) }
        'post'  { return @($l) + @($r) + @($n.key) }
        'level' {
            $q = New-Object System.Collections.Queue
            $q.Enqueue($n); $seq = @()
            while ($q.Count -gt 0) {
                $cur = $q.Dequeue(); $seq = @($seq) + @($cur.key)
                if ($cur.left)  { $q.Enqueue($cur.left) }
                if ($cur.right) { $q.Enqueue($cur.right) }
            }
            return @($seq)
        }
    }
    return @()
}

# ---------- AVL ----------
function AVL-RotateRight([object]$y) {   # LL 型：右旋
    $x = $y.left
    $y.left = $x.right
    $x.right = $y
    $y.h = Calc-H $y
    $x.h = Calc-H $x
    return $x
}
function AVL-RotateLeft([object]$x) {    # RR 型：左旋
    $y = $x.right
    $x.right = $y.left
    $y.left = $x
    $x.h = Calc-H $x
    $y.h = Calc-H $y
    return $y
}
function AVL-Rebalance([object]$n) {
    $n.h = Calc-H $n
    $bf = Get-BF $n
    if ($bf -gt 1) {
        if ((Get-BF $n.left) -ge 0) { return (AVL-RotateRight $n) }          # LL
        else { $n.left = AVL-RotateLeft $n.left; return (AVL-RotateRight $n) } # LR
    }
    if ($bf -lt -1) {
        if ((Get-BF $n.right) -le 0) { return (AVL-RotateLeft $n) }           # RR
        else { $n.right = AVL-RotateRight $n.right; return (AVL-RotateLeft $n) } # RL
    }
    return $n
}
function AVL-Insert([object]$n, [int]$k) {
    if ($null -eq $n) { return (New-Node $k) }
    if ($k -lt $n.key)      { $n.left = AVL-Insert $n.left $k }
    elseif ($k -gt $n.key) { $n.right = AVL-Insert $n.right $k }
    else { throw "SIM-KEY_EXISTS" }
    return (AVL-Rebalance $n)
}
# 删除：教材口径（bst.md 同源）双孩子取直接前驱（左子树最右）
function AVL-MaxNode([object]$n) { while ($n.right) { $n = $n.right }; return $n }
function AVL-Erase2([object]$n, [int]$k) {
    if ($null -eq $n) { throw "SIM-NOT_FOUND" }
    if ($k -lt $n.key)      { $n.left = AVL-Erase2 $n.left $k }
    elseif ($k -gt $n.key) { $n.right = AVL-Erase2 $n.right $k }
    else {
        if ($null -eq $n.left) { return $n.right }
        if ($null -eq $n.right) { return $n.left }
        $pred = AVL-MaxNode $n.left
        $n.key = $pred.key
        $n.left = AVL-Erase2 $n.left $pred.key
    }
    return (AVL-Rebalance $n)
}

# ---------- 红黑树（CLRS 插入修复；删除本矩阵不涉及 RBT 特有断言，标准 CLRS 删除） ----------
function RB-Insert-Fixup([ref]$root, [object]$z) {
    while ($z.parent -and $z.parent.color -eq 'R') {
        $p = $z.parent
        $g = $p.parent
        if (-not $g) { break }
        if ($p -eq $g.left) {
            $u = $g.right
            if ($u -and $u.color -eq 'R') {
                $p.color = 'B'; $u.color = 'B'; $g.color = 'R'; $z = $g
            } else {
                if ($z -eq $p.right) { $z = $p; $root.Value = (RB-RotateLeft $root.Value $z); $p = $z.parent }
                $p.color = 'B'; $g.color = 'R'
                $root.Value = (RB-RotateRight $root.Value $g)
            }
        } else {
            $u = $g.left
            if ($u -and $u.color -eq 'R') {
                $p.color = 'B'; $u.color = 'B'; $g.color = 'R'; $z = $g
            } else {
                if ($z -eq $p.left) { $z = $p; $root.Value = (RB-RotateRight $root.Value $z); $p = $z.parent }
                $p.color = 'B'; $g.color = 'R'
                $root.Value = (RB-RotateLeft $root.Value $g)
            }
        }
    }
    $root.Value.color = 'B'
}
function RB-RotateLeft([object]$root, [object]$x) {
    $y = $x.right
    $x.right = $y.left
    if ($y.left) { $y.left.parent = $x }
    $y.parent = $x.parent
    if (-not $x.parent) { $root = $y }
    elseif ($x -eq $x.parent.left) { $x.parent.left = $y }
    else { $x.parent.right = $y }
    $y.left = $x
    $x.parent = $y
    return $root
}
function RB-RotateRight([object]$root, [object]$y) {
    $x = $y.left
    $y.left = $x.right
    if ($x.right) { $x.right.parent = $y }
    $x.parent = $y.parent
    if (-not $y.parent) { $root = $x }
    elseif ($y -eq $y.parent.left) { $y.parent.left = $x }
    else { $y.parent.right = $x }
    $x.right = $y
    $y.parent = $x
    return $root
}
function RB-Insert([ref]$root, [int]$k) {
    $z = New-Node $k
    $z.parent = $null
    $y = $null; $x = $root.Value
    while ($x) {
        $y = $x
        if ($k -lt $x.key) { $x = $x.left } elseif ($k -gt $x.key) { $x = $x.right } else { throw "SIM-KEY_EXISTS" }
    }
    $z.parent = $y
    if (-not $y) { $root.Value = $z }
    elseif ($k -lt $y.key) { $y.left = $z } else { $y.right = $z }
    $z.color = 'R'
    if ($root.Value) { RB-Insert-Fixup $root $z }
}
function RB-Find([object]$n, [int]$k) {
    while ($n) {
        if ($k -eq $n.key) { return $n }
        if ($k -lt $n.key) { $n = $n.left } else { $n = $n.right }
    }
    return $null
}
function RB-Transplant([ref]$root, [object]$u, [object]$v) {
    if (-not $u.parent) { $root.Value = $v }
    elseif ($u -eq $u.parent.left) { $u.parent.left = $v }
    else { $u.parent.right = $v }
    if ($v) { $v.parent = $u.parent }
}
function RB-MinNode([object]$n) { while ($n.left) { $n = $n.left }; return $n }
function RB-Delete-Fixup([ref]$root, [object]$x) {
    while ($x -and $x -ne $root.Value -and $x.color -eq 'B') {
        if ($x -eq $x.parent.left) {
            $w = $x.parent.right
            if ($w -and $w.color -eq 'R') {
                $w.color = 'B'; $x.parent.color = 'R'
                $root.Value = (RB-RotateLeft $root.Value $x.parent)
                $w = $x.parent.right
            }
            $wlB = (-not $w) -or (($w.left -eq $null) -or ($w.left.color -eq 'B'))
            $wrB = (-not $w) -or (($w.right -eq $null) -or ($w.right.color -eq 'B'))
            if ($wlB -and $wrB) {
                if ($w) { $w.color = 'R' }
                $x = $x.parent
            } else {
                if ($wrB) {
                    if ($w.left) { $w.left.color = 'B' }
                    $w.color = 'R'
                    $root.Value = (RB-RotateRight $root.Value $w)
                    $w = $x.parent.right
                }
                $w.color = $x.parent.color
                $x.parent.color = 'B'
                if ($w.right) { $w.right.color = 'B' }
                $root.Value = (RB-RotateLeft $root.Value $x.parent)
                $x = $root.Value
            }
        } else {
            $w = $x.parent.left
            if ($w -and $w.color -eq 'R') {
                $w.color = 'B'; $x.parent.color = 'R'
                $root.Value = (RB-RotateRight $root.Value $x.parent)
                $w = $x.parent.left
            }
            $wlB = (-not $w) -or (($w.left -eq $null) -or ($w.left.color -eq 'B'))
            $wrB = (-not $w) -or (($w.right -eq $null) -or ($w.right.color -eq 'B'))
            if ($wlB -and $wrB) {
                if ($w) { $w.color = 'R' }
                $x = $x.parent
            } else {
                if ($wlB) {
                    if ($w.right) { $w.right.color = 'B' }
                    $w.color = 'R'
                    $root.Value = (RB-RotateLeft $root.Value $w)
                    $w = $x.parent.left
                }
                $w.color = $x.parent.color
                $x.parent.color = 'B'
                if ($w.left) { $w.left.color = 'B' }
                $root.Value = (RB-RotateRight $root.Value $x.parent)
                $x = $root.Value
            }
        }
    }
    if ($x) { $x.color = 'B' }
}
function RB-Delete([ref]$root, [object]$z) {
    $y = $z
    $yOrigColor = $y.color
    $x = $null
    if (-not $z.left) {
        $x = $z.right
        RB-Transplant $root $z $z.right
    } elseif (-not $z.right) {
        $x = $z.left
        RB-Transplant $root $z $z.left
    } else {
        $y = RB-MinNode $z.right
        $yOrigColor = $y.color
        $x = $y.right
        if ($y.parent -eq $z) {
            if ($x) { $x.parent = $y }
        } else {
            RB-Transplant $root $y $y.right
            $y.right = $z.right
            if ($y.right) { $y.right.parent = $y }
        }
        RB-Transplant $root $z $y
        $y.left = $z.left
        if ($y.left) { $y.left.parent = $y }
        $y.color = $z.color
    }
    if ($yOrigColor -eq 'B') { RB-Delete-Fixup $root $x }
}

# ---------- 哈夫曼（无参空树 + insert(w) = 新建权值叶 + 两最小权值子树合并循环） ----------
# 初始孤儿森林：insert(w) 后 forest = 孤儿叶集合 + 已成树子树；
# 每次插入后：若孤儿叶 >= 2，反复取两最小「总权」子树合并成一棵（内部结点不带权，总权=子树权和）。
# 注：矩阵只覆盖「每次 insert 后触发至多一轮合并」的用例（见契约 §4 设计决策）。
function Huff-TreeWeight([object]$n) {
    if ($null -eq $n) { return 0 }
    return $n.key + (Huff-TreeWeight $n.left) + (Huff-TreeWeight $n.right)
}
# 哈夫曼模拟状态（原 class HuffSim 改用 hashtable，PowerShell 5.1 class 与函数定义混排易出解析问题）：
# st.root = 当前整树根（森林归一后）；st.leaves / st.pending / st.pendingW 为中间态。

# 哈夫曼完整语义模拟：维护森林（初始为孤儿叶集合）。
# insert(w)：新建权值 w 的孤儿叶；然后当森林中元素（孤儿叶或子树）>= 2 时：
#   反复合并两棵「权值最小」的树（权值 = 树的根权之和），直至森林只剩一棵。
# 这即标准哈夫曼构造：对逐次到达的权值立即做「贪心合并至森林规模 1」。
# 但注意：标准哈夫曼要求全部权值就位后才开始合并（一次成树）；逐次到达的
# 「在线哈夫曼」会导致不同权值序列得到不同树形——契约必须定死该语义。
# 本模拟实现「立即归一」在线语义（契约 §4 insert(w) 定义），矩阵预期值以此为准。

function Huff-CountNodes([object]$n) {
    if ($null -eq $n) { return 0 }
    return 1 + (Huff-CountNodes $n.left) + (Huff-CountNodes $n.right)
}
function Huff-Insert([hashtable]$st, [int]$w) {
    $leaf = New-Node $w
    # 森林 = 上次归一的整树（若有）+ 新叶——立即归一语义下每轮森林至多两棵
    $forest = New-Object System.Collections.ArrayList
    if ($null -ne $st.root) { [void]$forest.Add(@{ node = $st.root; w = (Huff-TreeWeight $st.root) }) }
    [void]$forest.Add(@{ node = $leaf; w = $w })
    # 反复合并两最小，直至一棵
    while ($forest.Count -ge 2) {
        # 排序取最小两个（稳定：同权时先到的/叶优先——见契约「并列取先入森林者」约定）
        $sorted = $forest | Sort-Object { $_.w }
        $a = $sorted[0]; $b = $sorted[1]
        $inner = New-Node ($a.w + $b.w)
        $inner.left = $a.node; $inner.right = $b.node
        $forest.Remove($a) | Out-Null
        $forest.Remove($b) | Out-Null
        [void]$forest.Add(@{ node = $inner; w = ($a.w + $b.w) })
    }
    $st.root = $forest[0].node
    # 孤儿叶与 pending 更新：合并后全部叶已进树
    $st.leaves = @()
    $st.pending = $null
}

# ---------- runner ----------
function Run-Matrix([string]$adt, [string]$path) {
    $raw = [System.IO.File]::ReadAllText($path, [System.Text.Encoding]::UTF8)
    $json = $raw | ConvertFrom-Json
    if ($json.adt -ne $adt) { Write-Output "ADT MISMATCH: matrix=$($json.adt) expect=$adt"; exit 1 }
    $pass = 0; $fail = 0; $failDetail = @()
    $ci = 0
    foreach ($case in $json.cases) {
        $ci++
        $root = $null
        $rbroot = [ref]$null
        $huffSt = @{ root = $null; leaves = @(); pending = $null; pendingW = 0 }
        $size = 0
        $errExpected = $case.error
        $actualErr = $null
        $outIdx = 0
        $outs = @()
        foreach ($op in $case.ops) {
            $m = $op[0]
            try {
                switch ($m) {
                    'insert' {
                        if ($adt -eq 'avl') { $root = AVL-Insert $root ([int]$op[1]); $size++ }
                        elseif ($adt -eq 'rbtree') { RB-Insert $rbroot ([int]$op[1]); $size++ }
                        else {
                            $before = 0; if ($huffSt.root) { $before = (Huff-CountNodes $huffSt.root) }
                            Huff-Insert $huffSt ([int]$op[1])
                            $size = (Huff-CountNodes $huffSt.root)
                        }
                        $outs += $null
                    }
                    'erase' {
                        if ($adt -eq 'avl') { $root = AVL-Erase2 $root ([int]$op[1]); $size-- }
                        elseif ($adt -eq 'rbtree') {
                            if (-not $rbroot.Value) { throw "SIM-NOT_FOUND" }
                            $found = RB-Find $rbroot.Value ([int]$op[1])
                            if (-not $found) { throw "SIM-NOT_FOUND" }
                            RB-Delete $rbroot $found; $size--
                        }
                        else { throw "SIM-NOT_IMPLEMENTED-erase-$adt" }
                        $outs += $null
                    }
                    'find' {
                        if ($adt -eq 'avl') {
                            $cur = $root
                            while ($cur -and $cur.key -ne [int]$op[1]) {
                                if ([int]$op[1] -lt $cur.key) { $cur = $cur.left } else { $cur = $cur.right }
                            }
                            if (-not $cur) { throw "SIM-NOT_FOUND" }
                            $outs += $cur.key
                        } elseif ($adt -eq 'rbtree') {
                            $found = RB-Find $rbroot.Value ([int]$op[1])
                            if (-not $found) { throw "SIM-NOT_FOUND" }
                            $outs += $found.key
                        } else { throw "SIM-NOT_IMPLEMENTED-find-$adt" }
                    }
                    'contains' {
                        if ($adt -eq 'avl') {
                            $cur = $root; $found = $false
                            while ($cur) {
                                if ([int]$op[1] -eq $cur.key) { $found = $true; break }
                                if ([int]$op[1] -lt $cur.key) { $cur = $cur.left } else { $cur = $cur.right }
                            }
                            $outs += $found
                        } elseif ($adt -eq 'rbtree') {
                            $outs += [bool](RB-Find $rbroot.Value ([int]$op[1]))
                        } elseif ($adt -eq 'huffman') {
                            # 哈夫曼 contains：按**叶子权值**匹配（叶=用户插入的权值；内部和值非用户数据）
                            # 叶 = 无孩子的结点
                            $stack = New-Object System.Collections.Stack
                            if ($huffSt.root) { $stack.Push($huffSt.root) }
                            $leafVals = @()
                            while ($stack.Count -gt 0) {
                                $cur = $stack.Pop()
                                if (-not $cur.left -and -not $cur.right) { $leafVals = @($leafVals) + @($cur.key) }
                                if ($cur.left)  { $stack.Push($cur.left) }
                                if ($cur.right) { $stack.Push($cur.right) }
                            }
                            $outs += ($leafVals -contains [int]$op[1])
                        } else { throw "SIM-NOT_IMPLEMENTED-contains-$adt" }
                    }
                    'min' {
                        if ($adt -eq 'avl') {
                            if (-not $root) { throw "SIM-EMPTY" }
                            $cur = $root; while ($cur.left) { $cur = $cur.left }
                            $outs += $cur.key
                        } elseif ($adt -eq 'rbtree') {
                            if (-not $rbroot.Value) { throw "SIM-EMPTY" }
                            $cur = $rbroot.Value; while ($cur.left) { $cur = $cur.left }
                            $outs += $cur.key
                        } else { throw "SIM-NOT_IMPLEMENTED-min-$adt" }
                    }
                    'max' {
                        if ($adt -eq 'avl') {
                            if (-not $root) { throw "SIM-EMPTY" }
                            $cur = $root; while ($cur.right) { $cur = $cur.right }
                            $outs += $cur.key
                        } elseif ($adt -eq 'rbtree') {
                            if (-not $rbroot.Value) { throw "SIM-EMPTY" }
                            $cur = $rbroot.Value; while ($cur.right) { $cur = $cur.right }
                            $outs += $cur.key
                        } else { throw "SIM-NOT_IMPLEMENTED-max-$adt" }
                    }
                    'size' { $outs += $size }
                    'empty' { $outs += ($size -eq 0) }
                    'clear' { $root = $null; $rbroot = [ref]$null; $size = 0; $huffSt = @{ root = $null; leaves = @(); pending = $null; pendingW = 0 }; $outs += $null }
                    'assert_size' {
                        if ($size -ne [int]$op[1]) { throw "SIM-ASSERT_SIZE: got $size expect $($op[1])" }
                        $outs += $null
                    }
                    'assert_inorder' {
                        $rt = $root; if ($adt -eq 'rbtree') { $rt = $rbroot.Value }
                        if ($adt -eq 'huffman') { $rt = $huffSt.root }
                        $seq = Traverse $rt 'in'
                        $exp = @($op[1]); $ok = ($seq.Count -eq $exp.Count)
                        if ($ok) { for ($i = 0; $i -lt $exp.Count; $i++) { if ($seq[$i] -ne $exp[$i]) { $ok = $false; break } } }
                        if (-not $ok) { throw "SIM-ASSERT_INORDER: got [$($seq -join ',')] expect [$($exp -join ',')]" }
                        $outs += $null
                    }
                    'assert_preorder' {
                        if ($adt -eq 'huffman') { $rt = $huffSt.root } else { $rt = $root }
                        if ($adt -eq 'rbtree') { $rt = $rbroot.Value }
                        $seq = Traverse $rt 'pre'
                        $exp = @($op[1]); $ok = ($seq.Count -eq $exp.Count)
                        if ($ok) { for ($i = 0; $i -lt $exp.Count; $i++) { if ($seq[$i] -ne $exp[$i]) { $ok = $false; break } } }
                        if (-not $ok) { throw "SIM-ASSERT_PREORDER: got [$($seq -join ',')] expect [$($exp -join ',')]" }
                        $outs += $null
                    }
                    'assert_postorder' {
                        if ($adt -eq 'huffman') { $rt = $huffSt.root } else { $rt = $root }
                        if ($adt -eq 'rbtree') { $rt = $rbroot.Value }
                        $seq = Traverse $rt 'post'
                        $exp = @($op[1]); $ok = ($seq.Count -eq $exp.Count)
                        if ($ok) { for ($i = 0; $i -lt $exp.Count; $i++) { if ($seq[$i] -ne $exp[$i]) { $ok = $false; break } } }
                        if (-not $ok) { throw "SIM-ASSERT_POSTORDER: got [$($seq -join ',')] expect [$($exp -join ',')]" }
                        $outs += $null
                    }
                    'assert_items' {
                        if ($adt -eq 'huffman') {
                            # 层序
                            $seq = Traverse $huffSt.root 'level'
                        } else {
                            $rt = $root; if ($adt -eq 'rbtree') { $rt = $rbroot.Value }
                            $seq = if ($adt -eq 'avl' -or $adt -eq 'rbtree') { Traverse $rt 'in' } else { Traverse $rt 'level' }
                        }
                        $exp = @($op[1]); $ok = ($seq.Count -eq $exp.Count)
                        if ($ok) { for ($i = 0; $i -lt $exp.Count; $i++) { if ($seq[$i] -ne $exp[$i]) { $ok = $false; break } } }
                        if (-not $ok) { throw "SIM-ASSERT_ITEMS: got [$($seq -join ',')] expect [$($exp -join ',')]" }
                        $outs += $null
                    }
                    default { throw "SIM-UNKNOWN-OP: $m" }
                }
            } catch {
                $actualErr = $_.Exception.Message
                break
            }
        }
        if ($errExpected) {
            $codeMap = @{ 'KEY_EXISTS' = 'SIM-KEY_EXISTS'; 'NOT_FOUND' = 'SIM-NOT_FOUND'; 'EMPTY' = 'SIM-EMPTY' }
            $want = $codeMap[$errExpected]
            if ($actualErr -eq $want) { $pass++ }
            else { $fail++; $failDetail += "case ${ci}: error expect $errExpected got '$actualErr'" }
        } else {
            if ($actualErr) { $fail++; $failDetail += "case ${ci}: unexpected error '$actualErr'" }
            else {
                # out 对账
                $expOut = @($case.out)
                $ok = ($expOut.Count -eq $outs.Count)
                if ($ok) {
                    for ($i = 0; $i -lt $expOut.Count; $i++) {
                        $e = $expOut[$i]; $a = $outs[$i]
                        if ($null -eq $e) { if ($null -ne $a) { $ok = $false; break } }
                        elseif ($e -is [bool]) { if ($a -isnot [bool] -or $a -ne $e) { $ok = $false; break } }
                        else { if ($a -ne $e) { $ok = $false; break } }
                    }
                }
                if ($ok) { $pass++ } else { $fail++; $failDetail += "case ${ci}: out mismatch exp=[$($expOut -join ',')] got=[$($outs -join ',')]" }
            }
        }
    }
    Write-Output "== $adt : PASS $pass / FAIL $fail =="
    foreach ($d in $failDetail) { Write-Output $d }
    if ($fail -gt 0) { exit 1 }
}

Run-Matrix $Adt $MatrixPath

