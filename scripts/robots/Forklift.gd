extends Node2D

## Local origin is the centre of the forks at dock height. This visitor has
## no crew slot or inventory. The load is the actual crate from the dock.
signal dock_clear
signal engaged

const SHEET := preload("res://assets/forklift.png")
const SHADOW := preload("res://assets/ground_shadow.tres")
const BODY := Rect2(29, 24, 875, 918)
const WHEEL := Rect2(997, 113, 432, 442)
const SPEED := 525.0
const CRUISE_TIME := 2.45
const BRAKE_TIME := 0.62
const AXLE_HEIGHT := 17.0
const INK := Color("#371a0b")

var carriage := Node2D.new()
var _speed := 0.0
var _squat := 0.0
var _cleared := false


func collect(crate: Node2D) -> void:
	set_process(false)
	z_index = 10
	add_child(carriage)
	carriage.draw.connect(_draw_fork)
	# Start beyond the left edge of the camera. If the station is off to
	# the right, keep the entire exchange near it, out of the player's way.
	var view := get_global_transform_with_canvas().affine_inverse() * get_viewport_rect()
	position.x = minf(view.position.x - 75.0, -480.0)
	if view.end.x < -720:
		position.x = -480.0
	# Panning changes the entry point but never the production rate. Under
	# quadratic braking the average speed is half of the cruising speed.
	var speed := -position.x / (CRUISE_TIME + BRAKE_TIME * 0.5)
	var brake_x := -speed * BRAKE_TIME * 0.5
	var trip := create_tween()
	trip.tween_method(_roll, position.x, brake_x, CRUISE_TIME)
	var brake := trip.tween_method(_roll, brake_x, 0.0, BRAKE_TIME)
	brake.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	trip.tween_callback(crate.reparent.bind(carriage))
	trip.tween_callback(engaged.emit)
	trip.tween_interval(0.12)
	trip.tween_method(_lift, 0.0, 1.0, 0.56).set_trans(Tween.TRANS_SINE)
	trip.tween_interval(0.16)
	trip.tween_callback(set_process.bind(true))


func _roll(x: float) -> void:
	position.x = x
	queue_redraw()


func _lift(amount: float) -> void:
	_squat = sin(amount * PI) * 3.0
	carriage.position.y = -56 * amount - 3 * sin(PI * amount)
	carriage.rotation = -0.055 * amount
	queue_redraw()


func _process(delta: float) -> void:
	_speed = move_toward(_speed, SPEED, 790 * delta)
	_roll(position.x - _speed * delta)
	if not _cleared and position.x < -136:
		_cleared = true
		dock_clear.emit()
	# Recheck in camera space so panning along with the robot keeps it alive.
	var bounds := get_global_transform_with_canvas() * Rect2(-230, -145, 306, 200)
	if _cleared and not get_viewport_rect().intersects(bounds):
		queue_free()


func _draw() -> void:
	draw_texture_rect(SHADOW, Rect2(-226, 25, 173, 26), false)
	var bob := _squat + 0.9 * sin(position.x / 17.0)
	# The driver faces right and reverses out, keeping the forks under the load.
	draw_set_transform(Vector2(-140, AXLE_HEIGHT + bob), 0, Vector2(-1, 1))
	draw_texture_rect_region(SHEET, Rect2(-65, -130, 130, 136), BODY)
	for x in [-176, -110]:
		draw_set_transform(Vector2(x, AXLE_HEIGHT), position.x / 22.0)
		draw_texture_rect_region(SHEET, Rect2(-23, -23, 46, 46), WHEEL)
	draw_set_transform(Vector2.ZERO)
	# A sliding carriage travels on a fixed mast bolted to the bumper.
	_bar(self, Vector2(-95, 13), Vector2(-68, 13), 14)
	_bar(self, Vector2(-69, 12), Vector2(-69, -96), 13)
	for y in [-96, -77, 10]:
		_bar(self, Vector2(-76, y), Vector2(-62, y), 8, true)
	var glow := 0.24 + 0.21 * cos(position.x / 34)
	draw_circle(Vector2(-161, -103 + bob), 13, Color(1, 0.86, 0.31, glow), true, -1, true)


func _draw_fork() -> void:
	_bar(carriage, Vector2(-69, -23), Vector2(-69, 5), 14)
	_bar(carriage, Vector2(-70, 4), Vector2(49, 4), 8)
	carriage.draw_circle(Vector2(-69, 2), 9, INK, true, -1, true)
	carriage.draw_circle(Vector2(-69, 2), 6.5, Color("#bdada2"), true, -1, true)
	carriage.draw_circle(Vector2(-70, 0), 3.5, Color("#fff6dc"), true, -1, true)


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
