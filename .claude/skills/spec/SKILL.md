---
name: spec
description: Interview the developer to produce a structured feature spec with machine-checkable acceptance criteria. Use before implementing any new feature or change.
---

# /spec — Feature Specification Generator

## Purpose
Interviews the developer about a proposed feature, then outputs a structured
specification document with machine-checkable acceptance criteria.

## Workflow

### Step 1: Interview
Ask the developer these questions ONE AT A TIME (wait for each answer):

1. **What** — What does this feature do? Describe it in one sentence.
2. **Why** — Why does the player/game need this? What problem does it solve?
3. **Where** — Which scenes/systems does this touch? (new scene, existing scene, autoload?)
4. **Inputs** — What triggers this feature? (player action, signal, timer, game state?)
5. **Outputs** — What should happen when it works? What does the player see/hear/feel?
6. **Edge cases** — What happens on invalid input, rapid repeated use, or interruption?
7. **Dependencies** — Does this need anything that doesn't exist yet?

### Step 2: Generate Spec
After collecting answers, generate a spec file at:
`docs/specs/YYYY-MM-DD-<feature-slug>.md`

Use this template:

```markdown
# Feature: <Feature Name>
Date: <YYYY-MM-DD>
Status: DRAFT

## Summary
<One-sentence description from interview>

## Motivation
<Why this feature exists — from interview>

## Design
### Affected Systems
- <Scene/system 1>
- <Scene/system 2>

### Inputs
- <Trigger 1>

### Outputs
- <Observable result 1>

### Edge Cases
- <Edge case 1> → <Expected behavior>

### Dependencies
- <Dependency 1> (exists: yes/no)

## Acceptance Criteria
Every criterion MUST be machine-checkable (file-exists or command-exits-zero).
Every negative check MUST have a paired positive check.

- [ ] `ls project/scenes/<scene>.tscn` exits 0 (scene file exists)
- [ ] `ls project/scripts/<script>.gd` exits 0 (script file exists)
- [ ] `ls project/tests/test_<feature>.gd` exits 0 (test file exists)
- [ ] `godot --headless -s addons/gut/gut_cmdln.gd -gtest=test_<feature>.gd` exits 0 (tests pass)
- [ ] `gdlint project/scripts/<script>.gd` exits 0 (lint passes)
- [ ] `grep -c "func test_" project/tests/test_<feature>.gd` returns ≥1 (at least one test)
- [ ] <Feature-specific positive check>
- [ ] <Feature-specific negative check with paired positive>

## Plan Gate
- [ ] Spec reviewed by developer
- [ ] Acceptance criteria are complete and machine-checkable
- [ ] No unresolved dependencies

## Ship Gate
- [ ] All acceptance criteria pass with literal command output
- [ ] No gdlint warnings
- [ ] All existing tests still pass
- [ ] Developer approves the result
```

### Step 3: Confirm
Show the generated spec to the developer and ask:
"Does this spec capture what you want? Any criteria to add or change?"

Save corrections and finalize the spec file.

## Rules
- Never skip the interview — assumptions kill features
- Every acceptance criterion must be runnable as a shell command
- Every negative check ("X is absent") gets a paired positive check
- Criteria target the actual game files, not documentation
- If a dependency doesn't exist yet, flag it — don't assume it will appear
