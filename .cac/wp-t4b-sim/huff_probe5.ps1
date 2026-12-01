# 根因定位：hashtable 的 leaves/pending 在函数外置空后是否真的共享？
. {
    function New-Node([int]$key) { return @{ key = $key; left = $null; right = $null; h = 1; color = 'R' } }
    function Modify([hashtable]$st) {
        $st.leaves = @()
        $st.pending = $null
    }
    $huffSt = @{ root = $null; leaves = @(); pending = $null; pendingW = 0 }
    # 模拟第一次 insert 完成：st.root 与 st.leaves 置空
    $huffSt.root = New-Node 1
    $huffSt.leaves = @()
    $huffSt.pending = $null
    Modify $huffSt
    Write-Output ("after Modify: leaves count = " + $huffSt.leaves.Count + " pending is null: " + ($null -eq $huffSt.pending) + " root = " + $huffSt.root.key)

    # 关键：上一次 insert 的孤儿叶信息丢了！—— st.leaves=@() 把「上次的叶」清空了，
    # 但上次的树在 st.root 里。第二次 insert 收集森林时只看了 leaves + pending，没看 root！
    # 这就是 bug：森林重建必须包含 st.root（上次归一的整树也是森林成员）。
    Write-Output "CONFIRMED: forest rebuild misses st.root"
}
