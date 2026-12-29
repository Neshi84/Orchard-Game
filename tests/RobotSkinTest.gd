extends SceneTree

const GAME = preload("res://scenes/Game.tscn")
const Fruit = preload("res://scripts/Fruit.gd")
const Crew = preload("res://scripts/OrchardCrew.gd")
var game


func _initialize() -> void:
	_run.call_deferred()


func _start(path: String) -> void:
	game = GAME.instantiate()
	game.workshop.path = path
	root.add_child(game)
	for tree in game.trees:
		tree.max_fruits = 0
	if not game.current_order:
		game.order_picker.cards[0].action.pressed.emit()


func _run() -> void:
	var temp := FileAccess.create_temp(FileAccess.WRITE, "rivet-skins", "cfg", true)
	var path := temp.get_path_absolute()
	temp.close()
	DirAccess.remove_absolute(path)
	_start(path)
	var ok := await _workbench()
	game.queue_free()
	await process_frame
	_start(path)
	ok = ok and _restored() and await _bee_flight() and await _harvest()
	game.queue_free()
	await process_frame
	# Allow the mixer to release the collection sound before shutdown.
	OS.delay_msec(90)
	await process_frame
	DirAccess.remove_absolute(path)
	if ok:
		print("Rivet skins, Bee flight, attachment locks, portraits, saves and harvest swaps passed")
	quit(0 if ok else 1)


func _click(button: Button) -> void:
	var center := button.get_global_transform_with_canvas() * (button.size / 2)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = center
		event.global_position = center
		root.push_input(event, true)


func _drive_styles(page) -> void:
	var robot = page.selected
	var gear = game.crew.gear
	var preview = page.preview.portrait.artwork
	assert(page.drive_buttons.tracks.button_pressed and not gear.set_drive_style(robot, "unknown"))
	page.drive_buttons.wheels.mouse_entered.emit()
	assert(preview.wheels and not robot.artwork.wheels and gear.profile(robot).drive_style == "tracks")
	page.drive_buttons.wheels.mouse_exited.emit()
	assert(not preview.wheels)
	_click(page.drive_buttons.wheels)
	assert(gear.profile(robot).drive_style == "wheels" and game.gold == 100)
	assert(not robot.artwork.wheels and robot._stride_speed == 1.0 and gear.profile(robot).parts.is_empty())
	_click(page.actions.tracks)
	assert(robot.artwork.wheels and not robot.artwork.tracks.visible and robot._stride_speed == 1.5)
	var task = robot.task
	var angle: float = preview._wheel_angle
	await process_frame
	assert(preview._wheel_angle != angle and robot.artwork._wheel_angle == 0.0)
	_click(page.drive_buttons.tracks)
	assert(robot.artwork.tracks.visible and not robot.artwork.wheels and robot._stride_speed == 1.5)
	_click(page.drive_buttons.wheels)
	assert(robot.task == task and robot.artwork.wheels and page.drive_buttons.wheels.has_focus())
	assert(game.gold == 90 and gear.profile(robot).parts == ["tracks"] and not gear.spares.get("tracks", 0))
	_click(page.actions.tracks)
	assert(gear.spares.tracks == 1 and not robot.artwork.wheels and robot._stride_speed == 1.0)
	_click(page.actions.tracks)
	assert(gear.spares.tracks == 0 and robot.artwork.wheels and game.gold == 90)


