extends Node2D

## View of the rotating assembly, in game pixels relative to the dial height.
## The belt, undercarriage and feet stay on the original rig.
const ATLAS = preload("res://assets/rivet.png")
const INK := Color("#371408")
enum { TURN, GREET, REST }
var gesture := -1
var progress := 0.0
var yaw := 0.0
var _rivet: bool
var _tank: ShaderMaterial
var _random := RandomNumberGenerator.new()
var _next: int
var _wait: float
var _blink := 0.0
var _power := 0.0
var _return_angle := 0.0

func _init(tank: ShaderMaterial, rivet: bool) -> void:
	_tank = tank
	_rivet = rivet
	_random.randomize()
	_next = _random.randi_range(0, 2)
	_wait = _random.randf_range(1.6, 3.6)
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	hide()

func idle(delta: float, free: bool, walking: bool) -> void:
	# Turn back along the short arc if a job comes in during a look around.
	# Reaching and powered spins always take control immediately.
	if walking and gesture == TURN:
		_return_angle = wrapf(yaw, -PI, PI)
	_return_angle = move_toward(_return_angle, 0.0, delta * 17.0) if walking else 0.0
	if not free:
		gesture = -1
		_wait = _random.randf_range(1.8, 3.8) if progress > 0 else maxf(_wait, 1.5)
		progress = 0.0
		return
	if gesture < 0:
		_wait -= delta
		if _wait > 0:
			return
		gesture = _next
		_next = (gesture + _random.randi_range(1, 2)) % 3
	progress += delta / (2.25 if gesture == TURN else 1.8)
	if progress >= 1.0:
		progress = 0.0
		gesture = -1
		_wait = _random.randf_range(2.7, 5.3)

func amount() -> float:
	return smoothstep(0.0, 0.23, progress) * (1.0 - smoothstep(0.72, 1.0, progress))

func idle_angle() -> float:
	if gesture != TURN:
		return _return_angle
	# Look over the other shoulder, hold for a beat, then finish the turn.
	var turn := 0.186 * smoothstep(0.0, 0.28, progress) + 0.814 * smoothstep(0.42, 1.0, progress)
	return TAU * turn

func pose(angle: float, blink: float, power := 0.0) -> void:
	var turning := angle != 0.0
	if visible != turning:
		visible = turning
		_tank.set_shader_parameter("turning", turning)
	yaw = angle
	if turning:
		_blink = blink
		_power = power
		_tank.set_shader_parameter("yaw", angle)
		queue_redraw()

func _draw() -> void:
	var front := 0.30 - yaw
	var radius := 46.0 if _rivet else 43.0
	# Project each rivet separately so the collar looks solid edge-on.
	for i in 6:
		var a := front + i * TAU / 6.0 + 0.25
		if cos(a) > 0.06:
			draw_set_transform(Vector2((radius - 3) * sin(a), -26 + 4 * cos(a)), 0, Vector2(cos(a), 1))
			draw_texture_rect_region(ATLAS, Rect2(-4.1, -4.1, 8.2, 8.2), Rect2(374, 87, 47, 47))
	if cos(front) > 0.02:
		_dial(front, radius)
	elif cos(front) < -0.02:
		_vent(front + PI, radius)
	_lid(front)
	if not _rivet:
		# A rounded bearing covers the pivot as the nearer piston crosses the chest.
		var side := -1 if sin(yaw) < 0 else 1
		var shoulder := Vector2(46 * side * cos(yaw), -14 + 12 * absf(sin(yaw)))
		draw_set_transform(shoulder)
		draw_circle(Vector2.ZERO, 12.5, INK, true, -1, true)
		draw_circle(Vector2.ZERO, 10.7, Color("#ad4516"), true, -1, true)
		draw_circle(Vector2(-1, -2), 8.9, Color("#ed7f2e"), true, -1, true)
		draw_circle(Vector2(-4, -6), 3, Color("#ffd480"), true, -1, true)

