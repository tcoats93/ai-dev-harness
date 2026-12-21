# Spec: main-menu

## Summary
Minimal main menu scene showing the game title. Vertical-slice proof of the harness.

## Acceptance Criteria (machine-checkable)
- [ ] File exists: project/scenes/main_menu.tscn
- [ ] File exists: project/scripts/main_menu.gd
- [ ] `run_tests.bat` exits 0 with test_main_menu passing
- [ ] `gdlint project/scripts` exits 0
- [ ] Positive: project.godot contains run/main_scene pointing at main_menu.tscn
