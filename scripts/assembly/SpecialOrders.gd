extends RefCounted

const Order = preload("res://scripts/OrchardOrder.gd")
const FRUITS := Order.FRUITS
const MIN_REGULAR := 5
const MAX_REGULAR := 8
const MIN_BOTTLES := 10
const MAX_BOTTLES := 14
const PER_KIND := 2
const LEGACY_FRUIT_PER_BOTTLE := 5
var regular_count := 0
var threshold := randi_range(MIN_REGULAR, MAX_REGULAR)
var pending: Order
var queued := 0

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
	for i in randi_range(MIN_BOTTLES, MAX_BOTTLES) - PER_KIND * FRUITS.size():
		needs[FRUITS.pick_random()] += 1
	_create(needs)

func _create(needs: Dictionary[StringName, int]) -> void:
	pending = Order.new("Special Order", needs, 0, true)

func clear() -> void:
	pending = null
	if queued > 0:
		queued -= 1
		_generate()

func snapshot() -> Dictionary:
	return {"count": regular_count, "threshold": threshold,
		"queued": queued, "needs": pending.needs.duplicate() if pending else {}}

func restore(data: Dictionary, legacy_fruit := false) -> void:
	queued = 0
	pending = null
	threshold = clampi(data.get("threshold", threshold), MIN_REGULAR, MAX_REGULAR)
	regular_count = clampi(data.get("count", 0), 0, threshold - 1)
	var saved = data.get("needs", {})
	if not saved is Dictionary or not saved.has_all(FRUITS):
		return
	var needs: Dictionary[StringName, int] = {}
	var total := 0
	for kind in FRUITS:
		if not saved[kind] is int or saved[kind] < (1 if legacy_fruit else 0):
			return
		needs[kind] = saved[kind]
		total += needs[kind]
	if legacy_fruit:
		if total < 50 or total > 70:
			return
		# Convert only the unpaid balance. Already delivered fruit belongs
		# to this request, never to the player's spendable bottle stock.
		for kind in FRUITS:
			var paid := clampi(data.get("collected", {}).get(kind, 0), 0, needs[kind])
			needs[kind] = ceili(float(needs[kind] - paid) / LEGACY_FRUIT_PER_BOTTLE)
	# Rounding each legacy variety up can add up to two bottles. An already
	# completed legacy request has three zero balances and is still claimable.
	elif total > MAX_BOTTLES + FRUITS.size() - 1:
		return
	_create(needs)
	queued = maxi(0, data.get("queued", 0))
