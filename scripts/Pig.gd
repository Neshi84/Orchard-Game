extends Node2D

signal returned(full: bool)

const AnimalAnimationMesh = preload("res://scripts/AnimalAnimationMesh.gd")
const Fruit = preload("res://scripts/Fruit.gd")
const STRIDE_LENGTH := 56.0
const UI_THEME = preload("res://assets/robot_picker_theme.tres")
enum State { SLEEP, WAKE, FORAGE, EAT, SNIFF, CHASE, SHADE, NAP, HOME, JUMP }

@export var walk_speed := 235.0
@export var snout_reach := 46.0
var state := State.SLEEP
var eaten := 0
var appetite := 0
var _trees: Array
var _target: Fruit
var _bitten := false
var _search_in := 0.0
var _home: float
var _elapsed := 0.0
var _stride := 0.0
var _wander_x := 0.0
var _hungry_time := 0.0
var _start_jump := 0.0
var _scared := false
var _resume := State.FORAGE
var _sniffed: Node2D
var _fox: Node2D
var _sleep := 1.0
var _belly := 0.0
var _twitch := 0.0

@onready var visual: MeshInstance2D = $Visual
@onready var animation: ShaderMaterial = visual.material
@onready var click_area: Control = $ClickArea

func _ready() -> void:
	_home = global_position.x
	visual.mesh = AnimalAnimationMesh.build(visual.texture.get_size() * 0.1)
	click_area.gui_input.connect(_clicked)
	_enter(State.SLEEP)
	animation.set_shader_parameter("asleep", 1.0)

func wake(trees: Array) -> void:
	if state != State.SLEEP:
		return
	_trees = trees
	appetite = randi_range(5, 8)
	eaten = 0
	_scared = false
	_sniffed = null
	_hungry_time = 0.0
	_wander_x = _trees.front().global_position.x
	_enter(State.WAKE)

func _enter(next: State) -> void:
	state = next
	_elapsed = 0.0
	animation.set_shader_parameter("walk_weight", 0.0)
	animation.set_shader_parameter("head_dip", 0.0)
	animation.set_shader_parameter("chew", 0.0)
	if state == State.EAT:
		_bitten = false
	elif state != State.FORAGE:
		_target = null
	var clickable := state not in [State.JUMP, State.SLEEP] and not _scared
	click_area.mouse_filter = Control.MOUSE_FILTER_STOP if clickable else Control.MOUSE_FILTER_IGNORE
	click_area.tooltip_text = "Send pig home  •  %d/%d fruit eaten" % [eaten, appetite] if clickable else ""
	queue_redraw()

