extends Node2D

signal started_distilling
signal finished_distilling(bottle_count)
signal bottle_collected(fruit_kind: StringName)
signal filling(duration: float, elapsed: float)
signal filled
signal heating_changed(active: bool)
signal arm_installed(arm: Node2D, dock: Node2D)

enum State { IDLE, DISTILLING, WAITING_FOR_PICKUP, CONVEYING }

const MAX_BOILERS := 4
const UPGRADE_COSTS := [5, 10, 15]
const CONVEYOR_COST := 5
const TANK_COSTS := [10, 20, 35]
const SLOTS_PER_LEVEL := 2
const CopperWorkshop = preload("res://scripts/CopperWorkshop.gd")
const BottlingStation = preload("res://scripts/BottlingStation.gd")

@export var bottle_scene: PackedScene
@export var plum_bottle_scene: PackedScene
@export var pear_bottle_scene: PackedScene
@export var distill_time: float = 6.0
@export var bottle_fill_time: float = 0.6
@export var fruits_per_bottle: int = 5
## Fit the fixed arm and forklift dock with the existing conveyor purchase.
@export var packing_arm := false

var state: State = State.IDLE
var bottle_crate: Node2D
var boiler_count := 1
var conveyor_installed := false
# Stable slot IDs are shared by the queue, the active batch and save files.
# The first MAX_BOILERS slots are the tower. Purchased tank slots follow them.
var _slots: Array[Dictionary] = [{}, {}, {}, {}]
var tank_level := 0
var purchase_upgrade: Callable
var available_coins := 0
var _bottling_queue: Array[int] = []
var _active_slot := -1
var _batch_fruit_kind: StringName
var _full_bottle: Area2D
var _timers := {}
var _upgrade_button: Button
var _conveyor_button: Button
var _tank_button: Button

@onready var artwork: CopperWorkshop = $Artwork
@onready var furnace_fire: AnimatedSprite2D = $FurnaceFire
@onready var bottler: BottlingStation = $BottlingStation
@onready var bottle_spawn_point: Marker2D = bottler.spawn
@onready var conveyor: Node2D = $Conveyor
@onready var steam_jets: Array[CPUParticles2D] = [
	$Artwork/LidMount/BoilerJointSteam, $Artwork/TankMount/CondenserJointSteam
]

func _ready() -> void:
	bottler.started.connect(filling.emit)
	_build_upgrade_controls()
	_update_boilers()

func _build_upgrade_controls() -> void:
	artwork.setup(MAX_BOILERS)
	_upgrade_button = _make_upgrade_button(136)
	$Artwork/ArchMount.add_child(_upgrade_button)
	_upgrade_button.position = Vector2(-184, -239)
	_upgrade_button.pressed.connect(add_boiler)
	_tank_button = _make_upgrade_button(184)
	add_child(_tank_button)
	_tank_button.position = Vector2(240, -102)
	_tank_button.pressed.connect(upgrade_tank)
	_conveyor_button = _make_upgrade_button(184)
	add_child(_conveyor_button)
	_conveyor_button.position = Vector2(240, -38)
	_conveyor_button.text = "Conveyor %d" % CONVEYOR_COST
	_conveyor_button.tooltip_text = "Fit a conveyor to carry full bottles to the crate"
	if packing_arm:
		_conveyor_button.tooltip_text = "Pack 12 bottles per crate and call the forklift automatically"
	_conveyor_button.pressed.connect(install_conveyor)

func _make_upgrade_button(width: float) -> Button:
	var button := Button.new()
	button.size = Vector2(width, 52)
	button.icon = preload("res://assets/gold_coin.svg")
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 22)
	button.add_theme_font_size_override("font_size", 19)
	for style_name in ["normal", "hover", "pressed", "focus"]:
		var paper := StyleBoxTexture.new()
		paper.texture = preload("res://assets/fruit_label_parchment.png")
		paper.content_margin_left = 16
		paper.content_margin_right = 16
		paper.content_margin_top = 10
		paper.content_margin_bottom = 10
		if style_name == "hover":
			paper.modulate_color = Color(1.1, 1.05, 0.9)
		elif style_name == "pressed":
			paper.modulate_color = Color(0.85, 0.75, 0.6)
		button.add_theme_stylebox_override(style_name, paper)
	for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(color_name, Color("#543018"))
	return button

