# PowerShell tokenizer 行号口径与 awk 不同——直接找「tokenizer 眼中 line 162」
# 用 Get-Content 逐行（PowerShell 口径）取 line 162
$lines = [System.IO.File]::ReadAllLines('D:/data_structure/.cac/wp-t4b-sim/simulate.ps1', [System.Text.Encoding]::UTF8)
Write-Output ("total lines: " + $lines.Count)
for ($i = 160; $i -le 168; $i++) {
    Write-Output ("L" + $i + " (len " + $lines[$i-1].Length + "): " + $lines[$i-1].Substring(0, [Math]::Min(50, $lines[$i-1].Length)))
}
