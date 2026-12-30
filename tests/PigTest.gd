extends SceneTree

## Run with godot --headless --fixed-fps 60 --path . --script tests/PigTest.gd
const Pig = preload("res://scripts/Pig.gd")
const Fruit = preload("res://scripts/Fruit.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var game = preload("res://scenes/Game.tscn").instantiate()
	game.workshop.path = ""
	root.add_child(game)
	game.order_picker.cards[0].action.pressed.emit()
	for timer in [game.squirrel_peek_timer, game.pig_visit_timer, game.fox_visit_timer, game.hedgehog_visit_timer]:
		timer.stop()
	for tree in game.trees:
		tree.max_fruits = 0
	for robot in game._helpers:
		robot.set_physics_process(false)

	game._camera.pan_to(960)
	await process_frame
	var draws := [0]
	game.pig.draw.connect(func(): draws[0] += 1)
	var elapsed: float = game.pig._elapsed
	for i in 4:
		await process_frame
	assert(draws[0] == 0 and game.pig._elapsed > elapsed)
	game._camera.pan_to(game.pig.global_position.x)
	for i in 3:
		await process_frame
	assert(draws[0] > 0)
	game._camera.pan_to(960)
	var success: bool = await _test_visit(game)
	game.queue_free()
	await process_frame
	OS.delay_msec(100)
	if success:
		print("Pig and fertilizer tests passed")
	quit(0 if success else 1)

func _test_visit(game) -> bool:
	var pig: Pig = game.pig
	var sty = game.pigsty
	var tree = game.trees.front()
	var fertilizer = game.get_node("UI/Fertilizer")
	game._on_pig_visit_timeout()
	assert(pig.state == Pig.State.SLEEP and not game.pig_visit_timer.is_stopped())

	# Keep all the food within easy reach, and make the first fruit rotten.
	for i in 9:
		tree.drop_fruit(Vector2(50 + 35 * i, 850))
		var fruit: Fruit = tree.active_fruits.back()
		fruit.fresh_duration = 35.0
		fruit.rotten_duration = 35.0
	for i in 25:
		await process_frame
	var rotten: Fruit = tree.active_fruits.front()
	rotten._turn_rotten()
	var napped := false
	var jumped := false
	for i in 2400:
		await process_frame
		if pig.state == Pig.State.NAP:
			napped = true
			assert(pig.eaten == pig.appetite and pig.eaten >= 5 and pig.eaten <= 8)
			assert(is_equal_approx(pig.global_position.x, tree.global_position.x))
		if pig.state == Pig.State.JUMP:
			jumped = true
		if jumped and pig.state == Pig.State.SLEEP:
			break
	assert(napped and jumped and not is_instance_valid(rotten))
	assert(sty.waiting == 1 and sty.bag.visible and not game.pig_visit_timer.is_stopped())
	sty.bag.pressed.emit()
	assert(fertilizer.inventory == 1 and not sty.bag.visible)
	fertilizer._finish()
	assert(fertilizer.inventory == 1)
	fertilizer._use_or_find()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = tree.get_global_transform_with_canvas().origin
	fertilizer._gui_input(click)
	assert(fertilizer.inventory == 0 and not tree.fertilize())
	tree._until_fruit = 10.0
	tree._process(1.0)
	assert(tree._until_fruit == 8.0)
	tree._process(tree.BOOST_SECONDS - 1.0)
	assert(tree.fertilizer_left == 0.0)
	tree._until_fruit = 10.0
	tree._process(1.0)
	return tree._until_fruit == 9.0
