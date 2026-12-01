# 独立最小复现：Traverse 的数组 + 运算
function New-Node([int]$key) { return @{ key = $key; left = $null; right = $null; h = 1; color = 'R' } }
function Traverse([object]$n, [string]$order) {
    if ($null -eq $n) { return ,@() }
    switch ($order) {
        'in'    { return (Traverse $n.left 'in') + @($n.key) + (Traverse $n.right 'in') }
    }
    return ,@()
}
$a = New-Node 5
$b = New-Node 3
$a.left = $b
$r = Traverse $a 'in'
Write-Output ("type: " + $r.GetType().FullName)
Write-Output ("count: " + $r.Count)
Write-Output ("values: " + ($r -join ','))
