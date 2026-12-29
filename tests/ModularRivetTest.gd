extends SceneTree

## godot --headless --fixed-fps 60 --path . --script tests/ModularRivetTest.gd
const GAME = preload("res://scenes/Game.tscn")
const Crew = preload("res://scripts/OrchardCrew.gd")
const Fruit = preload("res://scripts/Fruit.gd")
const Catalog = preload("res://scripts/assembly/RobotCatalog.gd")
const Progress = preload("res://scripts/assembly/WorkshopProgress.gd")
var game
var path: String

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	_start()
	var ok := await _stock_arms()
	game.queue_free()
	await process_frame
	var temp := FileAccess.create_temp(FileAccess.WRITE, "modular-rivet", "cfg", true)
	path = temp.get_path_absolute()
	temp.close()
	ok = ok and _migrate_tools() and _migrate()
	_start()
	ok = ok and _swap() and await _harvest()
	game.queue_free()
	await process_frame
	_start()
	ok = ok and _check_restored()
	game.queue_free()
	await process_frame
	OS.delay_msec(90)
	DirAccess.remove_absolute(path)
	if ok:
		print("Modular Rivet Kettle arms, bucket, migration, claw transfer, interrupted reach and reload passed")
	quit(0 if ok else 1)

func _stock_arms() -> bool:
	var robot = game.robot_helper
	var art = robot.artwork
	var gear = game.crew.gear
	var store = game.workshop.inventory
	var tree = game.trees[0]
	for starter in game._helpers:
		assert(starter.artwork.arms.left.visible and starter.artwork.arms.right.visible)
		assert(not starter.artwork.has_bucket and starter.offhand == "" and starter.attachment == "")
	game.gold = 0
	assert(store.spares.claw == 0 and store.spares.bucket == 0)
	assert(not gear.toggle(game, robot, "bucket") and not gear.toggle(game, robot, "claw"))
	game.crew.assign(robot, Crew.APPLE, 2)
	robot.position.x = tree.position.x + 124
	var received := []
	tree.fruit_collected.connect(func(fruit): received.append(fruit.global_position))
	for side in [-1, 1]:
		tree._spawn_fruit_at(Vector2(robot.position.x + 55 * side, 968), null,
			{"state": Fruit.State.FRESH_ON_GROUND, "angle": 0, "left": 15.0})
	for i in 6:
		await process_frame
	assert(is_equal_approx(robot.walk_speed, 170.0))
	assert(tree.active_fruits.filter(robot.reserves).size() == 1)
	assert(game._claimed_by_other(robot._target, game._helpers[1]))
	var lifts := {}
	for i in 155:
		await process_frame
		if art.working:
			# Both piston pivots should stay beyond the boiler's sides,
			# even at the deepest point of the reach and when mirrored.
			var edge: float = 49.0
			var left: Vector2 = art.to_local(art.arms.left.global_position) - art._body
			var right: Vector2 = art.to_local(art.arms.right.global_position) - art._body
			assert(left.x < -edge and right.x > edge)
			assert(art.arms.right.z_index < art.arms.left.z_index)
		if art.arms.held.visible:
			var t: float = art.arms.player.current_animation_position
			assert(t >= 0.38 and art.arms.held.get_parent() == art.arms.wrist)
			if t > 0.7 and t < 0.78:
				assert(art.arms.held.global_position.y < robot.position.y - 55)
				lifts[signf(art.transform.x.x)] = true
	assert(lifts.size() == 2 and received.size() == 2 and tree.active_fruits.is_empty())
	game.gold = 25
	# No tree claw is required for a shaker or a bucket.
	assert(gear.toggle(game, robot, "shaker") and game.gold == 10)
	assert(not gear.toggle(game, robot, "claw") and robot.attachment == "shaker")
	assert(gear.toggle(game, robot, "bucket") and game.gold == 0)
	assert(art.shaker and art.has_bucket and not art.arms.left.visible)
	game.bench.customize(robot)
	game.bench.customizer.actions.bucket.pressed.emit()
	game.bench.dismiss()
	assert(art.shaker and art.arms.left.visible and not art.has_bucket)
	assert(store.spares.bucket == 1 and gear.toggle(game, game._helpers[1], "bucket"))
	assert(game.hopper.stock.apple + game.barrels[0].current_amount == 2)
	# Without the catch bucket, shaking releases the fruit to the ground.
	var point = tree.spawn_points[0]
	point.set_meta("occupied", true)
	tree._spawn_fruit_at(point.global_position, point, {"state": Fruit.State.RIPE, "left": 14.0})
	for i in 160:
		await process_frame
		assert(art._extension == 0.0)
	assert(tree.get_fallen_fruits().size() == 1 and received.size() == 2)
	var saved = gear.snapshot()
	gear.restore(game._helpers, saved)
	assert(not art.has_bucket and game._helpers[1].artwork.has_bucket)
	return store.spares.bucket == 0 and not robot._busy

