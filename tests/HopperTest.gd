extends SceneTree

## Real pickups, save boundaries and automatic resumption with no player save.
const GAME = preload("res://scenes/Game.tscn")
const Fruit = preload("res://scripts/Fruit.gd")
const Barrel = preload("res://scripts/Barrel.gd")
const Crew = preload("res://scripts/OrchardCrew.gd")
var game
var hopper


func _initialize() -> void:
	_run.call_deferred()


func _start(path := "") -> void:
	game = GAME.instantiate()
	game.workshop.path = path
	root.add_child(game)
	hopper = game.hopper
	game.pip.set_process(false)
	for timer in [game.pig_visit_timer, game.fox_visit_timer, game.squirrel_peek_timer, game.hedgehog_visit_timer]:
		timer.stop()
	for tree in game.trees:
		tree.max_fruits = 0
	if not game.current_order:
		game.order_picker.cards[0].action.pressed.emit()


func _stop() -> void:
	game.workshop.path = ""
	game.queue_free()
	await process_frame


func _ground(kind: StringName, x: float) -> void:
	var state := {"state": Fruit.State.FRESH_ON_GROUND, "left": 35.0, "angle": 0.0}
	game.varieties[kind]._spawn_fruit_at(Vector2(x, 968), null, state)


func _full_rack() -> void:
	for barrel in game.barrels:
		barrel.restore({"amount": 5, "kind": &"apple", "state": Barrel.State.READY})


func _seed_load(kind: StringName, count: int) -> void:
	assert(hopper.reserve("fixture", count) == count)
	for i in count:
		assert(hopper.accept_pickup(kind, null, "fixture"))


func _conservation() -> Dictionary:
	var counts: Dictionary = hopper.stock.duplicate()
	for tree in game.trees:
		for fruit in tree.active_fruits:
			counts[fruit.fruit_kind] += 1
	for barrel in game.barrels:
		if barrel.current_amount:
			counts[barrel._batch_fruit_kind] += barrel.current_amount
	return counts


func _direct_pickups(path: String) -> bool:
	_start()
	# A random quick sale might instead prioritize a plum or pear on resumption.
	game.current_order = OrchardOrder.new("Market", {&"apple": 3}, 0)
	_full_rack()
	_seed_load(&"apple", 8)
	for i in 2:
		var robot = game._helpers[i]
		robot.position.x = 400
		game.crew.assign(robot, Crew.PLUM + i, 0)
	_ground(&"plum", 455)
	_ground(&"pear", 455)
	var initial := _conservation()
	for frame in 60:
		await process_frame
		if hopper.stored == 10:
			break
	# Both slots must become stock on contact while the claws are still lifting.
	assert(game._helpers.all(func(r): return r._busy and is_equal_approx(r.position.x, 400.0)))
	assert(hopper.blocked and hopper.reserved == 0 and hopper.stored == 10)
	assert(hopper.stock.plum == 1 and hopper.stock.pear == 1 and _conservation() == initial)
	game._helpers[0].configure(["vacuum"], Color.TRANSPARENT)
	game.workshop.path = path
	assert(game.workshop.save())
	await _stop()
	_start(path)
	assert(_conservation() == initial and hopper.free_slots == 0)
	assert(hopper.reserved == 0 and hopper.stored == 10)
	_ground(&"plum", 455)
	for frame in 35:
		await process_frame
	assert(game._helpers[0]._target == null and game.varieties.plum.active_fruits.size() == 1)
	assert(game._helpers[0].get_node("TaskBadge/Status").text == "Waiting for hopper capacity")
	assert(game.barrels[0].take_ready_batch() == 5)
	initial.apple -= 5
	initial.plum += 1
	assert(not hopper.clock.is_stopped())
	for frame in 200:
		await process_frame
		if hopper.stock.plum == 2:
			break
	assert(game.barrels[0]._batch_fruit_kind == &"apple" and game.barrels[0].current_amount > 0)
	assert(game.varieties.plum.active_fruits.is_empty() and hopper.stock.plum == 2)
	assert(_conservation() == initial)
	await _stop()
	return true


func _fractional_arrivals() -> bool:
	_start()
	_full_rack()
	var robot = game.robot_helper
	game._helpers[1].set_physics_process(false)
	for parts in [[], ["vacuum"]]:
		robot.configure(parts, Color.TRANSPARENT)
		robot.position.x = 550.0
		# The fruit fits in a Vector2, but adding either tool's reach puts
		# the destination halfway between two representable positions.
		_ground(&"apple", 246.03126525878906)
		var before: int = hopper.stored
		for frame in 190:
			await physics_frame
			if hopper.stored > before and not robot._busy:
				break
		assert(hopper.stored == before + 1 and hopper.reserved == 0)
		assert(game.varieties.apple.active_fruits.is_empty())
	await _stop()
	return true


