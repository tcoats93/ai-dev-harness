extends GutTest

var q: TicketQueue


func before_each() -> void:
    q = TicketQueue.new()


func test_empty_dequeue_returns_empty_string() -> void:
    assert_eq(q.dequeue(), "")
    assert_eq(q.size(), 0)


func test_highest_priority_first() -> void:
    q.enqueue("low", 1)
    q.enqueue("high", 9)
    q.enqueue("mid", 5)
    assert_eq(q.dequeue(), "high")
    assert_eq(q.dequeue(), "mid")
    assert_eq(q.dequeue(), "low")


func test_ties_are_fifo() -> void:
    q.enqueue("first", 3)
    q.enqueue("second", 3)
    q.enqueue("third", 3)
    assert_eq(q.dequeue(), "first")
    assert_eq(q.dequeue(), "second")
    assert_eq(q.dequeue(), "third")


func test_peek_does_not_remove() -> void:
    q.enqueue("a", 2)
    q.enqueue("b", 7)
    assert_eq(q.peek(), "b")
    assert_eq(q.size(), 2)


func test_peek_empty_returns_empty_string() -> void:
    assert_eq(q.peek(), "")


func test_size_tracks_enqueue_and_dequeue() -> void:
    q.enqueue("a", 1)
    q.enqueue("b", 2)
    assert_eq(q.size(), 2)
    q.dequeue()
    assert_eq(q.size(), 1)
