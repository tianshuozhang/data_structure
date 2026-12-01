$c = Get-Content -Raw -Encoding UTF8 'D:/data_structure/.cac/wp-t4b-sim/simulate.ps1'
# 逐字符查找非 ASCII 但非 CJK 标点的可疑字符（如 BOM U+FEFF、U+FFFE、零宽字符）
$suspects = @()
$idx = 0
$line = 1
foreach ($ch in $c.ToCharArray()) {
    $code = [int]$ch
    if ($code -eq 10) { $line++ }
    if ($code -eq 0xFEFF -or $code -eq 0xFFFE -or $code -eq 0x200B -or $code -eq 0x200C -or $code -eq 0x200D -or $code -eq 0x2060 -or $code -eq 0x00A0) {
        $suspects += ("U+{0:X4} @line {1} col context: {2}" -f $code, $line, ($c.Substring([Math]::Max(0,$idx-10), 20) -replace "`r","" -replace "`n",""))
    }
    $idx++
}
if ($suspects.Count -eq 0) { Write-Output 'NO ZERO-WIDTH/BOM SUSPECTS' } else { $suspects }
# 检查花括号配对
$depth = 0
$line = 1
$stack = @()
foreach ($ch in $c.ToCharArray()) {
    if ([int]$ch -eq 10) { $line++ }
    if ($ch -eq '{') { $stack += $line }
    if ($ch -eq '}') {
        if ($stack.Count -eq 0) { Write-Output ("EXTRA } @line " + $line) }
        else { $stack = $stack[0..($stack.Count-2)] }
    }
}
Write-Output ("Unmatched { count: " + $stack.Count)
if ($stack.Count -gt 0) { Write-Output ("Unclosed { at lines: " + ($stack -join ',')) }
