New-Variable -Name errs -Value $null -Force
New-Variable -Name tokens -Value $null -Force
[void][System.Management.Automation.Language.Parser]::ParseFile('D:/data_structure/.cac/wp-t4b-sim/simulate.ps1', [ref]$tokens, [ref]$errs)
foreach ($t in $tokens) {
    if ($t.Kind -eq 'Comment' -and $t.Extent.Text -like '*function*') {
        Write-Output ('LINE ' + $t.Extent.StartLineNumber + ' LEN ' + $t.Extent.Text.Length)
        Write-Output ('TEXT: ' + $t.Extent.Text)
        Write-Output '----'
    }
}
