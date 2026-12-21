# status.ps1 - read-only snapshot of the whole project: git, usage log, last verify, local LLM, GPU.
# Changes nothing. Run: powershell -File scripts\status.ps1
$ErrorActionPreference = "Continue"
$Proj = Split-Path -Parent $PSScriptRoot
Set-Location $Proj
function Head($t) { "`n=== $t ===" }

Head "branch"
"branch: " + (git branch --show-current)
$ahead = git rev-list --left-right --count "origin/main...HEAD" 2>$null
if ($ahead) { "behind/ahead of origin/main: $ahead" }
"changed files: " + (@(git status --short | Where-Object { $_ -notmatch 'docs/specs/' }).Count)

Head "recent commits"
git log --oneline -n 8

Head "branches"
git branch --format="%(refname:short)"

Head "usage-log"
$log = Join-Path $Proj "docs\usage-log.md"
if (Test-Path $log) {
    $rows = @(Get-Content $log | Where-Object { $_ -match '^\|\s*\d{4}-\d{2}-\d{2}' -and $_ -match '(local|claude)' -and $_ -match '(pass|fail|PASS|FAIL|\d+ of \d+)' })
    "measured rows: " + $rows.Count + " (goal: 20 before any routing decision)"
    $rows | Select-Object -Last 5
} else { "usage-log.md missing" }

Head "last verify"
$v = Join-Path $Proj "docs\verify\latest.txt"
if (Test-Path $v) { (Get-Item $v).LastWriteTime.ToString("s"); Get-Content $v | Select-Object -Last 4 } else { "no verify result on disk (run scripts\verify.ps1)" }

Head "local LLM"
try {
    $ps = Invoke-RestMethod "http://127.0.0.1:11434/api/ps" -TimeoutSec 3
    if (@($ps.models).Count -eq 0) { "ollama up, no model loaded" }
    else { foreach ($m in $ps.models) { "{0}  size={1:N1} GB  vram={2:N1} GB" -f $m.name, ($m.size / 1GB), ($m.size_vram / 1GB) } }
} catch { "ollama not answering" }

Head "GPU"
if (Get-Command nvidia-smi -ErrorAction SilentlyContinue) { nvidia-smi --query-gpu=name,memory.used,memory.total --format=csv,noheader } else { "nvidia-smi not found" }
