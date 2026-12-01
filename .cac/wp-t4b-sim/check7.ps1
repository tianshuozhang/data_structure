$errs = $null
$tokens = $null
[void][System.Management.Automation.Language.Parser]::ParseFile('D:\data_structure\.cac\wp-t4b-sim\simulate.ps1', [ref]$tokens, [ref]$errs)
if ($errs) {
    foreach ($e in $errs) {
        Write-Output ($e.ErrorId + ' @line ' + $e.Extent.StartLineNumber + ' col ' + $e.Extent.StartColumnNumber)
    }
} else { Write-Output 'PARSE OK' }
