# 找出解析器认为 189 行 } 之前的 token 流断层：解析 tokens 列出 165-195 行范围
$errs = New-Object System.Collections.ArrayList
$tokens = New-Object System.Collections.ArrayList
[void][System.Management.Automation.Language.Parser]::ParseFile('D:\data_structure\.cac\wp-t4b-sim\simulate.ps1', [ref]$tokens, [ref]$errs)
foreach ($t in $tokens) {
    if ($t.Extent.StartLineNumber -ge 180 -and $t.Extent.StartLineNumber -le 190) {
        Write-Output ($t.Extent.StartLineNumber.ToString().PadLeft(3) + ':' + $t.Extent.StartColumnNumber.ToString().PadLeft(3) + ' ' + $t.Kind.ToString().PadRight(16) + ' [' + $t.Text + ']')
    }
}
