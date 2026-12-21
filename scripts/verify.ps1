# One-command harness verifier. Prints literal evidence. Exit codes: 0 = clean, 1 = DRIFT (at least one FAIL), 2 = CANNOT TELL (no FAIL, but at least one check could not run, shown as UNKN). Unknown is never reported as fine.
# Writes the same text to docs\verify\latest.txt (gitignored) so an independent reviewer can just Read it.
# Usage: powershell -File scripts\verify.ps1 [-Lane]     (-Lane also runs the local-LLM lane checks, slow)
param([switch]$Lane)
$ErrorActionPreference = "Continue"
$root = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
Set-Location $root
$godot = $(if ($env:GODOT_EXE) { $env:GODOT_EXE } else { "godot" })
$log = New-Object System.Collections.Generic.List[string]
$script:fail = 0; $script:warn = 0; $script:unkn = 0
function Emit($level, $id, $name, $evidence) {
    if ($level -eq "FAIL") { $script:fail++ } elseif ($level -eq "WARN") { $script:warn++ } elseif ($level -eq "UNKN") { $script:unkn++ }
    $line = "{0,-4} {1,-4} {2} :: {3}" -f $level, $id, $name, $evidence
    $log.Add($line); $line
}
function Chk($id, $name, $ok, $evidence) { Emit ($(if ($ok) { "PASS" } else { "FAIL" })) $id $name $evidence }
function Gut($dir) {
    $o = & $godot --headless -s addons/gut/gut_cmdln.gd "-gdir=$dir" -gprefix=test_ -gexit 2>&1 | Out-String
    $t = [regex]::Match($o, '(?m)^\s*Tests\s+(\d+)'); $p = [regex]::Match($o, '(?m)^\s*Passing Tests\s+(\d+)')
    [pscustomobject]@{ exit = $LASTEXITCODE; tests = $(if ($t.Success) { [int]$t.Groups[1].Value } else { 0 }); passing = $(if ($p.Success) { [int]$p.Groups[1].Value } else { 0 }) }
}
$head = (git rev-parse --short HEAD); $branch = (git branch --show-current)
$log.Add("VERIFY run $(Get-Date -Format s)  HEAD=$head  branch=$branch")

