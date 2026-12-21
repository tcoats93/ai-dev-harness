extends GutTest


func test_f_when_more_than_three_breaches() -> void:
    assert_eq(ShiftRank.rank_for(50, 4), "F")
    assert_eq(ShiftRank.rank_for(0, 10), "F")


func test_s_needs_20_resolved_and_zero_breaches() -> void:
    assert_eq(ShiftRank.rank_for(20, 0), "S")
    assert_eq(ShiftRank.rank_for(19, 0), "A")
    assert_eq(ShiftRank.rank_for(20, 1), "A")


func test_a_needs_15_resolved_and_at_most_one_breach() -> void:
    assert_eq(ShiftRank.rank_for(15, 1), "A")
    assert_eq(ShiftRank.rank_for(15, 2), "B")
    assert_eq(ShiftRank.rank_for(14, 0), "B")


func test_b_from_10_resolved() -> void:
    assert_eq(ShiftRank.rank_for(10, 3), "B")
    assert_eq(ShiftRank.rank_for(9, 0), "C")


func test_c_from_5_resolved() -> void:
    assert_eq(ShiftRank.rank_for(5, 3), "C")
    assert_eq(ShiftRank.rank_for(4, 0), "D")


func test_d_otherwise() -> void:
    assert_eq(ShiftRank.rank_for(0, 0), "D")
    assert_eq(ShiftRank.rank_for(3, 2), "D")


func test_exactly_three_breaches_is_not_f() -> void:
    assert_eq(ShiftRank.rank_for(10, 3), "B")
