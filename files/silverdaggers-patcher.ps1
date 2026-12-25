# Silver Daggers - Update & Play
# Downloads any new or changed Silver Daggers client files, then starts EverQuest.
# Started by "Play Silver Daggers.bat" in the EverQuest folder. Originals of replaced files are kept in silverdaggers-backup\
param([string]$BaseUrl = 'https://raw.githubusercontent.com/cdparr1-hash/silverdaggers-patch/main', [switch]$Relaunched, [switch]$NoWait)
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
    # Dec 22: GitHub serves "main" from a cache up to 5 minutes old (and ignores ?nocache). Ask for the newest commit and
    # download exactly that one; if that fails, use "main" as before.
    if ($BaseUrl -match '^https://raw\.githubusercontent\.com/([^/]+/[^/]+)/main$') {
        $repo = $Matches[1]
        try {
            $api = New-Object Net.WebClient
            $api.Headers['User-Agent'] = 'SilverDaggersPatcher'; $api.Headers['Accept'] = 'application/vnd.github.sha'
            $sha1 = $api.DownloadString("https://api.github.com/repos/$repo/commits/main").Trim()
            if ($sha1 -match '^[0-9a-f]{40}$') { $BaseUrl = "https://raw.githubusercontent.com/$repo/$sha1" }
        } catch {}
    }
    $listUrl = "$BaseUrl/filelist.txt"
    if ($BaseUrl -like 'http*') { $listUrl += "?nocache=$([DateTime]::UtcNow.Ticks)" }
    $list = $web.DownloadString($listUrl)
    $changed = 0; $inUse = 0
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
        # Dec 22: a file an open EverQuest window is using can't be replaced. Skip it, carry on with the rest, say so below.
        try { Move-Item -LiteralPath $tmp $dest -Force }
        catch {
            Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
            if (-not (Test-Path -LiteralPath $dest)) { throw }
            Write-Host "  $rel is in use, skipped for now" -ForegroundColor Yellow
            $inUse++; continue
        }
        $changed++
        if ($rel -eq 'silverdaggers-patcher.ps1') { $selfUpdated = $true }
    }
    # This patcher just updated itself: run the new version now (once), so its new steps happen in this same start.
    if ($selfUpdated -and -not $Relaunched) {
        Write-Host 'The updater itself was updated - continuing with the new version...' -ForegroundColor Cyan
        & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $eq 'silverdaggers-patcher.ps1') -BaseUrl $BaseUrl -Relaunched $(if ($NoWait) { '-NoWait' })
        exit
    }
    # Silver Daggers Guild Hall (Dec 20, take 2): the hall is now the third live guild hall's building, shipped above as
    # guildhall.eqg / .zon / _assets.txt (copies of the stock guildhall3.* files, which stay untouched). The earlier
    # Halls of Honor copy (guildhall.s3d etc.; the real hohonora.* files were never touched) would be drawn instead, so
    # its leftovers are moved into silverdaggers-backup\hoh-hall\ (delete that folder any time).
    $hoh = Join-Path $backup 'hoh-hall'
    foreach ($old in @('guildhall.s3d', 'guildhall_obj.s3d', 'guildhall_sounds.eff', 'guildhall_sndbnk.eff')) {
        $p = Join-Path $eq $old
        if (Test-Path -LiteralPath $p) {
            if (-not (Test-Path $hoh)) { New-Item -ItemType Directory -Force $hoh | Out-Null }
            Move-Item -LiteralPath $p (Join-Path $hoh $old) -Force
            Write-Host "  retired the old Halls of Honor hall file $old"; $changed++
        }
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
    if ($inUse) {
        Write-Host "$inUse file(s) could not be updated because EverQuest is still open." -ForegroundColor Yellow
        Write-Host 'To get them: close every EverQuest window, then start Play Silver Daggers again.' -ForegroundColor Yellow
        Start-Sleep 6
    }
    if ($changed) { Write-Host "Updated $changed file(s)." -ForegroundColor Green } elseif (-not $inUse) { Write-Host 'Everything is up to date.' -ForegroundColor Green }
}
catch {
    Write-Host "Could not update: $($_.Exception.Message)" -ForegroundColor Yellow
    Write-Host 'Going on without updates in 5 seconds...'
    Start-Sleep 5
}

