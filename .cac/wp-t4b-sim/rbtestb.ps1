# RB-Insert-Fixup 旋转参数传值方式验证：RotateLeft($root, $z) 的 $z 引用是否在旋转后失效
. {
    function New-Node([int]$key) { return @{ key = $key; left = $null; right = $null; h = 1; color = 'R'; parent = $null } }
    function RB-RotateLeft([object]$root, [object]$x) {
        $y = $x.right
        $x.right = $y.left
        if ($y.left) { $y.left.parent = $x }
        $y.parent = $x.parent
        if (-not $x.parent) { $root = $y }
        elseif ($x -eq $x.parent.left) { $x.parent.left = $y }
        else { $x.parent.right = $y }
        $y.left = $x
        $x.parent = $y
        return $root
    }
    function RB-RotateRight([object]$root, [object]$y) {
        $x = $y.left
        $y.left = $x.right
        if ($x.right) { $x.right.parent = $y }
        $x.parent = $y.parent
        if (-not $y.parent) { $root = $x }
        elseif ($y -eq $y.parent.left) { $y.parent.left = $x }
        else { $y.parent.right = $x }
        $x.right = $y
        $y.parent = $x
        return $root
    }
    function Traverse([object]$n, [string]$order) {
        if ($null -eq $n) { return @() }
        $l = @(); $r = @()
        if ($n.left)  { $l = @(Traverse $n.left $order) }
        if ($n.right) { $r = @(Traverse $n.right $order) }
        switch ($order) {
            'pre'   { return @($n.key) + @($l) + @($r) }
        }
        return @()
    }

    # 复现 case 6: insert 10,5,30,20 → 期望先序?
    $root = $null
    # insert 10
    $z10 = New-Node 10; $z10.color = 'B'; $root = $z10
    # insert 5: 父 10 黑? 根是黑——10 已黑，5 直接插入为红，父黑 → 不修复
    $z5 = New-Node 5; $z5.parent = $z10; $z10.left = $z5; $z5.color = 'R'
    # insert 30: 父 10 黑 → 红
    $z30 = New-Node 30; $z30.parent = $z10; $z10.right = $z30; $z30.color = 'R'
    # insert 20: 父 30 红，叔 5 红 → 变色：30 B, 5 B, 10 R → 循环：z=10 是根，退出，根染黑
    $z20 = New-Node 20; $z20.parent = $z30; $z30.left = $z20; $z20.color = 'R'
    # 手动 fixup:
    $z30.color = 'B'; $z5.color = 'B'; $z10.color = 'R'
    $z10.color = 'B'
    Write-Output ("case6 preorder: " + ((Traverse $root 'pre') -join ','))
    Write-Output ("rbtree insert 10,5,30,20 无需旋转，先序应为 10,5,30,20（我草稿的 [20,10,5,30] 是错的）")
}
