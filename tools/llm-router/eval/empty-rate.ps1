# Measure how often the local model returns EMPTY content on the ticket_queue retry prompt.
# Re-sends the same conversation N times (default 8) and prints done_reason / lengths per call.
param([int]$N = 8)
$ErrorActionPreference = "Continue"
$here  = $PSScriptRoot
$out   = Join-Path $here "..\logs\eval"
$model = if ($env:CHEAP_MODEL) { $env:CHEAP_MODEL } else { "qwen3.8-27b-cc" }
$tasks = Get-Content (Join-Path $here "tasks.json") -Raw | ConvertFrom-Json
$t = $tasks | Where-Object { $_.name -eq "ticket_queue" }
$raw = [string](Get-Content (Join-Path $out "ticket_queue.raw.txt") -Raw)
$fix = "The file failed these checks. Fix them and reply again with exactly one fenced gdscript block containing the complete corrected file. Only use methods that exist in Godot 4 GDScript.`n`nGodot/GUT output (errors only):`nSCRIPT ERROR: Parse Error: Cannot find member `"swap`" in base `"Array[Array]`"."
$body = @{ model = $model; stream = $false; options = @{ num_predict = 8000 }
    messages = @(
        @{ role = "system"; content = "You write GDScript for Godot 4. Reply with exactly one fenced code block (``````gdscript) containing the complete file, and no other text." },
        @{ role = "user"; content = [string]$t.prompt },
        @{ role = "assistant"; content = $raw },
        @{ role = "user"; content = $fix }) } | ConvertTo-Json -Depth 6
$empty = 0
for ($i = 1; $i -le $N; $i++) {
    $r = Invoke-RestMethod "http://127.0.0.1:11434/api/chat" -Method Post -Body $body -ContentType "application/json" -TimeoutSec 1200
    $len = ([string]$r.message.content).Length
    if ($len -eq 0) { $empty++ }
    "call=$i done_reason=$($r.done_reason) eval_count=$($r.eval_count) content_len=$len thinking_len=$(([string]$r.message.thinking).Length)"
}
"EMPTY REPLIES: $empty / $N"
