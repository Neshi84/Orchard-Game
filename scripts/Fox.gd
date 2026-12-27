extends Node2D

signal step_finished

const AnimalAnimationMesh = preload("res://scripts/AnimalAnimationMesh.gd")
const SHADE = preload("res://assets/ground_shadow.tres")
const Rig = preload("res://scripts/FoxRig.gd")
const SNATCH_OFFSET := Vector2(5.0, 4.0)
const DOOR_STEP := 86.0

static var _sit_mesh: ArrayMesh
static var _sleep_mesh: ArrayMesh

var _game
var _home: Vector2
var _motion: Tween
var _startled := false
var _frozen := false
var _saw_pig := false
var _sniffed := false
var _hid := false
var _sprinting := false
var _digging := false
var _find := ""
var _time := 0.0
var _alert := 0.0
var _last_stride := 0.0
var _landing_dust := 0.0
var _slow := false

@onready var facing: Node2D = $Facing
@onready var visual: Node2D = $Facing/Visual
@onready var body: Rig = $Facing/Visual/Body
@onready var rest: MeshInstance2D = $Facing/Rest
@onready var bottle_carry: Marker2D = $Facing/Visual/BottleCarry
@onready var coin: Sprite2D = $Facing/Visual/Find
@onready var click_area: Control = $ClickArea

func _ready() -> void:
	if _sit_mesh == null:
		_sit_mesh = AnimalAnimationMesh.build(Vector2(930, 840) * 0.115)
		_sleep_mesh = AnimalAnimationMesh.build(Vector2(817, 640) * 0.125)
	click_area.gui_input.connect(_clicked)

func visit(game: Node2D, trip: String, perches: Array[Marker2D]) -> void:
	_game = game
	_home = global_position
	_face(1)
	await _doorway(true)
	await _rest(1.15)
	if not _startled:
		match trip:
			"raid": await _raid(perches)
			"squirrel": await _chase_squirrel(_pick_tree())
			_: await _hunt(_pick_tree())

	var doorstep := _home.x + DOOR_STEP
	if not _startled:
		await _run_to(doorstep, 525.0)
	if _startled:
		_face(-1)
		await _jump_to(Vector2(move_toward(global_position.x, doorstep, 102), _home.y), 40, 0.32)
		await _run_to(doorstep, 640.0)

	_clickable(false)
	_game.fox_den.deposit(_find)
	coin.hide()
	bottle_carry.hide()
	if not _startled:
		await _rest(2.5, true)
	_face(-1)
	await _doorway(false)

func _pick_tree() -> Node2D:
	return _game.trees.filter(func(tree): return tree.sapling_kind == &"").pick_random()

func _doorway(leaving: bool) -> void:
	_clickable(false)
	var motion := create_tween().set_trans(Tween.TRANS_SINE)
	var start := 0.0 if leaving else 1.0
	_last_stride = start
	_door_pose(start)
	motion.tween_method(_door_pose, start, 1.0 - start, 0.52)
	await motion.finished
	_stop_running()
	_clickable(leaving)

func _door_pose(amount: float) -> void:
	global_position = _home + Vector2(DOOR_STEP * amount, -31 * (1.0 - amount))
	scale = Vector2.ONE * lerpf(0.53, 1.0, amount)
	body.advance(absf(amount - _last_stride) * DOOR_STEP, sin(amount * PI), true)
	_last_stride = amount
	modulate = Color(0.24, 0.1, 0.05, 0).lerp(Color.WHITE, smoothstep(0, 0.78, amount))

func _rest(seconds: float, sleeping := false) -> void:
	# Lower the hips before changing silhouette, then unfold from the same base.
	var settle := create_tween().set_trans(Tween.TRANS_SINE)
	settle.tween_property(body, "tuck", 1.0, 0.18)
	await _play_step(settle)
	if _startled:
		body.tuck = 0.0
		return
	visual.hide()
	rest.mesh = _sleep_mesh if sleeping else _sit_mesh
	rest.position = Vector2(-3, -37) if sleeping else Vector2(5, -44)
	rest.material.set_shader_parameter("sleeping", sleeping)
	_fold(1.0)
	rest.show()
	click_area.offset_top = -92
	var pause := create_tween().set_trans(Tween.TRANS_SINE)
	pause.tween_method(_fold, 1.0, 0.0, 0.19)
	pause.tween_interval(maxf(seconds - 0.6, 0.2))
	pause.tween_method(_fold, 0.0, 1.0, 0.16)
	await _play_step(pause)
	click_area.offset_top = -72
	rest.hide()
	visual.show()
	if not _startled:
		var rise := create_tween().set_trans(Tween.TRANS_SINE)
		rise.tween_property(body, "tuck", 0.0, 0.17)
		await _play_step(rise)
	body.tuck = 0.0

