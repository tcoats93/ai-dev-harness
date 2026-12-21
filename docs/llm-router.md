# LLM router (Phase 1: local lane)

Two lanes, chosen by which command you launch. Nothing is shared between them.

| Lane | Command | Model | Cost |
|------|---------|-------|------|
| Subscription | `claude` | Claude (your plan) | counts against plan limits |
| Local | `powershell -File tools\llm-router\claude-cheap.ps1` | `qwen3.8-27b-cc` on the RTX 3090 (fallback `qwen3.6-27b-cc` via `$env:CHEAP_MODEL`) | $0 tokens, GPU power only |

`claude-cheap` is Claude Code pointed at Ollama's built-in Anthropic-compatible API on `127.0.0.1:11434`.
No gateway or proxy package is installed (LiteLLM was dropped: two credential-stealer compromises of its PyPI releases, Mar and Oct 2026).

## Routing policy (which lane for which task)

| Task | Lane |
|------|------|
| Planning, architecture, spec interviews, DA #1/#2, hard debugging | subscription |
| Ship-gate review, security-sensitive changes, anything Tyler will act on | subscription |
| Boilerplate GDScript, scene wiring, renaming, formatting, docstrings | local |
| Writing GUT tests from an existing spec | subscription (the local qa-tester ran away in the smoke test, see docs/studio/README.md) |
| File summaries, grep-and-report, log triage, commit-message drafts | local |
| Local result fails gdlint/GUT twice | escalate to subscription |

Rule of thumb: if a machine check (gdlint, GUT, exit code) can judge the output, try local first.

## How to run

1. Start the Ollama app (tray icon). One-time model setup: `tools\llm-router\setup-model.ps1` (builds both models).
2. `powershell -File tools\llm-router\claude-cheap.ps1` (interactive) or add `-p "prompt"` for one-shot.
3. Prove the lane works: `powershell -File tools\llm-router\check-local-lane.ps1` (exit code = number of failed checks).

## Isolation guarantees (each is tested by `check-local-lane.ps1`)

- Endpoint is hard-coded to loopback; the script refuses anything else (L2).
- Own config dir `tools\llm-router\.claude-cheap-home`, no subscription credentials (L8). No env vars leak to the parent shell (L7).
- Global hooks are disabled for the session via `cheap-settings.json`.

## ToS

Anthropic restricts subscription (Free/Pro/Max) OAuth tokens to Claude Code and claude.ai. This setup never routes subscription traffic anywhere: the local lane has no OAuth token and the subscription lane is untouched. Do not add a gateway that forwards subscription traffic.

## Not configured: Claude API

No Anthropic API key exists, so no Claude-via-API lane and no automatic subscription-to-API switching. Free cloud tiers are also not configured: they would send project code to third parties and some train on prompts. Both are an opt-in Phase 2.

## Known limits

- VRAM is nearly full with the 64k context (about 23.4 of 24.5 GB). Running Godot's editor or another GPU app at the same time may spill to CPU and slow down sharply.
- 64k context is small for Claude Code. Expect earlier auto-compaction than on the subscription lane.
- Claude Code prints `[claude-code:unrecognized_model]` for the local model name. Harmless.
- No automatic per-prompt router yet. Lane choice is manual, by launch command.

## Unverified

- Qwen 3.6 27B quality beyond the 3 small tasks below, and on multi-step agent work (only one Read tool call was tested through Claude Code).
- Behavior over long sessions, many tool calls, or after compaction.
- Whether a Phase 2 free-tier lane is worth the data-exposure trade-off.

## Measured on this PC (2026-12-20, anecdote-sized)

`tools\llm-router\eval\run-eval.ps1` gives the model 3 small GDScript tasks; frozen tests (written by us) plus gdlint decide pass/fail.

| Task | First attempt | After 1 retry with the error text |
|------|---------------|-----------------------------------|
| inventory | pass (gdlint 0, GUT 7/7) | not needed |
| ticket_queue | fail: invented `Array.swap()`, script did not parse (0/6) | pass (6/6) on the 2nd retry; the 1st retry returned empty content (cause not logged) |
| shift_rank | fail: gdlint `no-elif-return` (logic right, 7/7) | pass (gdlint 0, 7/7) |