# Silver Daggers names and descriptions (Dec 22): silverdaggers-dbstr.txt holds our own id^type^text lines. They are added
# to this client's own dbstr_us.txt (or replaced there), every other line stays exactly as it was. Original kept once in
# silverdaggers-backup\. Latin-1 keeps every byte of the file unchanged.
try {
    $ours = Join-Path $eq 'silverdaggers-dbstr.txt'; $dbstr = Join-Path $eq 'dbstr_us.txt'
    if ((Test-Path -LiteralPath $ours) -and (Test-Path -LiteralPath $dbstr)) {
        $latin = [Text.Encoding]::GetEncoding(28591)
        $old = [IO.File]::ReadAllText($dbstr, $latin); $new = $old
        foreach ($l in [IO.File]::ReadAllLines($ours, $latin)) {
            if ($l -notmatch '^(\d+\^\d+\^)') { continue }
            $key = $Matches[1]
            $at = if ($new.StartsWith($key, [StringComparison]::Ordinal)) { 0 } else { $p = $new.IndexOf("`n$key", [StringComparison]::Ordinal); if ($p -ge 0) { $p + 1 } else { -1 } }
            if ($at -ge 0) {
                $end = $new.IndexOf("`n", $at); if ($end -lt 0) { $end = $new.Length }
                $was = $new.Substring($at, $end - $at).TrimEnd("`r")
                if ($was -cne $l) { $new = $new.Substring(0, $at) + $l + $new.Substring($at + $was.Length) }
            } else {
                if (-not $new.EndsWith("`n")) { $new += "`r`n" }
                $new += "$l`r`n"
            }
        }
        if ($new -cne $old) {
            $b = Join-Path $backup 'dbstr_us.txt'
            if (-not (Test-Path -LiteralPath $b)) { New-Item -ItemType Directory -Force $backup | Out-Null; Copy-Item -LiteralPath $dbstr $b }
            [IO.File]::WriteAllText("$dbstr.new", $new, $latin)
            Move-Item -LiteralPath "$dbstr.new" $dbstr -Force
            Write-Host '  updated the Silver Daggers names and descriptions' -ForegroundColor Green
        }
    }
}
catch { Write-Host "Names and descriptions not updated: $($_.Exception.Message)" -ForegroundColor Yellow }

# The new armor, weapons and monsters: made from the player's own live EverQuest, or already there from the graphics pack.
# Without them the game does not start.
$go = $false
$gfx = Join-Path $eq 'silverdaggers-graphics.ps1'
$have = { (Test-Path (Join-Path $eq 'sdblackdarkelfplate.eqg')) -and (Test-Path (Join-Path $eq 'sdplainclothtan.eqg')) }
try {
    if ((Test-Path $gfx) -and (Test-Path (Join-Path $eq 'silverdaggers-graphics.dat'))) { $go = [bool](@(& $gfx -Game $eq) | Select-Object -Last 1) }
    else { $go = & $have; if (-not $go) { Write-Host 'The new graphics are missing and could not be downloaded. Check your internet connection and start again.' -ForegroundColor Yellow } }
}
catch { Write-Host "Could not check the new graphics: $($_.Exception.Message)" -ForegroundColor Yellow; $go = & $have }
if (-not $go) { Write-Host ''; Write-Host 'The game was not started.' -ForegroundColor Yellow; if (-not $NoWait) { [void](Read-Host 'Press Enter to close') }; exit 1 }

# Our loot window (Dec 25): the game only loads window files that are named in EQUI.xml, so add its line there (in every UI skin that
# has its own list), once. Original kept once in silverdaggers-backup\.
try {
    if (Test-Path -LiteralPath (Join-Path $eq 'uifiles\default\EQUI_SDLootWnd.xml')) {
        $latin = [Text.Encoding]::GetEncoding(28591)
        foreach ($skin in Get-ChildItem (Join-Path $eq 'uifiles') -Directory) {
            $ui = Join-Path $skin.FullName 'EQUI.xml'
            if (-not (Test-Path -LiteralPath $ui)) { continue }
            $old = [IO.File]::ReadAllText($ui, $latin)
            if ($old -match 'EQUI_SDLootWnd\.xml') { continue }
            $m = [regex]::Match($old, '[ \t]*</Composite>')
            if (-not $m.Success) { continue }
            $eol = if ($old.Contains("`r`n")) { "`r`n" } else { "`n" }
            $b = Join-Path $backup "uifiles\$($skin.Name)\EQUI.xml"
            if (-not (Test-Path -LiteralPath $b)) { New-Item -ItemType Directory -Force (Split-Path $b -Parent) | Out-Null; Copy-Item -LiteralPath $ui $b }
            [IO.File]::WriteAllText("$ui.new", $old.Insert($m.Index, "`t`t<Include>EQUI_SDLootWnd.xml</Include>$eol"), $latin)
            Move-Item -LiteralPath "$ui.new" $ui -Force
            Write-Host "  added the loot window to the $($skin.Name) UI" -ForegroundColor Green
        }
    }
}
catch { Write-Host "Loot window not added: $($_.Exception.Message)" -ForegroundColor Yellow }

