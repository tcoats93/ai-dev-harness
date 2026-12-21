# claude-cheap: run Claude Code against the LOCAL Ollama model instead of the subscription.
# Subscription traffic never passes through here: no OAuth token, isolated config dir, loopback only.
# Run as a child process (not dot-sourced). All arguments pass straight through to claude:
#   powershell -File tools\llm-router\claude-cheap.ps1                 # interactive
#   powershell -File tools\llm-router\claude-cheap.ps1 -p "prompt"     # one-shot
# No param() block on purpose: an advanced script would swallow -p as -PipelineVariable.
$ErrorActionPreference = "Stop"
$Model   = if ($env:CHEAP_MODEL) { $env:CHEAP_MODEL } else { "qwen3.8-27b-cc" }
$here    = $PSScriptRoot
$project = (Resolve-Path (Join-Path $here "..\..")).Path
$cfgDir  = Join-Path $here ".claude-cheap-home"
$baseUrl = "http://127.0.0.1:11434"

# Guard: only loopback is allowed as the endpoint.
if ($baseUrl -notmatch '^http://127\.0\.0\.1:\d+$') { throw "Refusing non-loopback endpoint: $baseUrl" }

# Ollama must be serving and the model must exist.
try { $tags = Invoke-RestMethod -Uri "$baseUrl/api/tags" -TimeoutSec 5 }
catch { throw "Ollama is not answering on $baseUrl. Start the Ollama app first." }
if (-not ($tags.models | Where-Object { $_.name -like "$Model*" })) { throw "Model '$Model' not found in Ollama. Run: tools\llm-router\setup-model.ps1" }

# Isolated Claude config dir (no subscription credentials, separate history).
New-Item -ItemType Directory -Force $cfgDir | Out-Null
$cj = Join-Path $cfgDir ".claude.json"
if (-not (Test-Path $cj)) {
    [IO.File]::WriteAllText($cj, '{"hasCompletedOnboarding":true,"numStartups":1}', (New-Object Text.UTF8Encoding $false))
}
$ov = Join-Path $here "cheap-settings.json"   # disables global hooks

$set = [ordered]@{
    ANTHROPIC_BASE_URL                       = $baseUrl
    ANTHROPIC_AUTH_TOKEN                     = "ollama"
    ANTHROPIC_API_KEY                        = ""
    ANTHROPIC_MODEL                          = $Model
    ANTHROPIC_DEFAULT_OPUS_MODEL             = $Model
    ANTHROPIC_DEFAULT_SONNET_MODEL           = $Model
    ANTHROPIC_DEFAULT_HAIKU_MODEL            = $Model
    CLAUDE_CODE_SUBAGENT_MODEL               = $Model
    CLAUDE_CODE_MAX_CONTEXT_TOKENS           = "65536"   # real window of qwen3.8-27b-cc (Modelfile.qwen38 num_ctx)
    CLAUDE_CONFIG_DIR                        = $cfgDir
    CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC = "1"
    DISABLE_TELEMETRY                        = "1"
    DISABLE_AUTOUPDATER                      = "1"
    CLAUDE_CODE_OAUTH_TOKEN                  = $null
}
$saved = @{}
foreach ($k in $set.Keys) { $saved[$k] = [Environment]::GetEnvironmentVariable($k, "Process") }
$code = 1
try {
    foreach ($k in $set.Keys) { [Environment]::SetEnvironmentVariable($k, $set[$k], "Process") }
    Push-Location $(if ($env:CHEAP_CWD) { $env:CHEAP_CWD } else { $project })   # CHEAP_CWD: run in a scratch copy (smoke tests)
    & claude --settings $ov @args
    $code = $LASTEXITCODE
}
finally {
    Pop-Location -ErrorAction SilentlyContinue
    foreach ($k in $saved.Keys) { [Environment]::SetEnvironmentVariable($k, $saved[$k], "Process") }
}
exit $code
