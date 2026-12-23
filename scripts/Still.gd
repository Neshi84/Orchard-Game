extends Node2D

signal started_distilling
signal finished_distilling(bottle_count)
signal bottle_collected(fruit_kind: StringName)

enum State { IDLE, DISTILLING, WAITING_FOR_PICKUP, CONVEYING }

const MAX_BOILERS := 4
const UPGRADE_COSTS := [5, 10, 15]
const CONVEYOR_COST := 5
const TANK_COSTS := [10, 20, 35]
const SLOTS_PER_LEVEL := 2
const CopperWorkshop = preload("res://scripts/CopperWorkshop.gd")

@export var bottle_scene: PackedScene
@export var plum_bottle_scene: PackedScene
@export var pear_bottle_scene: PackedScene
@export var distill_time: float = 6.0
@export var bottle_fill_time: float = 0.6
@export var fruits_per_bottle: int = 5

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
var _batch_size: int
var _bottles_remaining: int
var _batch_bottle_scene: PackedScene
var _batch_fruit_kind: StringName
var _full_bottle: Area2D
var _timers := {}
var _fill_motion: Tween
var _upgrade_button: Button
var _conveyor_button: Button
var _tank_button: Button

@onready var artwork: CopperWorkshop = $Artwork
@onready var furnace_fire: AnimatedSprite2D = $FurnaceFire
@onready var bottle_spawn_point: Marker2D = $BottleSpawnPoint
@onready var conveyor: Node2D = $Conveyor
@onready var stream: ColorRect = $PourStream
@onready var pour_sound: AudioStreamPlayer = $PourSound
@onready var bottle_pickup_sound: AudioStreamPlayer = $BottlePickupSound
@onready var steam_jets: Array[CPUParticles2D] = [$Artwork/LidMount/BoilerJointSteam, $Artwork/TankMount/CondenserJointSteam]

func _ready() -> void:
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
	_tank_button.position = Vector2(147, -102)
	_tank_button.pressed.connect(upgrade_tank)
	_conveyor_button = _make_upgrade_button(184)
	add_child(_conveyor_button)
	_conveyor_button.position = Vector2(147, -38)
	_conveyor_button.text = "Conveyor %d" % CONVEYOR_COST
	_conveyor_button.tooltip_text = "Fit a conveyor to carry full bottles to the crate"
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

func _enable_conveyor() -> void:
	conveyor_installed = true
	artwork.show_clockwork()
	conveyor.show()
	bottle_crate.show_clockwork_crate()
	_convey_waiting_bottle()
	_update_boilers()

func _convey_waiting_bottle() -> void:
	if conveyor_installed and state == State.WAITING_FOR_PICKUP:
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
	_slots[slot] = {"fruit": fruit_kind, "scene": selected_scene, "quantity": quantity, "ready": false}
	if state == State.IDLE:
		state = State.DISTILLING
	_update_boilers()
	_distill_batch(slot)
	started_distilling.emit()
	return true

func _distill_batch(slot: int, remaining := -1.0) -> void:
	var delay := distill_time if remaining < 0 else remaining
	_timers[slot] = get_tree().create_timer(maxf(delay, 0.001), false)
	await _timers[slot].timeout
	_timers.erase(slot)
	_slots[slot]["ready"] = true
	_bottling_queue.append(slot)
	_store_ready_batches()
	_update_boilers()
	_start_next_batch()

# Transfer ownership without changing queue order or restarting an active fill.
func _store_ready_batches() -> void:
	if tank_level == 0:
		return
	if _active_slot >= 0:
		_active_slot = _store_batch(_active_slot)
	for i in _bottling_queue.size():
		_bottling_queue[i] = _store_batch(_bottling_queue[i])

func _store_batch(slot: int) -> int:
	if slot < MAX_BOILERS:
		for dest in range(MAX_BOILERS, _slots.size()):
			if _slots[dest].is_empty():
				_slots[dest] = _slots[slot]
				_slots[slot] = {}
				return dest
	return slot

func _start_next_batch(elapsed := 0.0) -> void:
	if _active_slot >= 0 or _bottling_queue.is_empty():
		return
	_active_slot = _bottling_queue.pop_front()
	var batch := _slots[_active_slot]
	_batch_fruit_kind = batch["fruit"]
	_batch_bottle_scene = batch["scene"]
	_batch_size = batch["quantity"]
	_bottles_remaining = _batch_size
	_fill_next_bottle(elapsed)

