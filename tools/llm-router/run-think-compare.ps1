# Repeat the 3-task eval N times with thinking ON and OFF. Output: tools\llm-router\logs\think-compare.txt
param([int]$N = 3)
$here = $PSScriptRoot
$env:CHEAP_MODEL = "qwen3.8-27b-cc"
foreach ($mode in @("on","off")) {
  if ($mode -eq "off") { $env:CHEAP_THINK = "false" } else { Remove-Item Env:CHEAP_THINK -ErrorAction SilentlyContinue }
  for ($i = 1; $i -le $N; $i++) {
    "=== think=$mode run=$i"
    & powershell -NoProfile -File (Join-Path $here "eval\run-eval.ps1") 2>&1 | Select-String -Pattern 'inventory|ticket_queue|shift_rank|TASKS FULLY PASSING'
  }
}
"DONE"