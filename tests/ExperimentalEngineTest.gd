extends SceneTree

## godot --headless --fixed-fps 60 --path . --script tests/ExperimentalEngineTest.gd
const Crew = preload("res://scripts/OrchardCrew.gd")
const Fruit = preload("res://scripts/Fruit.gd")
var game
var collector
var rivet

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	game = preload("res://scenes/Game.tscn").instantiate()
	game.workshop.path = ""
	root.add_child(game)
	game.order_picker.cards[0].action.pressed.emit()
	for timer in [game.squirrel_peek_timer, game.pig_visit_timer, game.fox_visit_timer, game.hedgehog_visit_timer]:
		timer.stop()
	for tree in game.trees:
		tree.max_fruits = 0
	collector = game.robot_helper
	rivet = game.get_node("Rivet")
	game.gold = 15
	assert(game.crew.gear.toggle(game, rivet, "claw"))
	game.crew.assign(collector, Crew.APPLE, 2)
	game.crew.assign(rivet, Crew.APPLE, 2)
	var ok := _test_engines() and await _test_sweep() and await _test_travel()
	game.queue_free()
	await process_frame
	OS.delay_msec(100)
	if ok:
		print("Experimental engine, vacuum burst and burst travel tests passed")
	quit(0 if ok else 1)

func _test_engines() -> bool:
	var gear = game.crew.gear
	game.gold = 20
	assert(gear.toggle(game, collector, "twin"))
	assert(not gear.toggle(game, collector, "experimental"))
	assert(gear.profile(collector).parts == ["twin"])
	game.gold = 55
	game.crew_panel.open(collector)
	game.crew_panel._customize()
	var page = game.bench.customizer
	page.actions.experimental.mouse_entered.emit()
	assert(page.preview.portrait.artwork.boost.enabled and not collector.artwork.boost.enabled)
	page.actions.experimental.pressed.emit()
	page.actions.vacuum.pressed.emit()
	game.bench.dismiss()
	assert(game.gold == 20 and gear.spares.twin == 1)
	assert(gear.toggle(game, rivet, "twin"))
	assert(gear.toggle(game, rivet, "experimental"))
	assert(game.gold == 0 and gear.spares.twin == 1)
	var saved = gear.snapshot()
	var drawer = gear.inventory.snapshot()
	assert(gear.toggle(game, rivet, "twin") and not rivet.artwork.boost.enabled)
	gear.inventory.restore(drawer)
	gear.restore(game._helpers, saved)
	assert(gear.profile(rivet).parts == ["claw", "experimental"] and rivet.artwork.boost.enabled)
	var boost = collector.artwork.boost
	assert(boost.waiting >= 3 and boost.waiting <= 7)
	boost.tick(9.0, false)
	return not boost.active and boost.waiting == 0.0 and gear.spares.twin == 1

func _test_sweep() -> bool:
	var tree = game.trees[0]
	var accepted := [0]
	collector.accept_pickup = func(_kind, _art):
		accepted[0] += 1
		return true
	collector.position.x = 240
	collector.set_physics_process(false)
	for i in 11:
		tree.drop_fruit(Vector2(45 + i * 39, 930))
	game.trees[1].drop_fruit(Vector2(240, 930))
	tree.drop_fruit(Vector2(650, 930))
	for i in 24:
		await process_frame
	collector.set_physics_process(true)
	var art = collector.artwork
	for i in 90:
		await process_frame
		assert(art.vacuum.position == art._shoulder() and art.vacuum.transform.determinant() > 0)
		assert(art.engine.position.is_equal_approx(art._body + Vector2(-50,-116)))
	assert(art._surging and collector.task._burst_count == 10 and accepted[0] == 10)
	assert(tree.active_fruits.size() == 2 and game.trees[1].active_fruits.size() == 1)
	assert(tree.active_fruits.back().is_on_ground())
	for i in 20:
		await process_frame
	assert(not art._surging and art.boost.speed == 1.0)
	assert(art.boost.waiting >= 7.9 and art.boost.waiting <= 15.0)
	return accepted[0] == 10 and art.claw == art.REST

func _test_travel() -> bool:
	# The last loose apple can be in reach as the burst stops. Finish that
	# ordinary sweep before repositioning the robot for the travel test.
	for frame in 70:
		if not collector._busy:
			break
		await process_frame
	assert(not collector._busy)
	var tree = game.trees[0]
	var point = tree.spawn_points[0]
	point.set_meta("occupied", true)
	tree._spawn_fruit_at(point.global_position, point, {"state": Fruit.State.RIPE, "left": 12.0})
	collector.position.x = -1100
	rivet.position.x = -840
	assert(game.crew.gear.toggle(game, collector, "vacuum"))
	for robot in [collector, rivet]:
		robot.artwork.boost.waiting = 0.0
	collector._search_in = 0.0
	rivet._search_in = 0.0
	for i in 35:
		await process_frame
	assert(collector.artwork._surging and rivet.artwork.claw != rivet.artwork.REST)
	var kx: float = collector.position.x
	var rx: float = rivet.position.x
	for i in 10:
		await process_frame
	assert(is_equal_approx(collector.position.x - kx, 0.5 * collector.walk_speed))
	assert(is_equal_approx(rivet.position.x - rx, 0.5 * rivet.walk_speed))
	assert(game.crew.gear.toggle(game, collector, "twin"))
	await process_frame
	assert(not collector.artwork._surging and collector.artwork.boost.speed == 1.0)
	for i in 75:
		await process_frame
	return not rivet.artwork.boost.active and rivet.artwork.claw == rivet.artwork.REST
