extends Node2D

## One moving belt, one pickup stop, one arm. Only the stop can release the
## nozzle, and the next index waits until the lifted bottle clears the stop.
signal indexed

const BELT_SPEED := 112.0
const PICKUP_X := 203.0
const INDEX_TIME := 0.66
const PackingArm = preload("res://scripts/PackingArm.gd")
const PackingDock = preload("res://scripts/PackingDock.gd")

var arm: PackingArm
var _dock: PackingDock
var _incoming: Area2D
var _stop: Area2D
var _moving := false
var _travel := 0.0

@onready var belt: Polygon2D = $Belt
@onready var exit_point: Marker2D = $Exit


func install_arm(dock: PackingDock) -> void:
	_dock = dock
	belt.scale.x = 0.092
	exit_point.position.x = PICKUP_X
	arm = PackingArm.new()
	add_child(arm)
	arm.setup(exit_point.position.x)
	arm.cleared.connect(_clear_stop)
	arm.parked.connect(_dispatch)
	_dock.available.connect(_dispatch)


func carry(bottle: Area2D) -> void:
	bottle.input_pickable = false
	if arm:
		_incoming = bottle
		_incoming.sprite.material.set_shader_parameter("cork_seat", 0.0)
		_dispatch()
		return

	var distance := exit_point.global_position.x - bottle.global_position.x
	var duration := absf(distance) / BELT_SPEED
	var texture_travel := distance / belt.global_scale.x
	var ride := create_tween()
	ride.tween_property(bottle, "global_position:x", exit_point.global_position.x, duration)
	ride.parallel().tween_property(belt.material, "shader_parameter/travel", texture_travel, duration).as_relative()
	ride.tween_callback(bottle.drop_into_crate)


func _dispatch() -> void:
	if _stop and not arm.busy and not _dock.busy:
		arm.pack(_stop, _dock)
	if _incoming and not _stop and not _moving:
		_moving = true
		var start := _incoming.global_position.x
		var step := create_tween()
		step.tween_method(_index.bind(start, _travel), 0.0, 1.0, INDEX_TIME).set_trans(Tween.TRANS_SINE)
		step.tween_callback(_arrive)
	var blocked := (_incoming != null and not _moving) or (_stop != null and _dock.busy)
	arm.indicate(_moving or _stop != null or _dock.busy, blocked)


func _index(t: float, start: float, phase: float) -> void:
	var travel := (exit_point.global_position.x - start) * t
	_incoming.global_position.x = start + travel
	_travel = phase + travel / belt.global_scale.x
	belt.material.set_shader_parameter("travel", _travel)
	# Seat the cork only after the neck clears the spout.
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