# Graphics pack fix (Dec 23): some new monsters come in several colors, and the game only shows them when their section in
# Resources\moddat.ini has BDSEnable=1. Adds that line where the section exists without it. Players without the pack: nothing happens.
try {
    $mod = Join-Path $eq 'Resources\moddat.ini'
    if (Test-Path -LiteralPath $mod) {
        $latin = [Text.Encoding]::GetEncoding(28591)
        $old = [IO.File]::ReadAllText($mod, $latin); $new = $old
        foreach ($tag in @('DGV')) {
            $m = [regex]::Match($new, "(?ms)^\[$tag\][ \t]*\r?\n(.*?)(?=^\[|\z)")
            if ($m.Success -and $m.Groups[1].Value -notmatch '(?m)^BDSEnable=') { $new = $new.Insert($m.Groups[1].Index, "BDSEnable=1`r`n") }
        }
        if ($new -cne $old) {
            [IO.File]::WriteAllText("$mod.new", $new, $latin)
            Move-Item -LiteralPath "$mod.new" $mod -Force
            Write-Host '  updated the new monster colors' -ForegroundColor Green
        }
    }
}
catch { Write-Host "Monster colors not updated: $($_.Exception.Message)" -ForegroundColor Yellow }

# Bot Commands window (Dec 20). Once per character: add 12 bot command buttons on Actions > Socials page 10, switch the
# character to the SilverDaggers UI skin (default UI plus a titled "Bot Commands" hotbar 10) and show that window.
# Socials already on page 10
# are never overwritten. Originals go to silverdaggers-backup\ini\. Characters done are listed in silverdaggers-botui.txt
# (delete a name there to redo it).
function Set-IniValue([string]$text, [string]$section, [string]$key, [string]$value) {
    $lines = [Collections.Generic.List[string]]($text -split "`r?`n")
    $start = $lines.IndexOf("[$section]")
    if ($start -lt 0) { if ($lines[$lines.Count - 1] -eq '') { $lines.RemoveAt($lines.Count - 1) }; $lines.Add("[$section]"); $lines.Add("$key=$value"); return ($lines -join "`r`n") + "`r`n" }
    $end = $lines.Count
    for ($k = $start + 1; $k -lt $lines.Count; $k++) { if ($lines[$k] -like '`[*') { $end = $k; break } }
    for ($k = $start + 1; $k -lt $end; $k++) { if ($lines[$k] -like "$key=*") { $lines[$k] = "$key=$value"; return $lines -join "`r`n" } }
    $lines.Insert($start + 1, "$key=$value")
    return $lines -join "`r`n"
}
# Spell effects, undone (Dec 23): for a few hours the launcher turned on everybody's spell effects, which nobody had asked for.
# Puts back the player's own two settings from the copy made then, unless they changed them since. Nothing else is touched.
try {
    $fxMark = Join-Path $eq 'silverdaggers-spelleffects.txt'; $fxIni = Join-Path $eq 'eqclient.ini'
    $fxOld = Join-Path (Join-Path $backup 'ini') 'eqclient.ini.before-spelleffects'
    if ((Test-Path -LiteralPath $fxMark) -and (Get-Content -LiteralPath $fxMark -TotalCount 1) -eq 'done' -and -not (Get-Process eqgame -ErrorAction SilentlyContinue)) {
        if ((Test-Path -LiteralPath $fxIni) -and (Test-Path -LiteralPath $fxOld)) {
            $latin1 = [Text.Encoding]::GetEncoding(28591)
            $old = [IO.File]::ReadAllText($fxIni, $latin1); $new = $old; $was = [IO.File]::ReadAllText($fxOld, $latin1)
            foreach ($k in 'SpellParticleCastFilter', 'ActorParticleCastFilter') {
                $m = [regex]::Match($was, "(?m)^$k=(\d+)")
                if ($m.Success -and $new -match "(?m)^$k=24\s*$") { $new = Set-IniValue $new 'Defaults' $k $m.Groups[1].Value }
            }
            if ($new -cne $old) {
                [IO.File]::WriteAllText($fxIni, $new, $latin1)
                Write-Host '  put your spell effects setting back the way it was' -ForegroundColor Green
            }
        }
        Set-Content -LiteralPath $fxMark 'undone'
    }
}
catch { Write-Host "Spell effects setting skipped: $($_.Exception.Message)" -ForegroundColor Yellow }