func _expired_target(with_replacement: bool) -> bool:
	_start()
	_full_rack()
	_seed_load(&"apple", 9)
	var robot = game.robot_helper
	game._helpers[1].set_physics_process(false)
	robot.position.x = 550.0
	var tree = game.varieties.apple
	var state := {"state": Fruit.State.ROTTEN, "angle": 0.0, "left": 0.15}
	tree._spawn_fruit_at(Vector2(340, 968), null, state)
	var expiring = tree.active_fruits.back()
	if with_replacement:
		_ground(&"apple", 181.0)
	var openings := [0]
	hopper.space_opened.connect(func(): openings[0] += 1)
	for frame in 3:
		await physics_frame
	assert(robot._target == expiring and hopper.free_slots == 0)
	for frame in 20:
		await physics_frame
		if not is_instance_valid(expiring):
			break
	assert(not is_instance_valid(expiring))
	# Give the robot exactly one physics tick to release the last slot and search again.
	await physics_frame
	assert(openings[0] == 1 and hopper.stored == 9)
	if with_replacement:
		assert(robot._target == tree.active_fruits[0] and hopper.has_claim(robot.crew_id))
	else:
		assert(typeof(robot._target) == TYPE_NIL and hopper.free_slots == 1)
	await _stop()
	return true


func _interruptions() -> bool:
	_start()
	var robot = game.robot_helper
	game._helpers[1].set_physics_process(false)
	game.crew.assign(robot, Crew.APPLE, 0)
	_ground(&"apple", 120)
	for frame in 4:
		await process_frame
	assert(hopper.reserved == 1 and robot._target)
	robot.configure(["claw"], Color.TRANSPARENT)
	assert(hopper.reserved == 0 and not robot._target)
	robot.configure([], Color.TRANSPARENT)
	for frame in 4:
		await process_frame
	assert(hopper.reserved == 1)
	game.varieties.apple.active_fruits[0]._get_collected()
	for frame in 2:
		await process_frame
	assert(hopper.reserved == 0 and game.barrels[0].current_amount == 1)
	# A workshop request cannot take raw pears or bypass a blocked rack.
	for barrel in game.barrels:
		barrel.add_fruit(&"apple", null)
	_seed_load(&"pear", 2)
	assert(hopper.blocked)
	var special = game.workshop.special
	for i in special.threshold:
		special.regular_shipped()
	game._show_special()
	assert(not game._route_fruit(&"pear", null))
	for frame in 66:
		await process_frame
	assert(hopper.stock.pear == 2 and game.bottle_counts.pear == 0)
	assert(game.special_scroll.action.disabled)
	assert(hopper.blocked and hopper.clock.is_stopped())
	await _stop()
	return true


func _upgrades(path: String) -> bool:
	_start()
	for robot in game._helpers:
		robot.set_physics_process(false)
	game._camera.pan_to(960)
	await process_frame
	var panel = game.hopper_panel
	var inspect = hopper.get_node("Inspect")
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = inspect.get_global_transform_with_canvas() * (inspect.size / 2.0)
		root.push_input(click, true)
	assert(panel.visible and paused and panel._upgrade.disabled)
	assert(panel._follow.button_pressed and hopper.following)
	panel._follow.button_pressed = false
	assert(not hopper.following and panel._priority.text.contains("takes turns"))
	assert(not hopper.upgrade() and hopper.level == 1)
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape, true)
	assert(not paused and not panel.visible and not game.get_node("UI/PauseMenu").visible)
	game.gold = 65
	_seed_load(&"apple", 5)
	_seed_load(&"pear", 5)
	panel.open()
	assert(not panel._upgrade.disabled and panel._status.text == "Storage full")
	assert(not panel._follow.button_pressed)
	for i in 3:
		panel._upgrade.pressed.emit()
		assert(hopper.capacity == [15, 20, 30][i] and hopper.rate == [1.5, 2.0, 4.0][i])
		assert(hopper.stored == 10 and game.gold == [55, 35, 0][i])
	assert(not panel._upgrade.visible and not hopper.upgrade())
	panel.dismiss()
	game.workshop.path = path
	assert(game.workshop.save())
	await _stop()
	_start(path)
	assert(hopper.level == 4 and hopper.stock.pear == 5 and game.gold == 0)
	assert(not hopper.following)
	for i in 35:
		await process_frame
	assert(hopper.stored == 8 and hopper.stock.pear == 4 and hopper.stock.apple == 4)
	assert(game.barrels[0]._batch_fruit_kind == &"apple" and game.barrels[1]._batch_fruit_kind == &"pear")
	for i in 140:
		await process_frame
	assert(hopper.stored == 0 and hopper.clock.is_stopped() and not hopper.get_node("Artwork").is_processing())
	assert(game.barrels[0].current_amount == 5 and game.barrels[1].current_amount == 5)
	await _stop()
	var old := ConfigFile.new()
	assert(old.load(path) == OK)
	old.set_value("workshop", "version", 4)
	var world: Dictionary = old.get_value("orchard", "state")
	world.erase("hopper")
	world.follow = true
	world.jobs["Rivet 1"] = {"mode": 0, "area": 2}
	world.jobs["Rivet 2"] = {"mode": Crew.PEAR, "area": 1}
	old.set_value("orchard", "state", world)
	assert(old.save(path) == OK)
	_start(path)
	assert(hopper.level == 1 and hopper.stored == 0 and hopper.reserved == 0)
	assert(hopper.following and game.crew.jobs["Rivet 1"] == {"mode": Crew.FREE, "area": 2})
	assert(game.crew.jobs["Rivet 2"] == {"mode": Crew.PEAR, "area": 1})
	await _stop()
	return true


