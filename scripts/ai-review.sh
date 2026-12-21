#!/bin/sh
# Review of a git diff on stdin.
#  1) Deterministic credential scan on the FULL diff (always runs, always blocks).
#  2) Advisory AI review of the first 60 KB. Blocks ONLY on a VERDICT: BLOCK line. Fails open.
# Skip the AI step once with SKIP_AI_REVIEW=1. Hooks are disabled for the claude call (no side effects).
tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT
skipped() { echo "!! REVIEW SKIPPED !! $1"; d="${REVIEW_LOG_DIR:-$(git rev-parse --show-toplevel 2>/dev/null)/docs/verify}"; mkdir -p "$d" 2>/dev/null && echo "$(date +%Y-%m-%dT%H:%M:%S) SKIPPED $1" >> "$d/review-log.txt"; }
cat > "$tmp"
size=$(wc -c < "$tmp" | tr -d ' ')
if [ "$size" -eq 0 ]; then echo "AI review: nothing to review"; exit 0; fi
if grep -E '^\+' "$tmp" | grep -Eq 'BEGIN [A-Z ]*PRIVATE KEY|AKIA[0-9A-Z]{16}|sk-ant-[A-Za-z0-9_-]{10,}|ghp_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{20,}'; then
  echo "REJECTED: pushed diff contains a credential-looking string."
  exit 1
fi
if [ "$SKIP_AI_REVIEW" = "1" ]; then skipped "AI review skipped (SKIP_AI_REVIEW=1)"; exit 0; fi
if ! command -v claude >/dev/null 2>&1; then skipped "AI review unavailable: claude CLI not found (not blocking)"; exit 0; fi
if [ "$size" -gt 60000 ]; then echo "NOTE: diff is $size bytes; AI reviewed only the first 60000 (credential scan covered all)."; fi
prompt='You are a pre-push reviewer for a Godot 4 / GDScript game repo. The git diff of what is about to be uploaded is on stdin. Reply with exactly one first line: "VERDICT: OK" or "VERDICT: BLOCK". Use BLOCK only if the diff adds secrets, API keys, tokens, private keys, passwords, or personal data. Then list up to 6 short bullets: bugs, missing tests, style-rule violations (static typing, no magic strings, no hardcoded values), or accidental files (build output, caches, large binaries). If nothing notable write "No findings." Do not use tools.'
out=$(head -c 60000 "$tmp" | timeout 120 claude -p --settings '{"disableAllHooks":true}' "$prompt" 2>&1)
rc=$?
if [ $rc -ne 0 ] || [ -z "$out" ]; then skipped "AI review unavailable (exit $rc) - not blocking"; exit 0; fi
echo "---- AI review ----"; echo "$out"; echo "-------------------"
if ! echo "$out" | grep -Eq '^[[:space:]*#>]*VERDICT:[[:space:]]*(OK|BLOCK)'; then skipped "AI output had no VERDICT line (treated as not reviewed)"; fi
if echo "$out" | grep -Eq '^[[:space:]*#>]*VERDICT:[[:space:]]*BLOCK'; then
  echo "REJECTED: AI review flagged a possible secret or personal data in this push."
  exit 1
fi
exit 0