- Generation speed: 96.6 to 109.2 tokens/s (3 runs).
- Takeaway: 1 of 3 clean first-try; 3 of 3 after feedback. Always let gdlint and GUT judge local output and feed errors back; escalate to the subscription after two failed rounds.
- Not shown: harder tasks, long sessions, and whether the empty reply happens often. Rerun with `eval\run-eval.ps1` then `eval\retry-eval.ps1`.

### Empty-reply rate (ticket_queue retry prompt, 8 calls, num_predict 8000)

1 of 8 replies was empty. The empty one hit done_reason=length (8000 tokens, 25189 chars of thinking, no answer). The other 7 ended stop with 3416-6270 tokens. So empty means the thinking budget ran out. Lane policy: an empty reply counts as one failed round; after 2 failed rounds, escalate to the subscription. Sample size is small; rate is indicative only. Script: `tools/llm-router/eval/empty-rate.ps1`.

### Candidate: qwen3.8:27b (2026-12-20) - now the default (qwen3.8-27b-cc, built from tools/llm-router/Modelfile.qwen38)

| | qwen3.6-27b-cc | qwen3.8-27b-cc |
|---|---|---|
| Tasks passing first try (3 frozen tasks) | 1 of 3 | 3 of 3 |
| Generation speed | 96.6-109.2 tok/s | 110.3, 109.5, 127.3 tok/s |
| Empty replies (8 calls, retry prompt) | 1 of 8 (hit the 8000-token cap) | 1 of 8 (finished normally, empty content) |
| Tokens per call on the retry prompt | 3416-8000 | 941-1870 |
| Lane check | 8 of 8 | 8 of 8 (run with CHEAP_MODEL set) |

Same 65536 context, 100% GPU, 23199 of 24576 MiB VRAM. Sample is 3 tasks, so this shows it is not worse and likely better. It does not show it handles multi-file or long work. qwen3.6-27b-cc stays installed as a fallback: set $env:CHEAP_MODEL. Empty replies still need the retry rule. Run: tools/llm-router/run-candidate-eval.ps1.

### Thinking on vs off (qwen3.8-27b-cc, 3 frozen tasks x 3 runs each, 2026-12-20)

| | think on (default) | think off (\"think\": false) |
|---|---|---|
| Task runs fully passing | 9 of 9 | 8 of 9 (one ticket_queue run passed 5 of 6 tests) |
| Generation time per task | 4.5-21.7 s | 1.5-2.9 s |
| Speed | 97-124 tok/s | 114-126 tok/s |

Off is about 5x faster with one miss in 9. Both samples are tiny (Wilson lower bounds roughly 0.70 and 0.57). Empty-reply risk with thinking off was not measured. Reading: try think-off first for short single-file tasks, and retry with thinking on. Script: tools/llm-router/run-think-compare.ps1 (env CHEAP_THINK=false).

### Empty-reply rate, 50 calls (qwen3.8-27b-cc, think on, 2026-12-20)

0 of 50 empty. All 50 ended with done_reason=stop; eval_count 796-1703 (average 1231). Combined with the earlier 8-call run: 1 empty in 58 (about 2%). Caveat: this is one prompt repeated 50 times at temperature 0.2, not 50 different tasks, so it does not show the rate on varied work. Log: tools/llm-router/logs/empty-rate-50.txt.

### VRAM with the Godot editor open (2026-12-20)

| State | VRAM used (of 24576 MiB) |
|-------|--------------------------|
| Qwen3.8 loaded, 65536 context | 23084 |
| plus Godot 4.8 editor open on project/ | 23268 (+184) |
| Qwen speed with editor open | 126.3 tok/s, still 100% on GPU |

The editor fits next to Qwen with about 1.3 GB spare. Not tested: a game run window, a larger scene, or Whisper. Opening the editor rewrites project/project.godot (features 4.3 to 4.8, reordered keys); undo with git checkout -- project/project.godot if you did not mean to change it.

### Producer role on the local lane (2026-12-20)

`claude-cheap.ps1 --agent producer -p "<vague request>"` ran on Qwen3.8 and returned a brief with genre, comparable games, mechanic names, one visible outcome, 3 questions with defaults, testable criteria and a role plan. The write to docs/briefs/ was refused because headless runs cannot write without a permission rule, so the brief was only printed. One sample, judged by reading it.