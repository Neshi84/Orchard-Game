extends RefCounted

const Order = preload("res://scripts/OrchardOrder.gd")
const FRUITS := [&"apple", &"plum", &"pear"]
const MIN_REGULAR := 5
const MAX_REGULAR := 8
const MIN_FRUIT := 50
const MAX_FRUIT := 70
const PER_KIND := 10
var regular_count := 0
var threshold := randi_range(MIN_REGULAR, MAX_REGULAR)
var pending: Order
var accepted := false
var queued := 0
var collected: Dictionary[StringName, int] = {}

func regular_shipped() -> void:
	regular_count += 1
	if regular_count < threshold:
		return
	regular_count = 0
	threshold = randi_range(MIN_REGULAR, MAX_REGULAR)
	if pending:
		queued += 1
		return
	_generate()

func _generate() -> void:
	var needs: Dictionary[StringName, int] = {}
	for kind in FRUITS:
		needs[kind] = PER_KIND
	for i in randi_range(MIN_FRUIT, MAX_FRUIT) - PER_KIND * FRUITS.size():
		needs[FRUITS.pick_random()] += 1
	_create(needs)

func _create(needs: Dictionary[StringName, int]) -> void:
	pending = Order.new("Special Order", needs, 0, true)
	for kind in FRUITS:
		collected[kind] = 0

func wants(kind: StringName) -> bool:
	return accepted and pending != null and collected.get(kind, 0) < pending.needs.get(kind, 0)

func collect(kind: StringName) -> bool:
	if not wants(kind):
		return false
	collected[kind] += 1
	return true

func finished() -> bool:
	return accepted and pending != null and pending.packed(collected) == pending.quantity

func clear() -> void:
	accepted = false
	pending = null
	collected.clear()
	if queued > 0:
		queued -= 1
		_generate()
		accepted = true

func snapshot() -> Dictionary:
	return {"count": regular_count, "threshold": threshold, "accepted": accepted,
		"queued": queued, "needs": pending.needs.duplicate() if pending else {}, "collected": collected.duplicate()}

func restore(data: Dictionary) -> void:
	queued = 0
	clear()
	threshold = clampi(data.get("threshold", threshold), MIN_REGULAR, MAX_REGULAR)
	regular_count = clampi(data.get("count", 0), 0, threshold - 1)
	var needs: Dictionary[StringName, int] = {}
	var total := 0
	for kind in FRUITS:
		needs[kind] = data.get("needs", {}).get(kind, 0)
		if needs[kind] < 1:
			return
		total += needs[kind]
	if total < MIN_FRUIT or total > MAX_FRUIT:
		return
	_create(needs)
	queued = maxi(0, data.get("queued", 0))
	accepted = data.get("accepted", false)
	for kind in FRUITS:
		collected[kind] = clampi(data.get("collected", {}).get(kind, 0), 0, needs[kind])
