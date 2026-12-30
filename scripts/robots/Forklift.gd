extends Node2D

## Local origin is the centre of the forks at dock height. This visitor has
## no crew slot or inventory. The load is the actual crate from the dock.
signal dock_clear
signal engaged
signal departed

const SHEET := preload("res://assets/forklift.png")
const SHADOW := preload("res://assets/ground_shadow.tres")
const BODY := Rect2(29, 24, 875, 918)
const WHEEL := Rect2(997, 113, 432, 442)
const Warehouse = preload("res://scripts/Warehouse.gd")
const APPROACH_TIME := 3.07
const RETURN_TIME := 3.55
const RAMP_TIME := 0.48
const PARKED_SCALE := 0.86
const PARKED_LAYER := -6
const ROAD_LAYER := 10
const AXLE_HEIGHT := 17.0
const INK := Color("#371a0b")

var carriage := Node2D.new()
var _parked: Vector2
var _squat := 0.0
var _waiting_to_clear := false


func collect(crate: Node2D, warehouse: Warehouse) -> void:
	add_child(carriage)
	carriage.draw.connect(_draw_fork)
	# Centre the whole loaded silhouette, including the fork tips, inside the bay.
	_parked = get_parent().to_local(warehouse.global_position) - Vector2(72, 40) * PARKED_SCALE - Vector2(0, 8)
	z_index = PARKED_LAYER
	_roll(_parked.x)
	var trip := create_tween()
	warehouse.move_door(trip, true)
	trip.tween_callback(set_z_index.bind(ROAD_LAYER))
	trip.tween_callback(departed.emit)
	_drive(trip, _parked.x, 0.0, APPROACH_TIME)
	trip.tween_callback(crate.reparent.bind(carriage))
	trip.tween_callback(engaged.emit)
	trip.tween_interval(0.12)
	trip.tween_method(_lift, 0.0, 1.0, 0.56).set_trans(Tween.TRANS_SINE)
	trip.tween_interval(0.16)
	trip.tween_callback(func(): _waiting_to_clear = true)
	_drive(trip, 0.0, _parked.x, RETURN_TIME)
	trip.tween_callback(set_z_index.bind(PARKED_LAYER))
	trip.tween_method(_lift, 1.0, 0.0, 0.36).set_trans(Tween.TRANS_SINE)
	warehouse.move_door(trip, false)
	trip.tween_callback(queue_free)


func _drive(trip: Tween, start: float, end: float, duration: float) -> void:
	# Each quadratic ramp covers half the distance of cruising for that time.
	var speed := (end - start) / (duration - RAMP_TIME)
	var ramp := speed * RAMP_TIME * 0.5
	var launch := trip.tween_method(_roll, start, start + ramp, RAMP_TIME)
	launch.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	trip.tween_method(_roll, start + ramp, end - ramp, duration - 2 * RAMP_TIME)
	var brake := trip.tween_method(_roll, end - ramp, end, RAMP_TIME)
	brake.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _roll(x: float) -> void:
	# Move slightly into the background on the last stretch. At the dock the
	# carriage is exactly at the crate's origin and at its original scale.
	var depth := smoothstep(_parked.x - 210.0, _parked.x, x)
	position = Vector2(x, _parked.y * depth)
	scale = Vector2.ONE * lerpf(1.0, PARKED_SCALE, depth)
	modulate = Color.WHITE.lerp(Color("#bca295"), depth)
	if _waiting_to_clear and x > 136.0:
		_waiting_to_clear = false
		dock_clear.emit()
	queue_redraw()


func _lift(amount: float) -> void:
	_squat = sin(amount * PI) * 3.0
	carriage.position.y = -56 * amount - 3 * sin(PI * amount)
	carriage.rotation = 0.055 * amount
	queue_redraw()


func _draw() -> void:
	draw_texture_rect(SHADOW, Rect2(53, 25, 173, 26), false)
	var bob := _squat + 0.9 * sin(position.x / 17.0)
	# The native left-facing body keeps its highlights and the crate text upright.
	draw_set_transform(Vector2(140, AXLE_HEIGHT + bob))
	draw_texture_rect_region(SHEET, Rect2(-65, -130, 130, 136), BODY)
	for x in [176, 110]:
		draw_set_transform(Vector2(x, AXLE_HEIGHT), position.x / 22.0)
		draw_texture_rect_region(SHEET, Rect2(-23, -23, 46, 46), WHEEL)
	draw_set_transform(Vector2.ZERO)
	# A sliding carriage travels on a fixed mast bolted to the bumper.
	_bar(self, Vector2(95, 13), Vector2(68, 13), 14)
	_bar(self, Vector2(69, 12), Vector2(69, -96), 13)
	for y in [-96, -77, 10]:
		_bar(self, Vector2(76, y), Vector2(62, y), 8, true)
	var glow := 0.24 + 0.21 * cos(position.x / 34)
	draw_circle(Vector2(161, -103 + bob), 13, Color(1, 0.86, 0.31, glow), true, -1, true)


func _draw_fork() -> void:
	_bar(carriage, Vector2(69, -23), Vector2(69, 5), 14)
	_bar(carriage, Vector2(70, 4), Vector2(-49, 4), 8)
	carriage.draw_circle(Vector2(69, 2), 9, INK, true, -1, true)
	carriage.draw_circle(Vector2(69, 2), 6.5, Color("#bdada2"), true, -1, true)
	carriage.draw_circle(Vector2(68, 0), 3.5, Color("#fff6dc"), true, -1, true)


func _bar(canvas: Node2D, a: Vector2, b: Vector2, width: float, silver := false) -> void:
	var edge := (b - a).normalized().orthogonal() * (width * -0.22)
	var metal := Color("#bdaea0") if silver else Color("#ffab20")
	for p in [a, b]:
		canvas.draw_circle(p, width * 0.5 + 2, INK, true, -1, true)
	canvas.draw_line(a, b, INK, width + 4, true)
	var shade := Color("#81675a") if silver else Color("#bc5410")
	for p in [a, b]:
		canvas.draw_circle(p, width * 0.5, shade, true, -1, true)
		canvas.draw_circle(p + edge * 0.55, width * 0.335, metal, true, -1, true)
	canvas.draw_line(a, b, shade, width, true)
	canvas.draw_line(a + edge * 0.55, b + edge * 0.55, metal, width * 0.67, true)
	canvas.draw_line(a + edge, b + edge, Color("#ffeebf"), width * 0.19, true)
