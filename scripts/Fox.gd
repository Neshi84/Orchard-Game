extends Node2D

signal step_finished

const AnimalAnimationMesh = preload("res://scripts/AnimalAnimationMesh.gd")
const SHADE = preload("res://assets/ground_shadow.tres")
const STRIDE_LENGTH := 96.0
const SNATCH_OFFSET := Vector2(5.0, 4.0)

static var _animation_mesh: ArrayMesh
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

@onready var facing: Node2D = $Facing
@onready var visual: Node2D = $Facing/Visual
@onready var body: MeshInstance2D = $Facing/Visual/Body
@onready var rest: MeshInstance2D = $Facing/Rest
@onready var animation: ShaderMaterial = body.material
@onready var bottle_carry: Marker2D = $Facing/Visual/BottleCarry
@onready var coin: Sprite2D = $Facing/Visual/Find
@onready var click_area: Control = $ClickArea
@onready var _visual_rest_y: float = visual.position.y
@onready var _mouth_rest_position: Vector2 = bottle_carry.position

func _ready() -> void:
	if _animation_mesh == null:
		_animation_mesh = AnimalAnimationMesh.build(body.texture.get_size() * 0.078)
		_sit_mesh = AnimalAnimationMesh.build(Vector2(930, 840) * 0.115)
		_sleep_mesh = AnimalAnimationMesh.build(Vector2(817, 640) * 0.125)
	body.mesh = _animation_mesh
	click_area.gui_input.connect(_clicked)

func visit(game: Node2D, trip: String, perches: Array[Marker2D]) -> void:
	_game = game
	_home = global_position
	_face(-1)
	await _doorway(true)
	await _rest(1.15)
	if not _startled:
		match trip:
			"raid": await _raid(perches)
			"squirrel": await _chase_squirrel(_pick_tree())
			_: await _hunt(_pick_tree())

	_face(1)
	var doorstep := _home.x - 86.0
	if not _startled:
		await _run_to(doorstep, 525.0)
	if _startled:
		_face(1)
		await _jump_to(Vector2(minf(global_position.x + 102, doorstep), _home.y), 40, 0.32)
		await _run_to(doorstep, 640.0)

	_clickable(false)
	_game.fox_den.deposit(_find)
	coin.hide()
	bottle_carry.hide()
	if not _startled:
		_face(-1)
		await _rest(2.5, true)
	_face(1)
	await _doorway(false)

func _pick_tree() -> Node2D:
	return _game.trees.filter(func(tree): return tree.sapling_kind == &"").pick_random()

func _doorway(leaving: bool) -> void:
	_clickable(false)
	var motion := create_tween().set_trans(Tween.TRANS_SINE)
	var start := 0.0 if leaving else 1.0
	_door_pose(start)
	motion.tween_method(_door_pose, start, 1.0 - start, 0.52)
	await motion.finished
	_clickable(leaving)

func _door_pose(amount: float) -> void:
	global_position = _home + Vector2(-86 * amount, -31 * (1.0 - amount))
	scale = Vector2.ONE * lerpf(0.53, 1.0, amount)
	modulate = Color(0.24, 0.1, 0.05, 0).lerp(Color.WHITE, smoothstep(0, 0.78, amount))

func _rest(seconds: float, sleeping := false) -> void:
	visual.hide()
	rest.mesh = _sleep_mesh if sleeping else _sit_mesh
	rest.position.y = -37.0 if sleeping else -44.0
	rest.material.set_shader_parameter("sleeping", sleeping)
	rest.show()
	click_area.offset_top = -92
	await _wait(seconds)
	click_area.offset_top = -66
	rest.hide()
	visual.show()

func _hunt(tree: Node2D) -> void:
	var spot := tree.global_position.x + randf_range(-65, 65)
	await _travel(spot + 208)
	if _startled:
		return
	animation.set_shader_parameter("crouch", 1.0)
	await _run_to(spot + 125, 105.0)
	if not _startled:
		await _wind_up()
	animation.set_shader_parameter("crouch", 0.0)
	if not _startled:
		await _jump_to(Vector2(spot, _home.y), 72, 0.46)
	if _startled:
		return
	_digging = true
	animation.set_shader_parameter("crouch", 1.0)
	animation.set_shader_parameter("digging", 1.0)
	await _wait(1.4)
	animation.set_shader_parameter("digging", 0.0)
	animation.set_shader_parameter("crouch", 0.0)
	_digging = false
	if not _startled:
		_find = _game.fox_den.next_find()
		coin.show()
		await _wait(0.68)

func _wind_up() -> void:
	var motion := create_tween()
	motion.tween_method(func(t: float):
		animation.set_shader_parameter("wiggle", sin(t * TAU * 3.0))
	, 0.0, 1.0, 0.45)
	await _play_step(motion)
	animation.set_shader_parameter("wiggle", 0.0)

