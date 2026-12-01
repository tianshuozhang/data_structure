# 修复版 Traverse v2：不用 switch 分支 return（switch 会展开管道返回），用结果变量
function New-Node([int]$key) { return @{ key = $key; left = $null; right = $null; h = 1; color = 'R' } }
function Traverse([object]$n, [string]$order) {
    if ($null -eq $n) { return ,@() }
    $result = @()
    switch ($order) {
        'in'    { $result = @(Traverse $n.left 'in') + @($n.key) + @(Traverse $n.right 'in') }
        'pre'   { $result = @($n.key) + @(Traverse $n.left 'pre') + @(Traverse $n.right 'pre') }
        'post'  { $result = @(Traverse $n.left 'post') + @(Traverse $n.right 'post') + @($n.key) }
    }
    return ,$result
}
$a = New-Node 5
$b = New-Node 3
$c = New-Node 8
$d = New-Node 1
$a.left = $b
$a.right = $c
$b.left = $d
$r = Traverse $a 'in'
Write-Output ("type: " + $r.GetType().FullName)
Write-Output ("count: " + $r.Count)
Write-Output ("inorder: " + ($r -join ','))
$p = Traverse $a 'pre'
Write-Output ("preorder: " + ($p -join ','))
$q = Traverse $a 'post'
Write-Output ("postorder: " + ($q -join ','))
