# CLAUDE.md — AI dev harness (demo project: Godot game)

## Project Overview
Career simulation game built in Godot 4.x with GDScript.
Solo developer using AI agents as the dev team.

## Architecture Rules
- **Engine**: Godot 4.x (GDScript only — no C#, no GDNative)
- **Scene structure**: One root scene per feature, composition over inheritance
- **Scripts**: One script per scene node that needs logic; no god-scripts
- **Signals**: Prefer signals over direct node references for decoupling
- **Autoloads**: Use sparingly — only for truly global state (GameManager, SaveManager)
- **Resources**: Use custom Resources (.tres) for data (items, stats, configs)
- **File naming**: snake_case for files and folders, PascalCase for class names

## GDScript Style Rules
- Static typing on ALL variables and function signatures: `var speed: float = 5.0`
- Use `@export` for inspector-exposed vars, `@onready` for node refs
- Guard clauses over nested ifs: return early
- Max function length: ~40 lines. If longer, extract helper functions
- Comments explain WHY, not WHAT. Code should be self-documenting
- Use enums for state machines and categories
- Prefix private functions/vars with underscore: `_internal_helper()`
- Group script sections: @export vars → @onready vars → signals → lifecycle → public → private

## Testing Rules
- Every feature has at least one test in `project/tests/`
- Tests use GUT framework
- Test file naming: `test_<feature_name>.gd`
- Tests must pass headless: `godot --headless -s addons/gut/gut_cmdln.gd`
- gdlint must pass: `gdlint project/scripts/`
- A failing test blocks the ship-gate — no exceptions

## Never Rules (hard blocks)
- NEVER commit without running tests first
- NEVER use `get_node()` with magic strings — use @onready or %UniqueNode
- NEVER put game logic in _process() without delta — use _physics_process() for movement
- NEVER hardcode values — use @export, Resources, or constants
- NEVER ignore gdlint warnings without documenting why in a comment
- NEVER merge to main without passing plan-gate AND ship-gate
- NEVER delete test files or reduce test coverage
- NEVER use await in _ready() — it causes frame-skip bugs in Godot 4

## Workflow — 2 Human Gates Per Feature
1. **Spec**: Run `/spec` to interview and generate acceptance criteria
2. **Plan-Gate**: Review the spec + plan before ANY implementation starts
   - Save gate record to `docs/gates/YYYY-MM-DD-<feature>-plan.md`
   - Must include: spec link, approach chosen, risks identified
3. **Implement**: Build the feature on a task branch (`task/<feature-slug>`)
4. **Test**: Run headless tests + gdlint — must pass before ship-gate
5. **Ship-Gate**: Verify ALL acceptance criteria with literal command output. Name the model that did the work, and include a revert proof for every fix (see docs/gates/README.md)
   - Save gate record to `docs/gates/YYYY-MM-DD-<feature>-ship.md`
   - Must include: each criterion + its command output (copy-paste, not summarized)
6. **Merge**: Merge task branch to main, tag the release

## Claims: what "works" means
- A format or lint check proves a file is well-formed. It does NOT prove it works. Never say an agent, role, script, hook or command "works" until it has been RUN once on a real input and its output checked.
- Report coverage as N of M exercised (for example "1 of 7 roles run"). Anything not run is "written, not proven". Say so before saying "done".
- Every new check ships with a planted failure it must catch and a revert proof against the old version (docs/gates/README.md).
- Any command written into a doc or agent file must be run once on the machine first. Godot is found via the GODOT_EXE environment variable (default: godot on PATH): use ./run_tests.bat and gdlint (Git Bash, project root).
- Tests green does not mean it looks or feels right. A playtest by Tyler is a separate gate.
- The agent that built something does not grade it alone: use scripts\smoke-studio.ps1 and scripts\verify.ps1 output, not a summary.

## Git Rules
- NEVER push or merge to main while testing or experimenting. Experiments stay on a task/ branch, local only. Push only finished, verified work, and only when Tyler says to. (Tyler, 2026-12-20)
- ALWAYS git add explicit file paths, never a folder or -A, so uncommitted work like docs/specs/ cannot be swept in.
- Main branch: `main` — always clean, always passes tests
- Task branches: `task/<slug>`, `fix/<slug>`, `refactor/<slug>`
- Commit messages: Conventional Commits, imperative mood, summary <= 72 chars (enforced by .githooks/commit-msg)
- Tag after each shipped feature: `v0.1.0`, `v0.2.0`, etc.
- Never force-push to main

## Deferred Layers (NOT installed — trigger conditions below)
- **SuperWhisper**: Install when Tyler is ready for voice input workflow
- **Computer Use**: Install when visual testing or UI verification is needed
- **Multi-agent orchestration**: Install when project complexity requires parallel agent work

## Usage Log
Append one line per session to `docs/usage-log.md`:
`YYYY-MM-DD | session-type | tokens-est | what-was-done`

## Git Standards
Full rules: docs/git-workflow.md. Hooks in .githooks/ enforce them (Conventional Commits, no direct commits to main, gdlint, tests before push). Claude must never use --no-verify, never force-push, and must create annotated tags only.


## Project Boundary
This project is standalone. Never read, write, link, or commit anything from another project's folders or vaults. Deny rules in .claude/settings.json keep secrets out of reach of file tools, and the pre-commit hook blocks commits that reference any name listed in .githooks/boundary-patterns.local (a per-machine, gitignored list). Session notes for this project live only in this repo (docs/usage-log.md, docs/gates/). If something seems to belong elsewhere, stop and ask. Any claude -p call from scripts or hooks must pass --settings '{"disableAllHooks":true}' so global hooks cannot write outside this project.
