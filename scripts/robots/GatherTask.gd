extends RefCounted

## Face one fallen fruit and collect on the leading claw's contact frame.
const WALK_SPEED := preload("res://scripts/robots/GroundArms.gd").GAIT_SPEED
const SEARCH_INTERVAL := 0.4
const VACUUM_RADIUS := 150.0
const VACUUM_REACH := 108.0
const HAND_REACH := 55.0
var robot
var action := "Gathering"
var _vacuum := false
var _burst_count := 0
var _next_sweep := 0.0

func _init(owner_robot) -> void:
	robot = owner_robot
	_vacuum = "suction" in robot.capabilities()

func accepts(fruit) -> bool:
	return fruit.is_on_ground()

func valid(fruit) -> bool:
	return robot.can_collect.call(fruit)

func reserves(fruit) -> bool:
	return robot._target == fruit

func seek() -> Node2D:
	var fruit: Node2D = robot.find_fruit.call(robot.global_position)
	if fruit:
		var x := fruit.global_position.x
		var close := _vacuum and absf(robot.global_position.x - x) <= VACUUM_REACH
		robot.motion.approach(robot, x, VACUUM_REACH if _vacuum else HAND_REACH, close)
	return fruit

func burst(delta: float) -> bool:
	var art = robot.artwork
	var boost = art.boost
	if not _vacuum or not boost.active:
		_burst_count = 0
		_next_sweep = 0.0
		return false
	if is_instance_valid(robot._target):
		robot.move_step(delta)
	if boost.phase <= 0.0 or _burst_count >= boost.MAX_FRUIT or boost.elapsed < _next_sweep:
		return true
	_next_sweep = boost.elapsed + 0.115
	var fruit: Node2D = robot.find_fruit.call(robot.global_position)
	if fruit and robot.global_position.distance_to(fruit.global_position) <= boost.RADIUS:
		fruit._get_collected()
		if not fruit.is_on_ground():
			art.suck_in(fruit.sprite, _burst_count, true)
			_burst_count += 1
			if robot._target == fruit:
				robot._target = null
	return true

func execute(target: Node2D) -> void:
	var art = robot.artwork
	await art.lower_hand()
	var held := _take(target)
	if _vacuum and held:
		art.suck_in(held, 0)
		var intake: Vector2 = art.vacuum.to_global(art.vacuum.mouth)
		for i in range(1, 3):
			var next: Node2D = robot.find_fruit.call(intake)
			if not next or next.global_position.distance_to(intake) > VACUUM_RADIUS:
				break
			var extra := _take(next)
			if not extra:
				break
			art.suck_in(extra, i)
	await art.finish_pickup(null if _vacuum else held)

func _take(fruit) -> Sprite2D:
	if robot.task != self or not is_instance_valid(fruit) or not valid(fruit):
		return null
	fruit._get_collected()
	return null if fruit.is_on_ground() else fruit.sprite
