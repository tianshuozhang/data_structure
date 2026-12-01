# 三层探针：完整复现 runner 中的调用方式（$st 从循环体重建、函数写入）
. {
    function New-Node([int]$key) { return @{ key = $key; left = $null; right = $null; h = 1; color = 'R' } }
    function Traverse([object]$n, [string]$order) {
        if ($null -eq $n) { return @() }
        $l = @(); $r = @()
        if ($n.left)  { $l = @(Traverse $n.left $order) }
        if ($n.right) { $r = @(Traverse $n.right $order) }
        switch ($order) {
            'in'    { return @($l) + @($n.key) + @($r) }
            'pre'   { return @($n.key) + @($l) + @($r) }
        }
        return @()
    }
    function Huff-Insert([hashtable]$st, [int]$w) {
        $leaf = New-Node $w
        $forest = New-Object System.Collections.ArrayList
        foreach ($l in $st.leaves) { [void]$forest.Add(@{ node = $l; w = $l.key }) }
        if ($null -ne $st.pending) { [void]$forest.Add(@{ node = $st.pending; w = $st.pendingW }) }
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
        $st.leaves = @()
        $st.pending = $null
    }

    # 关键差异复现：huff_probeb.ps1 中 Huff-Insert 定义在 . { } 块内且 st 也定义在块内——成功；
    # runner 中 st 每次 case 重建。逐案例模拟：
    foreach ($weights in @(@(1), @(1,3), @(1,2,3), @(5,3,8,2))) {
        $huffSt = @{ root = $null; leaves = @(); pending = $null; pendingW = 0 }
        foreach ($w in $weights) { Huff-Insert $huffSt $w }
        $pre = Traverse $huffSt.root 'pre'
        $ino = Traverse $huffSt.root 'in'
        Write-Output ("weights [" + ($weights -join ',') + "] size=?(n/a) preorder=[" + ($pre -join ',') + "] inorder=[" + ($ino -join ',') + "]")
    }
}
