# Git Workflow

Enforced by hooks in `.githooks/` (install with `scripts\install-hooks.ps1` after any clone).

## Rules
- Trunk-based: `main` is always green and shippable. No direct commits to main (pre-commit blocks it).
- One task = one branch: `task/<slug>` (fixes: `fix/<slug>`). Merge with `git merge --no-ff` after the ship gate.
- Commits: Conventional Commits, `type(scope): summary`, subject <= 72 chars (commit-msg blocks others).
  Types: feat fix docs test refactor chore build ci perf style revert.
- Small, single-purpose commits. Tests and the code they cover go in the same commit.
- Pre-commit: blocks main commits, secret-looking files, files > 5 MB, names listed in `.githooks/boundary-patterns.local` (optional, per machine, gitignored), and runs gdlint on staged `project/scripts/*.gd`. Tests: `sh scripts/test-precommit.sh`.
- Pre-push: blocks deleting or force-pushing main; runs the GUT suite and blocks the push if it fails.
- Never force-push, never `--no-verify`. Undo with `git revert`, never history rewrites on main.
- Tags: annotated only (`git tag -a vX.Y.Z -m "..."`). Pre-1.0 milestones are `v0.x.y`. Tag after every shipped feature/milestone.
- Line endings: LF everywhere (`.gitattributes`); `.bat/.ps1` stay CRLF. Godot `.uid` files ARE tracked; `.godot/` is not.
- Third-party addons are vendored under `project/addons/` and marked `linguist-vendored`.

## Git LFS (deferred until binary assets exist)
Trigger: first png/wav/ogg/ttf/psd over ~1 MB, or any asset import. Then run once:
`git lfs install` and `git lfs track "*.png" "*.wav" "*.ogg" "*.psd"` and commit `.gitattributes`.
The pre-commit 5 MB guard already blocks big binaries until LFS is set up.

## Backups
Use `scripts\backup.ps1 -Dest <folder>` for a verified git bundle backup in addition to the GitHub remote.

## Rollback
- Undo a merged task: `git revert -m 1 <merge-sha>` on a branch, merge via the normal gates.
- Return to a known-good state: `git checkout -b recover/<name> <tag>`.

## AI review of what gets pushed
- Pre-commit: deterministic scan blocks credential-looking strings (private keys, AWS/Anthropic/GitHub token patterns).
- Pre-push: the pushed diff (vendored addon excluded, capped at 60 KB) is reviewed by `claude -p` via `scripts/ai-review.sh`.
  It is advisory (bugs, missing tests, style-rule violations, accidental files) and blocks ONLY on `VERDICT: BLOCK`
  (secrets or personal data). It fails open if claude is missing, logged out, or times out.
- Skip once with `$env:SKIP_AI_REVIEW=1` (not `--no-verify`). Each push uses a small amount of Claude usage.
- The review call runs with Claude Code hooks disabled, so it does not write to your global session history.
- The credential scan runs on the FULL pushed diff and cannot be skipped by SKIP_AI_REVIEW. The AI sees the first 60 KB only (a notice is printed if truncated).
- Hook logic tests (stubbed claude, no usage): `sh scripts/test-hooks.sh`.
- GitHub Actions (`.github/workflows/ci.yml`) runs the hook tests, gdlint, the Godot test suite, the seeded-failure check and a gitleaks history scan on every push.
