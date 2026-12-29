extends SceneTree

## godot --headless --fixed-fps 60 --path . --script tests/RobotGearTest.gd
const GAME = preload("res://scenes/Game.tscn")
const Crew = preload("res://scripts/OrchardCrew.gd")
const Fruit = preload("res://scripts/Fruit.gd")
var game

func _initialize() -> void:
	_run.call_deferred()

func _start(path: String) -> void:
	game = GAME.instantiate()
	game.workshop.path = path
	root.add_child(game)
	for timer in [game.squirrel_peek_timer, game.pig_visit_timer, game.fox_visit_timer, game.hedgehog_visit_timer]:
		timer.stop()
	for tree in game.trees:
		tree.max_fruits = 0
	if not game.current_order:
		game.order_picker.cards[0].action.pressed.emit()

func _run() -> void:
	var temp := FileAccess.create_temp(FileAccess.WRITE, "gear-test", "cfg", true)
	var path := temp.get_path_absolute()
	temp.close()
	var old := ConfigFile.new()
	old.set_value("workshop", "version", 2)
	old.set_value("workshop", "built", {"kettle": 1})
	assert(old.save(path) == OK)
	_start(path)
	var ok := await _test_heads() and _test_bench()
	game.bench.dismiss()
	assert(game.workshop.save())
	game.queue_free()
	await process_frame
	_start(path)
	ok = ok and _test_restore() and await _test_team() and await _test_bucket_overflow()
	game.queue_free()
	await process_frame
	# Let the audio mixer release the last collection sounds.
	OS.delay_msec(90)
	await process_frame
	DirAccess.remove_absolute(path)
	if ok:
		print("Robot customization, transfer, save and orchard teamwork tests passed")
	quit(0 if ok else 1)

func _test_heads() -> bool:
	var first = game.robot_helper
	var second = game.get_node("Rivet")
	var original_task = first.task
	var gold: int = game.gold
	assert(game.bench.customizer == null)
	game.bench.customize(first)
	var page = game.bench.customizer
	var portrait = page.preview.portrait.artwork
	# A save from before cosmetic heads were added keeps its original look.
	assert(first.artwork.head.style == "classic" and second.artwork.head.style == "classic")
	assert(page.head_buttons.size() == 7)
	for style in page.head_buttons:
		page.head_buttons[style].pressed.emit()
		await process_frame
		assert(first.artwork.head.style == style and portrait.head.style == style)
		assert(first.task == original_task and game.gold == gold)
		assert(second.artwork.head.style == "classic")
	page.head_buttons.clockwork.pressed.emit()
	for child in page.preview.get_children():
		if child is Button:
			assert(child in page.head_buttons.values())
	var start: float = portrait.head.phase
	var saved_phase: float = first.artwork.head.phase
	for i in 105:
		await process_frame
		assert(portrait.engine.position.is_equal_approx(portrait._body + Vector2(-50,-116)))
	assert(portrait.head.phase > start + 1.0)
	assert(first.artwork.head.phase == saved_phase and paused)
	page._cycle(1)
	page.head_buttons.vane.pressed.emit()
	page.actions.shaker.mouse_entered.emit()
	assert(page.preview.portrait.artwork.head.style == "vane")
	assert(second.artwork.head.style == "vane" and second.artwork.fitting)
	assert(not page.preview.portrait.is_physics_processing())
	var hidden_time: float = page.preview.portrait.artwork._time
	game.bench.dismiss()
	for i in 4:
		await process_frame
	assert(page.preview.portrait.artwork._time == hidden_time)
	game.bench.customize(second)
	assert(game.bench.customizer == page)
	var reopened: float = page.preview.portrait.artwork._time
	for i in 4:
		await process_frame
	assert(paused and page.preview.portrait.artwork._time > reopened)
	return first.artwork.head.style == "clockwork" and await _test_rename(page)

