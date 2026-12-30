extends SceneTree

const GAME = preload("res://scenes/Game.tscn")
const PLAYGROUND = preload("res://scenes/dev/RobotPlayground.tscn")
const Crew = preload("res://scripts/OrchardCrew.gd")
const Fruit = preload("res://scripts/Fruit.gd")
const Visual = preload("res://scripts/robots/v2/RobotV2Visual.gd")
var game
var robot
var adapter
var accepted := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var ok := await _playground()
	await process_frame
	var normal = GAME.instantiate()
	normal.workshop.path = ""
	assert(normal.preview_robot_v2 == ("--robot-v2" in OS.get_cmdline_user_args()))
	normal.preview_robot_v2 = false
	root.add_child(normal)
	var profiles = normal.crew.gear.snapshot()
	for helper in normal._helpers:
		assert(helper.artwork.visible and not helper.has_node("RobotV2Adapter"))
	normal.queue_free()
	await process_frame
	_start()
	assert(game.crew.gear.snapshot() == profiles)
	ok = ok and await _gear() and await _gather() and await _pick()
	game.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(100)
	if ok:
		print("Robot V2 styles, drives, opt-in, fallback, mirrored pickups and pending mounts passed")
	quit(0 if ok else 1)


func _playground() -> bool:
	var pg = PLAYGROUND.instantiate()
	root.add_child(pg)
	var rig: Visual = pg.rig
	assert(not pg.reference.visible and not pg.reference.can_process())
	assert(rig.drive.kind == &"wheel" and rig.chassis.style == &"brass")
	await _variants(pg, rig)
	for clip in Visual.CLIPS:
		pg._select(clip)
		pg._seek(rig.player.current_animation_length * 0.5)
		await process_frame
		assert(not rig.player.is_playing())
		assert(rig.fruit.visible == (clip in [&"harvest", &"carry", &"unload"]))
		assert(rig.rim.visible)
		pg._restart()
		assert(rig.player.is_playing() and is_zero_approx(rig.player.current_animation_position))
	pg._timeline.value = 2.4
	pg._buttons[&"move"].pressed.emit()
	assert(rig.player.is_playing() and pg._timeline.value == 0)
	pg._zoom_slider.value = 4.0
	assert(rig.transform.x.x == 4.0)
	for child in pg.rows.get_children():
		if child is CheckButton and child.text in ["Compare with Rivet", "Face left"]:
			child.button_pressed = true
	assert(pg.zoom == 2.75)
	pg._select(&"harvest")
	pg._seek(1.1)
	await process_frame
	await process_frame
	var contact := rig.far_arm.contact.global_position
	assert(contact.distance_to(rig.to_global(Vector2(108, -163))) < 0.1)
	assert(pg.reference.visible and pg.reference.transform.x.x < 0 and rig.transform.x.x < 0)
	pg._toggle()
	pg._select(&"idle")
	for child in pg.rows.get_children():
		if child is CheckButton and child.text in ["Wicker basket", "Antenna"]:
			child.button_pressed = false
	await process_frame
	await process_frame
	assert(not rig.rim.visible and not rig.fruit.visible and not rig.antenna.visible)
	assert(not rig.chassis.feeler.visible)
	pg.queue_free()
	return true


func _variants(pg: Node2D, rig: Visual) -> void:
	var brass_body := rig.chassis.body.transform
	var brass_dome := rig.chassis.dome.transform
	pg._select(&"harvest")
	pg._seek(1.1)
	for style in Visual.Shell.OPTIONS:
		pg._styles[style].pressed.emit()
		for drive in Visual.Drive.OPTIONS:
			pg._drives[drive].pressed.emit()
			await process_frame
			await process_frame
			assert(rig.chassis.style == style and rig.drive.kind == drive)
			assert(rig.chassis.body.texture == Visual.Shell.BODIES[style])
			assert(rig.chassis.dome.texture == Visual.Shell.DOMES[style])
			assert(rig.chassis.feeler.visible == (style == &"bee"))
			assert(rig.chassis.get_node("Wings").visible == (style == &"bee"))
			assert(rig.chassis.get_node("Ivy").visible == (style == &"mossy"))
			assert(rig.chassis.get_node("Exhaust").visible == (style == &"racer"))
			assert(rig.wheel.visible == (drive == &"wheel"))
			for leg in rig.drive.legs:
				assert(leg.visible == (drive == &"legs"))
			for belt in rig.drive.tracks:
				assert(belt.visible == (drive == &"tracks"))
			assert(not rig.player.is_playing() and is_equal_approx(rig.player.current_animation_position, 1.1))
			assert(rig.far_arm.contact.global_position.distance_to(rig.to_global(Vector2(108, -163))) < 0.1)
	assert(rig.drive.legs.size() == 2 and rig.drive.tracks.size() == 2)
	pg._styles[&"brass"].pressed.emit()
	assert(rig.chassis.body.transform == brass_body and rig.chassis.dome.transform == brass_dome)
	pg._styles[&"bee"].pressed.emit()
	pg._select(&"move")
	pg._seek(0.2)
	await process_frame
	await process_frame
	var travel: float = rig.drive.tracks[0].travel
	assert(travel > 0 and is_equal_approx(travel, rig.drive.tracks[1].travel))
	pg._drives[&"legs"].pressed.emit()
	for time in [0.2, 0.6, 0.2]:
		pg._seek(time)
		await process_frame
		await process_frame
		var planted := 0 if time < 0.4 else 1
		var stance = rig.drive.legs[planted]
		var swing = rig.drive.legs[1 - planted]
		assert(is_zero_approx(rig.to_local(stance.foot.global_position).y + stance.ANKLE_HEIGHT))
		assert(swing.foot.position.y < stance.foot.position.y - 9.0)
		assert(stance.hip.position == rig.chassis.position + Vector2(5, -30))
	pg._drives[&"tracks"].pressed.emit()
	pg._seek(0.0)
	await process_frame
	await process_frame
	assert(is_zero_approx(rig.drive.tracks[0].travel))


