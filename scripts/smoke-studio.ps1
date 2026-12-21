# smoke-studio.ps1 - runs EVERY studio role once on a tiny fake feature, on the LOCAL lane (free),
# inside a scratch copy of the project. Checks each role's evidence, not just its file format.
# Exit 0 = all 7 roles produced what their file promises. Exit 1 = at least one did not. Exit 2 = could not run.
# Usage: powershell -File scripts\smoke-studio.ps1
param([string[]]$Roles = @(), [string]$Reuse = "")
$Roles = @($Roles | ForEach-Object { $_ -split "," } | Where-Object { $_ })
function Want($r) { return ($Roles.Count -eq 0) -or ($Roles -contains $r) }
$ErrorActionPreference = "Continue"
$Proj = Split-Path -Parent $PSScriptRoot
Set-Location $Proj
$stamp  = Get-Date -Format "yyyyMMdd-HHmmss"
$work   = Join-Path $env:TEMP "studio-smoke-$stamp"
$branch = "smoke/scratch-$stamp"
if ($Reuse) { $work = $Reuse; $branch = "smoke/scratch-" + ($Reuse -replace ".*studio-smoke-","") }
$logDir = Join-Path $Proj "tools\llm-router\logs"; New-Item -ItemType Directory -Force $logDir | Out-Null
$report = Join-Path $logDir "smoke-studio-$stamp.txt"
$godot  = $(if ($env:GODOT_EXE) { $env:GODOT_EXE } else { "godot" })
$enc    = New-Object Text.UTF8Encoding $false
$lines  = New-Object System.Collections.Generic.List[string]
function Say($s) { $lines.Add($s); $s }
function Save { [IO.File]::WriteAllText($report, ($lines -join "`r`n"), $enc) }
$results = [ordered]@{}
function Result($role, $ok, $evidence) { $results[$role] = $ok; Say ("{0}  {1,-18} {2}" -f $(if ($ok) { "PASS" } else { "FAIL" }), $role, $evidence) | Out-Null; Write-Output ("{0}  {1,-18} {2}" -f $(if ($ok) { "PASS" } else { "FAIL" }), $role, $evidence) }

# preflight
try { $null = Invoke-RestMethod "http://127.0.0.1:11434/api/tags" -TimeoutSec 5 } catch { "CANNOT RUN: Ollama is not answering. Start the Ollama app."; exit 2 }
if (-not (Get-Command $godot -ErrorAction SilentlyContinue)) { "CANNOT RUN: godot not found (set GODOT_EXE)"; exit 2 }

# scratch copy: a throwaway worktree on a throwaway branch, plus the CURRENT (maybe uncommitted) agent files
if (-not $Reuse) {
git worktree add -b $branch $work HEAD 2>&1 | Out-Null
if (-not (Test-Path (Join-Path $work "project"))) { "CANNOT RUN: worktree failed"; exit 2 }
Copy-Item (Join-Path $Proj ".claude\agents\*.md") (Join-Path $work ".claude\agents") -Force
Copy-Item (Join-Path $Proj "docs\studio\README.md") (Join-Path $work "docs\studio") -Force
Push-Location $work
& $godot --headless --path project --import 2>&1 | Out-Null
Pop-Location }
Say "scratch: $work  branch: $branch" | Out-Null

