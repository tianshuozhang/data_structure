# 定位：第二次 insert 后 root 还是旧根？st.root 引用替换是否生效
. {
    function New-Node([int]$key) { return @{ key = $key; left = $null; right = $null; h = 1; color = 'R' } }
    function Huff-TreeWeight([object]$n) {
        if ($null -eq $n) { return 0 }
        return $n.key + (Huff-TreeWeight $n.left) + (Huff-TreeWeight $n.right)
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
    $st = @{ root = $null }
    Huff-Insert $st 1
    Write-Output ("after insert(1): root=" + $st.root.key)
    Huff-Insert $st 3
    Write-Output ("after insert(3): root=" + $st.root.key + " root.left=" + $st.root.left.key + " root.right=" + $st.root.right.key)
    Huff-Insert $st 2
    Write-Output ("after insert(2): root=" + $st.root.key + " root.left=" + $st.root.left.key + " root.right=" + $st.root.right.key)
}
