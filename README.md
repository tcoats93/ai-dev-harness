# ai-dev-harness

A working setup for running a one-person software project with AI agents as the team: role agents, human approval gates, git hooks that enforce the rules, and a local GPU lane that takes routine work off a paid Claude subscription.

The demo project is a small Godot 4 game. The harness is the point, not the game.

![ci](https://github.com/tcoats93/ai-dev-harness/actions/workflows/ci.yml/badge.svg)

## What it shows

1. **AI as a team, with guardrails.** Seven role agents (producer, designers, writer, QA, engineer, reviewer), each with a narrow job and a report format. Each feature has a plan gate before building and a ship gate that needs command output as evidence.
2. **Getting the most out of a subscription.** Tasks a machine can grade (lint, tests, exit codes) go to a free local model on an RTX 3090 first. Claude handles planning, review and anything risky. Every task is logged so routing decisions come from data.
3. **Verification over claims.** "Works" means it was run on a real input. Every new check ships with a planted failure it must catch.

## Quickstart

Requirements: Git (with Git Bash on Windows), Python 3 for `gdlint`, Godot 4.8. Claude Code and Ollama are only needed for the agent and local-lane parts.

```sh
git clone https://github.com/tcoats93/ai-dev-harness.git
cd ai-dev-harness
pip install "gdtoolkit==4.*"
sh scripts/test-hooks.sh        # expect: passed=19 failed=0
sh scripts/test-precommit.sh    # expect: passed=8 failed=0
gdlint project/scripts/         # expect: Success: no problems found
```

Run the game's test suite (set `GODOT_EXE` if `godot` is not on your PATH):

```sh
cd project
godot --headless --import
godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/ -gprefix=test_ -gexit   # 4 of 4 pass
```

On Windows: `scripts\install-hooks.ps1` once after cloning, then `powershell -File scripts\verify.ps1` for the full health check.

## Architecture

```mermaid
flowchart LR
  A[Request in plain words] --> B[producer: brief]
  B --> G1{{Plan gate: human approves}}
  G1 --> C[designers + writer: spec]
  C --> D[qa-tester: tests first, then frozen]
  D --> E[engineer: make tests pass]
  E --> F[reviewer: fresh session, read-only]
  F -->|VERDICT: BLOCK| E
  F -->|VERDICT: OK| V[verify.ps1 evidence]
  V --> G2{{Ship gate: human decides}}
  G2 --> H[git hooks + CI]
```

| Part | Files | What it does |
|---|---|---|
| Role agents | `.claude/agents/` | One job each, a fixed report header, and a stop rule after 2 failed rounds |
| Spec skill | `.claude/skills/spec/` | Interviews for a feature and writes machine-checkable acceptance criteria |
| Gates | `docs/gates/` | Plan and ship templates. Ship gates need literal output and a revert proof |
| Git hooks | `.githooks/` | Conventional commits, no commits to main, secret scan, size limit, project-boundary list, tests before push |
| AI pre-push review | `scripts/ai-review.sh` | Deterministic credential scan first, then an advisory Claude review that blocks only on a secret or personal data |
| Health check | `scripts/verify.ps1` | 12 checks with PASS / FAIL / UNKN. Unknown is never reported as fine |
| Local lane | `tools/llm-router/` | Claude Code pointed at Ollama on loopback, isolated config, self-checks for isolation and model health |
| Evals | `tools/llm-router/eval/` | Frozen tests that grade the local model, plus retry and empty-reply measurements |

## Token economics

Two lanes, picked by which command you launch:

| Lane | Model | Used for |
|---|---|---|
| Subscription | Claude | Planning, specs, hard debugging, review, anything security-sensitive or that I will act on |
| Local (free) | Qwen 3.8 27B on an RTX 3090 via Ollama | Boilerplate, code against frozen tests, summaries, drafts, commit messages |

Rule: if a machine check can grade the output, try local first. After 2 failed rounds, escalate to Claude.

Measured on my hardware (December 2026, small samples, details in `docs/llm-router.md`):

| Measurement | Result |
|---|---|
| Frozen coding tasks passing on first try | 3 of 3 (Qwen 3.8) vs 1 of 3 (Qwen 3.6) |
| Generation speed | 97 to 127 tokens/s |
| Thinking off vs on | about 5x faster, 8 of 9 vs 9 of 9 passing |
| Empty replies | 1 in 58 calls (treated as a retry) |
| VRAM with 64k context | 23,199 of 24,576 MiB |
| Studio smoke test, local lane | 6 of 7 roles passed (the reviewer on report format only). The QA role ran away (8,000+ tokens) and was moved to Claude |

The usage log (`docs/usage-log.md`) records lane, pass or fail, retries and escalations per task. The goal is 20 measured rows before any automatic routing.

The local lane has no Claude credentials and never forwards subscription traffic.

## Verified vs written

| Item | Status | Evidence |
|---|---|---|
| Hook and review logic | Verified | `test-hooks.sh` 19 of 19 in CI and on Windows |
| Pre-commit hook | Verified | `test-precommit.sh` 8 of 8 in CI and on Windows (2026-12-21). Removing the boundary check, or the fine-grained token pattern, makes its test fail (revert proofs) |
| Godot test suite | Verified | 4 of 4 pass headless on Linux (2026-12-21). CI runs it on every push |
| Seeded failure is caught | Verified | `tests_gate_proof` exits 1 |
| gdlint | Verified | clean (2026-12-21) |
| Local lane self-checks, evals, studio smoke test | Verified on my PC before extraction | Results recorded in `docs/llm-router.md` and `docs/studio/README.md` |
| `verify.ps1`, `install-hooks.ps1` | Verified on Windows 11 | 2026-12-21 run on this repo: 17 PASS, 0 FAIL, 1 UNKN (no global-settings baseline recorded yet) |
| `smoke-studio.ps1`, `backup.ps1`, `setup-model.ps1`, eval scripts | Written, re-run pending | Edited for this repo (Godot path from `GODOT_EXE`, default model now qwen3.8). Not re-run since the edit |
| Reviewer catching a planted bug | Not proven | Only its report format has been tested |
| Multi-file features, long sessions | Not proven | Every test so far is a small, single-file feature |

## AI assistance

Built with Claude Code. I designed the workflow, the rules and the gates, chose the tools and models, and ran every measurement on my own hardware. Claude wrote most of the code and docs under that direction. I review and test everything before it merges.

## Design decisions

- **Gates scale with stakes.** Cheap reversible work gets no gate. Anything hard to undo gets a plan review before and evidence after.
- **Negative checks need a positive pair.** "X is absent" can pass by deleting everything, so each one has a matching "X still works" check.
- **Credential scan before AI review.** The regex scan always runs and cannot be skipped. The AI review is advisory and fails open, loudly, so a Claude outage never blocks work silently.
- **No LLM gateway.** LiteLLM was considered and dropped after its PyPI releases were compromised twice in 2026 (March and October). The local lane talks to Ollama on loopback directly.
- **Reviewer in a separate session.** The agent that built something never grades it.

## Limitations

- The AI pre-push review fails open. The credential regex still blocks, but a Claude outage means no AI review.
- The secret regex in the hooks is homegrown (private keys, AWS key IDs, Anthropic keys, classic and fine-grained GitHub tokens). It scans the net diff of a push, so CI adds a full-history gitleaks scan as the stronger check.
- Eval samples are tiny (3 tasks, 58 calls). They show direction, not a rate.
- CI cannot run the local lane (no GPU) or the PowerShell health check; those run on my PC.
- Windows-first: the PowerShell scripts and `.bat` launchers target Windows 11.
- The demo feature's two gates were recorded while I had the setup run end to end unattended. The gate records say so. The rule for every other feature is both gates, with me deciding each one.

## Repo layout

```
.claude/        agents, spec skill, settings (deny rules)
.githooks/      commit-msg, pre-commit, pre-push
docs/           gates, studio roles, router measurements, usage log
project/        Godot demo project, tests, vendored GUT
scripts/        verify, hook tests, AI review, smoke test, backup
tools/          local LLM lane and evals
```

This repo was extracted from a private project. History was not carried over.

## License

MIT. GUT is MIT (see `project/addons/gut/LICENSE.md`).
