# Huff-Insert 最小复现：为什么 insert(1) 后 size 是 1 而树是 [1]？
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
    $st = @{ root = $null; leaves = @(); pending = $null; pendingW = 0 }
    Huff-Insert $st 1
    Write-Output ("after insert(1): root key = " + $st.root.key)
    Huff-Insert $st 3
    Write-Output ("after insert(3): root key = " + $st.root.key + " left = " + $st.root.left.key + " right = " + $st.root.right.key)
    Write-Output ("inorder: " + ((Traverse $st.root 'in') -join ','))
    # 问题：case 2 里 insert(5) 后 assert_inorder([5]) 失败——因为 runner assert_inorder 用 $root 而非 huff root
}
