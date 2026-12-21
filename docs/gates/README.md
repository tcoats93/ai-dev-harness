# Gate Records

This folder stores plan-gate and ship-gate records for every feature.

## Naming Convention
- Plan gates: `YYYY-MM-DD-<feature-slug>-plan.md`
- Ship gates: `YYYY-MM-DD-<feature-slug>-ship.md`

## Rules
- Every feature gets exactly 2 gates (plan + ship)
- Ship gate MUST contain literal command output, not summaries
- Any criterion of the form "this fix works" or "this test catches the bug" needs a revert proof: undo the fix (or the production change), run the test, paste the failing output, restore, paste the passing output. A test that passes both ways proves nothing.
- Verifiers report three states per criterion: VERIFIED, FAILED, or CANNOT TELL (could not run the check). CANNOT TELL is never reported as VERIFIED.
- Every report names the model that produced it (for example qwen3.8-27b-cc or Sonnet 5.5).
- A ship gate with failing criteria is not a ship gate — it's a bug report
