# Ship Gate - main-menu

- Spec: docs/specs/main-menu.md
- Branch: task/main-menu
- Date: 2026-12-20

## Evidence (literal output)
### Tests (exit 0)
```
Godot Engine v4.8.stable.official.6b1d9928d - https://godotengine.org

---  GUT  ---
[INFO]:  using [<user-data-dir>/Godot/app_userdata/VideoGameProject] for temporary output.
Godot version:  4.8.0
GUT version:  9.6.1


res://tests/test_harness_verify.gd
* test_gut_is_running
* test_basic_math
* test_string_operations
3/3 passed.


res://tests/test_main_menu.gd
* test_main_menu_title
1/1 passed.




==============================================
= Run Summary
==============================================

Totals
------
Scripts               2
Tests                 4
Passing Tests         4
Asserts               5
Time              0.409s


---- All tests passed! ----
GUT 9.7.1:  https://github.com/bitwes/Gut/releases/tag/v9.7.1 is now available!

```
### gdlint scripts (exit 0)
```
Success: no problems found
```
### Seeded-failure gate proof (tests_gate_proof) exit: 1 (nonzero = gate catches bugs)

## Not verified
- Screenshot: Godot headless has no renderer; no screenshot captured. Scene load + title text asserted by test only.

## Human decision (gate 2 of 2)
- SHIPPED under Tyler's standing directive to install end-to-end without him in the loop; he should review at next session.
