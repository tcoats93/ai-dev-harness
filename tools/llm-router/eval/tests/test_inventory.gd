extends GutTest

var inv: Inventory


func before_each() -> void:
    inv = Inventory.new()


func test_empty_count_is_zero() -> void:
    assert_eq(inv.get_count("cable"), 0)


func test_add_default_count_is_one() -> void:
    inv.add_item("cable")
    assert_eq(inv.get_count("cable"), 1)


func test_add_accumulates() -> void:
    inv.add_item("cable", 3)
    inv.add_item("cable", 2)
    assert_eq(inv.get_count("cable"), 5)


func test_remove_success_returns_true() -> void:
    inv.add_item("switch", 4)
    assert_true(inv.remove_item("switch", 3))
    assert_eq(inv.get_count("switch"), 1)


func test_remove_insufficient_returns_false_and_changes_nothing() -> void:
    inv.add_item("switch", 2)
    assert_false(inv.remove_item("switch", 5))
    assert_eq(inv.get_count("switch"), 2)


func test_remove_unknown_item_returns_false() -> void:
    assert_false(inv.remove_item("ghost"))


func test_total_items_sums_all() -> void:
    inv.add_item("a", 2)
    inv.add_item("b", 5)
    assert_eq(inv.total_items(), 7)
    inv.remove_item("a", 2)
    assert_eq(inv.total_items(), 5)
