extends Node2D

const Barrel = preload("res://scripts/Barrel.gd")
const Station = preload("res://scripts/Still.gd")
const Artwork = preload("res://scripts/PipArtwork.gd")

@export_range(100.0, 800.0) var flight_speed := 440.0
var station: Station
var _waiting: Array[Barrel] = []
var _dock_line: Array[Node2D] = []
var _saved_loads: Array[Dictionary] = []
var _busy := false
var _aim_y := 0.0
var cargo := {}

@onready var bird: Artwork = $Bird
@onready var perch: Node2D = $Perch

func join_team(lead: Node2D) -> void:
	# The lead watches the barrels, including any built after we spawn.
	station = lead.station
	_waiting = lead._waiting
	_dock_line = lead._dock_line
	_saved_loads = lead._saved_loads

func watch(barrel: Barrel) -> void:
	barrel.ready_to_empty.connect(func(): _waiting.append(barrel))
	barrel.emptied.connect(func(_amount): _waiting.erase(barrel))

func _process(_delta: float) -> void:
	if _busy or not is_instance_valid(station):
		return
	if cargo.is_empty() and not _saved_loads.is_empty():
		restore_delivery(_saved_loads.pop_front())
	if not cargo.is_empty():
		var slot := station.available_slot()
		var destination := _holding_position(slot)
		if not bird.global_position.is_equal_approx(destination):
			_busy = true
			await _fly_to(destination)
			bird.face(1.0)
			_busy = false
			# The free row may have changed during the flight.
			return
		if _dock_line.front() == self and station.artwork.port_visible(slot):
			_busy = true
			await _deliver(slot)
			_busy = false
		return
	var rest := perch.global_position
	# Leave a clear approach when the other bird needs this perch's airspace.
	if not _dock_line.is_empty() and absf(_dock_line.front()._aim_y - rest.y) < 105:
		rest = station.artwork.port_position(station.boiler_count - 1) - Vector2(130, 156)
	if _waiting.is_empty() and bird.global_position.is_equal_approx(rest):
		return
	_busy = true
	bird.flying = true
	$Perch/Indicator/Light.hide()
	if not _waiting.is_empty():
		# Claim the job before either bird starts flying.
		await _collect(_waiting.pop_front())
	else:
		await _fly_to(rest)
		bird.face(-1.0)
		bird.flying = not rest.is_equal_approx(perch.global_position)
		$Perch/Indicator/Light.visible = not bird.flying
	_busy = false

func _collect(barrel: Barrel) -> void:
	await _fly_to(barrel.rim_point.global_position - bird.contact_offset())
	var kind := barrel.open_for_pickup()
	if kind == &"":
		return
	bird.face(1.0)
	bird.glass.set_shader_parameter("fruit_color", barrel.liquid.self_modulate)
	await _reach(1.0)
	if barrel.liquid.visible:
		var sip := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
		sip.tween_property(bird, "level", 1.0, 0.74)
		sip.tween_property(barrel.liquid, "scale", Vector2(0.78, 0.12), 0.74)
		await sip.finished
	var amount := barrel.take_ready_batch()
	if amount > 0:
		cargo = {"amount": amount, "kind": kind}
		_dock_line.append(self)
	await _reach(0.0)
	if amount == 0:
		# The player emptied the barrel during pickup.
		bird.level = 0.0
		return

	await _fly_to(_holding_position(station.available_slot()))
	bird.face(1.0)

func _holding_position(slot: int) -> Vector2:
	var offset := bird.contact_offset() + Vector2.DOWN * station.artwork.POUR_GAP
	if _dock_line.front() != self:
		# Keep the approach to all rows clear for the first bird.
		return station.artwork.port_position(station.boiler_count - 1) - offset + Vector2(-70, -105)
	var target := station.artwork.port_position(maxi(0, slot)) - offset
	_aim_y = target.y
	return target

func _deliver(slot: int) -> void:
	await _reach(1.0)
	# Only pour if the receiving row still matches the beak's position.
	if station.available_slot() == slot and station.start_distilling(cargo.amount, cargo.kind):
		station.artwork.show_pour(slot, Barrel.FRUIT_COLORS[cargo.kind])
		cargo = {}
		var unload := create_tween().set_trans(Tween.TRANS_SINE)
		unload.tween_property(bird, "level", 0.0, 0.48)
		await unload.finished
		station.artwork.show_pour(-1)
	await _reach(0.0)
	if cargo.is_empty():
		_dock_line.pop_front()

func deliveries() -> Array[Dictionary]:
	var loads: Array[Dictionary] = []
	for courier in _dock_line:
		if not courier.cargo.is_empty():
			loads.append(courier.cargo)
	loads.append_array(_saved_loads)
	return loads

func restore_delivery(saved: Dictionary, extra := {}) -> void:
	# Debug birds are temporary. The original Pip can finish both loads.
	if not extra.is_empty():
		_saved_loads.append(extra)
	if saved.is_empty():
		return
	cargo = saved
	_dock_line.append(self)
	bird.global_position = _holding_position(station.available_slot())
	bird.face(1.0)
	bird.glass.set_shader_parameter("fruit_color", Barrel.FRUIT_COLORS[cargo.kind])
	bird.level = 1.0
	bird.flying = true
	$Perch/Indicator/Light.hide()

func _reach(value: float) -> void:
	var tween := create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(bird, "reach", value, 0.22)
	await tween.finished

func _fly_to(destination: Vector2) -> void:
	var start := bird.global_position
	var distance := start.distance_to(destination)
	if distance < 0.1:
		return
	if absf(destination.x - start.x) > 5.0:
		bird.face(signf(destination.x - start.x))
	var duration := clampf(distance / flight_speed, 0.38, 1.6)
	var arc := minf(78.0, distance * 0.19)
	var tween := create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_method(_flight_pose.bind(start, destination, arc), 0.0, 1.0, duration)
	await tween.finished
	bird.global_position = destination
	bird.bank = 0.0

func _flight_pose(t: float, start: Vector2, destination: Vector2, arc: float) -> void:
	bird.global_position = start.lerp(destination, t) + Vector2.UP * sin(PI * t) * arc
	bird.bank = sin(PI * t) * clampf(0.14 + (destination.y - start.y) * 0.0007, -0.2, 0.34)
