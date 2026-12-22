@tool
extends Node2D

# Sprite regions share one sheet. Local coordinates keep the bench fixed at every level.
const SHEET := preload("res://assets/copper_workshop.png")
const FruitLabel := preload("res://scripts/FruitLabel.gd")
const STEP := 60.0
const CENTER := -116.0
const ROW_Y := -14.0
const BADGE_OFFSET := Vector2(34, 0)
const LID := Rect2(168, 79, 401, 237)
const ARCH := Rect2(839, 13, 431, 235)
const BODY := Rect2(157, 461, 443, 138)
const BAND := Rect2(183, 425, 393, 51)
const COLLAR := Rect2(141, 716, 457, 84)
const HEARTH := Rect2(141, 800, 457, 247)
const SIDE := Rect2(917, 345, 317, 355)
const BENCH := Rect2(709, 728, 647, 316)
const INK := Color("#391606")

var _dials: Array[AnimatedSprite2D] = []
var _labels: Array[Panel] = []
var _levels := 1
var _rise := 0.0
var _lift: Tween
var _clockwork := false

func setup(count: int) -> void:
	for i in count:
		var dial: AnimatedSprite2D = $Gauge
		if i > 0:
			dial = dial.duplicate()
			add_child(dial)
		dial.position = _center(i) + BADGE_OFFSET
		_dials.append(dial)
		var label := FruitLabel.new()
		label.size = Vector2(61, 61)
		label.pivot_offset = label.size / 2
		label.position = _center(i) - BADGE_OFFSET - label.pivot_offset
		add_child(label)
		label.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		_labels.append(label)
	_refresh()

func set_row(i: int, fruit: StringName, status: String, active: bool) -> void:
	var label := _labels[i]
	label.set_fruit(fruit)
	label.tooltip_text = status
	var dial := _dials[i]
	if active:
		dial.play()
	else:
		dial.stop()
		dial.frame = 0
	queue_redraw()

func show_levels(count: int) -> void:
	if count == _levels:
		return
	_levels = count
	if _lift:
		_lift.kill()
	_lift = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_lift.tween_method(_move_lid, _rise, (count - 1) * STEP, 0.45)

func _move_lid(height: float) -> void:
	_rise = height
	$LidMount.position.y = -height
	_refresh()

func _refresh() -> void:
	for i in _dials.size():
		var amount := _reveal(i)
		_dials[i].visible = amount > 0
		_dials[i].scale = Vector2.ONE * (0.30 * amount)
		_labels[i].scale = Vector2.ONE * amount
	queue_redraw()

func _reveal(i: int) -> float:
	return smoothstep(i * STEP - 29.0, i * STEP, _rise)

func show_clockwork() -> void:
	_clockwork = true
	queue_redraw()

func _center(i: int) -> Vector2:
	return Vector2(CENTER, ROW_Y - STEP * i)

func _draw() -> void:
	# Extend only the straight part of the right leg, keeping the arch round.
	if _rise > 0:
		draw_texture_rect_region(SHEET, Rect2(25.8, -107 - _rise, 36.4, _rise + 2),
			Rect2(1187, 246, 78, 20))
	draw_texture_rect_region(SHEET, Rect2(-136.5, -185 - _rise, 201, 80), ARCH)
	# Give the enamel collar more height without moving the feet.
	draw_texture_rect_region(SHEET, Rect2(-212, 18, 192, 36), COLLAR)
	draw_texture_rect_region(SHEET, Rect2(-212, 54, 192, 84), HEARTH)
	for i in range(_levels - 1, -1, -1):
		# The overlapping metal bands hide the seam as a new row slides up.
		var y := maxf(_center(i).y, ROW_Y - _rise)
		var bounds := Rect2(CENTER - 81, y - 26, 162, 50)
		var section := BODY
		if i == 0:
			# Include the lower rim where the tower meets the base.
			bounds = bounds.grow_side(SIDE_BOTTOM, 16)
			section = section.grow_side(SIDE_BOTTOM, 52)
		draw_texture_rect_region(SHEET, bounds, section)
		if i < _levels - 1:
			draw_texture_rect_region(SHEET, Rect2(CENTER - 76, y - 40, 152, 17), BAND)
	draw_texture_rect_region(SHEET, Rect2(CENTER - 76, -116 - _rise, 152, 84), LID)

	for i in _levels:
		var center := _center(i)
		var amount := _reveal(i)
		if amount <= 0:
			continue
		var occupied := i < _labels.size() and _labels[i].visible
		_bezel(center - BADGE_OFFSET, amount, true, not occupied)
		_bezel(center + BADGE_OFFSET, amount)

	# Both bench styles share the same oak worktop.
	var wood := BENCH
	if _clockwork:
		wood.size.y = 105
	draw_texture_rect_region(SHEET, Rect2(-25, 40, 242, wood.size.y * 0.308), wood)
	draw_texture_rect_region(SHEET, Rect2(-8, -128, 149, 186), SIDE)

func _bezel(center: Vector2, amount: float, socket := false, empty := false) -> void:
	draw_set_transform(center, 0, Vector2.ONE * 0.87 * amount)
	draw_circle(Vector2(0, 1), 26, INK, true, -1, true)
	draw_circle(Vector2.ZERO, 24, Color("#c66a10"), true, -1, true)
	draw_arc(Vector2.ZERO, 22, 3.3, 6.1, 32, Color("#ffd759"), 4, true)
	draw_arc(Vector2.ZERO, 22, 3.8, 4.4, 12, Color("#fff6b5"), 2.5, true)
	draw_arc(Vector2.ZERO, 22, 0.7, 2.5, 16, Color("#ffab27"), 1.5, true)
	draw_circle(Vector2.ZERO, 20, Color("#652609"), true, -1, true)
	if socket:
		draw_circle(Vector2.ZERO, 18, Color("#95551e"), true, -1, true)
		draw_circle(Vector2(0, 1), 16.5, Color("#ac702f"), true, -1, true)
		for axis in [Vector2.LEFT, Vector2.UP, Vector2.RIGHT, Vector2.DOWN]:
			var pin: Vector2 = axis * 22
			draw_circle(pin, 2.1, INK, true, -1, true)
			draw_circle(pin, 1.5, Color("#ffda63"), true, -1, true)
		if empty:
			_draw_engraving()
	draw_set_transform(Vector2.ZERO)

func _draw_engraving() -> void:
	var stem := Vector2(-8, 8)
	var tip := Vector2(10, -10)
	var leaf := PackedVector2Array()
	for i in 13:
		leaf.append(stem.bezier_interpolate(Vector2(-12, -5), Vector2(1, -6), tip, i / 12.0))
	for i in range(1, 13):
		leaf.append(tip.bezier_interpolate(Vector2(9, 3), Vector2(4, 12), stem, i / 12.0))
	draw_polyline(leaf, Color("#d39549"), 1.8, true)
	draw_colored_polygon(leaf, Color("#62330e"))
	draw_polyline(leaf, Color("#50280d"), 0.8, true)
	draw_line(Vector2(-11, 11), Vector2(6, -5), Color("#d39549"), 1.3, true)