func _clicked(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		click_area.accept_event()
		_scared = true
		$Squeal.pitch_scale = randf_range(0.94, 1.06)
		$Squeal.play()
		_enter(State.HOME)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and state in [State.SLEEP, State.NAP]:
		queue_redraw()

func _physics_process(delta: float) -> void:
	_elapsed += delta
	var resting := state == State.SLEEP or state == State.NAP
	var asleep := 1.0 if resting else 0.0
	if _sleep != asleep:
		_sleep = move_toward(_sleep, asleep, delta * 3.0)
		animation.set_shader_parameter("asleep", _sleep)
	var fullness := float(eaten) / appetite if state != State.SLEEP else 0.0
	if _belly != fullness:
		_belly = move_toward(_belly, fullness, delta * 1.6)
		animation.set_shader_parameter("fullness", _belly)
	var phase := fmod(_elapsed, 3.4)
	var twitch := maxf(sin(phase * 15.0), 0.0) if phase < 0.42 else 0.0
	if _twitch != twitch:
		_twitch = twitch
		animation.set_shader_parameter("twitch", twitch)
	# Entering another state clears the sleep letters in _enter().
	if resting and get_viewport_rect().intersects(get_global_transform_with_canvas() * Rect2(-90,-155,180,160)):
		queue_redraw()
	if not _scared and state in [State.FORAGE, State.EAT, State.SHADE, State.NAP, State.HOME, State.SNIFF]:
		_check_neighbors()
	match state:
		State.SLEEP:
			visual.scale.x = 1.0
		State.WAKE, State.SNIFF:
			animation.set_shader_parameter("head_dip", -absf(sin(_elapsed * TAU)) * 1.3)
			if _elapsed >= 1.0:
				_enter(State.FORAGE if state == State.WAKE else _resume)
		State.FORAGE:
			_forage(delta)
		State.EAT:
			_eat()
		State.CHASE:
			if _elapsed >= 1.3 or not is_instance_valid(_fox):
				_enter(_resume)
			else:
				_walk(maxf(_home + 90.0, _fox.global_position.x), 420.0, delta)
		State.SHADE:
			if _walk(_wander_x, walk_speed * 0.65, delta):
				_enter(State.NAP)
		State.NAP:
			if _elapsed >= 3.5:
				_enter(State.HOME)
		State.HOME:
			var speed := 150.0 if eaten >= appetite else walk_speed
			if global_position.x <= _home + 90.0 or _walk(_home + 90.0, 425.0 if _scared else speed, delta):
				_start_jump = global_position.x
				_enter(State.JUMP)
		State.JUMP:
			var t := minf(_elapsed / 0.44, 1.0)
			global_position.x = lerpf(_start_jump, _home, t)
			visual.position.y = -32.0 - 4.0 * t * (1.0 - t) * 44.0
			if t >= 1.0:
				_enter(State.SLEEP)
				returned.emit(eaten >= appetite)

func _check_neighbors() -> void:
	var fox = get_tree().get_first_node_in_group("fox")
	if fox and global_position.distance_to(fox.global_position) < 175.0 and fox.chase_away(global_position.x, visual.scale.x):
		_fox = fox
		match state:
			State.NAP: _resume = State.SHADE
			State.EAT: _resume = State.SHADE if eaten >= appetite else State.FORAGE
			State.SNIFF: pass # Keep the destination from before the sniff.
			_: _resume = state
		_enter(State.CHASE)
		return
	if state not in [State.FORAGE, State.SHADE, State.HOME]:
		return
	var hedgehog = get_tree().get_first_node_in_group("hedgehog")
	if hedgehog and hedgehog != _sniffed and absf(global_position.x - hedgehog.global_position.x) < 100.0:
		if hedgehog.sniffed_by_pig():
			_sniffed = hedgehog
			_face(hedgehog.global_position.x)
			_resume = state
			_enter(State.SNIFF)

func _forage(delta: float) -> void:
	# Recheck fallen fruit throughout the trip. A robot can get there first.
	if not is_instance_valid(_target) or not _target.is_on_ground():
		_target = null
	_search_in -= delta
	if not _target and _search_in <= 0:
		_search_in = 0.15
		var best := INF
		for tree in _trees:
			for fruit in tree.active_fruits:
				if not fruit.is_on_ground():
					continue
				var distance := absf(fruit.global_position.x - global_position.x)
				if distance < best:
					best = distance
					_target = fruit
		if _target:
			_face(_target.global_position.x)
			_hungry_time = 0.0
	if _target:
		var stop := _target.global_position.x - visual.scale.x * snout_reach
		if _walk(stop, walk_speed, delta, true):
			_enter(State.EAT)
		return
	_hungry_time += delta
	if _hungry_time > 12.0:
		_enter(State.HOME)
	elif _walk(_wander_x, walk_speed * 0.82, delta):
		_wander_x = _trees.pick_random().global_position.x

func _eat() -> void:
	if _elapsed < 0.18:
		animation.set_shader_parameter("head_dip", _elapsed / 0.18)
		return
	if not _bitten:
		if not is_instance_valid(_target) or not _target.is_on_ground():
			_enter(State.FORAGE)
			return
		_bitten = true
		_target.eat()
		_target = null
		eaten += 1
		if eaten == appetite:
			_wander_x = _nearest_shade()
	var bite := clampf((_elapsed - 0.18) / 0.4, 0.0, 1.0)
	animation.set_shader_parameter("chew", 0.5 - 0.5 * cos(bite * TAU * 3.0))
	animation.set_shader_parameter("head_dip", 1.0 - smoothstep(0.58, 0.76, _elapsed))
	if _elapsed >= 0.76:
		_enter(State.FORAGE if eaten < appetite else State.SHADE)

func _nearest_shade() -> float:
	var nearest := INF
	var shade := global_position.x
	for tree in _trees:
		var distance := absf(tree.global_position.x - global_position.x)
		if tree.sapling_kind == &"" and distance < nearest:
			nearest = distance
			shade = tree.global_position.x
	return shade

func _face(x: float) -> void:
	visual.scale.x = 1.0 if x >= global_position.x else -1.0

func _walk(x: float, speed: float, delta: float, keep_facing := false) -> bool:
	var previous := global_position.x
	if not keep_facing:
		_face(x)
	global_position.x = move_toward(previous, x, speed * delta)
	_stride += absf(global_position.x - previous) * TAU / STRIDE_LENGTH
	animation.set_shader_parameter("walk_phase", _stride)
	animation.set_shader_parameter("walk_weight", smoothstep(0.0, 10.0, absf(x - global_position.x)))
	# World coordinates round slightly when transformed through the pigsty.
	return absf(global_position.x - x) < 0.01

func _draw() -> void:
	if state not in [State.SLEEP, State.NAP]:
		return
	var font := UI_THEME.get_font("font", "Button")
	for i in 3:
		var t := fmod(_elapsed * 0.47 + i / 3.0, 1.0)
		var pos := Vector2((34.0 + sin(t * 5.0) * 9.0) * visual.scale.x, -51.0 - 63.0 * t)
		var alpha := sin(PI * t)
		var height := int(14 + 14 * t)
		draw_string_outline(font, pos, "Z", HORIZONTAL_ALIGNMENT_LEFT, -1, height, 5, Color(0.22, 0.10, 0.04, alpha))
		draw_string(font, pos, "Z", HORIZONTAL_ALIGNMENT_LEFT, -1, height, Color(1, 0.97, 0.77, alpha))
