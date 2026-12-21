extends GutTest

## Harness verification — proves GUT runs headless and the test gate works.

func test_gut_is_running() -> void:
	# If this executes, GUT is installed and running.
	assert_true(true, "GUT framework is operational")

func test_basic_math() -> void:
	var result: int = 2 + 2
	assert_eq(result, 4, "Basic arithmetic works")

func test_string_operations() -> void:
	var greeting: String = "Hello, World!"
	assert_string_contains(greeting, "World")
	assert_eq(greeting.length(), 13, "String length is correct")
