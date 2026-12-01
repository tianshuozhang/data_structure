$errs = $null
$tokens = $null
[void][System.Management.Automation.Language.Parser]::ParseFile('D:\data_structure\.cac\wp-t4b-sim\simulate.ps1', [ref]$tokens, [ref]$errs)
if ($errs) { $errs | ForEach-Object { Write-Output ($_.Message + ' @line ' + $_.Extent.StartLineNumber) } } else { Write-Output 'PARSE OK' }