func add_boiler() -> bool:
	if boiler_count >= MAX_BOILERS:
		return false
	var cost: int = UPGRADE_COSTS[boiler_count - 1]
	if not purchase_upgrade.is_valid() or not purchase_upgrade.call(cost):
		return false
	boiler_count += 1
	_update_boilers()
	return true

func upgrade_tank() -> bool:
	if tank_level >= TANK_COSTS.size() or not purchase_upgrade.is_valid():
		return false
	if not purchase_upgrade.call(TANK_COSTS[tank_level]):
		return false
	_set_tank_level(tank_level + 1)
	_store_ready_batches()
	_update_boilers()
	return true

func _set_tank_level(level: int) -> void:
	tank_level = level
	while _slots.size() < MAX_BOILERS + tank_level * SLOTS_PER_LEVEL:
		_slots.append({})

func install_conveyor() -> bool:
	if conveyor_installed or not is_instance_valid(bottle_crate):
		return false
	if not purchase_upgrade.is_valid() or not purchase_upgrade.call(CONVEYOR_COST):
		return false
	_enable_conveyor()
	return true

func _enable_conveyor(packed := 0) -> void:
	conveyor_installed = true
	artwork.show_clockwork()
	conveyor.show()
	if packing_arm:
		_tank_button.position.y = -225
		bottle_crate.install_dock(packed)
		conveyor.install_arm(bottle_crate.dock)
		conveyor.indexed.connect(_on_indexed)
		conveyor.blocked_changed.connect(bottler.set_blocked)
		arm_installed.emit(conveyor.arm, bottle_crate.dock)
	else:
		bottle_crate.show_clockwork_crate()
	_convey_waiting_bottle()
	_update_boilers()

func _convey_waiting_bottle() -> void:
	if conveyor_installed and state == State.WAITING_FOR_PICKUP:
		bottler.set_waiting(false)
		state = State.CONVEYING
		conveyor.carry(_full_bottle)

func set_available_coins(coins: int) -> void:
	available_coins = coins
	_update_boilers()

func available_slot() -> int:
	for index in range(boiler_count):
		if _slots[index].is_empty():
			return index
	return -1

func start_distilling(fruit_amount: int, fruit_kind: StringName = &"apple") -> bool:
	var selected_scene: PackedScene
	match fruit_kind:
		&"apple":
			selected_scene = bottle_scene
		&"plum":
			selected_scene = plum_bottle_scene
		&"pear":
			selected_scene = pear_bottle_scene
	if selected_scene == null or fruit_amount <= 0:
		return false
	var slot := available_slot()
	if slot < 0:
		return false
	var quantity := maxi(1, floori(float(fruit_amount) / maxi(fruits_per_bottle, 1)))
	_slots[slot] = _batch(fruit_kind, selected_scene, quantity, false)
	if state == State.IDLE:
		state = State.DISTILLING
	_update_boilers()
	_distill_batch(slot)
	if _timers.size() == 1:
		heating_changed.emit(true)
	started_distilling.emit()
	return true

# A batch stays in its original queue position until the last bottle lands.
# "sent" counts bottles past the belt, still included in the uncredited quantity.
func _batch(kind: StringName, scene: PackedScene, count: int, ready_to_fill: bool) -> Dictionary:
	return {"fruit": kind, "scene": scene, "quantity": count, "size": count, "sent": 0, "ready": ready_to_fill}

func _distill_batch(slot: int, remaining := -1.0) -> void:
	var delay := distill_time if remaining < 0 else remaining
	_timers[slot] = get_tree().create_timer(maxf(delay, 0.001), false)
	await _timers[slot].timeout
	_timers.erase(slot)
	if _timers.is_empty():
		heating_changed.emit(false)
	_slots[slot]["ready"] = true
	_bottling_queue.append(slot)
	_store_ready_batches()
	_update_boilers()
	_start_next_batch()

