extends Node2D

const Barrel = preload("res://scripts/Barrel.gd")
const Station = preload("res://scripts/Still.gd")
const Artwork = preload("res://scripts/PipArtwork.gd")

@export_range(100.0, 800.0) var flight_speed := 440.0
var station: Station
var _waiting: Array[Barrel] = []
var _busy := false
var cargo := {}

@onready var bird: Artwork = $Bird
@onready var perch: Node2D = $Perch

func watch(barrel: Barrel) -> void:
	barrel.ready_to_empty.connect(func(): _waiting.append(barrel))
	barrel.emptied.connect(func(_amount): _waiting.erase(barrel))

func _process(_delta: float) -> void:
	if _busy or not is_instance_valid(station):
		return
	var has_job := not _waiting.is_empty() and station.available_slot() >= 0
	if not has_job and bird.position.is_equal_approx(perch.position):
		return
	_busy = true
	bird.flying = true
	$Perch/Indicator/Light.hide()
	if has_job:
		await _collect(_waiting.front())
	else:
		await _fly_to(perch.global_position)
		bird.face(-1.0)
		bird.flying = false
		$Perch/Indicator/Light.show()
	_busy = false

func _collect(barrel: Barrel) -> void:
	await _fly_to(barrel.rim_point.global_position - bird.contact_offset())
	if station.available_slot() < 0:
		return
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
	await _reach(0.0)
	if amount == 0:
		# The player emptied the barrel during pickup.
		bird.level = 0.0
		return

	await _fly_to(station.pip_dock.global_position - bird.contact_offset())
	bird.face(1.0)
	await _reach(1.0)
	# A manual delivery can take the last slot mid-flight. Keep the cargo
	# on Pip until it is accepted, without visiting another barrel.
	await _deliver()
	var unload := create_tween().set_trans(Tween.TRANS_SINE)
	unload.tween_property(bird, "level", 0.0, 0.48)
	await unload.finished
	await _reach(0.0)

func _deliver() -> void:
	while not station.start_distilling(cargo.amount, cargo.kind):
		await get_tree().create_timer(0.2, false).timeout
	cargo = {}

func restore_delivery(saved: Dictionary) -> void:
	if saved.is_empty():
		return
	_busy = true
	cargo = saved
	await _deliver()
	_busy = false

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
