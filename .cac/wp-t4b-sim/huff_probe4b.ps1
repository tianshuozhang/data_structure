# 找 Huff-Insert 的 bug：第二次 insert 后丢树。逐语句打印。
. {
    function New-Node([int]$key) { return @{ key = $key; left = $null; right = $null; h = 1; color = 'R' } }
    function Huff-Insert([hashtable]$st, [int]$w) {
        $leaf = New-Node $w
        $forest = New-Object System.Collections.ArrayList
        foreach ($l in $st.leaves) { [void]$forest.Add(@{ node = $l; w = $l.key }) }
        if ($null -ne $st.pending) { [void]$forest.Add(@{ node = $st.pending; w = $st.pendingW }) }
        [void]$forest.Add(@{ node = $leaf; w = $w })
        Write-Output ("  forest after collect: count=" + $forest.Count)
        while ($forest.Count -ge 2) {
            $sorted = $forest | Sort-Object { $_.w }
            $a = $sorted[0]; $b = $sorted[1]
            Write-Output ("  merging a.w=" + $a.w + " b.w=" + $b.w)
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
    $huffSt = @{ root = $null; leaves = @(); pending = $null; pendingW = 0 }
    Write-Output "insert(1):"
    Huff-Insert $huffSt 1
    Write-Output ("  root = " + $huffSt.root.key)
    Write-Output "insert(3):"
    Huff-Insert $huffSt 3
    Write-Output ("  root = " + $huffSt.root.key + " left = " + $huffSt.root.left + " right = " + $huffSt.root.right)
}