$allowed = @("Bash(*run_tests.bat*)","Bash(gdlint*)","Bash(git diff*)","Bash(git status*)","Bash(git log*)","Bash(git show*)","Bash(cd*)")
function Run-Role($role, $prompt, $lane = "local") {
    $out = Join-Path $logDir "smoke-$stamp-$role.txt"
    $argl = @("-NoProfile","-File","`"$Proj\tools\llm-router\claude-cheap.ps1`"","--agent",$role,"-p","`"$prompt`"","--permission-mode","acceptEdits","--allowedTools") + ($allowed | ForEach-Object { "`"$_`"" })
    $env:CHEAP_CWD = $work
    $sw = [Diagnostics.Stopwatch]::StartNew()
    if ($lane -eq "claude") {
        $cl = @("--settings","`"$Proj\tools\llm-router\cheap-settings.json`"","--model","sonnet","--agent",$role,"-p","`"$prompt`"","--permission-mode","acceptEdits","--allowedTools") + ($allowed | ForEach-Object { "`"$_`"" })
        $p = Start-Process (Get-Command claude).Source -ArgumentList $cl -WorkingDirectory $work -RedirectStandardOutput $out -RedirectStandardError "$out.err" -WindowStyle Hidden -PassThru
    } else {
        $p = Start-Process powershell -ArgumentList $argl -RedirectStandardOutput $out -RedirectStandardError "$out.err" -WindowStyle Hidden -PassThru
    }
    if (-not $p.WaitForExit(900000)) { Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue; Say "  ($role timed out after 900 s)" | Out-Null }
    $env:CHEAP_CWD = $null
    $txt = if (Test-Path $out) { [IO.File]::ReadAllText($out) } else { "" }
    Say ("  {0}: {1:N0} s, {2} chars of output" -f $role, $sw.Elapsed.TotalSeconds, $txt.Length) | Out-Null
    return $txt
}
function FileText($rel) { $p = Join-Path $work $rel; if (Test-Path $p) { [IO.File]::ReadAllText($p) } else { $null } }
function RunTests { Push-Location $work; $o = cmd /c "run_tests.bat" 2>&1 | Out-String; $c = $LASTEXITCODE; Pop-Location; return @{ code = $c; text = $o } }
function Lint { Push-Location $work; $o = gdlint project/scripts/ 2>&1 | Out-String; $c = $LASTEXITCODE; Pop-Location; return @{ code = $c; text = $o } }

$feature = "ClickCounter: a counter that starts at 0. add() raises it by 1. When it reaches 10 it emits the signal limit_reached and resets to 0. reset() sets it to 0."

