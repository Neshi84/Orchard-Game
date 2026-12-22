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
	var ok := _test_bench()
	game.bench.dismiss()
	assert(game.workshop.save())
	game.queue_free()
	await process_frame
	_start(path)
	ok = ok and _test_restore() and await _test_team()
	game.queue_free()
	await process_frame
	# Let the audio mixer release the last collection sounds.
	OS.delay_msec(90)
	await process_frame
	DirAccess.remove_absolute(path)
	if ok:
		print("Robot customization, transfer, save and orchard teamwork tests passed")
	quit(0 if ok else 1)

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
	game.gold = 90
	game.crew_panel.open(rivet)
	game.crew_panel._customize()
	assert(page.selected == rivet and not page.actions.vacuum.is_visible_in_tree())
	assert(not gear.toggle(game, rivet, "vacuum"))
	assert(not gear.toggle(game, first, "shaker"))
	page.actions.tracks.pressed.emit()
	assert(game.gold == 80 and rivet.artwork.tracks.visible)
	page.actions.tracks.pressed.emit()
	assert(not rivet.artwork.tracks.visible)
	page._cycle(-1)
	page.actions.tracks.pressed.emit()
	assert(game.gold == 80 and first.artwork.tracks.visible)
	page.actions.vacuum.pressed.emit()
	page.actions.twin.pressed.emit()
	page.swatches.Lagoon.pressed.emit()
	page.nickname.text_changed.emit("Puff")
	assert(gear.display_name(first) == "Puff" and gear.display_name(second) == "Kettle 2")
	assert(not second.artwork.tracks.visible)
	page._cycle(1)
	for part in ["shaker", "twin", "tracks"]:
		page.actions[part].pressed.emit()
	assert(game.gold == 0)
	page.actions.tracks.pressed.emit()
	return gear.spares.tracks == 1

func _test_restore() -> bool:
	var gear = game.crew.gear
	var k = game.robot_helper
	var r = game.get_node("Rivet")
	assert(gear.display_name(k) == "Puff" and gear.profile(k).paint == "Lagoon")
	assert(k.artwork.tracks.visible and k.artwork.engine.visible and k.artwork.vacuum.visible)
	assert(gear.profile(game._helpers[2]).parts.is_empty())
	assert(r.artwork.shaker and r.artwork.engine.visible and not r.artwork.tracks.visible)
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
	k.position.x = 420
	r.position.x = -46
	for idx in [0, 5, 7]:
		var point = tree.spawn_points[idx]
		point.set_meta("occupied", true)
		tree._spawn_fruit_at(point.global_position, point, {"state": Fruit.State.RIPE, "left": 12.0})
		tree.active_fruits.back().ground_x_scatter = 0.0
	var shaken := false
	var collected := false
	for frame in 220:
		await process_frame
		if frame == 3:
			assert(game._claimed_by_other(tree.active_fruits.back(), other))
		if not crown.transform.is_equal_approx(rest):
			shaken = true
		if tree.active_fruits.is_empty():
			assert(k.artwork.player.current_animation == &"pickup")
			assert(is_equal_approx(k.artwork.player.get_playing_speed(), 1.3))
			collected = true
			break
	assert(shaken and collected and r.artwork.tracks.travel > 0 and k.artwork.tracks.travel > 0)
	for frame in 50:
		await process_frame
	assert(crown.transform.is_equal_approx(rest))
	for point in tree.spawn_points:
		assert(not point.has_meta("occupied"))
	# Refuse the next fruit after one accepted pickup and respect another helper's claim.
	var remaining := [1]
	tree.accept_fruit = func(_kind, _art):
		if remaining[0] == 0:
			return false
		remaining[0] -= 1
		return true
	for i in 3:
		tree.drop_fruit(Vector2(244 + 10*i, 910))
	other._target = tree.active_fruits.back()
	for frame in 100:
		await process_frame
	return remaining[0] == 0 and tree.active_fruits.size() == 2 and other._target.is_on_ground()
