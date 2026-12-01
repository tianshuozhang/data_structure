# 模拟 PowerShell tokenizer 对逐字符的行推进：找行号 162 对应的 \n 索引
$txt = [System.IO.File]::ReadAllText('D:/data_structure/.cac/wp-t4b-sim/simulate.ps1', [System.Text.Encoding]::UTF8)
$nls = @()
for ($i = 0; $i -lt $txt.Length; $i++) { if ($txt[$i] -eq "`n") { $nls += $i } }
Write-Output ("total newlines: " + $nls.Count)
# 第 161 个 \n 结束 line 161；line 162 从 nls[160]+1 到 nls[161]
$start = $nls[160] + 1
$end = $nls[161]
$line = $txt.Substring($start, $end - $start)
Write-Output ("LINE 162 length: " + $line.Length)
Write-Output ("LINE 162 text: " + $line)