# V1 hook drift: installed copies must equal .githooks
foreach ($h in Get-ChildItem .githooks -File) {
    $ip = Join-Path ".git\hooks" $h.Name
    $same = (Test-Path $ip) -and ((Get-FileHash $h.FullName).Hash -eq (Get-FileHash $ip).Hash)
    Chk "V1" ("hook installed == repo: " + $h.Name) $same $(if ($same) { "hash equal" } else { "DRIFT or missing; run scripts\install-hooks.ps1" })
}
# V2 hook behaviour tests (stubbed claude), needs git's sh
$sh = "C:\Program Files\Git\bin\sh.exe"
if (Test-Path $sh) {
    $o = & $sh scripts/test-hooks.sh 2>&1 | Out-String; $c = $LASTEXITCODE
    $tail = ($o -split "`n" | Where-Object { $_.Trim() } | Select-Object -Last 2) -join " | "
    Chk "V2" "scripts/test-hooks.sh (hook + review tests)" ($c -eq 0) "exit=$c :: $tail"
} else { Emit "UNKN" "V2" "test-hooks.sh could not run" "sh.exe not found at $sh" }
# V3 test gate: suite passes with >=1 test, seeded failure fails (paired)
if (-not (Get-Command $godot -ErrorAction SilentlyContinue)) { Emit "UNKN" "V3" "GUT could not run" "godot not found: $godot (set GODOT_EXE)" } else {
Push-Location project
if (-not (Test-Path ".godot\global_script_class_cache.cfg")) { & $godot --headless --import 2>&1 | Out-Null }
$s = Gut "res://tests/"
Chk "V3" "GUT suite passes" ($s.exit -eq 0 -and $s.tests -ge 1 -and $s.tests -eq $s.passing) "exit=$($s.exit) tests=$($s.tests) passing=$($s.passing)"
$g = Gut "res://tests_gate_proof/"
Chk "V3" "seeded failure is detected (must exit 1)" ($g.exit -eq 1) "exit=$($g.exit) tests=$($g.tests) passing=$($g.passing)"
Pop-Location
}
# V4 lint: gdlint clean AND it actually saw files
$gd = @(Get-ChildItem project\scripts -Filter *.gd -Recurse)
$lo = & gdlint project/scripts 2>&1 | Out-String
Chk "V4" "gdlint project/scripts" ($LASTEXITCODE -eq 0 -and $gd.Count -ge 1) "exit=$LASTEXITCODE files=$($gd.Count) :: $($lo.Trim().Split("`n")[-1].Trim())"
# V5 isolation config present (positive) 
$set = Get-Content .claude\settings.json -Raw | ConvertFrom-Json
$denyCount = @($set.permissions.deny).Count
Chk "V5" "deny rules + claudeMdExcludes configured" ($denyCount -ge 4 -and @($set.claudeMdExcludes).Count -ge 1) "deny=$denyCount claudeMdExcludes=$(@($set.claudeMdExcludes).Count) (Read/Edit only; Bash not covered)"
$mcp = Get-Content .mcp.json -Raw
Chk "V5" "MCP server pinned to exact version" ($mcp -match 'better-godot-mcp@\d+\.\d+\.\d+') ([regex]::Match($mcp, 'better-godot-mcp@[\d\.]+').Value)
# V6 secrets in tracked files: regex must find nothing AND must catch a planted dummy
$rx = 'sk-[A-Za-z0-9]{20,}|ghp_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}|AKIA[0-9A-Z]{16}|BEGIN [A-Z ]*PRIVATE KEY'
$hits = @(git grep -nE $rx -- . ':!scripts/verify.ps1' ':!.githooks' ':!scripts/ai-review.sh' ':!scripts/test-hooks.sh' 2>$null)
Chk "V6" "no credential patterns in tracked files" ($hits.Count -eq 0) "matches=$($hits.Count)"
Chk "V6" "scanner positive controls (planted dummies)" ((("ghp_" + ("A" * 30)) -match $rx) -and (("github_pat_" + ("A" * 22)) -match $rx)) "regex flags planted ghp_ and github_pat_ dummies"
# V7 git state
$dirty = @(git status --porcelain | Where-Object { $_ -notmatch 'docs/specs/' })
Chk "V7" "tree clean (ignoring Tyler's docs/specs)" ($dirty.Count -eq 0) "dirty=$($dirty.Count) $($dirty -join '; ')"
if ($branch -eq "main") {
    $o = git rev-parse --short origin/main
    Chk "V7" "main == origin/main" ($head -eq $o) "main=$head origin/main=$o"
}
Chk "V7" "origin remote exists" ([bool](git remote get-url origin)) (git remote get-url origin)
$offsite = (git remote -v | Out-String) -match 'github|gitlab|bitbucket|\\\\'
if (-not $offsite -and -not (Test-Path "$root\docs\verify\last-backup.txt")) { Emit "WARN" "V7" "no offsite copy recorded" "origin is a local bare repo on the same disk; run scripts\backup.ps1 -Dest <path>" }
else { Emit "PASS" "V7" "offsite copy recorded" (Get-Content "$root\docs\verify\last-backup.txt" -ErrorAction SilentlyContinue | Select-Object -First 1) }
# V8 global settings drift vs recorded baseline (WARN only: Tyler may edit it on purpose)
$gs = Join-Path $HOME ".claude\settings.json"; $bl = Join-Path $root "docs\verify\global-settings.sha256"
if (Test-Path $bl) {
    $now = (Get-FileHash $gs -Algorithm SHA256).Hash; $was = (Get-Content $bl -Raw).Trim()
    if ($now -eq $was) { Emit "PASS" "V8" "global settings.json unchanged vs baseline" $now } else { Emit "WARN" "V8" "global settings.json CHANGED vs baseline" "now=$now baseline=$was" }
} else { Emit "UNKN" "V8" "no baseline for global settings.json" "write one: (Get-FileHash `$HOME\.claude\settings.json).Hash > docs\verify\global-settings.sha256" }
# V9 plaintext token indicator in global settings (counts only, never prints the value)
$gtxt = Get-Content $gs -Raw
$tok = [regex]::Matches($gtxt, 'ghp_[A-Za-z0-9]{10,}|github_pat_[A-Za-z0-9_]{10,}').Count
if ($tok -gt 0) { Emit "WARN" "V9" "plaintext GitHub token present in global settings.json" "count=$tok (value not shown). Revoke it, then remove the line" } else { Emit "PASS" "V9" "no GitHub token pattern in global settings.json" "count=0" }
# V11 studio roles: seven well-formed agent files, read-only roles stay read-only, planted bad file is caught
function Test-Agent($text, $name) {
    $m = [regex]::Match($text, '(?s)\A---\r?\n(.*?)\r?\n---')
    if (-not $m.Success) { return "no frontmatter" }
    $fm = $m.Groups[1].Value
    if ($fm -notmatch "(?m)^name:\s*$name\s*$") { return "name does not match $name" }
    if ($fm -notmatch '(?m)^description:\s*\S') { return "empty description" }
    if ($fm -notmatch '(?m)^tools:\s*\S') { return "no tools line" }
    if ($fm -notmatch '(?m)^model:\s*inherit\s*$') { return "model is not inherit" }
    if ($name -eq 'reviewer' -and $fm -match '(?m)^tools:.*\b(Write|Edit)\b') { return "reviewer has a write tool" }
    if ($text -match 'disableAllHooks|--no-verify') { return "disables hooks" }
    return $null
}
$roles = 'producer','game-designer','ux-designer','writer','qa-tester','gdscript-engineer','reviewer'
$bad = New-Object System.Collections.Generic.List[string]
foreach ($r in $roles) {
    $p = Join-Path $root ".claude\agents\$r.md"
    if (-not (Test-Path $p)) { $bad.Add("$r missing"); continue }
    $e = Test-Agent ([IO.File]::ReadAllText($p)) $r
    if ($e) { $bad.Add("${r}: $e") }
}
$planted = "---`nname: reviewer`ndescription: x`ntools: Read, Write`nmodel: inherit`n---`nbody"
$caught = [bool](Test-Agent $planted 'reviewer')
Chk "V11" "7 studio roles well-formed; planted bad reviewer is caught" (($bad.Count -eq 0) -and $caught) ("roles=$($roles.Count) problems=$($bad.Count) $($bad -join '; ') plantedCaught=$caught")
# V12 studio consistency: producer names every role, README lists every role, no agent tells anyone to run bare godot (not on PATH here)
function Test-Roster($text, $names) { return @($names | Where-Object { $text -notmatch [regex]::Escape($_) }) }
$pt = [IO.File]::ReadAllText((Join-Path $root ".claude\agents\producer.md"))
$miss = @(Test-Roster $pt $roles)
$bare = @(Get-ChildItem (Join-Path $root ".claude\agents") -Filter *.md | Where-Object { [IO.File]::ReadAllText($_.FullName) -match 'godot --headless' })
$rd = [IO.File]::ReadAllText((Join-Path $root "docs\studio\README.md"))
$rdMiss = @($roles | Where-Object { $rd -notmatch ('\| ' + [regex]::Escape($_) + ' \|') })
$plantRoster = (@(Test-Roster "producer only" $roles).Count -gt 0)
$plantBare = ("run godot --headless now" -match 'godot --headless')
Chk "V12" "producer names all 7 roles, README lists all 7, no bare godot in agents; planted breaks are caught" (($miss.Count -eq 0) -and ($bare.Count -eq 0) -and ($rdMiss.Count -eq 0) -and $plantRoster -and $plantBare) ("producerMissing=$($miss.Count) readmeMissing=$($rdMiss.Count) bareGodotFiles=$($bare.Count) plantedRosterCaught=$plantRoster plantedBareCaught=$plantBare")
# V10 optional local lane
if ($Lane) {
    $o = & powershell -NoProfile -File tools\llm-router\check-local-lane.ps1 2>&1 | Out-String; $c = $LASTEXITCODE
    Chk "V10" "local lane checks (8)" ($c -eq 0) "exit=$c failed=$c"
}
$log.Add("")
$state = if ($script:fail -gt 0) { "DRIFT" } elseif ($script:unkn -gt 0) { "CANNOT-TELL" } else { "CLEAN" }
$sum = "RESULT: $state FAILED=$script:fail UNKNOWN=$script:unkn WARN=$script:warn"
$log.Add($sum); $sum
New-Item -ItemType Directory -Force docs\verify | Out-Null
[IO.File]::WriteAllText((Join-Path $root "docs\verify\latest.txt"), ($log -join "`r`n"), (New-Object Text.UTF8Encoding $false))
$code = if ($script:fail -gt 0) { 1 } elseif ($script:unkn -gt 0) { 2 } else { 0 }
exit $code
