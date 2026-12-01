# 修复版 Traverse：逗号包裹数组参数避免 + 展开为元素级算术
function New-Node([int]$key) { return @{ key = $key; left = $null; right = $null; h = 1; color = 'R' } }
function Traverse([object]$n, [string]$order) {
    if ($null -eq $n) { return ,@() }
    switch ($order) {
        'in'    { return (@(Traverse $n.left 'in') + @($n.key) + @(Traverse $n.right 'in')) }
        'pre'   { return (@($n.key) + @(Traverse $n.left 'pre') + @(Traverse $n.right 'pre')) }
        'post'  { return (@(Traverse $n.left 'post') + @(Traverse $n.right 'post') + @($n.key)) }
    }
    return ,@()
}
$a = New-Node 5
$b = New-Node 3
$c = New-Node 8
$a.left = $b
$a.right = $c
$r = Traverse $a 'in'
Write-Output ("type: " + $r.GetType().FullName)
Write-Output ("count: " + $r.Count)
Write-Output ("inorder: " + ($r -join ','))
$p = Traverse $a 'pre'
Write-Output ("preorder: " + ($p -join ','))
