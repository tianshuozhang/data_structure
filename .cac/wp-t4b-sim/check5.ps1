$c = Get-Content -Raw -Encoding UTF8 'D:/data_structure/.cac/wp-t4b-sim/simulate.ps1'
$lines = $c -split "`r?`n"
# 输出 185-190 行的每个字符的 codepoint（检测隐藏字符）
for ($i = 185; $i -le 190; $i++) {
    $l = $lines[$i-1]
    Write-Output ("--- LINE ${i} (len " + $l.Length + ") ---")
    $hex = ($l.ToCharArray() | ForEach-Object { '{0:X4}' -f [int]$_ }) -join ' '
    Write-Output $hex
}
