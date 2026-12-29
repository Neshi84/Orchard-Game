extends Node2D

## At pickup the helper's reserved slot becomes stored fruit immediately.
## Only stored fruit survives a checkpoint.
signal changed
signal space_opened
signal transferred(kind: StringName)
signal barrel_delivery(kind: StringName, destination: Vector2)
signal received
signal follow_changed

const KINDS = preload("res://scripts/OrchardOrder.gd").FRUITS
const ICONS = preload("res://scripts/FruitLabel.gd").FRUIT_TEXTURES

const TITLES := [
	"Basic Fruit Hopper", "Reinforced Hopper", "Mechanical Fruit Crusher", "Automated Distribution Station"
]
@export var capacities: Array[int] = [10, 15, 20, 30]
@export var rates: Array[float] = [1.0, 1.5, 2.0, 4.0]
@export var costs: Array[int] = [0, 10, 20, 35]
var purchase: Callable
var level := 1
var stock: Dictionary[StringName, int] = {&"apple": 0, &"plum": 0, &"pear": 0}
var stored := 0
var reserved := 0
var _claims := {}
var _next := 0
var can_route: Callable
var route: Callable
var order_priorities: Callable
var following := true
var capacity: int:
	get:
		return capacities[level - 1]
var rate: float:
	get:
		return rates[level - 1]
var lanes: int:
	get:
		return 2 if level == 4 else 1
var interval: float:
	get:
		return lanes / rate
var free_slots: int:
	get:
		return capacity - stored - reserved
var blocked: bool:
	get:
		return stored > 0 and clock.is_stopped()

@onready var clock: Timer = $Transfer
@onready var receipt: Timer = $Receipt


func _ready() -> void:
	clock.timeout.connect(_transfer)
	receipt.timeout.connect(changed.emit)


func upgrade() -> bool:
	if level >= TITLES.size() or not purchase.is_valid() or not purchase.call(costs[level]):
		return false
	var was_full := free_slots <= 0
	var progress := clock.time_left / interval
	level += 1
	clock.stop()
	refresh(progress * interval)
	if was_full and free_slots > 0:
		space_opened.emit()
	return true


func status() -> String:
	if free_slots <= 0:
		return "Storage full" if stored >= capacity else "All space reserved"
	if blocked:
		return "Waiting for barrels"
	if not receipt.is_stopped():
		return "Receiving fruit"
	return "Processing" if stored else "Idle"


func has_space(_kind: StringName, id: String) -> bool:
	return free_slots > 0 or _claims.has(id)


func has_claim(id: String) -> bool:
	return _claims.has(id)


func reserve(id: String, count := 1) -> int:
	var granted := clampi(count, 0, maxi(0, free_slots))
	if granted:
		_claims[id] = _claims.get(id, 0) + granted
		reserved += granted
		changed.emit()
	return granted


func cancel(id: String) -> void:
	if not _claims.has(id):
		return
	var was_full := free_slots <= 0
	reserved -= _claims[id]
	_claims.erase(id)
	changed.emit()
	if was_full and free_slots > 0:
		space_opened.emit()


func accept_pickup(kind: StringName, _texture: Texture2D, id: String) -> bool:
	if not stock.has(kind) or not _claims.has(id):
		return false
	_claims[id] -= 1
	if _claims[id] == 0:
		_claims.erase(id)
	reserved -= 1
	stock[kind] += 1
	stored += 1
	receipt.start()
	refresh()
	received.emit()
	return true


func set_follow(enabled: bool) -> void:
	if following == enabled:
		return
	following = enabled
	follow_changed.emit()


func priorities() -> Array:
	return order_priorities.call() if following and order_priorities.is_valid() else []


func _candidate(use_priority := true) -> int:
	if not can_route.is_valid() or not route.is_valid():
		return -1
	# Recheck demand on each lane. A preceding transfer may have filled
	# the last batch of an order or used the only available barrel.
	if use_priority:
		for kind in priorities():
			if stock.get(kind, 0) > 0 and can_route.call(kind):
				return KINDS.find(kind)
	for offset in KINDS.size():
		var index := (_next + offset) % KINDS.size()
		var kind: StringName = KINDS[index]
		if stock[kind] > 0 and can_route.call(kind):
			return index
	return -1


## Only a pickup, a changed outlet or the transfer clock wakes distribution.
func refresh(remaining := 0.0) -> void:
	# Priority only affects which fruit moves, never whether the timer runs.
	if stored == 0 or _candidate(false) < 0:
		clock.stop()
	elif clock.is_stopped():
		clock.start(remaining if remaining > 0.0 else interval)
	changed.emit()


func _transfer() -> void:
	var was_full := free_slots <= 0
	# At level four the two outlets recheck their destinations separately.
	# Rotate varieties between lanes so a blocked fruit can't stall another.
	for lane in lanes:
		var index := _candidate()
		if index < 0:
			break
		var kind: StringName = KINDS[index]
		if not route.call(kind, ICONS[kind]):
			break
		stock[kind] -= 1
		stored -= 1
		_next = (index + 1) % KINDS.size()
		transferred.emit(kind)
	refresh()
	if was_full and free_slots > 0:
		space_opened.emit()


func snapshot() -> Dictionary:
	# Keep an empty cargo field for older version 5 readers.
	return {"level": level, "stock": stock.duplicate(), "cargo": {}, "next": _next, "left": clock.time_left}


func restore(data: Dictionary) -> void:
	level = clampi(data.get("level", 1), 1, capacities.size())
	_next = posmod(data.get("next", 0), KINDS.size())
	stored = 0
	reserved = 0
	_claims.clear()
	receipt.stop()
	for kind in KINDS:
		stock[kind] = maxi(0, data.get("stock", {}).get(kind, 0))
		stored += stock[kind]
	# Older v5 saves can contain fruit being carried or unloaded. Credit
	# each item once, even if the original helper no longer exists.
	for load in data.get("cargo", {}).values():
		for kind in load:
			if stock.has(kind):
				stock[kind] += 1
				stored += 1
	clock.stop()
	refresh(data.get("left", 0.0))
