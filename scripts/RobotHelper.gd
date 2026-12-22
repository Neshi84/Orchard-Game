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
	if artwork.player.current_animation == &"pickup":
		return
	artwork.vacuum.visible = _vacuum

	if not find_fruit.is_valid() or not can_collect.is_valid():
		artwork.idle(delta)
		return

	if not is_instance_valid(_target) or not can_collect.call(_target):
		_target = null
		_search_delay -= delta
		if _search_delay <= 0.0:
			_target = find_fruit.call(global_position)
			_search_delay = 0.4
		if _target == null:
			artwork.idle(delta)
			return
		var distance := _target.global_position.x - global_position.x
		if not is_zero_approx(distance):
			_direction = signf(distance)
		facing.transform = Transform2D(Vector2(_direction, 0), Vector2.DOWN, Vector2.ZERO)

	artwork.watch_fruit(_target.global_position)
	var stand_x := _target.global_position.x - _direction * (VACUUM_REACH if _vacuum else CLAW_REACH)
	if _vacuum and absf(_target.global_position.x - global_position.x) <= VACUUM_REACH:
		stand_x = global_position.x
	if not is_equal_approx(global_position.x, stand_x):
		var speed := walk_speed * _stride_speed
		var previous := global_position.x
		global_position.x = move_toward(global_position.x, stand_x, speed * delta)
		artwork.walk((global_position.x - previous) * _direction, delta)
		return
	# A tool swap during the pickup takes effect on the next cycle.
	_sweeping = _vacuum
	artwork.pick_up(_rate)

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