# Temple bot buttons (Dec 22): one named button per Temple bot (summon it, invite it), once, for the test character Temple.
# Only on a computer Vassek plays from. Socials page 9 and page 2 of the main hot bar, each only if that page is empty.
# Marker: silverdaggers-temple.txt (delete it to do this again).
try {
    $tMark = Join-Path $eq 'silverdaggers-temple.txt'; $tIni = Join-Path $eq 'Temple_silverdaggers.ini'
    if ((Test-Path -LiteralPath (Join-Path $eq 'Vassek_silverdaggers.ini')) -and -not (Test-Path -LiteralPath $tMark)) {
        $t = ''
        if (Test-Path -LiteralPath $tIni) {
            $t = [IO.File]::ReadAllText($tIni)
            $bdir = Join-Path $backup 'ini'; if (-not (Test-Path $bdir)) { New-Item -ItemType Directory -Force $bdir | Out-Null }
            $b = Join-Path $bdir 'Temple_silverdaggers.ini.before-temple'; if (-not (Test-Path -LiteralPath $b)) { Copy-Item -LiteralPath $tIni $b }
        }
        if ($t -notmatch '(?m)^Page9Button\d+') {
            $tBots = 'Templecleric', 'Templeshaman', 'Templebard', 'Templechanter', 'Templerogue', 'Templezerker', 'Templewizard', 'Templenecro'
            $m = [regex]::Match($t, '(?ms)^\[HotButtons\]\r?\n(.*?)(?=^\[|\z)')
            $barFree = -not ($m.Success -and $m.Groups[1].Value -match '(?m)^Page2Button\d+=')
            for ($n = $tBots.Count; $n -ge 1; $n--) {
                $bot = $tBots[$n - 1]
                $t = Set-IniValue $t 'Socials' "Page9Button${n}Line3" "/invite $bot"
                $t = Set-IniValue $t 'Socials' "Page9Button${n}Line2" '/pause 3'
                $t = Set-IniValue $t 'Socials' "Page9Button${n}Line1" "#bot spawn $bot"
                $t = Set-IniValue $t 'Socials' "Page9Button${n}Color" '0'
                $t = Set-IniValue $t 'Socials' "Page9Button${n}Name" $bot
                if ($barFree) { $t = Set-IniValue $t 'HotButtons' "Page2Button$n" ('E' + (95 + $n) + ',@-1,0000000000000000,0,') }
            }
            [IO.File]::WriteAllText($tIni, $t, (New-Object Text.UTF8Encoding $false))
            Write-Host '  added the named bot buttons for Temple' -ForegroundColor Green
        }
        if (-not (Get-Process eqgame -ErrorAction SilentlyContinue)) { Set-Content -LiteralPath $tMark 'done' }
    }
}
catch { Write-Host "Temple bot buttons skipped: $($_.Exception.Message)" -ForegroundColor Yellow }