func _chase_squirrel(tree: Node2D) -> void:
	var trunk := tree.global_position.x
	await _travel(trunk + 370)
	# Let any independent peek finish before borrowing the squirrel sprite.
	while _game.squirrel.visible and not _startled:
		await _wait(0.15)
	if _startled:
		return
	_game.squirrel_peek_timer.stop()
	animation.set_shader_parameter("crouch", 1.0)
	await _wind_up()
	animation.set_shader_parameter("crouch", 0.0)
	if _startled:
		_game._schedule_squirrel_peek()
		return
	_game.chase_squirrel(tree)
	await _jump_to(Vector2(trunk + 247, _home.y), 52, 0.35)
	if not _startled:
		await _run_to(trunk + 74, 445)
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
			global_position.y -= 28
			animation.set_shader_parameter("crouch", 1.0)
			await _wait(0.92)
			global_position.y += 28
			z_index = 6
			traveled = 0.0
			continue
		_face(target - global_position.x)
		animation.set_shader_parameter("crouch", 1.0 if nearby else 0.0)
		var speed := 122.0 if nearby else 452.0
		var old_x := global_position.x
		global_position.x = move_toward(old_x, target, get_physics_process_delta_time() * speed)
		traveled += absf(old_x - global_position.x)
		_set_run_pose(traveled, traveled + absf(target - global_position.x))
	_stop_running()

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
		animation.set_shader_parameter("crouch", t)
		animation.set_shader_parameter("snout_offset", Vector2(6 * t, 0))
	, 0.0, 1.0, 0.35)
	motion.tween_interval(0.35)
	await _play_step(motion)
	animation.set_shader_parameter("snout_offset", Vector2.ZERO)
	animation.set_shader_parameter("crouch", 0.0)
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

func _stop_running() -> void:
	_sprinting = false
	visual.rotation = 0
	visual.position.y = _visual_rest_y
	animation.set_shader_parameter("run_weight", 0.0)
	animation.set_shader_parameter("crouch", 0.0)

func _play_step(motion: Tween) -> void:
	_motion = motion
	motion.finished.connect(step_finished.emit, CONNECT_ONE_SHOT)
	await step_finished

func _pass_bottle_stand(bottle_position: Vector2, take_bottle: Callable) -> void:
	var ground_y := global_position.y
	await _run_to(bottle_position.x - 130.0)
	if _startled:
		return
	var mouth_reach := visual.to_global(_mouth_rest_position + SNATCH_OFFSET) - global_position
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
	_face(target_x - global_position.x)
	_sprinting = speed >= 500.0
	var duration := distance / speed
	var run := create_tween().set_parallel()
	run.tween_property(self, "global_position:x", target_x, duration)
	run.tween_method(_set_run_pose.bind(distance), 0.0, distance, duration)
	await _play_step(run)
	_stop_running()

func _set_run_pose(traveled: float, distance: float) -> void:
	var phase := traveled * TAU / STRIDE_LENGTH
	var weight := smoothstep(0.0, 20.0, minf(traveled, distance - traveled))
	animation.set_shader_parameter("run_phase", phase)
	animation.set_shader_parameter("run_weight", weight)
	visual.position.y = _visual_rest_y - (1.0 - cos(phase)) * 2.2 * weight
	visual.rotation = sin(phase) * 0.075 * weight

func _jump_to(target: Vector2, height: float, duration: float, reach_for_bottle: bool = false) -> void:
	var jump := create_tween()
	var initial_reach := bottle_carry.position - _mouth_rest_position
	jump.tween_method(
		_set_jump_pose.bind(global_position, target, height, initial_reach, reach_for_bottle),
		0.0, 1.0, duration
	)
	await _play_step(jump)
	visual.rotation = 0.0
	animation.set_shader_parameter("leap", 0.0)
	animation.set_shader_parameter("landing", 0.0)

func _set_jump_pose(
	progress: float, start: Vector2, target: Vector2, height: float,
	initial_reach: Vector2, reach_for_bottle: bool
) -> void:
	var arc := maxf(0.0, sin(progress * PI))
	global_position = start.lerp(target, progress) - Vector2(0.0, height * arc)
	visual.rotation = -sin(progress * TAU) * 0.22
	animation.set_shader_parameter("leap", arc)
	var landing := smoothstep(0.68, 0.88, progress) * (1.0 - smoothstep(0.88, 1.0, progress))
	animation.set_shader_parameter("landing", landing)

	var reach := initial_reach * (1.0 - smoothstep(0.0, 0.45, progress))
	if reach_for_bottle:
		reach = SNATCH_OFFSET * smoothstep(0.48, 1.0, progress)
	animation.set_shader_parameter("snout_offset", reach)
	bottle_carry.position = _mouth_rest_position + reach


func _process(delta: float) -> void:
	_time += delta
	_alert = maxf(0.0, _alert - delta)
	queue_redraw()

func _draw() -> void:
	if absf(global_position.y - _home.y) < 5:
		draw_texture_rect(SHADE, Rect2(-58,-7,116,15), false)
	if _alert > 0:
		var point := Vector2(32, -76.0 - 12 * sin(PI * _alert))
		for outline in [true, false]:
			var color := Color("#fff6ce") if outline else Color("#ea2613")
			var width := 12 if outline else 7
			draw_line(point, point - Vector2(0,23), color, width, true)
			draw_circle(point + Vector2(0,10), width * 0.55, color, true, -1, true)
	if _sprinting:
		for i in 6:
			var t := fmod(_time * 2.1 + i / 6.0, 1.0)
			var p := Vector2(-36 - t * 115, -3 - (8 + i * 3) * t)
			draw_circle(p, 4 + t * 9, Color(1.0, 0.85, 0.58, 0.54 * (1.0-t)), true, -1, true)
	if _digging:
		draw_set_transform(Vector2(-48,0), 0, Vector2(1,0.24))
		draw_circle(Vector2.ZERO, 35, Color("#9d5726"), true, -1, true)
		draw_circle(Vector2.ZERO, 26, Color("#512717"), true, -1, true)
		draw_set_transform(Vector2.ZERO)
		for i in 8:
			var t := fmod(_time * 2.8 + i / 8.0, 1.0)
			var p := Vector2(-38 + t * 108, -(15 + i * 5) * sin(t * PI))
			draw_circle(p, 3 + i % 3, Color("#7c3917") if i % 2 else Color("#c07a35"), true, -1, true)
