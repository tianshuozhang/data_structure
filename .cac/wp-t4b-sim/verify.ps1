# 最终验收：三矩阵 FORMAT.md 合规检查
$ErrorActionPreference = 'Stop'
foreach ($n in 'avl','rbtree','huffman') {
    $path = 'D:/data_structure/spec/tests/' + $n + '.json'
    $j = [System.IO.File]::ReadAllText($path, [System.Text.Encoding]::UTF8) | ConvertFrom-Json
    $errs = @()
    # 1. adt/spec_version 必填
    if ($j.adt -ne $n) { $errs += 'adt mismatch' }
    if ($j.spec_version -ne 1) { $errs += 'spec_version != 1' }
    $errCodes = @()
    $opNames = @()
    foreach ($c in $j.cases) {
        # 2. error case 不写 out；非 error case out 长度 = ops 长度
        if ($c.error) {
            if ($c.out) { $errs += 'error case has out' }
            $errCodes += $c.error
        } else {
            if ($c.ops.Count -ne $c.out.Count) { $errs += ('out length mismatch in case') }
        }
        # 3. op 名收集
        foreach ($op in $c.ops) { $opNames += $op[0] }
    }
    # 4. 错误码必须在 errors.json
    $validCodes = 'EMPTY','BOUNDS','KEY_EXISTS','NOT_FOUND','INVALID'
    foreach ($ec in ($errCodes | Select-Object -Unique)) {
        if ($validCodes -notcontains $ec) { $errs += ('invalid error code: ' + $ec) }
    }
    # 5. op 名必须在词表+保留断言词
    $validOps = 'insert','erase','find','contains','min','max','size','empty','clear',
                'assert_size','assert_items','assert_inorder','assert_preorder','assert_postorder'
    foreach ($o in ($opNames | Select-Object -Unique)) {
        if ($validOps -notcontains $o) { $errs += ('invalid op: ' + $o) }
    }
    if ($errs.Count -eq 0) {
        Write-Output ('[' + $n + '] OK: cases=' + $j.cases.Count + ' errorCodes=[' + (($errCodes | Select-Object -Unique) -join ',') + '] ops=[' + (($opNames | Select-Object -Unique) -join ',') + ']')
    } else {
        Write-Output ('[' + $n + '] FAIL: ' + ($errs -join '; '))
    }
}
