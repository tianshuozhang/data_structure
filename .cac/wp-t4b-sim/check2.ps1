$c = Get-Content -Raw -Encoding UTF8 'D:/data_structure/.cac/wp-t4b-sim/simulate.ps1'
Write-Output ("Contains class HuffSim: " + $c.Contains('class HuffSim'))
# 检查 line 208 附近原始字符（含不可见字符）
$lines = $c -split "`r?`n"
for ($i = 205; $i -le 210; $i++) {
    $l = $lines[$i-1]
    Write-Output ("LINE ${i}: [" + ($l -replace ' ', '.') + "] len=" + $l.Length)
}
# 非 ASCII 字符分布
for ($i = 205; $i -le 210; $i++) {
    $l = $lines[$i-1]
    $idx = 0
    foreach ($ch in $l.ToCharArray()) {
        if ([int]$ch -gt 127) { Write-Output ("LINE ${i} col ${idx}: U+" + ('{0:X4}' -f [int]$ch)) }
        $idx++
    }
}
