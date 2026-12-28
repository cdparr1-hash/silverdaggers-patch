# Silver Daggers - rebuild filelist.txt from everything in .\files (run after adding or changing a patch file).
# Paths in filelist.txt are relative to the player's EverQuest folder.
$root  = Join-Path $PSScriptRoot 'files'
$lines = Get-ChildItem $root -Recurse -File | Sort-Object FullName | ForEach-Object {
    $rel = $_.FullName.Substring($root.Length + 1)
    '{0}  {1}' -f (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash.ToLower(), $rel
}
[IO.File]::WriteAllLines((Join-Path $PSScriptRoot 'filelist.txt'), [string[]]$lines, (New-Object Text.UTF8Encoding $false))
Write-Host "filelist.txt: $($lines.Count) files"