func _migrate_tools() -> bool:
	# A v3 picker could carry a shaker on top of its claw. Older shakers
	# included a bucket, but an intentionally empty left slot must stay empty.
	var old := ConfigFile.new()
	old.set_value("workshop", "version", 3)
	old.set_value("workshop", "parts", {"attachments": {"claw": 1, "bucket": 2}})
	old.set_value("orchard", "state", {"gear": {
		"profiles": {
			"Rivet 1": {"parts": ["shaker"], "attachment": "claw", "offhand": ""},
			"Rivet 2": {"parts": ["shaker", "tracks"], "attachment": "claw"},
			"Rivet 3": {"parts": ["twin"], "attachment": "claw", "offhand": "bucket"}
		},
		"spares": {"vacuum": 2}
	}})
	assert(old.save(path) == OK)
	for i in 2:
		var progress := Progress.new()
		progress.path = path
		progress.restore()
		assert(progress.orchard.hopper == {"level": 1, "stock": {}, "cargo": {}})
		var profiles: Dictionary = progress.orchard.gear.profiles
		assert(profiles["Rivet 1"].parts == ["shaker"])
		assert(profiles["Rivet 2"].parts == ["shaker", "tracks", "bucket"])
		assert(profiles["Rivet 3"].parts == ["twin", "claw", "bucket"])
		var spares := progress.inventory.spares
		assert(spares.claw == 3 and spares.bucket == 2 and spares.vacuum == 2)
		assert(progress.save())
	return true

func _migrate() -> bool:
	var old := ConfigFile.new()
	old.set_value("workshop", "version", 1)
	old.set_value("workshop", "built", {"kettle": 1, "rivet": 1})
	old.set_value("workshop", "blueprint", "kettle")
	old.set_value("workshop", "parts", {
		"mounted": ["kettle/head", "rivet/head"],
		"cells": ["kettle/body", "rivet/body", ""], "fresh": ["kettle/body"]})
	assert(old.save(path) == OK)
	var progress := Progress.new()
	progress.path = path
	progress.restore()
	var store := progress.inventory
	assert(progress.assembly.built == {"rivet": 2} and progress.blueprint == "rivet")
	assert(store.mounted.has("rivet/head") and store.cells.count("rivet/head") == 1)
	assert(store.cells.count("rivet/body") == 2 and store.fresh.has("rivet/body"))
	assert(store.store("rivet/head", 3, 2) and store.mounted.has("rivet/head"))
	assert(store.install("rivet/body", "rivet/body", 1) and store.cells[0] == "rivet/body")
	for id in Catalog.parts("rivet"):
		if not store.owns(id):
			assert(store.receive(id) and store.install(id, id))
	assert(progress.assembly.assemble("rivet"))
	assert(store.owns("rivet/head") and store.owns("rivet/body"))
	return progress.save()

func _start() -> void:
	game = GAME.instantiate()
	game.workshop.path = path
	root.add_child(game)
	for timer in [game.squirrel_peek_timer, game.pig_visit_timer, game.fox_visit_timer, game.hedgehog_visit_timer]:
		timer.stop()
	for tree in game.trees:
		tree.max_fruits = 0
	if not game.current_order:
		game.order_picker.cards[0].action.pressed.emit()
	for robot in game._helpers:
		robot.set_physics_process(robot == game.robot_helper)