func _test_rename(page) -> bool:
	var id: String = page.selected.get_meta("crew_id")
	var writes := [0]
	var count := func(): writes[0] += 1
	game.workshop.saved.connect(count)
	for value in ["B", "Bo", "Bot"]:
		page.nickname.text_changed.emit(value)
		await process_frame
	assert(writes[0] == 0 and game.crew.gear.profile(page.selected).nickname == "Bot")
	for i in 24:
		await process_frame
	assert(writes[0] == 1 and game.workshop.orchard.gear.profiles[id].nickname == "Bot")
	# A checkpoint while typing also satisfies the pending rename.
	page.nickname.text_changed.emit("Bolt")
	assert(game.workshop.save())
	for i in 24:
		await process_frame
	assert(writes[0] == 2 and game.workshop.orchard.gear.profiles[id].nickname == "Bolt")
	page.nickname.text_changed.emit("Spark")
	page._cycle(1)
	await process_frame
	assert(writes[0] == 3 and game.workshop.orchard.gear.profiles[id].nickname == "Spark")
	page._cycle(-1)
	page.nickname.grab_focus()
	page.nickname.text_changed.emit("  Rusty  ")
	page.nickname.release_focus()
	await process_frame
	assert(writes[0] == 4 and game.workshop.orchard.gear.profiles[id].nickname == "Rusty")
	page.nickname.text_changed.emit("")
	game.bench.dismiss()
	await process_frame
	game.workshop.saved.disconnect(count)
	return writes[0] == 5 and game.workshop.orchard.gear.profiles[id].nickname == ""

func _test_bench() -> bool:
	var gear = game.crew.gear
	var first = game.robot_helper
	var second = game._helpers[2]
	var rivet = game.get_node("Rivet")
	game.bench.open()
	game.bench._custom_tab.pressed.emit()
	var page = game.bench.customizer
	assert(paused and page.is_visible_in_tree() and page.selected == first)
	assert(page.actions.tracks.disabled and not gear.toggle(game, first, "tracks"))
	page.actions.tracks.mouse_entered.emit()
	assert(page.preview.portrait.artwork.tracks.visible and not first.artwork.tracks.visible)
	page.actions.tracks.mouse_exited.emit()
	game.bench.dismiss()
	assert(not paused)
	game.gold = 100
	game.crew_panel.open(rivet)
	game.crew_panel._customize()
	assert(page.selected == rivet and page.actions.vacuum.is_visible_in_tree())
	for tool in ["shaker", "claw", "bucket"]:
		assert(page.actions[tool].is_visible_in_tree() and not page.actions[tool].disabled)
	assert(rivet.artwork.fitting and gear.price(rivet, "claw") == 0)
	page.actions.tracks.pressed.emit()
	assert(game.gold == 90 and rivet.artwork.tracks.visible)
	page.actions.tracks.pressed.emit()
	assert(not rivet.artwork.tracks.visible)
	page._cycle(-1)
	page.actions.tracks.pressed.emit()
	assert(game.gold == 90 and first.artwork.tracks.visible)
	page.actions.vacuum.pressed.emit()
	page.actions.twin.pressed.emit()
	page.swatches.Lagoon.pressed.emit()
	page.nickname.text_changed.emit("Puff")
	assert(gear.display_name(first) == "Puff" and gear.display_name(second) == "Rivet 3")
	assert(not second.artwork.tracks.visible)
	page._cycle(1)
	page.actions.bucket.mouse_entered.emit()
	assert(page.preview.portrait.artwork.has_bucket and not rivet.artwork.has_bucket)
	page.actions.bucket.pressed.emit()
	assert(rivet.offhand == "bucket" and rivet.attachment == "claw")
	for part in ["shaker", "twin", "tracks"]:
		page.actions[part].pressed.emit()
	assert(game.gold == 0 and gear.spares.claw == 1)
	assert(rivet.attachment == "shaker" and rivet.offhand == "bucket")
	page.actions.tracks.pressed.emit()
	return gear.spares.tracks == 1

func _test_restore() -> bool:
	var gear = game.crew.gear
	var k = game.robot_helper
	var r = game.get_node("Rivet")
	assert(gear.display_name(k) == "Puff" and gear.profile(k).paint == "Lagoon")
	assert(k.artwork.head.style == "clockwork" and r.artwork.head.style == "vane")
	assert(game._helpers[2].artwork.head.style == "classic")
	assert(k.artwork.tracks.visible and k.artwork.engine.visible and k.artwork.vacuum.visible)
	assert(gear.profile(game._helpers[2]).parts.is_empty())
	assert(r.artwork.has_bucket and r.artwork.shaker and r.artwork.engine.visible and not r.artwork.tracks.visible)
	assert(gear.toggle(game, r, "tracks") and game.gold == 0)
	return r.artwork.tracks.visible and gear.spares.tracks == 0

