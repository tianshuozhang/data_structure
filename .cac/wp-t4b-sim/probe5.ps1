# 修复版 Traverse v3：递归返回值先捕获再拼接（PowerShell 函数返回数组被逐元素展开的经典坑）
function New-Node([int]$key) { return @{ key = $key; left = $null; right = $null; h = 1; color = 'R' } }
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
$a = New-Node 5
$b = New-Node 3
$c = New-Node 8
$d = New-Node 1
$a.left = $b
$a.right = $c
$b.left = $d
$r = Traverse $a 'in'
Write-Output ("count: " + $r.Count)
Write-Output ("inorder: " + ($r -join ','))
$p = Traverse $a 'pre'
Write-Output ("preorder: " + ($p -join ','))
$q = Traverse $a 'post'
Write-Output ("postorder: " + ($q -join ','))
