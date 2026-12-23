extends Node2D

## Patrol the row in both directions, plucking fruit or shaking a ripe crop.
const Fruit = preload("res://scripts/Fruit.gd")
const Artwork = preload("res://scripts/RivetArtwork.gd")
const Gear = preload("res://scripts/assembly/RobotGear.gd")
const STAND_OFF := 124.0
const BASKET_CLEARANCE := 96.0

@export var walk_speed := 195.0

var trees: Array
var has_room: Callable
var claimed: Callable
var covers_tree: Callable
var selected_fruit: StringName
var world_bounds := Vector2(-INF, INF)
var _last_tree: Node2D
var _patrol := 1
var _target: Fruit
var _stand_x := 0.0
var _busy := false
var _search_in := 0.0
var _stride_speed := 1.0
var _shaker := false
var _shaking := false

@onready var artwork: Artwork = $Artwork

func configure(parts: Array, paint: Color) -> void:
	_stride_speed = Gear.TRACK_SPEED if "tracks" in parts else 1.0
	_shaker = "shaker" in parts
	artwork.configure(parts, paint)
	if not _busy:
		artwork.shaker = _shaker
		_target = null
		_search_in = 0.0

func _on_fruit_selected(kind: StringName) -> void:
	selected_fruit = kind
	_search_in = 0.0

func reserves(fruit: Fruit) -> bool:
	# A shaker reserves a tree's ripe crop until the fruit comes loose.
	if (_shaking if _busy else _shaker) and is_instance_valid(_target):
		return fruit.state == Fruit.State.RIPE and _target.get_parent() == fruit.get_parent()
	return _target == fruit

func _can_pick(fruit: Fruit) -> bool:
	return fruit.state == Fruit.State.RIPE \
		and (not covers_tree.is_valid() or covers_tree.call(fruit.get_parent())) \
		and (selected_fruit == &"" or fruit.fruit_kind == selected_fruit) \
		and has_room.call(fruit.fruit_kind)

func _physics_process(delta: float) -> void:
	var boost := artwork.boost
	var has_target := not _busy and _seek(delta)
	boost.tick(delta, has_target)
	if not has_target:
		return
	var speed := walk_speed * _stride_speed * boost.speed
	var step := move_toward(global_position.x, _stand_x, speed * delta) - global_position.x
	if not is_zero_approx(step):
		global_position.x += step
		artwork.walk(step * artwork.transform.x.x)
	elif not boost.launching:
		_pick()

func _seek(delta: float) -> bool:
	if not is_instance_valid(_target) or not _can_pick(_target):
		_search_in -= delta
		if _search_in > 0.0:
			return false
		_target = _next_fruit()
		if not _target:
			_search_in = 0.25
			return false
		var x: float = _target.get_parent().global_position.x if _shaker else _target.global_position.x
		var facing := 1.0 if x >= global_position.x else -1.0
		# Stand on the inside of a branch at either end of the world.
		if x - STAND_OFF < world_bounds.x + BASKET_CLEARANCE:
			facing = -1.0
		elif x + STAND_OFF > world_bounds.y - BASKET_CLEARANCE:
			facing = 1.0
		artwork.transform = Transform2D(Vector2(facing, 0), Vector2.DOWN, Vector2.ZERO)
		_stand_x = x - facing * STAND_OFF
	return true

func _next_fruit() -> Fruit:
	# The shared array stays sorted when the player plants new trees.
	var start := trees.find(_last_tree)
	if start == -1:
		_patrol = 1
	for direction in [_patrol, -_patrol]:
		var end := trees.size() if direction > 0 else -1
		for i in range(start + direction, end, direction):
			var fruit := _ripe_fruit(trees[i])
			if fruit:
				_patrol = direction
				return fruit
	return _ripe_fruit(_last_tree) if start >= 0 else null

func _ripe_fruit(tree) -> Fruit:
	for fruit: Fruit in tree.active_fruits:
		if _can_pick(fruit) and (not claimed.is_valid() or not claimed.call(fruit)):
			return fruit
	return null

func _pick() -> void:
	_busy = true
	artwork.working = true
	_last_tree = _target.get_parent()
	_shaking = _shaker
	if _shaking:
		await _shake(_last_tree)
	else:
		await _pluck()
	artwork.shaker = _shaker
	_target = null
	_shaking = false
	_busy = false
	artwork.working = false

func _shake(tree: Node2D) -> void:
	var trunk := Vector2(tree.global_position.x, global_position.y - 96)
	await artwork.clamp_trunk(trunk)
	tree.rattle(artwork.rate)
	await artwork.shake_trunk(_loosen_crop.bind(tree))

func _loosen_crop(tree: Node2D) -> void:
	for fruit in tree.active_fruits:
		if _can_pick(fruit) and (not claimed.is_valid() or not claimed.call(fruit)):
			fruit.shake_loose()

func _pluck() -> void:
	await artwork.reach_for(_target.global_position)
	# The selection can change while the claw is extending.
	if is_instance_valid(_target) and _can_pick(_target) and _target.try_pick():
		await artwork.stow(_target)
		_target._get_collected()
	else:
		await artwork.miss()
