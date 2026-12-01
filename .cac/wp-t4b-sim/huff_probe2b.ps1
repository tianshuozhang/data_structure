# Huff-Insert 深挖：st 是 hashtable，函数内 $st.root = ... 是否真的写回？
. {
    function New-Node([int]$key) { return @{ key = $key; left = $null; right = $null; h = 1; color = 'R' } }
    function Test-Set([hashtable]$st, [object]$v) {
        $st.root = $v
    }
    $st = @{ root = $null }
    $n = New-Node 42
    Test-Set $st $n
    Write-Output ("hashtable param assign works: " + ($null -ne $st.root) + " key = " + $st.root.key)

    # 检查 Sort-Object 稳定性与 hashtable 排序问题
    $forest = New-Object System.Collections.ArrayList
    [void]$forest.Add(@{ node = (New-Node 1); w = 1 })
    [void]$forest.Add(@{ node = (New-Node 3); w = 3 })
    $sorted = $forest | Sort-Object { $_.w }
    Write-Output ("sorted count: " + $sorted.Count + " type: " + $sorted.GetType().FullName)
    $a = $sorted[0]; $b = $sorted[1]
    Write-Output ("a.w = " + $a.w + " b.w = " + $b.w)
    # ArrayList.Remove 在 PowerShell 5.1 对 hashtable 的行为检查
    $inner = New-Node ($a.w + $b.w)
    $inner.left = $a.node; $inner.right = $b.node
    $removed = $forest.Remove($a)
    Write-Output ("Remove(a) returned: " + $removed + " forest count now: " + $forest.Count)
    $forest.Remove($b) | Out-Null
    Write-Output ("after Remove(b): " + $forest.Count)
    [void]$forest.Add(@{ node = $inner; w = ($a.w + $b.w) })
    Write-Output ("final forest count: " + $forest.Count + " node key: " + $forest[0].node.key + " left: " + $forest[0].node.left.key + " right: " + $forest[0].node.right.key)
}
