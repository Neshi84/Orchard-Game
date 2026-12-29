extends GutTest

const Hopper = preload("res://scenes/FruitHopper.tscn")
var hopper
var allowed: Array = []
var sent: Array = []


func before_each() -> void:
	allowed.clear()
	sent.clear()
	hopper = add_child_autofree(Hopper.instantiate())
	hopper.can_route = func(kind): return kind in allowed
	hopper.route = func(kind, _texture):
		sent.append(kind)
		return true


func test_last_slots_are_exclusive_and_cancellation_returns_only_unused_space() -> void:
	assert_eq(hopper.reserve("A", 8), 8)
	assert_eq(hopper.reserve("B", 4), 2)
	assert_eq(hopper.reserve("C"), 0)
	assert_true(hopper.has_space(&"pear", "B"))
	assert_false(hopper.has_space(&"pear", "C"))
	assert_true(hopper.accept_pickup(&"plum", null, "B"))
	watch_signals(hopper)
	hopper.cancel("B")
	hopper.cancel("B")
	assert_signal_emit_count(hopper, "space_opened", 1)
	assert_eq(hopper.free_slots, 1)
	assert_eq(hopper.reserve("C", 3), 1)
	assert_false(hopper.accept_pickup(&"plum", null, "B"))
	assert_eq(hopper.stock.plum, 1)
	assert_eq(hopper.free_slots, 0)
	assert_true(hopper.blocked)


func test_refusal_preserves_both_inventory_and_fruit_identity() -> void:
	assert_false(hopper.accept_pickup(&"pear", null, "A"))
	hopper.reserve("A", 3)
	assert_false(hopper.accept_pickup(&"unknown", null, "A"))
	for kind in [&"apple", &"plum", &"pear"]:
		assert_true(hopper.accept_pickup(kind, null, "A"))
	assert_true(hopper.clock.is_stopped())
	allowed.assign([&"pear"])
	hopper.refresh()
	assert_false(hopper.clock.is_stopped())
	hopper.route = func(_kind, _texture): return false
	hopper._transfer()
	assert_eq(hopper.stored, 3)
	hopper.route = func(kind, _texture):
		sent.append(kind)
		return true
	hopper._transfer()
	assert_eq(sent, [&"pear"])
	assert_eq(hopper.stock.pear, 0)
	assert_eq(hopper.stock.apple, 1)
	assert_eq(hopper.stock.plum, 1)
	assert_true(hopper.clock.is_stopped())


func test_snapshot_restores_only_committed_fruit() -> void:
	allowed.assign([&"apple"])
	hopper.reserve("A", 5)
	hopper.accept_pickup(&"apple", null, "A")
	hopper.cancel("A")
	hopper.reserve("B", 4)
	hopper.accept_pickup(&"pear", null, "B")
	hopper.reserve("C", 2)
	var saved: Dictionary = hopper.snapshot()
	hopper.accept_pickup(&"apple", null, "B")
	hopper.restore(saved)
	assert_eq(hopper.stock.apple, 1)
	assert_eq(hopper.stock.pear, 1)
	assert_eq(hopper.stored, 2)
	assert_eq(hopper.reserved, 0)
	assert_false(hopper.has_claim("C"))
	assert_almost_eq(hopper.clock.time_left, saved.left, 0.001)
	hopper.restore({})
	assert_eq(hopper.stored, 0)
	assert_eq(hopper.level, 1)


func test_legacy_cargo_is_credited_once_without_claims() -> void:
	var old := {"level": 2, "stock": {&"apple": 4}, "cargo": {"Rivet 1": [&"apple", &"pear"], "gone": [&"plum"]}}
	hopper.restore(old)
	assert_eq(hopper.stock.apple, 5)
	assert_eq(hopper.stock.pear, 1)
	assert_eq(hopper.stock.plum, 1)
	assert_eq(hopper.free_slots, 8)
	var saved: Dictionary = hopper.snapshot()
	assert_eq(saved.cargo, {})
	hopper.restore(saved)
	assert_eq(hopper.stored, 7)
	assert_eq(hopper.reserved, 0)


func test_upgrading_a_full_hopper_wakes_crew_and_preserves_clock_progress() -> void:
	allowed.assign([&"pear"])
	hopper.purchase = func(cost): return cost == 10
	hopper.reserve("A", 10)
	for i in 10:
		hopper.accept_pickup(&"pear", null, "A")
	watch_signals(hopper)
	hopper.clock.start(0.5)
	assert_true(hopper.upgrade())
	assert_eq(hopper.free_slots, 5)
	assert_eq(hopper.stock.pear, 10)
	assert_almost_eq(hopper.clock.time_left, 1.0 / 3.0, 0.001)
	assert_signal_emit_count(hopper, "space_opened", 1)
	assert_false(hopper.upgrade())
	assert_eq(hopper.level, 2)


func test_order_priority_skips_blocked_and_missing_fruit_without_stalling() -> void:
	allowed.assign([&"apple", &"plum"])
	hopper.order_priorities = func(): return [&"pear", &"plum"]
	hopper.restore({"stock": {&"apple": 2, &"plum": 1, &"pear": 1}})
	hopper._transfer()
	assert_eq(sent, [&"plum"])
	hopper._transfer()
	assert_eq(sent, [&"plum", &"apple"])
	assert_eq(hopper.stock.pear, 1)
	allowed.append(&"pear")
	hopper._transfer()
	assert_eq(sent.back(), &"pear")
	assert_eq(hopper.stock.apple, 1)


func test_switch_changes_the_next_transfer_without_resetting_the_timer() -> void:
	allowed.assign([&"apple", &"plum", &"pear"])
	hopper.order_priorities = func(): return [&"pear"]
	hopper.restore({"stock": {&"apple": 2, &"plum": 1, &"pear": 2}, "left": 0.25})
	watch_signals(hopper)
	hopper.set_follow(false)
	hopper.set_follow(false)
	assert_signal_emit_count(hopper, "follow_changed", 1)
	assert_almost_eq(hopper.clock.time_left, 0.25, 0.001)
	hopper._transfer()
	hopper.set_follow(true)
	hopper._transfer()
	assert_eq(sent, [&"apple", &"pear"])


func test_two_outlets_recheck_room_after_last_slot_fills() -> void:
	allowed.assign([&"apple", &"pear"])
	hopper.restore({"level": 4, "stock": {&"apple": 2, &"pear": 2}})
	hopper.route = func(kind, _texture):
		sent.append(kind)
		allowed.clear()
		return true
	hopper._transfer()
	assert_eq(sent, [&"apple"])
	assert_eq(hopper.stored, 3)
	assert_eq(hopper.stock.pear, 2)
	assert_true(hopper.blocked)
	assert_false(hopper.get_node("Artwork").is_processing())