func _test_team() -> bool:
	var k = game.robot_helper
	var r = game.get_node("Rivet")
	var other = game._helpers[2]
	other.set_physics_process(false)
	var tree = game.trees[0]
	var crown = tree.get_node("Sprite2D")
	var rest: Transform2D = crown.transform
	game.crew.assign(k, Crew.APPLE, 2)
	game.crew.assign(r, Crew.APPLE, 2)
	game.crew.assign(other, Crew.APPLE, 2)
	k.position.x = 420
	r.position.x = -46
	for idx in [0, 5, 7]:
		var point = tree.spawn_points[idx]
		point.set_meta("occupied", true)
		tree._spawn_fruit_at(point.global_position, point, {"state": Fruit.State.RIPE, "left": 12.0})
		tree.active_fruits.back().ground_x_scatter = 0.0
	var shaken := false
	var collected := false
	var caught := []
	tree.fruit_collected.connect(func(fruit): caught.append(fruit.global_position))
	for frame in 220:
		await process_frame
		if frame == 3:
			assert(game._claimed_by_other(tree.active_fruits.back(), other))
		if not crown.transform.is_equal_approx(rest):
			shaken = true
		if tree.active_fruits.is_empty():
			assert(r.artwork.working and r.artwork._extension == 1.0)
			var bucket: Vector2 = r.artwork.to_global(r.artwork._basket)
			assert(is_equal_approx(bucket.x, tree.global_position.x))
			assert(caught.size() == 3)
			for at in caught:
				assert(absf(at.x - bucket.x) < 30.0 and at.y < bucket.y and at.y > bucket.y - 27)
			collected = true
			break
	assert(shaken and collected and r.artwork.tracks.travel > 0 and k.artwork.tracks.travel == 0)
	for frame in 50:
		await process_frame
	assert(crown.transform.is_equal_approx(rest) and r.artwork._extension == 0.0)
	for point in tree.spawn_points:
		assert(not point.has_meta("occupied"))
	# Refuse the next fruit after one accepted pickup and respect another helper's claim.
	var remaining := [1]
	k.accept_pickup = func(_kind, _art):
		if remaining[0] == 0:
			return false
		remaining[0] -= 1
		return true
	for i in 3:
		tree._spawn_fruit_at(Vector2(244 + 10*i, 968), null,
			{"state": Fruit.State.FRESH_ON_GROUND, "angle": 0.0, "left": 12.0})
	other._target = tree.active_fruits.back()
	var swept := false
	for frame in 100:
		await process_frame
		if k.artwork.working:
			assert(k.artwork.vacuum.visible and k.artwork.vacuum.position == k.artwork._shoulder())
			assert(is_equal_approx(k.artwork.rate, 1.3))
			swept = true
	assert(swept and k.artwork.tracks.travel > 0 and remaining[0] == 0)
	return tree.active_fruits.size() == 2 and other._target.is_on_ground()

func _test_bucket_overflow() -> bool:
	var robot = game.get_node("Rivet")
	var other = game._helpers[2]
	var tree = game.trees[0]
	game.robot_helper.set_physics_process(false)
	assert(game.crew.gear.toggle(game, game.robot_helper, "vacuum"))
	for fruit in tree.active_fruits.duplicate():
		fruit.eat()
	# Face left and leave one fruit reserved for another picker.
	robot.position.x = tree.position.x + 190
	var gear = game.crew.gear
	var task = robot.task
	assert(gear.set_drive_style(robot, "wheels"))
	var attempts := [0]
	robot.accept_pickup = func(_kind, _art):
		attempts[0] += 1
		return attempts[0] == 1
	for point in tree.spawn_points.slice(0, 3):
		point.set_meta("occupied", true)
		tree._spawn_fruit_at(point.global_position, point, {"state": Fruit.State.RIPE, "left": 12.0})
	other._target = tree.active_fruits.back()
	var reached := false
	var switched := false
	for i in 175:
		await process_frame
		if not reached and robot._busy:
			assert(robot.artwork._wheel_angle > 0.0 and robot.artwork.transform.x.x < 0)
			assert(gear.set_drive_style(robot, "tracks"))
			assert(robot.task == task and robot.reserves(robot._target) and robot.artwork.tracks.visible)
			reached = true
		if not switched and robot.artwork.get_node("HeldFruit").get_child_count() == 2:
			assert(robot.artwork.transform.x.x < 0)
			assert(gear.set_drive_style(robot, "wheels") and robot.task == task and robot.artwork.wheels)
			assert(gear.toggle(game, robot, "vacuum"))
			assert(robot.artwork.shaker and not robot.artwork.vacuum.visible)
			# Let this action finish without starting another sweep.
			robot.set_physics_process(false)
			switched = true
	assert(reached and switched and attempts[0] == 2 and tree.active_fruits.size() == 2)
	assert(robot.artwork.vacuum.visible and not robot.artwork.shaker)
	assert(tree.get_fallen_fruits().size() == 1 and other._target.state == Fruit.State.RIPE)
	return not robot._busy and robot.artwork._extension == 0.0