func _dial(a: float, radius: float) -> void:
	var scale_factor := 1.0 if _rivet else 0.86
	draw_set_transform(Vector2(radius * sin(a), -3 + 3 * cos(a)), 0, Vector2(cos(a), 1) * scale_factor)
	# A circular UV crop avoids a red square around the brass rim on repainted tanks.
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in 40:
		var d := Vector2.from_angle(i * TAU / 40)
		points.append(d * 19.0)
		uvs.append((Vector2(559, 233) + d * 104.0) / ATLAS.get_size())
	draw_colored_polygon(points, Color.WHITE, uvs, ATLAS)
	var tip := Vector2.from_angle(-2.55 + 2.1 * _power + 0.35 * sin(yaw * 2)) * 11
	draw_line(-tip * 0.22, tip, INK, 3.2, true)
	draw_line(Vector2.ZERO, tip, Color("#e04c14"), 1.7, true)
	draw_circle(Vector2.ZERO, 3.4, INK, true, -1, true)
	draw_circle(Vector2.ZERO, 2.0, Color("#ffbd3d"), true, -1, true)

func _vent(a: float, radius: float) -> void:
	draw_set_transform(Vector2(radius * sin(a), -2), 0, Vector2(cos(a), 1))
	for layer in [[14, INK], [12, Color("#f2ac47")], [10, Color("#813315")]]:
		draw_circle(Vector2.ZERO, layer[0], layer[1], true, -1, true)
	for i in range(-1, 2):
		var v := Vector2(8 - 2 * abs(i), 0)
		var at := Vector2(0, i * 5)
		draw_line(at - v, at + v, INK, 3, true)
		draw_line(at - v + Vector2.DOWN, at + v + Vector2.DOWN, Color("#ffbd57"), 1, true)

func _lid(front: float) -> void:
	var a := front - 0.13 * sin(yaw)
	var height := -57.0 if _rivet else -55.0
	var size_factor := 1.0 if _rivet else 0.93
	draw_set_transform(Vector2(0, height), -0.055 * sin(yaw), Vector2.ONE * size_factor)
	# The handle turns edge-on while the circular lid keeps its diameter.
	var width := 0.19 + 0.81 * absf(cos(a))
	var rim := PackedVector2Array([Vector2(-28, -3), Vector2(-23, -7), Vector2(-15, -10),
		Vector2(-6, -12), Vector2(4, -12), Vector2(15, -10), Vector2(23, -7), Vector2(28, -3)])
	var dome := rim.duplicate()
	dome.append_array(PackedVector2Array([Vector2(44, -3), Vector2(44, 34), Vector2(-44, 34), Vector2(-44, -3)]))
	var uvs := PackedVector2Array()
	for point in dome:
		uvs.append((Vector2(1127, 257) + point * 6.08) / ATLAS.get_size())
	draw_colored_polygon(dome, Color.WHITE, uvs, ATLAS)
	draw_polyline(rim, INK, 2.4, true)
	draw_texture_rect_region(ATLAS, Rect2(-26 * width, -34, 52 * width, 26), Rect2(972, 48, 310, 158))
	for side in [-1, 1]:
		var eye: float = a + side * 0.37
		if cos(eye) <= 0.13:
			continue
		var center := Vector2(31 * sin(eye), 5 + 2 * cos(eye)) * size_factor
		center.y += height
		draw_set_transform(center, 0, Vector2(cos(eye), maxf(0.07, 1.0 - _blink)) * size_factor)
		draw_circle(Vector2.ZERO, 8.6, Color("#fff5d8"), true, -1, true)
		var pupil := Vector2(-2.2, -1.5 * _power)
		draw_circle(pupil, 5.2, INK, true, -1, true)
		draw_circle(pupil - Vector2(1.5, 2), 1.4, Color.WHITE, true, -1, true)
	if cos(a) > 0.1:
		draw_set_transform(Vector2(31 * sin(a) * size_factor, height + 12 * size_factor), 0, Vector2(cos(a), 1) * size_factor)
		draw_arc(Vector2.ZERO, 6.4, 0.38, PI - 0.38, 16, INK, 3.2, true)
