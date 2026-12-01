$errs = $null
$tokens = $null
[void][System.Management.Automation.Language.Parser]::ParseFile('D:\data_structure\.cac\wp-t4b-sim\simulate.ps1', [ref]$tokens, [ref]$errs)
$e = $errs[0]
Write-Output ('Message: ' + $e.Message)
Write-Output ('ErrorId: ' + $e.ErrorId)
Write-Output ('Extent line ' + $e.Extent.StartLineNumber + ' col ' + $e.Extent.StartColumnNumber + ' endline ' + $e.Extent.EndLineNumber + ' endcol ' + $e.Extent.EndColumnNumber)
Write-Output ('Text: [' + $e.Extent.Text + ']')
# 完整错误信息含位置上下文
Write-Output ('---- full toString ----')
Write-Output $e.ToString()