# Transfer ownership without changing queue order or restarting an active fill.
func _store_ready_batches() -> void:
	if tank_level == 0:
		return
	for i in _bottling_queue.size():
		var source := _bottling_queue[i]
		_bottling_queue[i] = _store_batch(source)
		if source == _active_slot:
			_active_slot = _bottling_queue[i]

func _store_batch(slot: int) -> int:
	if slot < MAX_BOILERS:
		for dest in range(MAX_BOILERS, _slots.size()):
			if _slots[dest].is_empty():
				_slots[dest] = _slots[slot]
				_slots[slot] = {}
				return dest
	return slot

func _start_next_batch(elapsed := 0.0) -> void:
	if _active_slot >= 0:
		return
	for slot in _bottling_queue:
		var batch := _slots[slot]
		if batch.sent < batch.quantity:
			_active_slot = slot
			_batch_fruit_kind = batch.fruit
			_fill_next_bottle(batch.scene, elapsed)
			return
	state = State.IDLE if _timers.is_empty() else State.DISTILLING
	if not _bottling_queue.is_empty():
		state = State.CONVEYING
	_update_boilers()

func _fill_next_bottle(scene: PackedScene, elapsed: float) -> void:
	state = State.DISTILLING
	var duration := maxf(bottle_fill_time, 0.001)
	steam_jets[1].show()
	steam_jets[1].restart()
	_update_boilers()
	var bottle = await bottler.fill_bottle(scene, bottle_crate, duration, elapsed)
	bottle.collected.connect(_on_bottle_collected, CONNECT_ONE_SHOT)
	filled.emit()
	steam_jets[1].emitting = false
	steam_jets[1].hide()
	state = State.WAITING_FOR_PICKUP
	_full_bottle = bottle
	if not conveyor_installed or not packing_arm:
		bottle.sprite.material.set_shader_parameter("cork_seat", 1.0)
	bottler.set_waiting(not conveyor_installed)
	bottle.mark_full()
	_convey_waiting_bottle()
	_update_boilers()
	var batch := _slots[_active_slot]
	if batch.quantity == batch.sent + 1:
		finished_distilling.emit(batch.size)

# The stop now owns this bottle. Another variety can start filling while the
# arm works, but neither Pip nor an order can spend this unit before release.
func _on_indexed() -> void:
	_slots[_active_slot].sent += 1
	_full_bottle = null
	_active_slot = -1
	_start_next_batch()

func _update_boilers() -> void:
	_tank_button.visible = tank_level < TANK_COSTS.size() and available_coins >= TANK_COSTS[tank_level]
	if tank_level < TANK_COSTS.size():
		_tank_button.text = "Tank   %d" % TANK_COSTS[tank_level]
		var capacity := (tank_level + 1) * SLOTS_PER_LEVEL
		_tank_button.tooltip_text = "Store up to %d finished batches and free their segments for Pip" % capacity
	var stored: Array[StringName] = []
	for slot in range(MAX_BOILERS, _slots.size()):
		stored.append(_slots[slot].get("fruit", &""))
	artwork.show_tank(stored)
	_conveyor_button.visible = not conveyor_installed and available_coins >= CONVEYOR_COST
	_upgrade_button.visible = boiler_count < MAX_BOILERS and available_coins >= UPGRADE_COSTS[boiler_count - 1]
	if boiler_count < MAX_BOILERS:
		_upgrade_button.text = "+ %d" % UPGRADE_COSTS[boiler_count - 1]
		_upgrade_button.tooltip_text = "Add a boiler segment for %d coins" % UPGRADE_COSTS[boiler_count - 1]
	artwork.show_levels(boiler_count)
	var any_heating := false
	for index in range(MAX_BOILERS):
		var batch := _slots[index]
		var heating: bool = not batch.is_empty() and not batch["ready"]
		var status := "Empty"
		if not batch.is_empty():
			status = "%s · Distilling" % str(batch["fruit"]).capitalize()
			if batch["ready"]:
				status = "%s · Queued" % str(batch["fruit"]).capitalize()
			if batch.sent:
				status = "Packing %s" % str(batch.fruit).to_lower()
			if index == _active_slot:
				status = "Collect bottle" if state == State.WAITING_FOR_PICKUP else "Bottling"
				if state == State.CONVEYING:
					status = "Moving to crate"
		any_heating = any_heating or heating
		artwork.set_row(index, batch.get("fruit", &""), status, heating)
	furnace_fire.visible = any_heating
	if any_heating:
		furnace_fire.play()
	else:
		furnace_fire.stop()
		furnace_fire.frame = 0
	if any_heating:
		steam_jets[0].show()
		steam_jets[0].emitting = true
	else:
		steam_jets[0].hide()
		steam_jets[0].emitting = false

