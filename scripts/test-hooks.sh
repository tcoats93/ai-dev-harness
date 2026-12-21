#!/bin/sh
# Tests scripts/ai-review.sh with a STUBBED claude (no usage cost). Run: sh scripts/test-hooks.sh
cd "$(dirname "$0")/.." || exit 1
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
mkdir "$work/bin"
cat > "$work/bin/claude" <<'EOF'
#!/bin/sh
cat > /dev/null
echo called >> "$STUB_LOG"
case "$STUB_MODE" in
  ok) printf 'VERDICT: OK\n- No findings.\n' ;;
  block_late) printf 'Preamble line\nAnother line\nVERDICT: BLOCK\n- secret\n' ;;
  fail) echo boom >&2; exit 1 ;;
  noverdict) printf 'Looks fine to me.\n' ;;
esac
EOF
chmod +x "$work/bin/claude"
export STUB_LOG="$work/calls"; : > "$STUB_LOG"
export REVIEW_LOG_DIR="$work/log"
pass=0; fail=0
check() { if [ "$2" -eq "$3" ]; then echo "[OK  ] $1"; pass=$((pass+1)); else echo "[BAD ] $1 (expected $2, got $3)"; fail=$((fail+1)); fi; }
calls() { wc -l < "$STUB_LOG" | tr -d ' '; }
run() { PATH="$work/bin:$PATH" STUB_MODE="$1" sh scripts/ai-review.sh < "$2" > "$work/out" 2>&1; echo $?; }
clean="$work/clean.diff"; printf '+++ b/a.gd\n+var x: int = 1\n' > "$clean"
secret="$work/secret.diff"; printf '+++ b/c.txt\n+key = %s%s\n' "AKI" "AIOSFODNN7EXAMPLE" > "$secret"
pat="$work/pat.diff"; printf '+++ b/d.txt\n+tok = %s%s\n' "github_" "pat_11ABCDEFG0123456789_abcdefghijklmnopqrstuv" > "$pat"
big="$work/big.diff"; awk 'BEGIN{for(i=0;i<5000;i++) print "+var v" i ": int = 1"}' > "$big"
empty="$work/empty.diff"; : > "$empty"

c0=$(calls); rc=$(run ok "$clean"); check "clean diff + OK verdict passes" 0 "$rc"; check "  ...claude was called once" 1 $(( $(calls) - c0 ))
rc=$(run block_late "$clean"); check "BLOCK on line 3 is detected" 1 "$rc"
rc=$(run fail "$clean"); check "claude failure fails open" 0 "$rc"
grep -q "REVIEW SKIPPED" "$work/out"; check "  ...and says REVIEW SKIPPED loudly" 0 $?
grep -q "SKIPPED" "$work/log/review-log.txt"; check "  ...and appends to the review log" 0 $?
rc=$(run noverdict "$clean"); check "output without a VERDICT line does not block" 0 "$rc"
grep -q "no VERDICT line" "$work/out"; check "  ...but is flagged as not reviewed" 0 $?
rc=$(run ok "$clean"); grep -q "REVIEW SKIPPED" "$work/out"; check "normal OK review is NOT flagged as skipped" 1 $?
c0=$(calls); rc=$(run ok "$secret"); check "credential in diff blocked by scan" 1 "$rc"; check "  ...without calling claude" 0 $(( $(calls) - c0 ))
c0=$(calls); rc=$(PATH="$work/bin:$PATH" STUB_MODE=ok SKIP_AI_REVIEW=1 sh scripts/ai-review.sh < "$clean" >/dev/null 2>&1; echo $?); check "SKIP_AI_REVIEW=1 passes clean diff" 0 "$rc"; check "  ...without calling claude" 0 $(( $(calls) - c0 ))
rc=$(PATH="$work/bin:$PATH" STUB_MODE=ok SKIP_AI_REVIEW=1 sh scripts/ai-review.sh < "$secret" >/dev/null 2>&1; echo $?); check "SKIP flag does NOT skip credential scan" 1 "$rc"
c0=$(calls); rc=$(run ok "$pat"); check "fine-grained GitHub token blocked by scan" 1 "$rc"; check "  ...without calling claude" 0 $(( $(calls) - c0 ))
rc=$(run ok "$big"); check "oversize diff passes" 0 "$rc"; grep -q 'NOTE: diff is' "$work/out"; check "  ...truncation notice printed" 0 $?
rc=$(run ok "$empty"); check "empty diff passes" 0 "$rc"
echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]
