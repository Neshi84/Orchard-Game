extends RefCounted

const Fruit = preload("res://scripts/Fruit.gd")
const WALK_SPEED := 195.0
const SEARCH_INTERVAL := 0.25
const STAND_OFF := 124.0
var _patrol := 1
var _shaker := false
var _bucket := false
var robot
var action := "Picking"

func _init(owner_robot) -> void:
	robot = owner_robot
	_shaker = "shake" in robot.capabilities()
	_bucket = "catch" in robot.capabilities()
	if _shaker:
		action = "Shaking"

func accepts(fruit: Fruit) -> bool:
	return fruit.state == Fruit.State.RIPE

func reserves(fruit: Fruit) -> bool:
	if _shaker and is_instance_valid(robot._target):
		return accepts(fruit) and robot._target.get_parent() == fruit.get_parent()
	return robot._target == fruit

func valid(fruit: Fruit) -> bool:
	return accepts(fruit) and robot.covers_tree.call(fruit.get_parent()) \
		and (robot.selected_fruit == &"" or fruit.fruit_kind == robot.selected_fruit) \
		and robot.has_room.call(fruit.fruit_kind)

func burst(_delta: float) -> bool:
	return false

func seek() -> Fruit:
	var fruit := _next_fruit()
	if fruit:
		var x: float = fruit.get_parent().global_position.x if _shaker else fruit.global_position.x
		robot.motion.approach(robot, x, STAND_OFF)
	return fruit

func _next_fruit() -> Fruit:
	# The shared array stays sorted when the player plants new trees.
	var start: int = robot.trees.find(robot._last_tree)
	if start == -1:
		_patrol = 1
	for direction in [_patrol, -_patrol]:
		var end: int = robot.trees.size() if direction > 0 else -1
		for i in range(start + direction, end, direction):
			var fruit := _ripe_fruit(robot.trees[i])
			if fruit:
				_patrol = direction
				return fruit
	return _ripe_fruit(robot._last_tree) if start >= 0 else null

func _ripe_fruit(tree) -> Fruit:
	for fruit: Fruit in tree.active_fruits:
		if valid(fruit) and (not robot.claimed.is_valid() or not robot.claimed.call(fruit)):
			return fruit
	return null

func execute(target: Fruit) -> void:
	var art = robot.artwork
	if _shaker:
		var tree := target.get_parent()
		await art.clamp_trunk(Vector2(tree.global_position.x, robot.global_position.y - 96))
		if robot.task == self and is_instance_valid(tree):
			var crop := _ripe_crop(tree)
			if not crop.is_empty():
				tree.rattle(art.rate)
				robot.tool_action.emit(&"shake", tree.global_position)
				if _bucket:
					# Reserve the extra catches together before any fruit detaches.
					var limit: int = 1 + robot.hopper.reserve(robot.crew_id, crop.size() - 1)
					var caught := crop.slice(0, limit).filter(func(fruit): return fruit.try_pick())
					for fruit in crop.slice(limit):
						fruit.shake_loose()
					robot.holding = true
					await art.shake_trunk(caught)
					for fruit in caught:
						robot.take_fruit(fruit)
					robot.holding = false
				else:
					for fruit in crop:
						fruit.shake_loose()
					await art.shake_trunk([])
		await art.fold_bucket()
		return

	await art.reach_for(target.global_position)
	# A wrist swap during the reach cancels the pick. Already-held fruit
	# finishes its pickup before the next job starts.
	if robot.task == self and is_instance_valid(target) and valid(target) and target.try_pick():
		robot.tool_action.emit(&"pluck", target.global_position)
		robot.holding = true
		await art.stow(target)
		robot.take_fruit(target)
		robot.holding = false
		if not _bucket:
			await art.raise_hand()
	else:
		await art.miss()

func _ripe_crop(tree: Node2D) -> Array[Fruit]:
	var crop: Array[Fruit] = []
	for fruit: Fruit in tree.active_fruits:
		if valid(fruit) and (not robot.claimed.is_valid() or not robot.claimed.call(fruit)):
			crop.append(fruit)
	return crop