func take_full_bottle(carrier: Node2D) -> Area2D:
	if state != State.WAITING_FOR_PICKUP:
		return null
	var bottle := _full_bottle
	bottle.input_pickable = false
	bottle.reparent(carrier, false)
	bottle.set_meta("stolen_kind", _batch_fruit_kind)
	# Recovered loot belongs to this batch, even if the next one has started.
	bottle.collected.disconnect(_on_bottle_collected)
	bottle.collected.connect(bottle_collected.emit.bind(_batch_fruit_kind), CONNECT_ONE_SHOT)
	_advance_batch()
	return bottle

func _on_bottle_collected() -> void:
	var fruit_kind: StringName = _slots[_bottling_queue[0]].fruit
	_advance_batch()
	bottle_collected.emit(fruit_kind)

func _advance_batch() -> void:
	var head := _bottling_queue[0]
	var batch := _slots[head]
	if batch.sent > 0:
		batch.sent -= 1
	else:
		# Manual pickup, fox theft or the original single-bottle conveyor.
		bottler.set_waiting(false)
		_full_bottle = null
		_active_slot = -1
	batch.quantity -= 1
	if batch.quantity == 0:
		_bottling_queue.pop_front()
		_slots[head] = {}
		_store_ready_batches()
	if _active_slot >= 0:
		_update_boilers()
	_start_next_batch()


# Count an item in transit once, until the crate acknowledges delivery.
func pending_units(kind: StringName) -> int:
	var total := 0
	for i in _slots.size():
		if _slots[i].get("fruit") == kind:
			total += _slots[i].quantity
	return total

func snapshot() -> Dictionary:
	var batches := []
	for i in _slots.size():
		if _slots[i].is_empty():
			continue
		batches.append({"slot": i, "kind": _slots[i].fruit, "amount": _slots[i].quantity,
			"left": _timers[i].time_left if _timers.has(i) else -1.0})
	var queue := _bottling_queue.duplicate()
	# Restore the oldest outstanding bottle at the nozzle. A partial fill
	# behind a gripped bottle must never become the head's elapsed time.
	var elapsed := 0.0
	if not queue.is_empty():
		elapsed = bottle_fill_time
		if bottler.motion and _slots[queue[0]].sent == 0:
			elapsed = bottler.motion.get_total_elapsed_time()
	return {"levels": boiler_count, "tank": tank_level, "belt": conveyor_installed, "batches": batches,
		"queue": queue, "elapsed": elapsed,
		"packed": bottle_crate.dock.packed if conveyor_installed and packing_arm else 0}

func restore(saved: Dictionary) -> void:
	boiler_count = saved.levels
	_set_tank_level(saved.get("tank", 0))
	if saved.belt:
		_enable_conveyor(saved.get("packed", 0))
	var scenes := {&"apple": bottle_scene, &"plum": plum_bottle_scene, &"pear": pear_bottle_scene}
	for batch in saved.batches:
		_slots[batch.slot] = _batch(batch.kind, scenes[batch.kind], batch.amount, batch.left < 0.0)
		state = State.DISTILLING
		if batch.left >= 0.0:
			_distill_batch(batch.slot, batch.left)
	_bottling_queue.assign(saved.queue)
	_update_boilers()
	_start_next_batch(saved.elapsed)
