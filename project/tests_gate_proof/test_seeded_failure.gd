extends GutTest

## Seeded failure — proves the test gate catches bugs.
## This file should FAIL when run. If it passes, the gate is broken.

func test_intentional_failure() -> void:
	# This MUST fail. If the gate lets this through, the gate is useless.
	assert_eq(1, 2, "SEEDED FAILURE: This test must fail to prove the gate works")