try {
    # Runs even when another EverQuest window is open (two-boxing). A character that is in game right now may save over
    # these changes when it camps, so a character only counts as done when this ran with no EverQuest open.
    $gameOpen = [bool](Get-Process eqgame -ErrorAction SilentlyContinue)
    if (Test-Path (Join-Path $eq 'uifiles\SilverDaggers\EQUI_HotButtonWnd.xml')) {
        $doneFile = Join-Path $eq 'silverdaggers-botui.txt'
        $done = @(); if (Test-Path -LiteralPath $doneFile) { $done = @(Get-Content -LiteralPath $doneFile) }
        $botButtons = @(
            @('Attack', '^attack spawned'), @('Hold', '^hold spawned'), @('Make Bot', '#makebot'), @('Follow', '^follow spawned'),
            @('Guard', '^guard spawned'), @('Summon', '^botsummon spawned'), @('Heal', '^cast regularheals'), @('Rez', '^cast resurrects'),
            @('Cure', '^cast cures'), @('Slow', '^cast slows'), @('Mez', '^cast mez'), @('Menu', '^menu'))
        $enc = New-Object Text.UTF8Encoding $false
        foreach ($ini in @(Get-ChildItem -LiteralPath $eq -Filter '*_silverdaggers.ini' | Where-Object { $_.Name -notlike 'UI_*' })) {
            $name = $ini.Name -replace '_silverdaggers\.ini$', ''
            $ui = Join-Path $eq ('UI_' + $ini.Name)
            # Dec 20: "done" is not forever. A character whose settings files were reset (no page 10 socials, or the UI
            # file lost the skin) is set up again; one that still has them is left alone.
            if ($done -contains $name) {
                $hasSocials = ([IO.File]::ReadAllText($ini.FullName)) -match '(?m)^Page10Button\d+'
                $hasSkin = (-not (Test-Path -LiteralPath $ui)) -or (([IO.File]::ReadAllText($ui)) -match '(?m)^UISkin=SilverDaggers\s*$')
                if ($hasSocials -and $hasSkin) { continue }
            }
            $bdir = Join-Path $backup 'ini'; if (-not (Test-Path $bdir)) { New-Item -ItemType Directory -Force $bdir | Out-Null }
            foreach ($f in @($ini.FullName, $ui)) { if (Test-Path -LiteralPath $f) { $b = Join-Path $bdir ((Split-Path $f -Leaf) + '.before-botui'); if (-not (Test-Path -LiteralPath $b)) { Copy-Item -LiteralPath $f $b } } }
            $text = [IO.File]::ReadAllText($ini.FullName)
            if ($text -notmatch '(?m)^Page10Button\d+') {
                for ($n = 1; $n -le $botButtons.Count; $n++) {
                    $text = Set-IniValue $text 'Socials' "Page10Button${n}Line1" $botButtons[$n - 1][1]
                    $text = Set-IniValue $text 'Socials' "Page10Button${n}Color" '0'
                    $text = Set-IniValue $text 'Socials' "Page10Button${n}Name" $botButtons[$n - 1][0]
                }
                # Attack takes bots off hold first (Hold then Attack would otherwise leave them standing)
                $text = Set-IniValue $text 'Socials' 'Page10Button1Line1' '^hold clear spawned'
                $text = Set-IniValue $text 'Socials' 'Page10Button1Line2' '^attack spawned'
                [IO.File]::WriteAllText($ini.FullName, $text, $enc)
            }
            if (Test-Path -LiteralPath $ui) {
                $t = [IO.File]::ReadAllText($ui)
                $t = Set-IniValue $t 'Main' 'UISkin' 'SilverDaggers'
                foreach ($kv in @(@('Show', '1'), @('ShowSpinner', '0'), @('WidthWindowed', '200'), @('HeightWindowed', '170'), @('RestoreWidthWindowed', '200'), @('RestoreHeightWindowed', '170'))) {
                    $t = Set-IniValue $t 'HotButtonWnd10' $kv[0] $kv[1]
                }
                [IO.File]::WriteAllText($ui, $t, $enc)
            }
            if (-not $gameOpen) { Add-Content -LiteralPath $doneFile $name }
            Write-Host "  added the Bot Commands window for $name" -ForegroundColor Green
        }
        # Put the 12 bot buttons on the Bot Commands window (hotbar 10, page 1), once per character, only when that
        # page is still empty. A social on a hotbar is saved as E<index>, index = (social page - 1) * 12 + (button - 1),
        # so Socials page 10 is E108-E119. Characters done are listed in silverdaggers-botui2.txt.
        $done2File = Join-Path $eq 'silverdaggers-botui2.txt'
        $done2 = @(); if (Test-Path -LiteralPath $done2File) { $done2 = @(Get-Content -LiteralPath $done2File) }
        foreach ($ini in @(Get-ChildItem -LiteralPath $eq -Filter '*_silverdaggers.ini' | Where-Object { $_.Name -notlike 'UI_*' })) {
            $name = $ini.Name -replace '_silverdaggers\.ini$', ''
            $text = [IO.File]::ReadAllText($ini.FullName)
            if ($text -notmatch '(?m)^Page10Button1Name=') { continue }   # social buttons not set up yet
            $m = [regex]::Match($text, '(?ms)^\[HotButtons10\]\r?\n(.*?)(?=^\[|\z)')
            # Dec 20: a character on the done list whose bot hotbar is empty again (settings reset) is filled again
            if ($done2 -contains $name -and $m.Success -and $m.Groups[1].Value -match '(?m)^Page1Button\d+=') { continue }
            if (-not ($m.Success -and $m.Groups[1].Value -match '(?m)^Page1Button\d+=')) {
                $bdir = Join-Path $backup 'ini'; if (-not (Test-Path $bdir)) { New-Item -ItemType Directory -Force $bdir | Out-Null }
                $b = Join-Path $bdir ($ini.Name + '.before-botui2'); if (-not (Test-Path -LiteralPath $b)) { Copy-Item -LiteralPath $ini.FullName $b }
                for ($n = 12; $n -ge 1; $n--) { $text = Set-IniValue $text 'HotButtons10' "Page1Button$n" ('E' + (107 + $n) + ',@-1,0000000000000000,0,') }
                [IO.File]::WriteAllText($ini.FullName, $text, $enc)
                Write-Host "  filled the Bot Commands window for $name" -ForegroundColor Green
            }
            if (-not $gameOpen) { Add-Content -LiteralPath $done2File $name }
        }
        # Dec 20: the window's Attack button now clears hold first. Fix characters set up before that: only an Attack
        # button that is still exactly our original one line. No marker file; a fixed button simply no longer matches.
        foreach ($ini in @(Get-ChildItem -LiteralPath $eq -Filter '*_silverdaggers.ini' | Where-Object { $_.Name -notlike 'UI_*' })) {
            $text = [IO.File]::ReadAllText($ini.FullName)
            if ($text -match '(?m)^Page10Button1Name=Attack\s*$' -and $text -match '(?m)^Page10Button1Line1=\^attack spawned\s*$' -and $text -notmatch '(?m)^Page10Button1Line2=') {
                $text = Set-IniValue $text 'Socials' 'Page10Button1Line1' '^hold clear spawned'
                $text = Set-IniValue $text 'Socials' 'Page10Button1Line2' '^attack spawned'
                [IO.File]::WriteAllText($ini.FullName, $text, $enc)
                Write-Host ('  Attack button now clears hold first for ' + ($ini.Name -replace '_silverdaggers\.ini$', '')) -ForegroundColor Green
            }
            # Dec 20: Release did the same as Attack (which now clears hold), so that button became Make Bot (#makebot,
            # the step-by-step bot maker). Only a Release button that is still exactly our original one is changed.
            $text = [IO.File]::ReadAllText($ini.FullName)
            if ($text -match '(?m)^Page10Button3Name=Release\s*$' -and $text -match '(?m)^Page10Button3Line1=\^release spawned\s*$' -and $text -notmatch '(?m)^Page10Button3Line2=') {
                $text = Set-IniValue $text 'Socials' 'Page10Button3Name' 'Make Bot'
                $text = Set-IniValue $text 'Socials' 'Page10Button3Line1' '#makebot'
                [IO.File]::WriteAllText($ini.FullName, $text, $enc)
                Write-Host ('  Release button is now Make Bot for ' + ($ini.Name -replace '_silverdaggers\.ini$', '')) -ForegroundColor Green
            }
        }
    }
}
catch { Write-Host "Bot Commands window setup skipped: $($_.Exception.Message)" -ForegroundColor Yellow }

# Start EverQuest. To run it on one CPU core (helps if the game runs too fast), create an empty file named
# singlecore.txt in the EverQuest folder.
$exe = Join-Path $eq 'eqgame.exe'
if (Test-Path $exe) {
    $p = Start-Process -FilePath $exe -ArgumentList 'patchme' -WorkingDirectory $eq -PassThru
    if (Test-Path (Join-Path $eq 'singlecore.txt')) { Start-Sleep 2; try { $p.ProcessorAffinity = [IntPtr]1 } catch {} }
}
