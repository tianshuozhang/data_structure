$j = [System.IO.File]::ReadAllText('D:/data_structure/.cac/wp-t4b-sim/avl_clean.json', [System.Text.Encoding]::UTF8) | ConvertFrom-Json
for ($i = 0; $i -lt $j.cases.Count; $i++) {
    $c = $j.cases[$i]
    if ($c.ops.Count -ne $c.out.Count) {
        Write-Output ("case " + ($i+1) + ": ops=" + $c.ops.Count + " out=" + $c.out.Count)
    }
}
Write-Output "done"
