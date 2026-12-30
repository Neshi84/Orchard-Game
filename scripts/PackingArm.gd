extends Node2D

## The shoulder never travels. Only the two nested sleeves pivot and extend.
signal cleared
signal parked
signal gripped(at: Vector2)

const Rig = preload("res://scripts/RivetArtwork.gd")
const Claw = preload("res://scripts/robots/PickingClaw.gd")
const PackingDock = preload("res://scripts/PackingDock.gd")
const SHOULDER := Vector2(-37, -101)
const WRIST_OFFSET := Vector2(0, -20)

var busy := false
var _home: Vector2
var _grip := Node2D.new()
var _claw := Claw.new()
var _swing := Node2D.new()
var _lamp := Color("#b2844b")


func setup() -> void:
	_home = Vector2(0, -40)
	add_child(_grip)
	add_child(_swing)
	_swing.draw.connect(_draw_swing)
	_swing.z_index = 3
	_grip.add_child(_claw)
	_claw.z_index = 4
	_claw.scale = Vector2.ONE * 0.72
	_claw.position = WRIST_OFFSET
	_claw.rotation = PI / 2
	_pose(_home)


func indicate(working: bool, blocked: bool) -> void:
	_lamp = Color("#cc7416")
	if working or busy:
		_lamp = Color("#ffdb54")
	if blocked:
		_lamp = Color("#ff6829")
	_swing.queue_redraw()


func pack(bottle: Area2D, dock: PackingDock) -> void:
	busy = true
	var pickup := to_local(bottle.mouth.global_position + Vector2.DOWN * 5.0)
	var target := to_local(dock.opening())
	var cycle := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	cycle.tween_method(_pose, _home, pickup, 0.22)
	cycle.tween_method(_clamp_jaws, 0.0, 1.0, 0.13)
	cycle.tween_callback(bottle.reparent.bind(_grip))
	cycle.tween_callback(gripped.emit.bind(to_global(pickup)))
	cycle.tween_method(_arc.bind(pickup, target, -103.0), 0.0, 1.0, 0.89)
	# Clear the stop on the rising part of the arc without pausing at the top.
	cycle.parallel().tween_callback(cleared.emit).set_delay(0.22)
	cycle.tween_method(_clamp_jaws, 1.0, 0.0, 0.1)
	cycle.tween_callback(dock.place.bind(bottle))
	cycle.tween_method(_arc.bind(target, _home, -79.0), 0.0, 1.0, 0.52)
	cycle.tween_callback(_park)


func _park() -> void:
	busy = false
	parked.emit()


func _arc(t: float, start: Vector2, end: Vector2, height: float) -> void:
	_pose(start.bezier_interpolate(Vector2(start.x, height), Vector2(end.x, height - 16), end, t))


func _pose(tip: Vector2) -> void:
	_grip.position = tip
	_swing.queue_redraw()


func _clamp_jaws(value: float) -> void:
	_claw.grip = value
	_claw.queue_redraw()


func _part(canvas: Node2D, region: Rect2, center: Vector2, size: Vector2, angle: float) -> void:
	canvas.draw_set_transform(center, angle)
	canvas.draw_texture_rect_region(Rig.PARTS, Rect2(-size / 2, size), region)
	canvas.draw_set_transform(Vector2.ZERO)


func _rod(canvas: Node2D, a: Vector2, b: Vector2, width: float) -> void:
	_part(canvas, Rig.TUBE, (a + b) / 2, Vector2(a.distance_to(b) + 1, width), (b - a).angle())


func _draw() -> void:
	var base := Vector2(SHOULDER.x, 42)
	_rod(self, SHOULDER, base, 24)
	_part(self, Rig.CUFF, base + Vector2.UP * 5, Vector2(23, 39), PI / 2)
	_part(self, Rig.CUFF, base + Vector2.UP * 19, Vector2(19, 32), PI / 2)
	_part(self, Rig.CUFF, SHOULDER + Vector2.DOWN * 25, Vector2(17, 29), PI / 2)


func _draw_swing() -> void:
	var wrist := _grip.position + WRIST_OFFSET
	var axis := wrist - SHOULDER
	var mid := SHOULDER.lerp(wrist, 0.49)
	_rod(_swing, SHOULDER, mid, 19)
	_rod(_swing, mid, wrist, 14.5)
	_part(_swing, Rig.CUFF, mid, Vector2(14, 23.5), axis.angle())
	_part(_swing, Rig.CUFF, wrist - 7 * axis.normalized(), Vector2(12, 21), axis.angle())
	_part(_swing, Rig.GEAR, SHOULDER, Vector2(48, 48), axis.angle() * 1.55)
	_part(_swing, Rig.GEAR, wrist, Vector2(20, 20), -axis.angle() * 1.55)
	_swing.draw_circle(SHOULDER, 5, _lamp, true, -1, true)
	_swing.draw_circle(SHOULDER - Vector2.ONE, 2, Color("#fff4c2"), true, -1, true)
