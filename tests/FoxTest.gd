extends SceneTree

## Run with godot --headless --fixed-fps 60 --path . --script tests/FoxTest.gd
const Fox = preload("res://scripts/Fox.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var game = preload("res://scenes/Game.tscn").instantiate()
	game.workshop.path = ""
	root.add_child(game)
	game.order_picker.cards[0].action.pressed.emit()
	for timer in [game.squirrel_peek_timer, game.pig_visit_timer, game.hedgehog_visit_timer]:
		timer.stop()
	for tree in game.trees:
		tree.max_fruits = 0
	for robot in game._helpers:
		robot.set_physics_process(false)

	var den_x: float = game.fox_den.global_position.x
	assert(den_x > game.pigsty.global_position.x and den_x < game.hedgehog_home.global_position.x)
	game.gold = game.sapling_cost
	assert(game.planting_error(den_x + 150) == "Too close to the fox den")
	assert(game.planting_error(-760).is_empty() and game.planting_error(3100).is_empty())
	assert(game.planting_error(3585) == "Too close to the warehouse")
	var success: bool = await _hunt(game, false) and await _hunt(game, true)
	game._camera.pan_to(960)
	game.fox_den.lanterns = 3
	await process_frame
	var draws := [0]
	game.fox_den.draw.connect(func(): draws[0] += 1)
	var clock: float = game.fox_den._time
	for i in 4:
		await process_frame
	assert(draws[0] == 0 and game.fox_den._time > clock)
	game._camera.pan_to(den_x)
	for i in 3:
		await process_frame
	assert(draws[0] > 0)
	game.queue_free()
	await process_frame
	OS.delay_msec(100)
	if success:
		print("Fox animation and interrupted hunt tests passed")
	quit(0 if success else 1)

func _hunt(game, interrupt: bool) -> bool:
	game.fox_visit_timer.stop()
	game._fox_trips.assign(["hunt"])
	game._on_fox_visit_timeout()
	var fox: Fox = get_first_node_in_group("fox")
	var den_x: float = game.fox_den.global_position.x
	assert(fox.global_position.x == den_x and fox.facing.transform.x.x > 0)
	var sat := false
	var stalked := false
	var pounced := false
	var dug := false
	var carried := false
	var slept := false
	var before: int = game.fox_den.stash.size()
	for frame in 2000:
		await process_frame
		if not game.fox_den.away:
			break
		assert(fox.global_position.x >= den_x)
		assert(fox.rest.visible != fox.visual.visible)
		if fox.rest.visible:
			assert(is_equal_approx(fox.global_position.x, den_x + Fox.DOOR_STEP))
			if fox.rest.material.get_shader_parameter("sleeping"):
				assert(fox.facing.transform.x.x < 0)
				slept = true
			else:
				assert(fox.facing.transform.x.x > 0)
				sat = true
		if fox.body.sneak > 0.0 and fox.body.crouch > 0.5 and fox.body.weight > 0.5:
			stalked = true
		if stalked and not pounced and fox.body.leap > 0.9:
			assert(fox.global_position.y < game.fox_den.global_position.y - 50)
			pounced = true
		if pounced and fox.body.dig > 0.9:
			dug = true
		if fox.coin.visible and fox._sprinting and fox.body.weight > 0.5:
			assert(fox.coin.position.distance_to(fox.body.mouth) < 12)
			carried = true
			if interrupt:
				fox._startle()
				assert(not fox.coin.visible and game.has_node("DroppedTreasure"))
	assert(sat and stalked and pounced and dug and carried)
	assert(slept == (not interrupt))
	assert(not game.fox_den.away and not game.fox_visit_timer.is_stopped())
	return game.fox_den.stash.size() == before + (0 if interrupt else 1)
