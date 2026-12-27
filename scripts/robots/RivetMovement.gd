extends RefCounted

const CLEARANCE := 96.0
var destination := 0.0

func approach(robot, x: float, reach: float, in_range := false) -> void:
	var facing := 1.0 if x >= robot.global_position.x else -1.0
	if is_equal_approx(x, robot.global_position.x):
		facing = robot.artwork.transform.x.x
	if x - reach < robot.world_bounds.x + CLEARANCE:
		facing = -1.0
	elif x + reach > robot.world_bounds.y - CLEARANCE:
		facing = 1.0
	robot.artwork.transform = Transform2D(Vector2(facing, 0), Vector2.DOWN, Vector2.ZERO)
	destination = robot.global_position.x if in_range else x - facing * reach

func walk(robot, distance: float) -> bool:
	var x: float = robot.global_position.x
	var step := move_toward(x, destination, distance) - x
	if is_zero_approx(step):
		return false
	robot.global_position.x += step
	robot.artwork.walk(step * robot.artwork.transform.x.x)
	return true
