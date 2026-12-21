#!/bin/sh
# Tests .githooks/pre-commit in a throwaway repo (no network, no Claude). Run: sh scripts/test-precommit.sh
root=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
cd "$work" || exit 1
git init -q -b main . && git config user.email t@example.com && git config user.name t
mkdir .githooks && cp "$root/.githooks/pre-commit" .githooks/pre-commit
git commit -q --allow-empty -m "chore: init" --no-verify
pass=0; fail=0
check() { if [ "$2" -eq "$3" ]; then echo "[OK  ] $1"; pass=$((pass+1)); else echo "[BAD ] $1 (expected $2, got $3)"; fail=$((fail+1)); fi; }
hook() { sh .githooks/pre-commit >/dev/null 2>&1; echo $?; }
reset() { git reset -q --hard; git clean -qfd -e .githooks; }

echo "x" > a.txt; git add a.txt; check "commit on main is blocked" 1 "$(hook)"; reset
git checkout -q -b task/t
echo "x" > a.txt; git add a.txt; check "clean change on a task branch passes" 0 "$(hook)"; reset
printf 'k = %s%s\n' "AKI" "AQWERTYUIOPASDFGH" > b.txt; git add b.txt; check "credential-looking string is blocked" 1 "$(hook)"; reset
printf 'tok = %s%s\n' "github_" "pat_11ABCDEFG0123456789_abcdefghijklmnopqrstuv" > g.txt; git add g.txt; check "fine-grained GitHub token is blocked" 1 "$(hook)"; reset
echo "SECRET=1" > .env; git add -f .env; check ".env file is blocked" 1 "$(hook)"; reset
printf 'OtherProjectName\n# comment\n' > .githooks/boundary-patterns.local
echo "see OtherProjectName notes" > c.txt; git add c.txt; check "name from boundary list is blocked" 1 "$(hook)"; reset
echo "nothing related" > d.txt; git add d.txt; check "  ...unrelated text still passes with the list present" 0 "$(hook)"; reset
rm -f .githooks/boundary-patterns.local
echo "see OtherProjectName notes" > c.txt; git add c.txt; check "  ...and the same text passes when no list exists" 0 "$(hook)"; reset
echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]
