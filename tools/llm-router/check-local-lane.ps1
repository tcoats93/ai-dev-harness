# Evidence script for the local lane. Prints literal results; exit code 0 only if every check passes.
$ErrorActionPreference = "Continue"
$here  = $PSScriptRoot
$model = if ($env:CHEAP_MODEL) { $env:CHEAP_MODEL } else { "qwen3.8-27b-cc" }
$base  = "http://127.0.0.1:11434"
$ol    = Join-Path $env:LOCALAPPDATA "Programs\Ollama\ollama.exe"
$fail  = 0
if (-not (Test-Path $ol)) { "FAIL  L0 ollama.exe not found at $ol"; exit 1 }
function Check($name, $ok, $detail) { if ($ok) { "PASS  $name  :: $detail" } else { $script:fail++; "FAIL  $name  :: $detail" } }
$hdr = @{ "x-api-key" = "ollama"; "anthropic-version" = "2023-06-01" }

# L1 model present
try { $tags = Invoke-RestMethod "$base/api/tags" -TimeoutSec 5 } catch { "FAIL  L0 Ollama not answering on $base (start the Ollama app); stopping early"; exit 1 }
Check "L1 model present" ([bool]($tags.models | Where-Object { $_.name -like "$model*" })) ($tags.models.name -join ", ")

# L2 loopback bind only
$ls = Get-NetTCPConnection -LocalPort 11434 -State Listen -ErrorAction SilentlyContinue
$addrs = ($ls.LocalAddress | Sort-Object -Unique) -join ","
Check "L2 11434 listens on loopback only" ($addrs -and ($addrs -notmatch '0\.0\.0\.0|::$')) $addrs

# L3 non-streaming /v1/messages
$b = @{ model = $model; max_tokens = 400; messages = @(@{ role = "user"; content = "Reply with exactly the single word: PONG" }) } | ConvertTo-Json -Depth 6
$r = Invoke-RestMethod -Uri "$base/v1/messages" -Method Post -Headers $hdr -ContentType "application/json" -Body $b -TimeoutSec 900
$txt = ($r.content | Where-Object { $_.type -eq "text" } | ForEach-Object { $_.text }) -join ""
Check "L3 /v1/messages text" ($txt -match "PONG") ("text='" + $txt.Trim() + "' blocks=" + (($r.content | ForEach-Object { $_.type }) -join ","))

# L4 context + GPU residency while loaded
$ps = (& $ol ps 2>&1 | Out-String).Trim()
$ps
$ctxOk = ($ps -match '65536'); $gpuOk = ($ps -match '100% GPU')
Check "L4 ollama ps context=65536 and 100% GPU" ($ctxOk -and $gpuOk) "ctx=$ctxOk gpu=$gpuOk"
$smi = Get-Command nvidia-smi -ErrorAction SilentlyContinue
if ($smi) { $vr = (& nvidia-smi --query-gpu=memory.used,memory.total --format=csv,noheader 2>&1 | Out-String).Trim(); Check "L4b nvidia-smi readable (VRAM used,total)" ($LASTEXITCODE -eq 0) $vr }
else { Check "L4b nvidia-smi readable (VRAM used,total)" $false "nvidia-smi not on PATH" }

# L5 streaming + tool definition
$tb = @{ model = $model; max_tokens = 600; stream = $true
  tools = @(@{ name = "read_file"; description = "Read a file by path"; input_schema = @{ type = "object"; properties = @{ path = @{ type = "string" } }; required = @("path") } })
  messages = @(@{ role = "user"; content = "Use the read_file tool to read the file notes.txt." }) } | ConvertTo-Json -Depth 8
$raw = Invoke-WebRequest -Uri "$base/v1/messages" -Method Post -Headers $hdr -ContentType "application/json" -Body $tb -TimeoutSec 900 -UseBasicParsing
$s = $raw.Content
$hasStart = $s -match "message_start"; $hasStop = $s -match "message_stop"; $hasTool = $s -match '"type":\s*"tool_use"'
Check "L5 streaming well-formed + tool_use" ($hasStart -and $hasStop -and $hasTool) "start=$hasStart stop=$hasStop tool_use=$hasTool"

# L6 Claude Code through claude-cheap: must call Read on a file and return the canary
$canary = Join-Path $here "canary.txt"
$out = & powershell -NoProfile -File (Join-Path $here "claude-cheap.ps1") -p "Use the Read tool to read the file tools/llm-router/canary.txt and reply with its exact contents and nothing else." --allowedTools Read --output-format text 2>&1 | Out-String
$expected = (Get-Content $canary -Raw).Trim()
Check "L6 claude-cheap tool call returns canary" ($out -match [regex]::Escape($expected)) ("expected=$expected output=" + $out.Trim().Substring(0, [Math]::Min(200, $out.Trim().Length)))

# L7 no env leakage into this shell
$leak = Get-ChildItem Env: | Where-Object { $_.Name -like "ANTHROPIC*" -or $_.Name -eq "CLAUDE_CONFIG_DIR" -or $_.Name -eq "CLAUDE_CODE_SUBAGENT_MODEL" }
Check "L7 no ANTHROPIC*/CLAUDE_CONFIG_DIR in parent shell" (-not $leak) (($leak.Name) -join ",")

# L8 isolated config dir holds no credentials file
$cred = Get-ChildItem (Join-Path $here ".claude-cheap-home") -Recurse -Force -Filter ".credentials.json" -ErrorAction SilentlyContinue
Check "L8 no .credentials.json in cheap home" (-not $cred) ("found=" + ($cred.FullName -join ","))

"----"
"FAILED CHECKS: $fail"
exit $fail
