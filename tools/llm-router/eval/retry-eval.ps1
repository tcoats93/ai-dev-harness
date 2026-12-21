# One retry with error feedback for tasks that failed in run-eval.ps1 (reads logs\eval\*).
# Mirrors what a real escalation loop does: send the tool errors back once, re-judge with gdlint + GUT.
$ErrorActionPreference = "Continue"
$here    = $PSScriptRoot
$project = (Resolve-Path (Join-Path $here "..\..\..\project")).Path
$out     = Join-Path $here "..\logs\eval"
$godot = $(if ($env:GODOT_EXE) { $env:GODOT_EXE } else { "godot" })
$model = if ($env:CHEAP_MODEL) { $env:CHEAP_MODEL } else { "qwen3.8-27b-cc" }
$tasks = Get-Content (Join-Path $here "tasks.json") -Raw | ConvertFrom-Json
$prev  = Get-Content (Join-Path $out "results.json") -Raw | ConvertFrom-Json
$noBom = New-Object Text.UTF8Encoding $false
$rows = @()
foreach ($t in $tasks) {
    if ($env:RETRY_ONLY -and $t.name -ne $env:RETRY_ONLY) { continue }
    $p = $prev | Where-Object { $_.task -eq $t.name }
    $ok = ($p.code -and $p.gdlint -eq 0 -and $p.gut_exit -eq 0 -and $p.tests -ge 1 -and $p.tests -eq $p.passing)
    if ($ok) { continue }
    $raw  = Get-Content (Join-Path $out ($t.name + ".raw.txt")) -Raw
    $lint = if (Test-Path (Join-Path $out ($t.name + ".gdlint.txt"))) { Get-Content (Join-Path $out ($t.name + ".gdlint.txt")) -Raw } else { "" }
    $gut  = if (Test-Path (Join-Path $out ($t.name + ".gut.txt"))) { Get-Content (Join-Path $out ($t.name + ".gut.txt")) -Raw } else { "" }
    $errs = @()
    if ($p.gdlint -ne 0) { $errs += "gdlint output:`n" + $lint }
    if ($p.gut_exit -ne 0) { $errs += "Godot/GUT output (errors only):`n" + (($gut -split "`n" | Select-String -Pattern 'ERROR|Error|Failed|Failing|assert' | Select-Object -First 25 | ForEach-Object { $_.Line }) -join "`n") }
    $fix = "The file failed these checks. Fix them and reply again with exactly one fenced gdscript block containing the complete corrected file. Only use methods that exist in Godot 4 GDScript.`n`n" + ($errs -join "`n`n")
    $body = @{ model = $model; stream = $false; options = @{ num_predict = 8000 }
        messages = @(
            @{ role = "system"; content = "You write GDScript for Godot 4. Reply with exactly one fenced code block (```gdscript) containing the complete file, and no other text." },
            @{ role = "user"; content = $t.prompt },
            @{ role = "assistant"; content = [string]$raw },
            @{ role = "user"; content = $fix }) } | ConvertTo-Json -Depth 6
    $r = Invoke-RestMethod "http://127.0.0.1:11434/api/chat" -Method Post -Body $body -ContentType "application/json" -TimeoutSec 1200
    $raw2 = $r.message.content
    $meta = ('done_reason=' + $r.done_reason + ' eval_count=' + $r.eval_count + ' content_len=' + $raw2.Length + ' thinking_len=' + ([string]$r.message.thinking).Length)
    $meta
    [IO.File]::WriteAllText((Join-Path $out ($t.name + ".retry.raw.txt")), $raw2, $noBom)
    $m = [regex]::Match($raw2, '(?s)```(?:gdscript|gd)?[ \t]*\r?\n(.*?)```')
    $row = [ordered]@{ task = $t.name; retry_code = $m.Success; gdlint = "n/a"; gut_exit = "n/a"; tests = 0; passing = 0 }
    if ($m.Success) {
        $tmp = Join-Path $env:TEMP ("eval-" + $t.name + "-retry")
        if (Test-Path $tmp) { Remove-Item $tmp -Recurse -Force }
        robocopy $project $tmp /E /XD .godot /NFL /NDL /NJH /NJS /NP | Out-Null
        Get-ChildItem (Join-Path $tmp "tests") -File -ErrorAction SilentlyContinue | Remove-Item -Force
        Copy-Item (Join-Path $here ("tests\" + $t.test)) (Join-Path $tmp "tests\") -Force
        $target = Join-Path $tmp ("scripts\" + $t.file)
        [IO.File]::WriteAllText($target, ($m.Groups[1].Value -replace "`r`n", "`n"), $noBom)
        $l2 = & gdlint $target 2>&1 | Out-String; $row.gdlint = $LASTEXITCODE
        [IO.File]::WriteAllText((Join-Path $out ($t.name + ".retry.gdlint.txt")), $l2, $noBom)
        Push-Location $tmp
        & $godot --headless --import 2>&1 | Out-Null
        $g2 = & $godot --headless -s addons/gut/gut_cmdln.gd "-gdir=res://tests/" -gprefix=test_ -gexit 2>&1 | Out-String
        $row.gut_exit = $LASTEXITCODE
        Pop-Location
        [IO.File]::WriteAllText((Join-Path $out ($t.name + ".retry.gut.txt")), $g2, $noBom)
        $mt = [regex]::Match($g2, '(?m)^\s*Tests\s+(\d+)'); if ($mt.Success) { $row.tests = [int]$mt.Groups[1].Value }
        $mp = [regex]::Match($g2, '(?m)^\s*Passing Tests\s+(\d+)'); if ($mp.Success) { $row.passing = [int]$mp.Groups[1].Value }
    }
    $rows += [pscustomobject]$row
    ($row.GetEnumerator() | ForEach-Object { $_.Key + "=" + $_.Value }) -join "  "
}
"----"
$rows | Format-Table -AutoSize | Out-String
$pass = @($rows | Where-Object { $_.retry_code -and $_.gdlint -eq 0 -and $_.gut_exit -eq 0 -and $_.tests -ge 1 -and $_.tests -eq $_.passing }).Count
"RETRIED TASKS NOW FULLY PASSING: $pass / $($rows.Count)"
