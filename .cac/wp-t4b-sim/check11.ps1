$txt = [System.IO.File]::ReadAllText('D:/data_structure/.cac/wp-t4b-sim/simulate.ps1', [System.Text.Encoding]::UTF8)
Write-Output ("U+000B (vertical tab): " + $txt.Contains([char]0x000B))
Write-Output ("U+000C (form feed): " + $txt.Contains([char]0x000C))
Write-Output ("U+0085 (NEL): " + $txt.Contains([char]0x0085))
Write-Output ("U+2028: " + $txt.Contains([char]0x2028))
Write-Output ("U+2029: " + $txt.Contains([char]0x2029))
# 定位 line 162 的原始串：从 161 个 \n 后到下一个 \n
$idx = 0
for ($i = 0; $i -lt 161; $i++) { $idx = $txt.IndexOf("`n", $idx) + 1 }
$end = $txt.IndexOf("`n", $idx)
$line162 = $txt.Substring($idx, $end - $idx)
Write-Output ("LINE 162 raw length: " + $line162.Length)
$hex = ($line162.ToCharArray() | Select-Object -Last 20 | ForEach-Object { '{0:X4}' -f [int]$_ }) -join ' '
Write-Output ("LAST 20 chars: " + $hex)
