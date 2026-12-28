# Silver Daggers: bot buttons for characters made while the game is running.
# newchar.ps1 -Eq <folder> -Name <character>   sets up one character now
# newchar.ps1 -Eq <folder>                     waits for new characters until the game is closed
param([string]$Eq, [string]$Name = '', [int]$MaxSeconds = 0)
$enc = New-Object Text.UTF8Encoding $false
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
$botButtons = @(
    @('Attack', '^attack spawned'), @('Hold', '^hold spawned'), @('Make Bot', '#makebot'), @('Follow', '^follow spawned'),
    @('Guard', '^guard spawned'), @('Summon', '^botsummon spawned'), @('Heal', '^cast regularheals'), @('Rez', '^cast resurrects'),
    @('Cure', '^cast cures'), @('Slow', '^cast slows'), @('Mez', '^cast mez'), @('Menu', '^menu'))
# Adds what is missing to <name>_silverdaggers.ini; buttons that are already there are never touched. True = something was added.
function Add-BotButtons([string]$eq, [string]$name) {
    $f = Join-Path $eq "${name}_silverdaggers.ini"; $old = ''
    if (Test-Path -LiteralPath $f) {
        $old = [IO.File]::ReadAllText($f)
        $bdir = Join-Path $eq 'silverdaggers-backup\ini'; if (-not (Test-Path $bdir)) { New-Item -ItemType Directory -Force $bdir | Out-Null }
    }
    $text = $old
    if ($text -notmatch '(?m)^Page10Button\d+') {
        for ($n = 12; $n -ge 1; $n--) {
            $text = Set-IniValue $text 'Socials' "Page10Button${n}Line1" $botButtons[$n - 1][1]
            $text = Set-IniValue $text 'Socials' "Page10Button${n}Color" '0'
            $text = Set-IniValue $text 'Socials' "Page10Button${n}Name" $botButtons[$n - 1][0]
        }
        $text = Set-IniValue $text 'Socials' 'Page10Button1Line1' '^hold clear spawned'
        $text = Set-IniValue $text 'Socials' 'Page10Button1Line2' '^attack spawned'
    }
    $m = [regex]::Match($text, '(?ms)^\[HotButtons10\]\r?\n(.*?)(?=^\[|\z)')
    if (-not ($m.Success -and $m.Groups[1].Value -match '(?m)^Page1Button\d+=')) {
        for ($n = 12; $n -ge 1; $n--) { $text = Set-IniValue $text 'HotButtons10' "Page1Button$n" ('E' + (107 + $n) + ',@-1,0000000000000000,0,') }
    }
    if ($text -ceq $old) { return $false }
    if ($old -ne '') { $b = Join-Path $bdir "${name}_silverdaggers.ini.before-newchar"; if (-not (Test-Path -LiteralPath $b)) { [IO.File]::WriteAllText($b, $old, $enc) } }
    [IO.File]::WriteAllText($f, $text, $enc)
    return $true
}
# What we know per character, kept between games: a time = we filled the bar then, and the game has not saved it since;
# ok = the game saved the bar with buttons on it, so it stays the player's own from then on.
$stateFile = Join-Path $Eq 'silverdaggers-botbar.txt'; $state = @{}
if (Test-Path -LiteralPath $stateFile) { foreach ($l in [IO.File]::ReadAllLines($stateFile)) { $p = $l -split '=', 2; if ($p.Count -eq 2) { $state[$p[0]] = $p[1] } } }
function Set-BarState([string]$who, [string]$value) {
    if ($state[$who] -eq $value) { return }
    $state[$who] = $value; [IO.File]::WriteAllLines($stateFile, [string[]]@($state.Keys | Sort-Object | ForEach-Object { "$_=$($state[$_])" }), $enc)
}
function Get-Stamp([string]$who) { [string][IO.File]::GetLastWriteTimeUtc((Join-Path $Eq "${who}_silverdaggers.ini")).Ticks }
$looked = @{}
# A character who was logged in while we filled the bar: the game saves its own empty bar over ours when they leave.
# Fill it again then, ready for the next login.
function Watch-BotBars {
    foreach ($f in @(Get-ChildItem -LiteralPath $Eq -Filter '*_silverdaggers.ini')) {
        if ($f.Name -like 'UI_*') { continue }
        $who = $f.Name -replace '_silverdaggers\.ini$', ''; if ($state[$who] -eq 'ok') { continue }
        $t = [string]$f.LastWriteTimeUtc.Ticks
        if ($t -eq $state[$who] -or $t -eq $looked[$who]) { continue }
        if (((Get-Date).ToUniversalTime() - $f.LastWriteTimeUtc).TotalSeconds -lt 1.5) { continue }   # the game may still be saving
        $looked[$who] = $t; $text = [IO.File]::ReadAllText($f.FullName)
        if ($text -notmatch '(?m)^Page10Button3Line1=#makebot') { continue }
        $m = [regex]::Match($text, '(?ms)^\[HotButtons10\]\r?\n(.*?)(?=^\[|\z)')
        if ($m.Success -and $m.Groups[1].Value -match '(?m)^Page1Button\d+=') { Set-BarState $who 'ok' }
        elseif (Add-BotButtons $Eq $who) { Set-BarState $who (Get-Stamp $who); Write-Host "$(Get-Date -Format 'HH:mm:ss.fff')  bot bar filled again for $who" }
    }
}
if ($Name -ne '') { if (Add-BotButtons $Eq $Name) { Set-BarState $Name (Get-Stamp $Name); $true } else { $false }; exit }
$exe = Join-Path $Eq 'eqgame.exe'
function Test-Game { [bool](Get-Process eqgame -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $exe }) }
# only one helper at a time per game folder
$one = New-Object Threading.Mutex $false, ('SilverDaggersNewChar_' + ($Eq.ToLower() -replace '[^a-z0-9]', '_'))
try { if (-not $one.WaitOne(0)) { exit } } catch [Threading.AbandonedMutexException] {}
if (-not $MaxSeconds) { for ($k = 0; $k -lt 60 -and -not (Test-Game); $k++) { Start-Sleep 1 } }   # a slow start of the game is fine
$fresh = @{}   # characters made in this game: looked after for 2 minutes, in case the game writes its own empty file over ours
$known = @{}; Get-ChildItem -LiteralPath $Eq -Filter 'UI_*_silverdaggers.ini' | ForEach-Object { $known[$_.Name] = 1 }
$w = New-Object IO.FileSystemWatcher $Eq, '*_silverdaggers.ini'; $w.NotifyFilter = 'FileName'
$end = if ($MaxSeconds) { (Get-Date).AddSeconds($MaxSeconds) } else { [DateTime]::MaxValue }
while ((Get-Date) -lt $end -and ($MaxSeconds -or (Test-Game))) {
    $r = $w.WaitForChanged('Created', 3000)
    # the look file (UI_...) of a new character comes first, a few seconds before its button file: be there before the game reads it
    foreach ($u in @(Get-ChildItem -LiteralPath $Eq -Filter 'UI_*_silverdaggers.ini')) {
        if ($known[$u.Name]) { continue }
        $known[$u.Name] = 1; $fresh[($u.Name -replace '^UI_', '' -replace '_silverdaggers\.ini$', '')] = (Get-Date).AddMinutes(2)
        $who = $u.Name -replace '^UI_', '' -replace '_silverdaggers\.ini$', ''
        try { if (Add-BotButtons $Eq $who) { Set-BarState $who (Get-Stamp $who); Write-Host "$(Get-Date -Format 'HH:mm:ss.fff')  bot buttons ready for $who" } } catch { Write-Host "  bot buttons for $who skipped: $($_.Exception.Message)" }
    }
    foreach ($who in @($fresh.Keys)) {
        try { if (Add-BotButtons $Eq $who) { Set-BarState $who (Get-Stamp $who); Write-Host "$(Get-Date -Format 'HH:mm:ss.fff')  bot buttons put back for $who" } } catch {}
        if ((Get-Date) -gt $fresh[$who]) { $fresh.Remove($who) }
    }
    try { Watch-BotBars } catch {}
}