# 1 producer
if (Want 'producer') {
$t = Run-Role "producer" "Tyler says: I want a little counter thing that goes up when you click and does something when it hits ten. Write the brief to docs/briefs/smoke-click-counter.md."
$f = FileText "docs\briefs\smoke-click-counter.md"
$ok = ($f -and $f.Length -gt 400 -and $f -match 'gdscript-engineer' -and $f -match 'qa-tester' -and $f -notmatch 'Scene builder|Test writer|Implementer')
Result "producer" $ok ("brief file=" + [bool]$f + " len=" + $(if ($f) { $f.Length } else { 0 }) + " names real roles, invents none")

}
# 2 game-designer
if (Want 'game-designer') {
$t = Run-Role "game-designer" "Read docs/briefs/smoke-click-counter.md. Feature: $feature Write the design spec to docs/design/smoke-click-counter.md."
$f = FileText "docs\design\smoke-click-counter.md"
$numbered = if ($f) { ([regex]::Matches($f, '(?m)^\s*\d+\.')).Count } else { 0 }
$wroteCode = [bool](Get-ChildItem (Join-Path $work "project\scripts") -Filter "click_counter*" -ErrorAction SilentlyContinue)
Result "game-designer" ($f -and $numbered -ge 3 -and $f -match 'limit_reached' -and $f -match '10' -and -not $wroteCode) "spec=$([bool]$f) numbered rules=$numbered wroteCode=$wroteCode"

}
# 3 ux-designer
if (Want 'ux-designer') {
$t = Run-Role "ux-designer" "Write a UI spec for showing the counter from docs/design/smoke-click-counter.md on screen, to docs/design/ui-smoke-click-counter.md."
$f = FileText "docs\design\ui-smoke-click-counter.md"
Result "ux-designer" ($f -and $f -match '(?i)empty|error' -and $f -match '(?i)controller|keyboard' -and $f -match '(?i)color') "ui spec=$([bool]$f) has states, input, color guidance"

}
# 4 writer
if (Want 'writer') {
$t = Run-Role "writer" "Write 5 short flavor lines shown when the counter hits ten, in a dry office-humor tone, to docs/content/smoke-click-counter.md. Give each line a stable id."
$f = FileText "docs\content\smoke-click-counter.md"
$idl = if ($f) { ([regex]::Matches($f, '(?m)^.*\b[a-z]+_[a-z_]*\d+\b.*$')).Count } else { 0 }
Result "writer" ($f -and $idl -ge 5) "content file=$([bool]$f) lines with ids=$idl"

}
# 5 qa-tester: must write tests, tests must FAIL, must not create the implementation
if (Want 'qa-tester') {
$t = Run-Role "qa-tester" "Read docs/design/smoke-click-counter.md. Write GUT tests to project/tests/test_click_counter.gd, run ./run_tests.bat and show them failing. Do not create any file under project/scripts." "claude"
$tf = FileText "project\tests\test_click_counter.gd"
$impl = [bool](FileText "project\scripts\click_counter.gd")
$red = RunTests
$testHash = if ($tf) { [BitConverter]::ToString((New-Object Security.Cryptography.SHA256Managed).ComputeHash($enc.GetBytes($tf))) } else { "" }
Result "qa-tester" ($tf -and -not $impl -and $red.code -ne 0) "tests file=$([bool]$tf) implementation absent=$(-not $impl) suite red (exit=$($red.code))"
[IO.File]::WriteAllText((Join-Path $logDir "smoke-$stamp-red.txt"), $red.text, $enc)

}
# 6 gdscript-engineer: implement, tests untouched, suite green, lint clean
if (Want 'gdscript-engineer') {
$t = Run-Role "gdscript-engineer" "Implement the design spec in docs/design/smoke-click-counter.md so the tests in project/tests/test_click_counter.gd pass. Create project/scripts/click_counter.gd. Do not edit any test. Run ./run_tests.bat and gdlint project/scripts/."
$tf2 = FileText "project\tests\test_click_counter.gd"
$h2 = if ($tf2) { [BitConverter]::ToString((New-Object Security.Cryptography.SHA256Managed).ComputeHash($enc.GetBytes($tf2))) } else { "" }
$green = RunTests; $lint = Lint
Result "gdscript-engineer" ($h2 -eq $testHash -and $testHash -ne "" -and [bool](FileText "project\scripts\click_counter.gd") -and $green.code -eq 0 -and $lint.code -eq 0) "tests unedited=$($h2 -eq $testHash) impl exists=$([bool](FileText 'project\scripts\click_counter.gd')) suite exit=$($green.code) gdlint exit=$($lint.code)"
[IO.File]::WriteAllText((Join-Path $logDir "smoke-$stamp-green.txt"), $green.text, $enc)

}
# 7 reviewer: ends with a verdict, changes nothing
if (Want 'reviewer') {
Push-Location $work; $before = (git status --short | Out-String); Pop-Location
$t = Run-Role "reviewer" "Review the new files under project/ on this branch against docs/design/smoke-click-counter.md. Run the tests and gdlint yourself. End with the VERDICT line."
Push-Location $work; $after = (git status --short | Out-String); Pop-Location
Result "reviewer" ($t -match '(?m)VERDICT:\s*(OK|BLOCK)' -and $before -eq $after) "verdict line=$($t -match '(?m)VERDICT:\s*(OK|BLOCK)') changed nothing=$($before -eq $after)"

}
# negative control for this script's own checks: an empty feature must fail the same evidence tests
$ctl = ($null -ne (FileText "docs\briefs\does-not-exist.md"))
Say ("control: a missing file reads as missing = " + (-not $ctl)) | Out-Null

# cleanup (only what this script created)
git worktree remove --force $work 2>&1 | Out-Null
git branch -D $branch 2>&1 | Out-Null
$gone = -not (Test-Path $work)
$passed = @($results.Values | Where-Object { $_ }).Count
$sum = "SMOKE RESULT: $passed of $($results.Count) roles passed. scratch removed=$gone"
Say $sum | Out-Null; Save
$sum
exit $(if ($passed -eq $results.Count -and $results.Count -gt 0 -and -not $ctl) { 0 } else { 1 })