func _workbench() -> bool:
	var first = game.robot_helper
	var other = game._helpers[1]
	var gear = game.crew.gear
	# Missing and unknown skin IDs must both keep old customization usable.
	var profiles := {"Rivet 1": {"head": "vane"}, "Rivet 2": {"skin": "unknown", "drive_style": "unknown"}}
	gear.restore(game._helpers, {"profiles": profiles})
	assert(first.artwork.head.style == "vane" and not first.artwork.skin and not other.artwork.skin)
	assert(not gear.set_skin(first, "unknown"))
	game.gold = 100
	game.bench.customize(first)
	var page = game.bench.customizer
	assert(page.skin_buttons.original.button_pressed)
	page.swatches.Lagoon.pressed.emit()
	await process_frame
	await _drive_styles(page)
	page.actions.twin.pressed.emit()
	var original_task = first.task
	var spares: Dictionary = gear.spares.duplicate()
	var preview = page.preview.portrait.artwork
	await process_frame
	for key in ["bee", "racer", "mossy"]:
		_click(page.skin_buttons[key])
		await process_frame
		assert(paused and page.skin_buttons[key].button_pressed and not page.preview.portrait.is_physics_processing())
		assert(page.skin_buttons[key].has_focus())
		assert(first.artwork.skin.key == key and preview.skin.key == key)
		assert(preview.head.skin_id == key and first.artwork.head.skin_id == key and not other.artwork.skin)
		assert(preview.head.visible and preview.head._goggles.visible)
		assert(preview.steam.visible == (key == "racer"))
		assert(preview.head._feelers.size() == (2 if key == "bee" else 0))
		assert(preview.skin.get_child_count() == (2 if key == "bee" else 1))
		assert(preview.skin.get_child(0).texture == preview.skin.ATLAS)
		assert(preview._gauge.position.is_equal_approx(preview.skin.position + preview.skin.dial))
		assert(not page.head_buttons.classic.visible and not page.swatches.Leaf.visible)
		assert(not gear.set_head(first, "steam") and not gear.set_paint(first, "Leaf"))
		assert(page.drive_buttons.tracks.disabled and not gear.set_drive_style(first, "tracks"))
		assert(first.artwork.wheels == (key == "racer") and preview.wheels == first.artwork.wheels)
		for part in ["twin", "experimental", "tracks"]:
			assert(page.actions[part].disabled and not gear.toggle(game, first, part))
			page.actions[part].mouse_entered.emit()
			assert(not preview.tracks.visible and not preview.engine.visible)
		assert(first._stride_speed == 1.0 and first.artwork.rate == 1.0)
		assert(first.task == original_task and gear.spares == spares and game.gold == 70)
		assert(game.workshop.orchard.gear.profiles["Rivet 1"].skin == key)
	page.actions.bucket.mouse_entered.emit()
	assert(preview.has_bucket and not first.artwork.has_bucket)
	for part in ["bucket", "shaker", "vacuum", "claw"]:
		assert(not page.actions[part].disabled)
		page.actions[part].pressed.emit()
		assert(first.artwork.skin.key == "mossy" and first.offhand == "bucket")
		if part != "bucket":
			assert(first.attachment == part)
	assert(game.gold == 15 and gear.spares.shaker == 1 and gear.spares.vacuum == 1)
	page._cycle(1)
	assert(page.drive_buttons.tracks.button_pressed and not page.drive_buttons.wheels.button_pressed)
	assert(page.selected == other and page.skin_buttons.original.button_pressed and page.head_buttons.vane.visible)
	# Racer needs no paid part and leaves Original's equipment and preferred style alone.
	_click(page.skin_buttons.racer)
	assert(other.artwork.wheels and page.preview.portrait.artwork.wheels and page.drive_buttons.wheels.button_pressed)
	assert(other._stride_speed == 1.0 and game.gold == 15 and gear.profile(other).parts.is_empty())
	_click(page.skin_buttons.original)
	assert(not other.artwork.wheels and not other.artwork.tracks.visible and page.drive_buttons.tracks.button_pressed)
	page.skin_buttons.bee.pressed.emit()
	var cancel := InputEventAction.new()
	cancel.action = &"ui_cancel"
	cancel.pressed = true
	root.push_input(cancel)
	await process_frame
	assert(not paused and not game.bench.visible)
	game.crew_panel.open(first)
	assert(game.crew_panel._head.skin_id == "mossy" and game.crew_panel._head.visible)
	game.crew_panel._cycle(1)
	assert(game.crew_panel._head.skin_id == "bee")
	game.crew_panel.dismiss()
	return game.workshop.orchard.gear.profiles["Rivet 2"].skin == "bee"


func _restored() -> bool:
	var first = game.robot_helper
	var art = first.artwork
	assert(art.skin.key == "mossy" and game._helpers[1].artwork.skin.key == "bee")
	assert(art.fitting and art.has_bucket and not art.engine.visible and not art.tracks.visible)
	game.bench.customize(first)
	var page = game.bench.customizer
	assert(page.skin_buttons.mossy.button_pressed and not page.swatches.Lagoon.visible)
	page.skin_buttons.original.pressed.emit()
	assert(art.wheels and not art.tracks.visible and page.drive_buttons.wheels.button_pressed)
	assert(page.preview.portrait.artwork.wheels and first._stride_speed == 1.5)
	_click(page.drive_buttons.tracks)
	assert(not art.skin and art.steam.visible and art.head.visible and art.head.style == "vane")
	assert(art.material.get_shader_parameter("enamel") == game.crew.gear.PAINTS.Lagoon)
	assert(art.engine.visible and art.tracks.visible and art.fitting and art.has_bucket)
	assert(page.head_buttons.vane.visible and page.swatches.Lagoon.visible and not page.actions.tracks.disabled)
	page.skin_buttons.racer.pressed.emit()
	assert(art.wheels and page.drive_buttons.wheels.button_pressed and first._stride_speed == 1.0)
	assert(game.crew.gear.profile(first).drive_style == "tracks")
	game.bench.dismiss()
	return game.gold == 15 and first.attachment == "claw"