func _swap() -> bool:
	var robots = game._helpers
	var gear = game.crew.gear
	var store = game.workshop.inventory
	assert(robots.size() == 5)
	for i in robots.size():
		assert(robots[i].get_meta("model") == "rivet")
		assert(robots[i].attachment == ("claw" if i in [1, 3] else ""))
	game.gold = 14
	assert(not gear.toggle(game, robots[0], "claw") and not gear.toggle(game, robots[0], "unknown"))
	assert(robots[4].artwork.arms.right.visible and not robots[3].artwork.arms.right.visible)
	game.gold = 30
	assert(gear.toggle(game, robots[1], "shaker") and store.spares.claw == 1)
	assert(gear.toggle(game, robots[0], "vacuum") and game.gold == 0)
	game.bench.customize(robots[1])
	var page = game.bench.customizer
	page.actions.claw.mouse_entered.emit()
	assert(page.preview.portrait.artwork.fitting and robots[1].artwork.shaker)
	page.actions.shaker.pressed.emit()
	assert(not robots[1].artwork.fitting and store.spares.claw == 1)
	assert(gear.spares.shaker == 1 and not robots[1].artwork.shaker)
	page._cycle(-1)
	page.actions.claw.mouse_entered.emit()
	assert(page.preview.portrait.artwork.fitting and not robots[0].artwork.fitting)
	assert(robots[0].artwork.vacuum.visible and not page.preview.portrait.artwork.vacuum.visible)
	assert(not robots[0].artwork.arms.right.visible)
	page.actions.claw.pressed.emit()
	assert(robots[0].artwork.fitting and store.spares.claw == 0)
	assert(gear.spares.vacuum == 1 and not robots[0].artwork.vacuum.visible)
	assert(not gear.toggle(game, robots[2], "claw"))
	page.actions.claw.pressed.emit()
	game.bench.dismiss()
	return robots[0].artwork.arms.right.visible and not robots[0].artwork.fitting and store.spares.claw == 1

func _harvest() -> bool:
	var robot = game.robot_helper
	var gear = game.crew.gear
	game.crew.assign(robot, Crew.APPLE, 2)
	var tree = game.trees[0]
	var accepted := [0]
	robot.accept_pickup = func(_kind, _art):
		accepted[0] += 1
		return true
	var point = tree.spawn_points[0]
	point.set_meta("occupied", true)
	tree._spawn_fruit_at(point.global_position, point, {"state": Fruit.State.RIPE, "left": 24.0})
	var fruit = tree.active_fruits[0]
	robot.position.x = fruit.global_position.x - 124.0
	for i in 22:
		await process_frame
	assert(not robot._target and not robot.task.accepts(fruit))
	assert(gear.toggle(game, robot, "claw"))
	for i in 12:
		await process_frame
	assert(robot._busy and robot.reserves(fruit) and robot.task.accepts(fruit))
	assert(gear.toggle(game, robot, "claw") and not robot.reserves(fruit))
	for i in 125:
		await process_frame
	assert(fruit.state == Fruit.State.RIPE and accepted[0] == 0 and not robot._busy)
	tree.drop_fruit(Vector2(robot.position.x + 78, 930))
	var gripped := false
	for i in 120:
		await process_frame
		var art = robot.artwork
		if art.arms.held.visible:
			gripped = true
			assert(art.arms.right.visible and art.arms.player.current_animation == &"pickup")
	assert(gripped and accepted[0] == 1 and fruit.state == Fruit.State.RIPE)
	assert(gear.toggle(game, robot, "claw"))
	for i in 225:
		await process_frame
	assert(accepted[0] == 2 and tree.active_fruits.is_empty())
	assert(game.workshop.inventory.receive("attachment/claw"))
	return game.workshop.save()

func _check_restored() -> bool:
	var store = game.workshop.inventory
	assert(game._helpers.size() == 5)
	assert(game._helpers[0].attachment == "claw" and game._helpers[0].artwork.fitting)
	assert(game._helpers[1].attachment == "" and not game._helpers[1].artwork.fitting)
	assert(game._helpers[3].attachment == "claw" and game._helpers[4].attachment == "")
	assert(game.crew.gear.spares.shaker == 1 and game.crew.gear.spares.vacuum == 1)
	assert(store.spares.claw == 1 and store.fresh.has("attachment/claw"))
	assert(not store.receive("attachment/claw"))
	assert(game.crew.gear.toggle(game, game._helpers[4], "claw"))
	return store.spares.claw == 0 and not store.fresh.has("attachment/claw")
