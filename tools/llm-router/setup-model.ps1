# Pull the base model and build the Claude-Code variant (64k context). Safe to re-run.
$ErrorActionPreference = "Stop"
$ol = Join-Path $env:LOCALAPPDATA "Programs\Ollama\ollama.exe"
# Default lane model (qwen3.8-27b-cc) plus the older fallback (qwen3.6-27b-cc, select with $env:CHEAP_MODEL).
foreach ($m in @(@{ base = "qwen3.8:27b"; name = "qwen3.8-27b-cc"; file = "Modelfile.qwen38" }, @{ base = "qwen3.6:27b"; name = "qwen3.6-27b-cc"; file = "Modelfile.claude-code" })) {
    & $ol pull $m.base
    if ($LASTEXITCODE -ne 0) { throw "pull $($m.base) failed (Ollama may need updating: https://ollama.com/download)" }
    & $ol create $m.name -f (Join-Path $PSScriptRoot $m.file)
    if ($LASTEXITCODE -ne 0) { throw "create $($m.name) failed" }
}
& $ol list
