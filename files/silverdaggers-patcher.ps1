# Silver Daggers - Update & Play
# Downloads any new or changed Silver Daggers client files, then starts EverQuest.
# Started by "Play Silver Daggers.bat" in the EverQuest folder. Originals of replaced files are kept in silverdaggers-backup\
param([string]$BaseUrl = 'https://raw.githubusercontent.com/cdparr1-hash/silverdaggers-patch/main')
$ErrorActionPreference = 'Stop'
$eq = $PSScriptRoot
$Host.UI.RawUI.WindowTitle = 'Silver Daggers - Update & Play'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$web = New-Object Net.WebClient
$web.Headers['User-Agent'] = 'SilverDaggersPatcher'
$backup = Join-Path $eq 'silverdaggers-backup'

function Get-Sha($path) { if (Test-Path -LiteralPath $path) { (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLower() } else { '' } }

Write-Host 'Silver Daggers - checking for updates...' -ForegroundColor Cyan
try {
    if (-not (Test-Path (Join-Path $eq 'eqgame.exe'))) { throw 'This file must be in your EverQuest folder (next to eqgame.exe).' }
    $listUrl = "$BaseUrl/filelist.txt"
    if ($BaseUrl -like 'http*') { $listUrl += "?nocache=$([DateTime]::UtcNow.Ticks)" }
    $list = $web.DownloadString($listUrl)
    $changed = 0
    foreach ($line in ($list -split "`r?`n")) {
        if ($line -notmatch '^([0-9a-f]{64})\s+(\S.*)$') { continue }
        $sha = $Matches[1]; $rel = $Matches[2].Trim()
        if ($rel -match '\.\.' -or $rel -match '^[\\/]' -or $rel -match ':') { continue }   # stay inside the EQ folder
        $dest = Join-Path $eq $rel
        if ((Get-Sha $dest) -eq $sha) { continue }
        Write-Host "  updating $rel"
        $tmp = "$dest.download"
        $dir = Split-Path $dest -Parent; if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force $dir | Out-Null }
        $url = "$BaseUrl/files/" + (($rel -split '[\\/]' | ForEach-Object { [Uri]::EscapeDataString($_) }) -join '/')
        $web.DownloadFile($url, $tmp)
        if ((Get-Sha $tmp) -ne $sha) { Remove-Item $tmp -Force; throw "download of $rel was corrupted - try again" }
        if (Test-Path -LiteralPath $dest) {
            $b = Join-Path $backup $rel
            if (-not (Test-Path -LiteralPath $b)) { New-Item -ItemType Directory -Force (Split-Path $b -Parent) | Out-Null; Copy-Item -LiteralPath $dest $b }
        }
        Move-Item -LiteralPath $tmp $dest -Force
        $changed++
    }
    # One-time client fix: some RoF2 copies ship gequip5.s3d renamed to gequip5_original.s3d (missing weapon and armor models).
    $g5 = Join-Path $eq 'gequip5.s3d'; $g5o = Join-Path $eq 'gequip5_original.s3d'
    if (-not (Test-Path -LiteralPath $g5) -and (Test-Path -LiteralPath $g5o)) { Rename-Item -LiteralPath $g5o 'gequip5.s3d'; Write-Host '  fixed gequip5.s3d'; $changed++ }
    # SD-icon shortcuts to Play Silver Daggers.bat, in the EverQuest folder and on the desktop (made when missing).
    $ico = Join-Path $eq 'SilverDaggers.ico'; $bat = Join-Path $eq 'Play Silver Daggers.bat'
    if ((Test-Path -LiteralPath $ico) -and (Test-Path -LiteralPath $bat)) {
        $sh = New-Object -ComObject WScript.Shell
        foreach ($where in @($eq, [Environment]::GetFolderPath('Desktop'))) {
            $lnk = Join-Path $where 'Silver Daggers.lnk'
            if ($where -and -not (Test-Path -LiteralPath $lnk)) {
                try { $s = $sh.CreateShortcut($lnk); $s.TargetPath = $bat; $s.WorkingDirectory = $eq; $s.IconLocation = "$ico,0"; $s.Description = 'Silver Daggers - Update & Play'; $s.Save() } catch {}
            }
        }
    }
    if ($changed) { Write-Host "Updated $changed file(s)." -ForegroundColor Green } else { Write-Host 'Everything is up to date.' -ForegroundColor Green }
}
catch {
    Write-Host "Could not update: $($_.Exception.Message)" -ForegroundColor Yellow
    Write-Host 'Starting the game anyway in 5 seconds...'
    Start-Sleep 5
}

# Start EverQuest. To run it on one CPU core (helps if the game runs too fast), create an empty file named
# singlecore.txt in the EverQuest folder.
$exe = Join-Path $eq 'eqgame.exe'
if (Test-Path $exe) {
    $p = Start-Process -FilePath $exe -ArgumentList 'patchme' -WorkingDirectory $eq -PassThru
    if (Test-Path (Join-Path $eq 'singlecore.txt')) { Start-Sleep 2; try { $p.ProcessorAffinity = [IntPtr]1 } catch {} }
}