func _start() -> void:
	game = GAME.instantiate()
	game.workshop.path = ""
	game.preview_robot_v2 = true
	root.add_child(game)
	for tree in game.trees:
		tree.max_fruits = 0
	for timer in [game.squirrel_peek_timer, game.pig_visit_timer, game.fox_visit_timer, game.hedgehog_visit_timer]:
		timer.stop()
	if not game.current_order:
		game.order_picker.cards[0].action.pressed.emit()
	game._helpers[1].set_physics_process(false)
	robot = game.robot_helper
	game.crew.assign(robot, Crew.APPLE, 0)
	robot.accept_pickup = func(_kind, _texture):
		accepted += 1
		return true
	adapter = robot.get_node("RobotV2Adapter")
	assert(robot.get_meta("crew_id") == "Rivet 1" and not robot.artwork.visible)
	assert(game._helpers[1].artwork.visible and not game._helpers[1].has_node("RobotV2Adapter"))


func _gear() -> bool:
	var selected = adapter.rig.drive.kind
	robot.configure(["tracks"], Color.TRANSPARENT)
	await physics_frame
	assert(adapter.visible and adapter.rig.drive.kind == &"tracks")
	robot.configure(["tracks"], Color.TRANSPARENT, "classic", "original", "wheels")
	await physics_frame
	assert(robot.artwork.visible and robot.artwork.wheels and not adapter.visible)
	robot.configure([], Color.TRANSPARENT)
	await physics_frame
	assert(adapter.visible and adapter.rig.drive.kind == selected)
	for part in ["vacuum", "shaker", "twin", "experimental"]:
		robot.configure([part], Color.TRANSPARENT)
		await physics_frame
		assert(robot.artwork.visible and not adapter.visible)
	robot.configure([], Color.TRANSPARENT, "signal")
	await physics_frame
	assert(not adapter.visible)
	robot.configure([], Color.TRANSPARENT, "classic", "mossy")
	await physics_frame
	assert(not adapter.visible and robot.artwork.visible and robot.artwork.head.skin_id == "mossy")
	robot.configure([], Color.TRANSPARENT)
	await physics_frame
	assert(adapter.visible and not adapter.rig.cargo.visible)
	return true


func _gather() -> bool:
	var tree = game.trees[0]
	for side in [-1, 1]:
		var where := Vector2(robot.position.x + 125 * side, 968)
		var save := {"state": Fruit.State.FRESH_ON_GROUND, "angle": 0, "left": 15.0}
		tree._spawn_fruit_at(where, null, save)
		var carried := false
		var wheel: float = adapter.rig.wheel.rotation
		for tick in 155:
			await physics_frame
			if adapter.rig.fruit.visible:
				assert(not robot.artwork.visible and adapter.transform.x.x == side)
				assert(adapter.rig.fruit.global_position.is_equal_approx(robot.artwork.arms.held.global_position))
				assert(is_equal_approx(adapter.rig.wheel.rotation - wheel, 70.0 / Visual.WHEEL_RADIUS))
				carried = true
			if carried and not robot._busy:
				break
		assert(carried and tree.active_fruits.is_empty())
	return accepted == 2


func _pick() -> bool:
	var tree = game.trees[0]
	var branch = tree.spawn_points[0]
	branch.set_meta("occupied", true)
	tree._spawn_fruit_at(branch.global_position, branch, {"state": Fruit.State.RIPE, "left": 18.0})
	var apple = tree.active_fruits[0]
	robot.position.x = apple.global_position.x - 124.0
	robot.configure(["claw", "bucket"], Color.TRANSPARENT)
	for tick in 12:
		await physics_frame
	assert(robot._busy and adapter.rig.cargo.visible)
	robot.configure([], Color.TRANSPARENT)
	for tick in 124:
		await physics_frame
	assert(not robot._busy and apple.state == Fruit.State.RIPE and accepted == 2)
	robot.configure(["claw", "bucket"], Color.TRANSPARENT)
	var swapped := false
	for tick in 240:
		await physics_frame
		if adapter.rig.fruit.visible and not swapped:
			assert(apple.state == Fruit.State.PICKED)
			var contact: Vector2 = adapter.rig.far_arm.contact.global_position
			assert(contact.distance_to(robot.artwork.to_global(robot.artwork.claw)) < 0.1)
			robot.configure(["tracks"], Color.TRANSPARENT)
			swapped = true
		if swapped:
			if not robot._busy:
				break
			assert(adapter.visible and adapter.rig.cargo.visible)
	assert(swapped and not robot.artwork.visible and adapter.visible)
	assert(adapter.rig.drive.kind == &"tracks" and not adapter.rig.cargo.visible)
	return accepted == 3 and tree.active_fruits.is_empty()
