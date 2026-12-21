# Candidate eval: build qwen3.8-27b-cc, run the 3 frozen tasks, then the empty-rate probe. Logs to tools\llm-router\logs\cand38.txt
$ol = "$env:LOCALAPPDATA\Programs\Ollama\ollama.exe"
$here = $PSScriptRoot
& $ol create qwen3.8-27b-cc -f (Join-Path $here "Modelfile.qwen38")
"CREATE exit: $LASTEXITCODE"
$env:CHEAP_MODEL = "qwen3.8-27b-cc"
& powershell -NoProfile -File (Join-Path $here "eval\run-eval.ps1")
"--- ollama ps after eval"; & $ol ps
"--- nvidia-smi"; nvidia-smi --query-gpu=memory.used,memory.total --format=csv,noheader
"--- empty-rate"; & powershell -NoProfile -File (Join-Path $here "eval\empty-rate.ps1")
"DONE"