# 复现 case 3：insert(1) 后 assert_size 预期 2 但模拟器给 1
# 原因：插入第一个叶时森林只有一棵（无合并发生），结点数=1。
# 我的草稿预期值错了：insert(1) 后 size 应为 1（只有叶 1，没有合并）。
# 但从教学角度（教材哈夫曼构造），单叶不成树——设计问题浮现：
#   「立即归一」语义下 insert(1); insert(3) 才产生 2 结点树。
# 修正矩阵预期：insert(1) 后 size=1、preorder=[1]。
. {
    function New-Node([int]$key) { return @{ key = $key; left = $null; right = $null; h = 1; color = 'R' } }
    function Huff-TreeWeight([object]$n) {
        if ($null -eq $n) { return 0 }
        return $n.key + (Huff-TreeWeight $n.left) + (Huff-TreeWeight $n.right)
    }
    function Huff-CountNodes([object]$n) {
        if ($null -eq $n) { return 0 }
        return 1 + (Huff-CountNodes $n.left) + (Huff-CountNodes $n.right)
    }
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
    function Huff-Insert([hashtable]$st, [int]$w) {
        $leaf = New-Node $w
        $forest = New-Object System.Collections.ArrayList
        if ($null -ne $st.root) { [void]$forest.Add(@{ node = $st.root; w = (Huff-TreeWeight $st.root) }) }
        [void]$forest.Add(@{ node = $leaf; w = $w })
        while ($forest.Count -ge 2) {
            $sorted = $forest | Sort-Object { $_.w }
            $a = $sorted[0]; $b = $sorted[1]
            $inner = New-Node ($a.w + $b.w)
            $inner.left = $a.node; $inner.right = $b.node
            $forest.Remove($a) | Out-Null
            $forest.Remove($b) | Out-Null
            [void]$forest.Add(@{ node = $inner; w = ($a.w + $b.w) })
        }
        $st.root = $forest[0].node
    }

    # 教材标准序列对账：{5,29,7,8,14,23,3,11}（严蔚敏哈夫曼例）
    $st = @{ root = $null }
    foreach ($w in 5,29,7,8,14,23,3,11) {
        Huff-Insert $st $w
        Write-Output ("after insert(" + $w + "): nodes=" + (Huff-CountNodes $st.root) + " preorder=[" + ((Traverse $st.root 'pre') -join ',') + "]")
    }
    Write-Output ""
    # 序列 {1,2,3} 与 {5,3,8,2}
    $st2 = @{ root = $null }
    foreach ($w in 1,2,3) {
        Huff-Insert $st2 $w
        Write-Output ("{1,2,3} after insert(" + $w + "): nodes=" + (Huff-CountNodes $st2.root) + " level=[" + ((Traverse $st2.root 'level') -join ',') + "] pre=[" + ((Traverse $st2.root 'pre') -join ',') + "] in=[" + ((Traverse $st2.root 'in') -join ',') + "] post=[" + ((Traverse $st2.root 'post') -join ',') + "]")
    }
    Write-Output ""
    $st3 = @{ root = $null }
    foreach ($w in 5,3,8,2) {
        Huff-Insert $st3 $w
        Write-Output ("{5,3,8,2} after insert(" + $w + "): nodes=" + (Huff-CountNodes $st3.root) + " level=[" + ((Traverse $st3.root 'level') -join ',') + "]")
    }
    Write-Output ""
    $st4 = @{ root = $null }
    foreach ($w in 1,3) {
        Huff-Insert $st4 $w
        Write-Output ("{1,3} after insert(" + $w + "): nodes=" + (Huff-CountNodes $st4.root) + " level=[" + ((Traverse $st4.root 'level') -join ',') + "] pre=[" + ((Traverse $st4.root 'pre') -join ',') + "] in=[" + ((Traverse $st4.root 'in') -join ',') + "] post=[" + ((Traverse $st4.root 'post') -join ',') + "]")
    }
}
