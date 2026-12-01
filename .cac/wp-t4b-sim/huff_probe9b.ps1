# contains 语义探针：叶权值 vs 全结点值
. {
    function New-Node([int]$key) { return @{ key = $key; left = $null; right = $null; h = 1; color = 'R' } }
    function Traverse([object]$n, [string]$order) {
        if ($null -eq $n) { return @() }
        $l = @(); $r = @()
        if ($n.left)  { $l = @(Traverse $n.left $order) }
        if ($n.right) { $r = @(Traverse $n.right $order) }
        switch ($order) {
            'in'    { return @($l) + @($n.key) + @($r) }
        }
        return @()
    }
    # {1,3}：树 4(1,3)。contains(1)=true contains(3)=true contains(4)=? contains(9)=false
    $root = New-Node 4
    $root.left = New-Node 1
    $root.right = New-Node 3
    $vals = @(Traverse $root 'in')
    Write-Output ("all node values: " + ($vals -join ','))
    Write-Output ("contains 1: " + ($vals -contains 1))
    Write-Output ("contains 3: " + ($vals -contains 3))
    Write-Output ("contains 4 (internal sum): " + ($vals -contains 4))
}