func _fold(value: float) -> void:
	rest.material.set_shader_parameter("fold", value)

func _hunt(tree: Node2D) -> void:
	var spot := tree.global_position.x + randf_range(-65, 65)
	await _travel(spot - 208)
	if _startled:
		return
	await _run_to(spot - 125, 105.0)
	if not _startled:
		await _wind_up()
	if not _startled:
		await _jump_to(Vector2(spot, _home.y), 72, 0.46)
	if _startled:
		return
	_digging = true
	var dig := create_tween()
	dig.tween_property(body, "crouch", 1.0, 0.13)
	dig.parallel().tween_property(body, "dig", 1.0, 0.18)
	dig.tween_interval(1.10)
	dig.tween_property(body, "dig", 0.0, 0.12)
	await _play_step(dig)
	body.dig = 0.0
	_digging = false
	if not _startled:
		_find = _game.fox_den.next_find()
		coin.show()
		var reveal := create_tween()
		reveal.tween_property(body, "crouch", 0.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		reveal.tween_interval(0.46)
		await _play_step(reveal)
	body.crouch = 0.0

func _wind_up() -> void:
	var motion := create_tween()
	var start := body.crouch
	motion.tween_method(func(t: float):
		body.wiggle = sin(t * TAU * 2.5) * sin(t * PI)
		body.crouch = lerpf(start, 1.0, smoothstep(0.0, 0.85, t))
	, 0.0, 1.0, 0.45)
	await _play_step(motion)
	body.wiggle = 0.0
	if _startled:
		body.crouch = 0.0

func _chase_squirrel(tree: Node2D) -> void:
	var trunk := tree.global_position.x
	await _travel(maxf(trunk - 370, _home.x + DOOR_STEP))
	# Let any independent peek finish before borrowing the squirrel sprite.
	while _game.squirrel.visible and not _startled:
		await _wait(0.15)
	if _startled:
		return
	_game.squirrel_peek_timer.stop()
	await _wind_up()
	if _startled:
		_game._schedule_squirrel_peek()
		return
	if not is_instance_valid(tree):
		_game._schedule_squirrel_peek()
		return
	_game.chase_squirrel(tree)
	await _jump_to(Vector2(trunk - 247, _home.y), 52, 0.35)
	if not _startled:
		await _run_to(trunk - 74, 445)
	if not _startled:
		await _rest(2.45)

func _raid(perches: Array[Marker2D]) -> void:
	await _travel(_game.get_node("Tree").global_position.x)
	if _startled:
		return
	await _run_to(perches.front().global_position.x - 125.0)
	if not _startled:
		await _wind_up()
	for perch in perches:
		if _startled:
			return
		await _jump_to(perch.global_position, 46.0, 0.45)
	if not _startled:
		await _jump_to(_game.fox_landing.global_position, 42.0, 0.52)
	if not _startled:
		await _pass_bottle_stand(_game.still.bottle_spawn_point.global_position, _game.still.take_full_bottle)

func _face(direction: float) -> void:
	facing.transform = Transform2D(Vector2(signf(direction), 0), Vector2.DOWN, Vector2.ZERO)

# Check the orchard as we approach, including trees planted during this visit.
func _travel(target: float) -> void:
	var traveled := 0.0
	while not _startled and not is_equal_approx(global_position.x, target):
		await get_tree().physics_frame
		if get_tree().paused or _startled:
			continue
		var pig = _game.pig
		var nearby: bool = pig.state != pig.State.SLEEP and absf(pig.global_position.x - global_position.x) < 290.0
		if nearby and not _saw_pig:
			_saw_pig = true
			_frozen = true
			_stop_running()
			await _wait(0.45)
			_frozen = false
			traveled = 0.0
			continue
		var hedgehog = get_tree().get_first_node_in_group("hedgehog")
		if not _sniffed and hedgehog and global_position.distance_to(hedgehog.global_position) < 100.0 and hedgehog.sniffed_by_fox():
			_sniffed = true
			_stop_running()
			await _sniff(hedgehog.global_position.x)
			traveled = 0.0
			continue
		if not _hid and _can_hide():
			_hid = true
			_stop_running()
			z_index = 0
			var hide_motion := create_tween().set_trans(Tween.TRANS_SINE)
			hide_motion.tween_method(_duck, 0.0, 1.0, 0.16)
			hide_motion.tween_interval(0.6)
			hide_motion.tween_method(_duck, 1.0, 0.0, 0.16)
			await _play_step(hide_motion)
			_duck(0)
			z_index = 6
			traveled = 0.0
			continue
		_face(target - global_position.x)
		_slow = nearby
		body.crouch = move_toward(body.crouch, 0.7 if nearby else 0.0, get_physics_process_delta_time() * 6)
		var speed := 122.0 if nearby else 452.0
		var old_x := global_position.x
		global_position.x = move_toward(old_x, target, get_physics_process_delta_time() * speed)
		traveled += absf(old_x - global_position.x)
		_set_run_pose(traveled, traveled + absf(target - global_position.x))
	_stop_running()

func _duck(t: float) -> void:
	global_position.y = _home.y - t * 28.0
	body.crouch = t

func _can_hide() -> bool:
	for tree in _game.trees:
		if tree.sapling_kind != &"" or absf(tree.global_position.x - global_position.x) > 32:
			continue
		for robot in _game._helpers:
			if absf(robot.global_position.x - global_position.x) < 256:
				return true
	return false

func _sniff(x: float) -> void:
	var side := signf(global_position.x - x)
	_face(-side)
	var motion := create_tween()
	motion.tween_method(func(t: float):
		body.crouch = t * 0.72
		body.sniff = t + 0.12 * sin(t * TAU * 2)
	, 0.0, 1.0, 0.35)
	motion.tween_interval(0.35)
	await _play_step(motion)
	body.sniff = 0.0
	body.crouch = 0.0
	if not _startled:
		await _jump_to(global_position + Vector2(105 * side, 0), 54.0, 0.4)
	if not _startled:
		await _wait(0.25)

func _clickable(enabled: bool) -> void:
	click_area.mouse_filter = Control.MOUSE_FILTER_STOP if enabled else Control.MOUSE_FILTER_IGNORE

func _clicked(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		click_area.accept_event()
		_startle()

func chase_away(pig_x: float, pig_direction: float) -> bool:
	if _frozen or _startled or click_area.mouse_filter == Control.MOUSE_FILTER_IGNORE:
		return false
	var distance := global_position.x - pig_x
	if distance * pig_direction < 0.0 and absf(distance) > 80.0:
		return false
	_startle()
	return true

func _startle() -> void:
	if _startled:
		return
	_startled = true
	_alert = 0.92
	_clickable(false)
	if not _find.is_empty():
		_game.fox_den.drop_find(_find, coin.global_position)
		_find = ""
		coin.hide()
	if bottle_carry.get_child_count() > 0:
		var bottle = bottle_carry.get_child(0)
		bottle.reparent(_game)
		bottle.rotation = 0
		bottle.scale = Vector2.ONE
		bottle.z_index = 8
		var drop := bottle.create_tween()
		drop.tween_property(bottle, "global_position:y", 955.0, 0.36).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		drop.tween_property(bottle, "input_pickable", true, 0)
	if _motion and _motion.is_running():
		# A killed tween never emits finished. Release the current step explicitly.
		_motion.kill()
		step_finished.emit()

func _wait(seconds: float) -> void:
	var timer := create_tween()
	timer.tween_interval(seconds)
	await _play_step(timer)

func _stop_running(keep_crouch := false) -> void:
	_sprinting = false
	_slow = false
	_last_stride = 0.0
	body.weight = 0.0
	if not keep_crouch:
		body.crouch = 0.0
	body.sneak = 0.0

func _play_step(motion: Tween) -> void:
	_motion = motion
	motion.finished.connect(step_finished.emit, CONNECT_ONE_SHOT)
	await step_finished

func _pass_bottle_stand(bottle_position: Vector2, take_bottle: Callable) -> void:
	var ground_y := global_position.y
	await _run_to(bottle_position.x - 130.0)
	if _startled:
		return
	var mouth_reach := visual.to_global(Rig.REST_MOUTH + SNATCH_OFFSET) - global_position
	var grab_position := bottle_position - mouth_reach
	grab_position.y -= 18.0
	await _jump_to(grab_position, 34.0, 0.34, true)
	if _startled:
		return
	var bottle = take_bottle.call(bottle_carry)
	if bottle != null:
		bottle.position = -bottle.mouth.position
	await _jump_to(Vector2(bottle_position.x + 60.0, ground_y), 32.0, 0.42)

func _run_to(target_x: float, speed := 440.0) -> void:
	var distance := absf(target_x - global_position.x)
	if is_zero_approx(distance):
		return
	var direction := signf(target_x - global_position.x)
	if direction != facing.transform.x.x and not _startled:
		# Gather the paws and pivot on the compressed beat.
		var pivot := create_tween().set_trans(Tween.TRANS_SINE)
		pivot.tween_property(body, "tuck", 0.65, 0.085)
		pivot.tween_callback(_face.bind(direction))
		pivot.tween_property(body, "tuck", 0.0, 0.085)
		await _play_step(pivot)
		body.tuck = 0.0
		if _startled:
			return
	_face(direction)
	_sprinting = speed >= 500.0
	_slow = speed < 200.0
	var duration := distance / speed
	var run := create_tween()
	var start := global_position.x
	var ramp := minf(0.22, 0.105 / duration)
	run.tween_method(func(t: float):
		# Short acceleration and braking ramps with a constant cruising speed.
		var progress := t - ramp * 0.5
		if t < ramp:
			progress = 0.5 * t * t / ramp
		elif t > 1 - ramp:
			progress = 1 - ramp - 0.5 * (1 - t) * (1 - t) / ramp
		var traveled := distance * progress / (1.0 - ramp)
		global_position.x = start + direction * traveled
		if _slow:
			body.crouch = 0.65 * smoothstep(0.0, 24.0, traveled)
		_set_run_pose(traveled, distance)
	, 0.0, 1.0, duration + minf(0.105, duration * 0.22))
	await _play_step(run)
	_stop_running(_slow and not _startled)

func _set_run_pose(traveled: float, distance: float) -> void:
	var weight := smoothstep(0.0, 24.0, minf(traveled, distance - traveled))
	body.advance(maxf(0.0, traveled - _last_stride), weight, _slow)
	_last_stride = traveled

func _jump_to(target: Vector2, height: float, duration: float, reach_for_bottle := false) -> void:
	var jump := create_tween()
	var initial_reach := body.reach
	# Take off from the hind legs and absorb the impact after touching down.
	if not _startled and initial_reach == Vector2.ZERO and is_zero_approx(body.crouch):
		jump.tween_property(body, "landing", 0.72, 0.065)
	jump.tween_method(
		_set_jump_pose.bind(global_position, target, height, initial_reach, reach_for_bottle),
		0.0, 1.0, duration
	)
	jump.parallel().tween_property(body, "crouch", 0.0, duration * 0.15)
	jump.parallel().tween_property(body, "landing", 0.0, duration * 0.14)
	if not reach_for_bottle:
		jump.tween_callback(_touch_down)
		jump.tween_property(body, "landing", 1.0, 0.045)
		jump.tween_property(body, "landing", 0.0, 0.105).set_trans(Tween.TRANS_SINE)
	await _play_step(jump)
	body.leap = 0.0
	body.pitch = 0.0
	body.landing = 0.0
	if _startled:
		body.crouch = 0.0
		body.reach = Vector2.ZERO

func _touch_down() -> void:
	if absf(global_position.y - _home.y) < 12:
		_landing_dust = 0.32

func _set_jump_pose(
	progress: float, start: Vector2, target: Vector2, height: float,
	initial_reach: Vector2, reach_for_bottle: bool
) -> void:
	var air_height := 4 * height * progress * (1 - progress)
	global_position = start.lerp(target, progress) - Vector2(0, air_height)
	body.leap = sin(progress * PI)
	body.pitch = cos(progress * PI)
	body.reach = initial_reach * (1.0 - smoothstep(0.0, 0.45, progress))
	if reach_for_bottle:
		body.reach = SNATCH_OFFSET * smoothstep(0.48, 1.0, progress)
	# The marker must already be at the lip when the snatch callback runs.
	_update_rig(0.0)

func _update_rig(delta: float) -> void:
	body.alarm = smoothstep(0.34, 0.92, _alert)
	body.pose(delta)
	coin.position = body.mouth + Vector2(2, 9)
	coin.rotation = sin(_time * 9.0) * 0.24
	bottle_carry.position = body.mouth
	bottle_carry.rotation = -1.309 + body.weight * sin(body.phase * TAU - 0.5) * 0.15

func _process(delta: float) -> void:
	_time += delta
	_alert = maxf(0, _alert - delta)
	_landing_dust = maxf(0, _landing_dust - delta)
	if rest.visible:
		rest.material.set_shader_parameter("clock", _time)
	else:
		_update_rig(delta)
	queue_redraw()

func _draw() -> void:
	var above := _home.y - global_position.y
	if above >= -12 and above < 145:
		var fade := 1.0 - smoothstep(0, 145, above)
		var width := lerpf(24.0, 56.0, fade)
		draw_texture_rect(SHADE, Rect2(-width, above - 7, width * 2, 15), false, Color(Color.WHITE, fade))
	if _landing_dust > 0.0:
		var t := 1.0 - _landing_dust / 0.32
		for i in 6:
			var side := 1.0 if i % 2 else -1.0
			var puff := Vector2(side * (15 + t * (16 + 5 * i)), -3 - t * (8 + 3 * i))
			draw_circle(puff, 3 + 6 * t, Color(1.0, 0.82, 0.53, 0.65 * (1 - t)), true, -1, true)
	if _alert > 0:
		var point := Vector2(32, -86.0 - 12 * sin(PI * _alert))
		for outline in [true, false]:
			var color := Color("#fff6ce") if outline else Color("#ea2613")
			var width := 12 if outline else 7
			draw_line(point, point - Vector2(0,23), color, width, true)
			draw_circle(point + Vector2(0,10), width * 0.55, color, true, -1, true)
	if _sprinting:
		for i in 6:
			var t := fmod(_time * 2.1 + i / 6.0, 1.0)
			var p := Vector2((-36 - t * 115) * facing.transform.x.x, -3 - (8 + i * 3) * t)
			draw_circle(p, 4 + t * 9, Color(1.0, 0.85, 0.58, 0.54 * (1.0-t)), true, -1, true)
	if _digging and body.dig > 0.0:
		_draw_dirt()

func _draw_dirt() -> void:
	var direction := facing.transform.x.x
	var size := sqrt(body.dig)
	draw_set_transform(Vector2(48 * direction, 0), 0, Vector2(1, 0.24) * size)
	draw_circle(Vector2.ZERO, 34, Color("#b8682d"), true, -1, true)
	draw_circle(Vector2(0, -2), 29, Color("#723617"), true, -1, true)
	draw_circle(Vector2(0, 5), 23, Color("#442215"), true, -1, true)
	draw_set_transform(Vector2.ZERO)
	# One spray per paw, just as the paw passes under the chin.
	for i in 6:
		var age := body.scratch_phase - 0.21 - (0.5 if i >= 3 else 0.0) - 0.04 * (i % 3)
		if age < 0.0:
			continue
		var t := fmod(age, 1.0)
		var p := Vector2(direction * (42 - t * (95 + i * 7)), -(27 + i * 4) * sin(t * PI))
		var radius := (2 + i % 3) * size * (1.0 - smoothstep(0.8, 1.0, t))
		draw_circle(p, radius, Color("#793516"), true, -1, true)
		draw_circle(p - Vector2.ONE * radius * 0.25, radius * 0.67, Color("#bf6a2c"), true, -1, true)
