# Automated in-game regression test for Showdown round resolution and the map draft.
#
# Builds the current Classes plus Tests/ShowdownTieProbe with UCC, then runs a
# dedicated server and two real clients (Red and Blue) on DM-Rankin. The probe
# mutator plays four scripted rounds:
#   1. both players pick on the map, then trade kills in the same frame (red first): draw
#   2. same-frame trade with blue dying first: draw
#   3. both pick with the RANDOM button; a single kill: blue scores normally and
#      the round summary lists the kill and the survivor
#   4. blue lets the pick timer run out (auto-assigned and told so), then
#      disconnects mid-round: red scores promptly
# and checks the floor plan, pins, hit-test and click path along the way.
#
# Needs the local runtime copies that are kept out of git (see .gitignore):
#   Version1_20261017  - UCC build runtime (System + make.ini)
#   Reliability_20261017 - server System plus RedClient/BlueClient System folders
#
# Usage:  powershell -NoProfile -ExecutionPolicy Bypass -File Tests\run-tie-test.ps1
#         add -Manual to start a two-client play session with no scripted picks.
#         add -ReleaseDir Releases\v4 to test a packaged release's Showdown_vN.u
#         instead of building Classes (only the probe is compiled, against it).
#         add -KeepRuntime to keep the ~400 MB runtime copy after the run (it is
#         deleted by default; logs and screenshots are kept in -Work).
#         -Clean only deletes the runtime copy, e.g. after a -Manual session.
#         add -ExtraPackages <file.u,...> -ExtraMutators <Pkg.Class,...> to run
#         alongside another mod, e.g. WSUT:
#           -ExtraPackages G:\...\WSUTComp_V30.u -ExtraMutators WSUTComp_V30.MutUTComp
param(
    [string]$Project = (Split-Path -Parent $PSScriptRoot),
    [string]$Work = (Join-Path $env:TEMP ('ShowdownTieTest-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))),
    [int]$Port = 18217,
    [int]$TimeoutSeconds = 420,
    [switch]$Manual,
    [string]$ReleaseDir,
    [string[]]$ExtraPackages = @(),
    [string[]]$ExtraMutators = @(),
    [switch]$KeepRuntime,
    [switch]$Clean
)
$ErrorActionPreference = 'Stop'

$buildRuntime = Join-Path $Project 'Version1_20261017'
$testRuntime = Join-Path $Project 'Reliability_20261017'
foreach ($p in @("$buildRuntime\System\UCC.exe", "$buildRuntime\make.ini", "$testRuntime\System\UCC.exe",
                 "$testRuntime\RedClient\System\UT2004.exe", "$testRuntime\BlueClient\System\UT2004.exe")) {
    if (!(Test-Path $p)) { throw "Missing local runtime file: $p" }
}
if (Test-Path $Work) { throw "Work folder already exists: $Work" }
New-Item -ItemType Directory $Work | Out-Null

# UCC.exe and UT2004.exe always run from this one folder. Windows Firewall asks
# about every new executable path, so a fresh copy per run would prompt each time;
# here one "Allow" covers every run. Logs and screenshots are copied to $Work.
$run = Join-Path $Project 'Tests\.runtime'
$busy = Get-CimInstance Win32_Process -Filter "Name='UCC.exe' OR Name='UT2004.exe'" |
    Where-Object { $_.ExecutablePath -and $_.ExecutablePath.StartsWith($run, [StringComparison]::OrdinalIgnoreCase) }
if ($busy) { throw "A test is still running from $run (PIDs $($busy.ProcessId -join ', ')); close it first." }
# Game processes can hold their files briefly after exiting, so retry the delete.
function Remove-TestRuntime {
    for ($i = 0; $i -lt 10 -and (Test-Path $run); $i++) {
        try { Remove-Item $run -Recurse -Force -ErrorAction Stop } catch { Start-Sleep 1 }
    }
    if (Test-Path $run) { Write-Warning "Could not fully remove $run; the next run will retry." }
}
Remove-TestRuntime
if ($Clean) { Remove-Item $Work -Recurse -Force; Write-Host "Removed $run"; return }

# --- Build showdown + probe in an isolated copy of the build runtime --------------
# $core is the game package under test: showdown (built from Classes) or a release's Showdown_vN.
$core = 'showdown'
$build = Join-Path $run 'build'
New-Item -ItemType Directory -Force "$build\showdown\Classes", "$build\ShowdownTieProbe\Classes" | Out-Null
Copy-Item "$buildRuntime\System" "$build\System" -Recurse
Get-ChildItem "$build\System" -Include 'showdown.u', 'showdown.ucl', 'Showdown_v*', 'ShowdownVersionProbe.*', 'ShowdownTieProbe.*', '*.log' -Recurse | Remove-Item -Force
if ($ReleaseDir) {
    $released = Get-ChildItem (Join-Path $ReleaseDir 'System') -Filter 'Showdown_v*.u' | Select-Object -First 1
    if (!$released) { throw "No Showdown_vN.u in $ReleaseDir\System" }
    $core = $released.BaseName
    Copy-Item (Join-Path $ReleaseDir "System\$core.*") "$build\System"
} else {
    Copy-Item "$Project\Classes\*.uc" "$build\showdown\Classes"
}
Copy-Item "$Project\Tests\ShowdownTieProbe\Classes\*.uc" "$build\ShowdownTieProbe\Classes"
$ini = (Get-Content "$buildRuntime\make.ini" -Raw) -replace '(?m)^EditPackages=ShowdownVersionProbe\r?\n', ''
$ini = $ini -replace '(?m)^EditPackages=showdown\r?$', "EditPackages=$core`r`nEditPackages=ShowdownTieProbe"
Set-Content "$build\make.ini" $ini -Encoding ASCII
Push-Location "$build\System"
try {
    $out = & .\UCC.exe make "-ini=$build\make.ini" -silent 2>&1 | Out-String
} finally { Pop-Location }
$out | Set-Content "$Work\build-output.txt"
if ($out -notmatch 'Success - 0 error\(s\)') {
    if (!$KeepRuntime) { Remove-TestRuntime }
    throw "UCC build failed; see $Work\build-output.txt"
}
if ($out -notmatch ', 0 warning\(s\)') { Write-Warning 'UCC reported warnings; see build-output.txt' }
Write-Host "Built ShowdownTieProbe.u against $core.u"

# --- Fresh server and client runtimes -----------------------------------------------
$test = Join-Path $run 'test'
Copy-Item "$testRuntime\System" "$test\System" -Recurse
foreach ($c in 'RedClient', 'BlueClient') {
    New-Item -ItemType Directory -Force "$test\$c\ScreenShots" | Out-Null
    Copy-Item "$testRuntime\$c\System" "$test\$c\System" -Recurse
    $cfg = "$test\$c\System\ShowdownTest.ini"
    (Get-Content $cfg) -replace '^WindowedViewportX=.*', 'WindowedViewportX=1280' -replace '^WindowedViewportY=.*', 'WindowedViewportY=720' | Set-Content $cfg
}
foreach ($d in "$test\System", "$test\RedClient\System", "$test\BlueClient\System") {
    Get-ChildItem $d -Include 'showdown.u', 'showdown.ucl', 'Showdown_v*', 'ShowdownProbe.*', '*.log' -Recurse | Remove-Item -Force
    Copy-Item "$build\System\$core.u", "$build\System\ShowdownTieProbe.u" $d
    foreach ($ext in 'ucl', 'int') { if (Test-Path "$build\System\$core.$ext") { Copy-Item "$build\System\$core.$ext" $d } }
}
foreach ($d in "$test\System", "$test\RedClient\System", "$test\BlueClient\System") {
    foreach ($pkg in $ExtraPackages) { Copy-Item $pkg $d }
}
if ($ExtraMutators.Count -gt 0) {
    # A mod's warmup (WSUT: bEnableWarmup) holds the match until players ready up and
    # resets every score meanwhile, which would hide Showdown's own scoring.
    # The mod may have no section yet (it writes its defaults on first save), so add one.
    $srv = "$test\System\ShowdownTest.ini"
    $cfg = (Get-Content $srv) -replace '^bEnableWarmup=.*', 'bEnableWarmup=False'
    foreach ($m in $ExtraMutators) {
        if (!($cfg -contains "[$m]")) { $cfg += @('', "[$m]", 'bEnableWarmup=False') }
    }
    $cfg | Set-Content $srv
}
(Get-Content "$test\System\showdown.ini") -replace '^RoundTimeLimit=.*', 'RoundTimeLimit=60' | Set-Content "$test\System\showdown.ini"

# --- Run ---------------------------------------------------------------------------
$url = "DM-Rankin?game=ShowdownTieProbe.ShowdownTieGame?MinPlayers=0?NumBots=0"
$mutators = @($ExtraMutators)
if ($Manual) { $url += '?TieManual=1' } else { $mutators = @('ShowdownTieProbe.MutShowdownTie') + $mutators }
if ($mutators.Count -gt 0) { $url += '?Mutator=' + ($mutators -join ',') }
# Console output is unbuffered, so it keeps a crash message the log file may lose.
$server = Start-Process "$test\System\UCC.exe" -WorkingDirectory "$test\System" -PassThru `
    -RedirectStandardOutput "$test\server-console.txt" -RedirectStandardError "$test\server-console-err.txt" -ArgumentList `
    "server `"$url`" -port=$Port -ini=ShowdownTest.ini -log=Tie-Server.log -lanplay -nosound -forcelogflush"
Start-Sleep 6
$clients = @()
foreach ($c in @(@('RedClient', 'ShowdownRed', 0), @('BlueClient', 'ShowdownBlue', 1))) {
    $clients += Start-Process "$test\$($c[0])\System\UT2004.exe" -WorkingDirectory "$test\$($c[0])\System" -PassThru -ArgumentList `
        "127.0.0.1:$Port`?Name=$($c[1])`?Team=$($c[2]) -newwindow -ini=ShowdownTest.ini -userini=User.ini -log=Tie-$($c[0]).log -lanplay -windowed -forcelogflush"
    Start-Sleep 4
}
if ($Manual) {
    Write-Host "Manual session running (server PID $($server.Id)). Close the windows when done. Logs: $test (replaced by the next run)"
    return
}

# The probe mutator exits the server cleanly when it finishes, which flushes the log.
if (!$server.WaitForExit($TimeoutSeconds * 1000)) {
    Stop-Process -Id $server.Id -Force
    Write-Warning "Server did not finish within $TimeoutSeconds s"
}
foreach ($p in $clients) { if (!$p.HasExited) { Stop-Process -Id $p.Id -Force; $p.WaitForExit(10000) | Out-Null } }

# Keep this run's logs and screenshots; the runtime folder is replaced next run.
foreach ($d in 'System', 'RedClient\System', 'BlueClient\System', 'RedClient\ScreenShots', 'BlueClient\ScreenShots') {
    $dest = Join-Path "$Work\test" $d
    New-Item -ItemType Directory -Force $dest | Out-Null
    Get-ChildItem (Join-Path $test $d) -File -ErrorAction SilentlyContinue |
        Where-Object { $_.Extension -in '.log', '.png', '.bmp' } | Copy-Item -Destination $dest
}
Copy-Item "$test\server-console*.txt" "$Work\test" -ErrorAction SilentlyContinue
if (!$KeepRuntime) { Remove-TestRuntime }
$test = "$Work\test"
$log = "$test\System\Tie-Server.log"
$lines = if (Test-Path $log) { Select-String -Path $log -Pattern 'SHOWDOWNTIE|ScriptWarning' | ForEach-Object { $_.Line } } else { @() }
$lines | ForEach-Object { Write-Host $_ }
$summary = $lines | Where-Object { $_ -match 'SHOWDOWNTIE summary' } | Select-Object -Last 1
$warnings = @($lines | Where-Object { $_ -match 'ScriptWarning' }).Count
if (!$summary -or $summary -notmatch 'failures=0' -or $summary -match 'aborted' -or $warnings -gt 0) {
    Write-Host "FAILED (script warnings: $warnings). Logs: $test" -ForegroundColor Red
    exit 1
}
Write-Host "PASSED. Logs: $test" -ForegroundColor Green