func _continuous_harvest_and_tools() -> bool:
	_start()
	_full_rack()
	var robot = game.robot_helper
	game._helpers[1].set_physics_process(false)
	game.crew.assign(robot, Crew.APPLE, 0)
	robot.position.x = 231
	# More than the former three-fruit trip limit. The robot is already in reach.
	for i in 4:
		_ground(&"apple", 176)
	for frame in 320:
		await process_frame
		assert(is_equal_approx(robot.position.x, 231.0))
		assert(hopper.stock.apple + game.varieties.apple.active_fruits.size() == 4)
		if hopper.stored == 4 and not robot._busy:
			break
	assert(hopper.stock.apple == 4 and hopper.reserved == 0 and not robot._busy)
	robot.configure(["vacuum"], Color.TRANSPARENT)
	for i in 3:
		_ground(&"apple", robot.position.x + 75 + i)
	for frame in 150:
		await process_frame
		if hopper.stored == 7:
			break
	assert(hopper.stock.apple == 7)
	_seed_load(&"plum", 1)
	robot.configure(["shaker", "bucket"], Color.TRANSPARENT)
	var tree = game.varieties.apple
	robot.position.x = tree.position.x + 124
	for point in tree.spawn_points.slice(0, 4):
		point.set_meta("occupied", true)
		tree._spawn_fruit_at(point.global_position, point, {"state": Fruit.State.RIPE, "left": 20.0})
	var before := _conservation()
	var switched := false
	for frame in 370:
		await process_frame
		if robot.holding and not switched:
			assert(hopper.reserved == 2)
			robot.configure([], Color.TRANSPARENT)
			assert(hopper.reserved == 2)
			switched = true
		if hopper.stored == 10:
			break
	assert(switched and hopper.stock.apple == 9 and hopper.stock.plum == 1)
	assert(tree.get_fallen_fruits().size() == 2 and hopper.reserved == 0)
	assert(_conservation() == before)
	await _stop()
	return true


func _save_in_claw(path: String) -> bool:
	_start()
	_full_rack()
	var robot = game.robot_helper
	game.crew.assign(robot, Crew.APPLE, 0)
	robot.configure(["claw"], Color.TRANSPARENT)
	var tree = game.varieties.apple
	var point = tree.spawn_points[0]
	robot.position.x = point.global_position.x - 124
	point.set_meta("occupied", true)
	tree._spawn_fruit_at(point.global_position, point, {"state": Fruit.State.RIPE, "left": 12.0})
	for i in 130:
		await process_frame
		if robot.holding:
			break
	assert(robot.holding and hopper.reserved == 1 and tree.active_fruits.size() == 1)
	game.workshop.path = path
	assert(game.workshop.save() and game.Progress.can_continue(path))
	await _stop()
	_start(path)
	assert(game.varieties.apple.active_fruits.is_empty())
	assert(hopper.stored == 1 and hopper.stock.apple == 1 and hopper.reserved == 0)
	for frame in 45:
		await process_frame
	assert(hopper.stored == 1 and game.robot_helper._target == null)
	await _stop()
	return true


func _crowded(count: int) -> bool:
	_start()
	_full_rack()
	for i in count - 2:
		game._spawn_helper("rivet")
	game.hopper.set_follow(false)
	for i in count:
		game._helpers[i].position.x = 335 + i * 9
		_ground(&"apple", 390 + i * 9)
	var before := _conservation()
	for frame in 330:
		await process_frame
		assert(hopper.free_slots >= 0)
		if hopper.stored == mini(count, hopper.capacity):
			break
	assert(hopper.stored == mini(count, hopper.capacity) and hopper.reserved == 0)
	assert(_conservation() == before)
	await _stop()
	return true


func _run() -> void:
	var file := FileAccess.create_temp(FileAccess.WRITE, "orchard-hopper", "cfg", true)
	var path := file.get_path_absolute()
	file.close()
	var ok := await _direct_pickups(path) and await _interruptions()
	ok = ok and await _fractional_arrivals()
	ok = ok and await _expired_target(false) and await _expired_target(true)
	ok = ok and await _upgrades(path)
	ok = ok and await _continuous_harvest_and_tools()
	ok = ok and await _save_in_claw(path)
	for count in [8, 24]:
		ok = ok and await _crowded(count)
	if is_instance_valid(game):
		await _stop()
	DirAccess.remove_absolute(path)
	OS.delay_msec(90)
	await process_frame
	if ok:
		print("Direct hopper pickup, resumption, conservation, interruption and save tests passed")
	quit(0 if ok else 1)
