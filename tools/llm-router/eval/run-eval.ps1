# GDScript quality eval for the local model. Tests are frozen inputs (eval\tests), not model-written.
# For each task: fresh copy of project\, model writes one file, then gdlint + GUT judge it.
# Prints raw exit codes and GUT counts. Anecdote-sized (3 tasks): not a general quality claim.
$ErrorActionPreference = "Continue"
$here    = $PSScriptRoot
$project = (Resolve-Path (Join-Path $here "..\..\..\project")).Path
$out     = Join-Path $here "..\logs\eval"
New-Item -ItemType Directory -Force $out | Out-Null
$godot = $(if ($env:GODOT_EXE) { $env:GODOT_EXE } else { "godot" })
$model = if ($env:CHEAP_MODEL) { $env:CHEAP_MODEL } else { "qwen3.8-27b-cc" }
$tasks = Get-Content (Join-Path $here "tasks.json") -Raw | ConvertFrom-Json
$noBom = New-Object Text.UTF8Encoding $false
"EVAL INPUT HASHES:"
Get-ChildItem (Join-Path $here "tests"), (Join-Path $here "tasks.json") -File | ForEach-Object { "  " + $_.Name + " " + (Get-FileHash $_.FullName -Algorithm SHA256).Hash.Substring(0, 16) }
$rows = @()
foreach ($t in $tasks) {
    $tmp = Join-Path $env:TEMP ("eval-" + $t.name)
    if (Test-Path $tmp) { Remove-Item $tmp -Recurse -Force }
    robocopy $project $tmp /E /XD .godot /NFL /NDL /NJH /NJS /NP | Out-Null
    Get-ChildItem (Join-Path $tmp "tests") -File -ErrorAction SilentlyContinue | Remove-Item -Force
    Copy-Item (Join-Path $here ("tests\" + $t.test)) (Join-Path $tmp "tests\") -Force

    $bodyObj = @{ model = $model; stream = $false; options = @{ num_predict = 8000 }
        messages = @(
            @{ role = "system"; content = "You write GDScript for Godot 4. Reply with exactly one fenced code block (```gdscript) containing the complete file, and no other text." },
            @{ role = "user"; content = $t.prompt }) }
    if ($env:CHEAP_THINK -eq 'false') { $bodyObj.think = $false }
    $body = $bodyObj | ConvertTo-Json -Depth 6
    $sw = [Diagnostics.Stopwatch]::StartNew()
    try { $r = Invoke-RestMethod "http://127.0.0.1:11434/api/chat" -Method Post -Body $body -ContentType "application/json" -TimeoutSec 1200 }
    catch { $r = $null }
    $sw.Stop()
    $raw = if ($r) { $r.message.content } else { "" }
    [IO.File]::WriteAllText((Join-Path $out ($t.name + ".raw.txt")), $raw, $noBom)
    $secs = [math]::Round($sw.Elapsed.TotalSeconds, 1)
    $tps  = if ($r -and $r.eval_duration) { [math]::Round($r.eval_count / ($r.eval_duration / 1e9), 1) } else { 0 }

    $m = [regex]::Match($raw, '(?s)```(?:gdscript|gd)?[ \t]*\r?\n(.*?)```')
    $row = [ordered]@{ task = $t.name; gen_s = $secs; tok_s = $tps; code = $m.Success; gdlint = "n/a"; gut_exit = "n/a"; tests = 0; passing = 0 }
    if ($m.Success) {
        $codeText = ($m.Groups[1].Value -replace "`r`n", "`n")
        $target = Join-Path $tmp ("scripts\" + $t.file)
        [IO.File]::WriteAllText($target, $codeText, $noBom)
        $lint = & gdlint $target 2>&1 | Out-String
        $row.gdlint = $LASTEXITCODE
        [IO.File]::WriteAllText((Join-Path $out ($t.name + ".gdlint.txt")), $lint, $noBom)
        Push-Location $tmp
        & $godot --headless --import 2>&1 | Out-Null
        $gut = & $godot --headless -s addons/gut/gut_cmdln.gd "-gdir=res://tests/" -gprefix=test_ -gexit 2>&1 | Out-String
        $row.gut_exit = $LASTEXITCODE
        Pop-Location
        [IO.File]::WriteAllText((Join-Path $out ($t.name + ".gut.txt")), $gut, $noBom)
        $mt = [regex]::Match($gut, '(?m)^\s*Tests\s+(\d+)'); if ($mt.Success) { $row.tests = [int]$mt.Groups[1].Value }
        $mp = [regex]::Match($gut, '(?m)^\s*Passing Tests\s+(\d+)'); if ($mp.Success) { $row.passing = [int]$mp.Groups[1].Value }
    }
    $rows += [pscustomobject]$row
    ($row.GetEnumerator() | ForEach-Object { $_.Key + "=" + $_.Value }) -join "  "
}
"----"
$rows | Format-Table -AutoSize | Out-String
$pass = @($rows | Where-Object { $_.code -and $_.gdlint -eq 0 -and $_.gut_exit -eq 0 -and $_.tests -ge 1 -and $_.tests -eq $_.passing }).Count
"TASKS FULLY PASSING (gdlint=0, GUT=0, tests>=1, all passing): $pass / $($rows.Count)"
$rows | ConvertTo-Json | Out-File (Join-Path $out "results.json") -Encoding ascii

