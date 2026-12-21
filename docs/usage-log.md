# Usage Log

One row per task. Fill it in by hand (or ask Claude to). This is how we find out whether the local lane really saves Claude tokens.

| Date | Lane / model | Shape | Task | First-try pass | Retries | Escalated to Claude | Cost driver | Notes |
|------|--------------|-------|------|----------------|---------|---------------------|-------------|-------|
| 2026-12-20 | local qwen3.8-27b-cc | boilerplate-with-test | eval: inventory, ticket_queue, shift_rank | pass 3 of 3 | 0 | no | n/a (local) | frozen tests, see docs/llm-router.md |
| 2026-12-20 | local qwen3.6-27b-cc | boilerplate-with-test | eval: same 3 tasks | pass 1 of 3 | 2 | no | n/a (local) | 3 of 3 after error feedback |
| 2026-12-20 | local qwen3.8-27b-cc | text-draft | producer brief from a vague request (worst-Monday sysadmin) | pass | 0 | no | n/a (local) | content good; save to docs/briefs/ blocked by headless permissions |
| 2026-12-21 | local qwen3.8-27b-cc | boilerplate-with-test | smoke: qa-tester writes GUT tests (ClickCounter) | fail | 0 | yes | n/a (local) | runaway generation 8,000+ tokens, no file in 15 min; moved qa-tester to Claude |
| 2026-12-21 | claude sonnet | boilerplate-with-test | smoke: qa-tester writes GUT tests (ClickCounter) | pass | 0 | no | unknown | red for the right reason; 49 s |
| 2026-12-21 | local qwen3.8-27b-cc | boilerplate-with-test | smoke: engineer implements ClickCounter against frozen tests | pass | 0 | no | n/a (local) | tests unedited, suite green, gdlint clean; 112 s |

## Earlier entries (before the lane columns)

| Date | Session type | Work done |
|------|--------------|-----------|
| 2026-12-20 | Harness install | GUT headless verified, vertical slice main-menu shipped (Sonnet 5.5) |
| 2026-12-21 | harness-install | Godot 4.8, MarkItDown, gdtoolkit, project structure, CLAUDE.md, /spec skill, git repo |

## How to fill a row

- **Shape:** boilerplate-with-test, text-draft, mechanical-complete-spec, code-from-prose, design-or-decision, security-sensitive, adversarial-review.
- **Lane / model:** `local qwen3.8-27b-cc`, `claude sonnet`, `claude haiku`, `claude opus`.
- **First-try pass:** `pass` or `fail` (add `n of m` for multi-test tasks). Retries = extra attempts before it passed.
- **Cost driver (Claude rows only):** where the usage went: `agent-loop` (file reads, tool output, retries), `prompt` (your message and the spec), `context-resend`, or `unknown`.
- **Goal:** 20 measured rows before any routing or router decision. `scripts\status.ps1` shows the count.
