extends Area2D

signal reached_door

const Fruit = preload("res://scripts/Fruit.gd")
const AnimalAnimationMesh = preload("res://scripts/AnimalAnimationMesh.gd")
const STRIDE_LENGTH := 38.0
const DOOR_STEP := 55.0
const ESCAPE_SPEED := 350.0

static var _animation_mesh: ArrayMesh

var _trees: Array
var _home: float
var _door_x: float
var _legs_left: int
var _speed: float
var _traveled: float
var _curl_motion: Tween
var _curled := false
var _fox_alarm := false
var _curl_amount := 0.0
var _clear_time := 0.0

@onready var visual: Node2D = $Visual
@onready var facing: Node2D = $Visual/Facing
@onready var walking_sprite: MeshInstance2D = $Visual/Facing/Body
@onready var animation: ShaderMaterial = walking_sprite.material
@onready var curled_sprite: Sprite2D = $Visual/Facing/Curled
@onready var _curled_rest_scale: Vector2 = curled_sprite.scale
@onready var cargo: Node2D = $Visual/Facing/Cargo
@onready var back: CollisionShape2D = $Back
@onready var _back_rest_x: float = back.position.x

func _ready() -> void:
	set_physics_process(false)
	if _animation_mesh == null:
		_animation_mesh = AnimalAnimationMesh.build(walking_sprite.texture.get_size() * 0.098)
	walking_sprite.mesh = _animation_mesh
	area_entered.connect(_on_area_entered)

func _physics_process(delta: float) -> void:
	var fox := get_tree().get_first_node_in_group("fox") as Node2D
	if fox != null and global_position.distance_squared_to(fox.global_position) < 105.0 * 105.0:
		sniffed_by_fox()
		return
	if _curled:
		_clear_time += delta
		if _clear_time >= 1.4:
			_curled = false
			_animate_curl(0.0, 0.24)
			_curl_motion.tween_callback(_uncurled)
		return
	if _curl_motion and _curl_motion.is_running():
		return
	_advance(delta)

func sniffed_by_fox() -> bool:
	if not is_physics_processing():
		return false
	_fox_alarm = true
	_clear_time = 0.0
	if not _curled:
		_curl_up()
	return true

func sniffed_by_pig() -> bool:
	if not is_physics_processing() or _curled or _fox_alarm or _legs_left == 0:
		return false
	_clear_time = 0.0
	_curl_up()
	return true

func _uncurled() -> void:
	if _fox_alarm:
		_head_home(ESCAPE_SPEED)
	else:
		back.set_deferred("disabled", false)

func _curl_up() -> void:
	_curled = true
	back.set_deferred("disabled", true)
	_animate_curl(1.0, 0.18)
	for icon in cargo.get_children():
		var drop: Callable = icon.get_meta("drop_handler")
		if drop.is_valid():
			drop.call(icon.global_position)
		icon.queue_free()

func _animate_curl(target: float, duration: float) -> void:
	if _curl_motion:
		_curl_motion.kill()
	_curl_motion = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_curl_motion.tween_method(_set_curl_pose, _curl_amount, target, duration)

func _set_curl_pose(amount: float) -> void:
	_curl_amount = amount
	animation.set_shader_parameter("tuck", amount)
	var curled_weight := smoothstep(0.48, 0.68, amount)
	walking_sprite.visible = curled_weight < 1.0
	walking_sprite.self_modulate.a = 1.0 - curled_weight
	curled_sprite.visible = curled_weight > 0.0
	curled_sprite.self_modulate.a = curled_weight
	curled_sprite.rotation = 0.45 * (1.0 - amount)
	curled_sprite.scale = _curled_rest_scale * lerpf(0.83, 1.0, amount)
	visual.position.y = -sin(amount * PI) * 4.0

func forage(trees: Array) -> void:
	_trees = trees
	_home = global_position.x
	_legs_left = randi_range(3, 5) * 2
	_start_leg(1.0, randf_range(180.0, 220.0))
	await _doorway(true)
	set_physics_process(true)
	back.set_deferred("disabled", false)
	await reached_door
	await _doorway(false)

func _start_leg(direction: float, speed: float) -> void:
	_speed = speed
	_traveled = 0.0
	facing.transform = Transform2D(Vector2(direction, 0), Vector2.DOWN, Vector2.ZERO)
	back.position.x = _back_rest_x * direction

func _advance(delta: float) -> void:
	# Game keeps this shared array sorted, including trees planted mid-run.
	var direction := facing.transform.x.x
	var target := _door_x
	if _legs_left > 0:
		var tree: Node2D = _trees.back() if direction > 0 else _trees.front()
		target = tree.global_position.x
	var previous := global_position.x
	global_position.x = move_toward(previous, target, _speed * delta)
	_traveled += absf(global_position.x - previous)
	var remaining := absf(target - global_position.x)
	_set_walk_pose(_traveled, _traveled + remaining)
	if remaining > 0.0:
		return
	if _legs_left == 0:
		reached_door.emit()
		return
	_legs_left -= 1
	if _legs_left == 0:
		_head_home(_speed)
	else:
		_start_leg(-direction, randf_range(180.0, 220.0))

func _head_home(speed: float) -> void:
	_legs_left = 0
	# Approach from the current side, even when startled right at the opening.
	_door_x = _home + clampf(global_position.x - _home, -DOOR_STEP, DOOR_STEP)
	_start_leg(1.0 if global_position.x < _home else -1.0, speed)

func _doorway(leaving: bool) -> void:
	set_physics_process(false)
	back.set_deferred("disabled", true)
	var trip := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	var pose := _door_pose.bind(DOOR_STEP if leaving else global_position.x - _home)
	if leaving:
		pose.call(0.0)
		trip.tween_method(pose, 0.0, 0.55, 0.42)
		trip.tween_interval(0.32)
		trip.tween_method(pose, 0.55, 1.0, 0.26)
	else:
		trip.tween_method(pose, 1.0, 0.0, 0.66)
	await trip.finished

func _door_pose(depth: float, offset: float) -> void:
	# Step down from the hollow into the foreground, with the feet as the pivot.
	global_position.x = _home + offset * depth * depth * depth
	visual.scale = Vector2.ONE * lerpf(0.52, 1.0, depth)
	visual.modulate = Color(0.09, 0.035, 0.015, 0).lerp(Color.WHITE, smoothstep(0.0, 0.68, depth))
	_set_walk_pose(depth * STRIDE_LENGTH * 2.0, STRIDE_LENGTH * 2.0)
	visual.position.y -= (1.0 - depth) * 24.0
	# Stow even a tall stack of fruit as the quills slip inside the arch.
	cargo.scale = Vector2.ONE * smoothstep(0.52, 1.0, depth)

func _set_walk_pose(traveled: float, distance: float) -> void:
	var phase := traveled * TAU / STRIDE_LENGTH
	var weight := smoothstep(0.0, 7.0, minf(traveled, distance - traveled))
	animation.set_shader_parameter("walk_phase", phase)
	animation.set_shader_parameter("walk_weight", weight)
	visual.position.y = -absf(sin(phase)) * 1.6 * weight

func _on_area_entered(area: Area2D) -> void:
	var fruit := area as Fruit
	if _curled or fruit == null or not fruit.try_carry():
		return

	var index := cargo.get_child_count()
	var icon := Sprite2D.new()
	icon.texture = fruit.sprite.texture
	icon.scale = fruit.sprite.global_scale
	icon.position = Vector2((index % 3 - 1) * 18.0, -floorf(index / 3.0) * 18.0)
	icon.set_meta("drop_handler", fruit.drop_handler)
	cargo.add_child(icon)