func _fill_next_bottle(elapsed := 0.0) -> void:
	state = State.DISTILLING
	var bottle = _batch_bottle_scene.instantiate()
	bottle.crate = bottle_crate
	bottle_spawn_point.add_child(bottle)
	var sprite: Sprite2D = bottle.sprite
	var sprite_bottom := sprite.transform * Vector2(0, sprite.get_rect().end.y)
	bottle.position.y = -sprite_bottom.y
	bottle.collected.connect(_on_bottle_collected)
	stream.offset_bottom = to_local(bottle.mouth.global_position).y
	stream.show()
	pour_sound.play()
	steam_jets[1].show()
	steam_jets[1].restart()
	_update_boilers()
	var fill := create_tween()
	_fill_motion = fill
	fill.tween_method(bottle.set_fill_level, 0.0, 1.0, maxf(bottle_fill_time, 0.001))
	if elapsed > 0:
		fill.custom_step(minf(elapsed, maxf(0.0, bottle_fill_time - 0.001)))
	await fill.finished
	_fill_motion = null
	stream.hide()
	pour_sound.stop()
	steam_jets[1].emitting = false
	steam_jets[1].hide()
	_bottles_remaining -= 1
	state = State.WAITING_FOR_PICKUP
	_full_bottle = bottle
	bottle.mark_full()
	_convey_waiting_bottle()
	_update_boilers()
	if _bottles_remaining == 0:
		finished_distilling.emit(_batch_size)

func _update_boilers() -> void:
	_tank_button.visible = tank_level < TANK_COSTS.size() and available_coins >= TANK_COSTS[tank_level]
	if tank_level < TANK_COSTS.size():
		_tank_button.text = "Tank   %d" % TANK_COSTS[tank_level]
		_tank_button.tooltip_text = "Store up to %d finished batches and free their segments for Pip" % ((tank_level + 1) * SLOTS_PER_LEVEL)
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
	var fruit_kind := _batch_fruit_kind
	bottle_pickup_sound.play()
	_advance_batch()
	bottle_collected.emit(fruit_kind)

func _advance_batch() -> void:
	_full_bottle = null
	if _bottles_remaining > 0:
		_fill_next_bottle()
		return
	_slots[_active_slot] = {}
	_active_slot = -1
	_store_ready_batches()
	state = State.IDLE
	for batch in _slots:
		if not batch.is_empty():
			state = State.DISTILLING
			break
	_update_boilers()
	_start_next_batch()


# Count an item in transit once, until the crate acknowledges delivery.
func pending_units(kind: StringName) -> int:
	var total := 0
	for i in _slots.size():
		if _slots[i].get("fruit") == kind:
			total += _remaining(i)
	return total

func _remaining(i: int) -> int:
	if i == _active_slot:
		return _bottles_remaining + int(_full_bottle != null)
	return _slots[i].quantity

func snapshot() -> Dictionary:
	var batches := []
	for i in _slots.size():
		if _slots[i].is_empty():
			continue
		batches.append({"slot": i, "kind": _slots[i].fruit, "amount": _remaining(i),
			"left": _timers[i].time_left if _timers.has(i) else -1.0})
	var queue := _bottling_queue.duplicate()
	if _active_slot >= 0:
		queue.push_front(_active_slot)
	var elapsed := _fill_motion.get_total_elapsed_time() if _fill_motion else bottle_fill_time
	return {"levels": boiler_count, "tank": tank_level, "belt": conveyor_installed, "batches": batches,
		"queue": queue, "elapsed": elapsed if _active_slot >= 0 else 0.0}

func restore(saved: Dictionary) -> void:
	boiler_count = saved.levels
	_set_tank_level(saved.get("tank", 0))
	if saved.belt:
		_enable_conveyor()
	var scenes := {&"apple": bottle_scene, &"plum": plum_bottle_scene, &"pear": pear_bottle_scene}
	for batch in saved.batches:
		_slots[batch.slot] = {"fruit": batch.kind, "scene": scenes[batch.kind],
			"quantity": batch.amount, "ready": batch.left < 0.0}
		state = State.DISTILLING
		if batch.left >= 0.0:
			_distill_batch(batch.slot, batch.left)
	_bottling_queue.assign(saved.queue)
	_update_boilers()
	_start_next_batch(saved.elapsed)
