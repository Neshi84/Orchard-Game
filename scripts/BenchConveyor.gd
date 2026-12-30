extends Node2D

## One moving belt, one pickup stop, one arm. Only the stop can release the
## nozzle, and the next index waits until the lifted bottle clears the stop.
signal indexed
signal moving_started(at: Vector2)
signal blocked_changed(blocked: bool)

const BELT_SPEED := 144.0
const INDEX_TIME := 0.66
const PackingArm = preload("res://scripts/PackingArm.gd")
const PackingDock = preload("res://scripts/PackingDock.gd")
const ConveyorArtwork = preload("res://scripts/ConveyorArtwork.gd")

@export_range(1, 12) var middle_sections := 3

var arm: PackingArm
var _dock: PackingDock
var _incoming: Area2D
var _stop: Area2D
var _moving := false
var _blocked := false
var _seat_cork := false
var _travel := 0.0

@onready var belt: ConveyorArtwork = $Belt
@onready var exit_point: Marker2D = $Exit


func _ready() -> void:
	# The direct-drop version needs two more sections to reach the crate.
	_fit(middle_sections + 2)


func _fit(sections: int) -> void:
	belt.sections = sections
	exit_point.position.x = belt.length_px() - 22.0


func install_arm(dock: PackingDock) -> void:
	_dock = dock
	_fit(middle_sections)
	arm = PackingArm.new()
	arm.position.x = exit_point.position.x
	add_child(arm)
	move_child(arm, 0)
	arm.setup()
	arm.cleared.connect(_clear_stop)
	arm.parked.connect(_dispatch)
	_dock.available.connect(_dispatch)


func carry(bottle: Area2D) -> void:
	bottle.input_pickable = false
	if arm:
		_incoming = bottle
		# A manual bottle waiting at purchase is already sealed.
		_seat_cork = bottle.sprite.material.get_shader_parameter("cork_seat") < 1.0
		_dispatch()
		return

	var distance := exit_point.global_position.x - bottle.global_position.x
	moving_started.emit(bottle.global_position)
	var duration := absf(distance) / BELT_SPEED
	var ride := create_tween()
	ride.tween_property(bottle, "global_position:x", exit_point.global_position.x, duration)
	var step := distance / belt.global_scale.x
	ride.parallel().tween_property(belt.material, "shader_parameter/travel", step, duration).as_relative()
	ride.tween_callback(bottle.drop_into_crate)


func _dispatch() -> void:
	if _stop and not arm.busy and not _dock.busy:
		arm.pack(_stop, _dock)
	if _incoming and not _stop and not _moving:
		_moving = true
		moving_started.emit(_incoming.global_position)
		var start := _incoming.global_position.x
		var step := create_tween()
		step.tween_method(_index.bind(start, _travel), 0.0, 1.0, INDEX_TIME).set_trans(Tween.TRANS_SINE)
		step.tween_callback(_arrive)
	var blocked := (_incoming != null and not _moving) or (_stop != null and _dock.busy)
	if _blocked != blocked:
		_blocked = blocked
		blocked_changed.emit(blocked)
	arm.indicate(_moving or _stop != null or _dock.busy, blocked)


func _index(t: float, start: float, phase: float) -> void:
	var travel := (exit_point.global_position.x - start) * t
	_incoming.global_position.x = start + travel
	_travel = phase + travel / belt.global_scale.x
	belt.material.set_shader_parameter("travel", _travel)
	# Seat the cork only after the neck clears the spout.
	if _seat_cork:
		_incoming.sprite.material.set_shader_parameter("cork_seat", smoothstep(0.22, 0.55, t))


func _arrive() -> void:
	_stop = _incoming
	_incoming = null
	_moving = false
	indexed.emit()
	_dispatch()


func _clear_stop() -> void:
	_stop = null
	_dispatch()
