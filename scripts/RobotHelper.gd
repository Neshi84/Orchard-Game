extends Node2D

const RobotArtwork := preload("res://scripts/RobotArtwork.gd")
# The horizontal distance from the robot's origin to its claw in the contact pose.
const CLAW_REACH := 55.0
const Gear = preload("res://scripts/assembly/RobotGear.gd")
const VACUUM_RADIUS := 150.0
const VACUUM_REACH := 108.0

@export var walk_speed: float = RobotArtwork.GAIT_SPEED

var find_fruit: Callable
var can_collect: Callable
var selected_fruit: StringName
var _target: Node2D
var _search_delay := 0.0
var _direction := 1.0
var _vacuum := false
var _sweeping := false
var _rate := 1.0
var _stride_speed := 1.0
var _spin_count := 0
var _next_sweep := 0.0

@onready var facing: Node2D = $Visual/Facing
@onready var artwork: RobotArtwork = $Visual/Facing/Artwork

func _ready() -> void:
	artwork.grip_closed.connect(_collect_at_grip)

func configure(parts: Array, paint: Color) -> void:
	_vacuum = "vacuum" in parts
	_stride_speed = Gear.TRACK_SPEED if "tracks" in parts else 1.0
	_rate = Gear.TWIN_SPEED if "twin" in parts else 1.0
	artwork.configure(parts, paint)

func _on_fruit_selected(kind: StringName) -> void:
	selected_fruit = kind
	_target = null
	_search_delay = 0.0

func reserves(fruit: Node2D) -> bool:
	return _target == fruit

func _physics_process(delta: float) -> void:
	var picking := artwork.player.current_animation == &"pickup"
	var boost := artwork.boost
	if picking:
		boost.tick(delta, false)
		return
	artwork.vacuum.visible = _vacuum

	if not find_fruit.is_valid() or not can_collect.is_valid():
		artwork.idle(delta)
		return
	var has_target: bool = is_instance_valid(_target) and can_collect.call(_target)
	if not has_target and not (boost.active and _vacuum):
		_target = null
		_search_delay -= delta
		if _search_delay <= 0.0:
			_target = find_fruit.call(global_position)
			_search_delay = 0.4
		has_target = _target != null
		if has_target:
			var distance := _target.global_position.x - global_position.x
			if not is_zero_approx(distance):
				_direction = signf(distance)
			facing.transform = Transform2D(Vector2(_direction, 0), Vector2.DOWN, Vector2.ZERO)

	boost.tick(delta, has_target)
	if boost.active and _vacuum:
		_spin_sweep(delta)
		return
	_spin_count = 0
	_next_sweep = 0.0
	if not has_target:
		artwork.idle(delta)
		return

	artwork.watch_fruit(_target.global_position)
	var stand_x := _target.global_position.x - _direction * (VACUUM_REACH if _vacuum else CLAW_REACH)
	if _vacuum and absf(_target.global_position.x - global_position.x) <= VACUUM_REACH:
		stand_x = global_position.x
	if not is_equal_approx(global_position.x, stand_x):
		_move_to(stand_x, delta)
		return
	if boost.launching:
		artwork.idle(delta)
		return
	# A tool swap during the pickup takes effect on the next cycle.
	_sweeping = _vacuum
	artwork.pick_up(_rate + boost.power)

func _move_to(x: float, delta: float) -> void:
	var previous := global_position.x
	var speed := walk_speed * _stride_speed * artwork.boost.speed
	global_position.x = move_toward(previous, x, speed * delta)
	artwork.walk((global_position.x - previous) * _direction, delta)

func _spin_sweep(delta: float) -> void:
	var boost := artwork.boost
	if is_instance_valid(_target) and can_collect.call(_target) and absf(_target.global_position.x - global_position.x) > VACUUM_REACH:
		_move_to(_target.global_position.x - _direction * VACUUM_REACH, delta)
	else:
		artwork.idle(delta)
	if boost.phase <= 0.0 or _spin_count >= boost.MAX_FRUIT or boost.elapsed < _next_sweep:
		return
	_next_sweep = boost.elapsed + 0.115
	# Search again on every pass. Assignments, reservations and free space
	# can change between two fruits even during the same revolution.
	var fruit: Node2D = find_fruit.call(global_position)
	if not fruit or global_position.distance_to(fruit.global_position) > boost.RADIUS:
		return
	fruit._get_collected()
	if fruit.is_on_ground():
		return
	artwork.suck_in(fruit.sprite, _spin_count, true)
	_spin_count += 1
	if _target == fruit:
		_target = null

func _collect_at_grip() -> void:
	var caught := false
	if is_instance_valid(_target) and can_collect.is_valid() and can_collect.call(_target):
		_target._get_collected()
		caught = not _target.is_on_ground()
		if caught and _sweeping:
			artwork.suck_in(_target.sprite, 0)
			# Reuse the regular search for each extra fruit. The previous
			# pickup can fill the last space or finish the requested variety.
			var intake := artwork.vacuum.to_global(artwork.vacuum.mouth)
			for i in range(1, 3):
				var next: Node2D = find_fruit.call(intake)
				if not next or next.global_position.distance_to(intake) > VACUUM_RADIUS:
					break
				next._get_collected()
				if next.is_on_ground():
					break
				artwork.suck_in(next.sprite, i)
		elif caught:
			artwork.lift_fruit(_target.sprite)
	_target = null
	# Spend the remaining recovery time empty-handed if the fruit disappeared.
	_search_delay = 0.0
	if not caught:
		_search_delay = artwork.player.current_animation_length - artwork.player.current_animation_position
		artwork.miss()
