$c = Get-Content -Raw -Encoding UTF8 'D:/data_structure/.cac/wp-t4b-sim/simulate.ps1'
# 检查整文件的花括号配对并输出不配对位置
$depth = 0
$line = 1
$stack = New-Object System.Collections.Stack
$i = 0
while ($i -lt $c.Length) {
    $ch = $c[$i]
    if ($ch -eq "`n") { $line++ }
    if ($ch -eq '{') { $stack.Push($line) }
    if ($ch -eq '}') {
        if ($stack.Count -eq 0) { Write-Output ("EXTRA } @line " + $line) }
        else { [void]$stack.Pop() }
    }
    $i++
}
Write-Output ("Unclosed { lines: " + ($stack -join ','))
# 还要检查 ( ) 配对
$stack2 = New-Object System.Collections.Stack
$line = 1
$i = 0
while ($i -lt $c.Length) {
    $ch = $c[$i]
    if ($ch -eq "`n") { $line++ }
    if ($ch -eq '(') { $stack2.Push($line) }
    if ($ch -eq ')') {
        if ($stack2.Count -eq 0) { Write-Output ("EXTRA ) @line " + $line) }
        else { [void]$stack2.Pop() }
    }
    $i++
}
Write-Output ("Unclosed ( lines: " + ($stack2 -join ','))
