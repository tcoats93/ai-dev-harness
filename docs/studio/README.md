# The Studio

Tyler is owner and creative director. The studio is seven roles in `.claude/agents/`. The roles do not choose a model: the model is whatever lane you launched, so the same studio runs on the local GPU or on Claude.

## Org chart

| Role | Does | Writes to | Lane that suits it |
|------|------|-----------|--------------------|
| producer | Translates Tyler's plain words into an industry-language brief with references, scope, criteria, role plan | docs/briefs/ | Claude (judgment) |
| game-designer | Rules, numbers, economy, failure states | docs/design/ | Claude |
| ux-designer | Screens, onboarding, input, accessibility | docs/design/ | Claude |
| writer | Dialogue, tickets, flavor text | docs/content/ | Local (a draft Tyler reads) |
| qa-tester | Writes the GUT tests first, then freezes them | project/tests/ | Claude (local ran 15 min and wrote nothing) |
| gdscript-engineer | Makes the frozen tests pass | project/scripts/ | Local for one file, else Claude |
| reviewer | Fresh adversarial check, read-only, ends with VERDICT | nothing | Claude, in a separate session |

## The flow

1. Tyler talks. **producer** writes the brief. (`@producer <what you want, in your words>`)
2. **Plan-gate:** Tyler reads the brief and says go. Nothing is built before this.
3. **game-designer** (and **ux-designer**, **writer** if needed) write the spec. These can run in parallel.
4. **qa-tester** writes the tests, shows them failing, freezes them.
5. **gdscript-engineer** implements. Stops after 2 failed rounds.
6. **reviewer** in a fresh session. VERDICT: BLOCK sends it back to step 5.
7. `scripts\verify.ps1`, then the **ship-gate**. Tyler decides when to merge or push.

## Swarm rules

- At most 3 roles in parallel, and only for independent work (spec, UX and copy).
- Merges, tests, git writes and the review run one at a time.
- One engineer per feature branch. Engineers never share a file.
- The reviewer never runs in the same session as the code it reviews.

## Lanes

- Local: `tools\llm-router\claude-cheap.ps1` (Qwen3.8 on the 3090, free). Good for writer and a one-file engineer task against frozen tests. An empty reply counts as a failed round: retry once, then switch lane.
- Claude: plain `claude`. Producer, designers and reviewer.
- Log every task in `docs/usage-log.md`. Twenty rows before any automatic routing.

## Report header

Every role starts its report with `ROLE / STATUS / FILES` (engineer and reviewer also name their MODEL). STATUS is DONE, BLOCKED or NEEDS-DECISION.

## Not here yet

Creative director, art, audio, narrative lead, release manager and the rest of a full studio. Add a role only when a real task needs it. The larger roster this was trimmed from is Claude Code Game Studios (49 agents).

## Smoke test results (2026-12-21, tiny fake feature "ClickCounter", `scripts\smoke-studio.ps1`)

| Role | Lane | Result |
|------|------|--------|
| producer | local | pass, twice. Brief written, real role names only |
| game-designer | local | pass. 7 to 12 numbered rules, wrote no code |
| ux-designer | local | pass |
| writer | local | pass. 6 lines with ids |
| qa-tester | local | FAIL: one runaway generation (8,000+ tokens), no test file after 15 min |
| qa-tester | Claude (Sonnet) | pass. Tests written, suite red, no implementation created |
| gdscript-engineer | local | pass. Tests unedited, suite green, gdlint clean |
| reviewer | local | pass on form only: ended with a VERDICT line and changed nothing. Whether its verdict is correct is NOT tested |

Not proven: anything beyond a 10-line feature, the reviewer catching a planted bug, all 7 roles in one single run.