func _bee_flight() -> bool:
	var bee = game._helpers[1]
	var art = bee.artwork
	var area: Control = bee.get_node("ClickArea")
	var badge: Control = bee.get_node("TaskBadge")
	var gear = game.crew.gear
	var start: Vector2 = bee.position
	var tree = game.trees[0]
	bee._flight._wait = 0.0
	for i in 45:
		await process_frame
	assert(bee.position == start and art.position.y < -65.0 and art._tuck == 1.0)
	assert(art._shadow.global_position.is_equal_approx(start) and art._shadow.modulate.a < 0.6)
	assert(is_equal_approx(area.offset_bottom, art.position.y))
	assert(is_equal_approx(badge.position.y, area.offset_top - 38))
	assert(game.robot_helper.artwork.position.y == 0.0 and art.idle.gesture == -1)

	# Switching skins while paused must also restore the shadow and hit area.
	game.bench.customize(bee)
	var preview = game.bench.customizer.preview.portrait
	preview._flight._wait = 0.0
	await process_frame
	assert(preview.artwork.position.y == 0.0 and art.position.y < -65.0)
	assert(gear.set_skin(bee, "original"))
	assert(art.position.y == 0.0 and art._shadow.scale == Vector2.ONE and area.offset_bottom == 0.0)
	assert(gear.set_skin(bee, "bee"))
	game.bench.dismiss()

	# Glide to the right at the usual speed and land for a ground pickup.
	bee._flight._wait = 0.0
	bee._search_in = 0.0
	var drop := Vector2(start.x + 405, 968)
	tree._spawn_fruit_at(drop, null, {"state": Fruit.State.FRESH_ON_GROUND, "angle": 0.0, "left": 12.0})
	var glided := false
	for i in 220:
		var before: float = bee.position.x
		await process_frame
		if art.position.y < -65.0:
			assert(art.transform.x.x > 0.0 and art._stride == 0.0)
			assert(is_equal_approx(bee.position.x - before, bee.walk_speed / 60.0))
			glided = true
		if bee._busy:
			assert(art.position.y == 0.0 and area.offset_bottom == 0.0)
		elif tree.active_fruits.is_empty():
			break
	assert(glided and tree.active_fruits.is_empty() and bee._flight._wait > 0.0)

	# A left-facing pick can begin immediately beneath a branch, mid-hover.
	var picker = game.robot_helper
	var point = tree.spawn_points[0]
	picker.position.x = point.global_position.x + picker.task.STAND_OFF
	assert(gear.set_skin(picker, "bee"))
	picker._flight._wait = 0.0
	picker.artwork.idle.gesture = -1
	for i in 45:
		await process_frame
	assert(picker.artwork.position.y < -65.0)
	point.set_meta("occupied", true)
	tree._spawn_fruit_at(point.global_position, point, {"state": Fruit.State.RIPE, "left": 12.0})
	var fruit = tree.active_fruits[0]
	var rig = picker.artwork
	var contact := []
	fruit.picked.connect(func(): contact.append(rig.to_global(rig.claw - rig.FRUIT_CENTER)))
	picker._search_in = 0.0
	await process_frame
	assert(picker._busy and rig.transform.x.x < 0.0 and rig.position.y < -65.0)
	for i in 210:
		await process_frame
		if not picker._busy:
			break
	assert(contact.size() == 1 and contact[0].is_equal_approx(point.global_position))
	assert(rig.position.y == 0.0 and tree.active_fruits.is_empty())
	return gear.set_skin(picker, "racer")


func _harvest() -> bool:
	var robot = game.robot_helper
	var gear = game.crew.gear
	game._helpers[1].set_physics_process(false)
	game.crew.assign(robot, Crew.APPLE, 2)
	var tree = game.trees[0]
	var accepted := [0]
	robot.accept_pickup = func(_kind, _texture):
		accepted[0] += 1
		return true
	var point = tree.spawn_points[0]
	point.set_meta("occupied", true)
	tree._spawn_fruit_at(point.global_position, point, {"state": Fruit.State.RIPE, "left": 24.0})
	var fruit = tree.active_fruits[0]
	robot.position.x = fruit.global_position.x + 160
	var changed := false
	var swapped := false
	for i in 240:
		await process_frame
		if not changed and robot._busy:
			assert(robot.artwork.transform.x.x < 0 and robot.reserves(fruit))
			assert(robot.artwork.wheels and robot.artwork._wheel_angle > 0.0)
			var current = robot.task
			assert(gear.set_skin(robot, "bee"))
			assert(robot.task == current and robot.reserves(fruit))
			changed = true
		if not swapped and robot.artwork.get_node("HeldFruit").get_child_count():
			assert(gear.toggle(game, robot, "vacuum") and robot.artwork.fitting)
			assert(robot.artwork.skin.key == "bee")
			swapped = true
		if swapped and not robot._busy:
			break
	assert(changed and swapped and accepted[0] == 1 and tree.active_fruits.is_empty())
	return robot.artwork.vacuum.visible and robot.artwork.has_bucket and robot.artwork.skin.key == "bee"
