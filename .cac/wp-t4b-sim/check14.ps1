[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
# PowerShell tokenizer 眼中的第 162 行内容（Get-Content 是 162 行空白？不对——342 行文件 tokenizer 也应 342 行）
# 直接以 tokenizer 口径重演：按 \n 分行后取 index 161
$txt = [System.IO.File]::ReadAllText('D:/data_structure/.cac/wp-t4b-sim/simulate.ps1', [System.Text.Encoding]::UTF8)
$parts = $txt.Split([char]10)
Write-Output ("split count: " + $parts.Count)
# tokenizer line 162 = parts[161]
$l = $parts[161]
Write-Output ("parts[161] length: " + $l.Length)
Write-Output ("parts[161]: [" + $l + "]")
# 但 tokenizer 给 comment 到 col 182 —— 说明 line 162 在 tokenizer 眼中不是空的！
# 检查 parts[161] 是否含 \r？CR count = 0。
# 尝试：tokenizer 可能把 CRLF 的 \r 也算？无 CR。或者 tokenizer 的 line 1 对应 parts[0]+1？
for ($i = 158; $i -le 166; $i++) {
    Write-Output ("parts[" + ($i-1) + "] len " + $parts[$i-1].Length + ": " + $parts[$i-1].Substring(0, [Math]::Min(40, $parts[$i-1].Length)))
}
