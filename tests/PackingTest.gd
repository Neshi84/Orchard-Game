extends SceneTree

const GAME := preload("res://scenes/Game.tscn")
var game
var station
var belt
var path: String


func _initialize() -> void:
	_run.call_deferred()


func _start(restore := false, prototype := true) -> void:
	game = GAME.instantiate()
	game.workshop.path = path if restore else ""
	game.get_node("Still").packing_arm = prototype
	root.add_child(game)
	if not game.current_order:
		game.order_picker.cards[0].action.pressed.emit()
	for timer in [game.squirrel_peek_timer, game.fox_visit_timer, game.hedgehog_visit_timer, game.pig_visit_timer]:
		timer.stop()
	for tree in game.trees:
		tree.max_fruits = 0
	station = game.still
	station.distill_time = 0.04
	station.bottle_fill_time = 0.08
	belt = station.conveyor


func _reload() -> void:
	game.workshop.path = path
	assert(game.workshop.save())
	# Freeze the outgoing game at the snapshot. A queued free happens after
	# tweens, so it could otherwise report a release during teardown.
	game.process_mode = Node.PROCESS_MODE_DISABLED
	game.queue_free()
	await process_frame
	_start(true)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _click(point: Vector2) -> void:
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = game.get_canvas_transform() * point
		click.pressed = pressed
		root.push_input(click, true)


func _run() -> void:
	var temp := FileAccess.create_temp(FileAccess.WRITE, "orchard-packing", "cfg", true)
	path = temp.get_path_absolute()
	temp.close()
	_start()
	var ok: bool = await _test_press()
	game.queue_free()
	await process_frame
	_start()
	ok = ok and await _test_pipeline()
	game.queue_free()
	await process_frame
	_start()
	ok = ok and await _test_shipping()
	game.queue_free()
	await process_frame
	_start()
	ok = ok and await _test_forklift()
	game.queue_free()
	await process_frame
	_start(false, false)
	ok = ok and await _test_original()
	game.queue_free()
	await process_frame
	# Fixed-step runs finish before the mixer releases the pour and clink.
	OS.delay_msec(80)
	await process_frame
	DirAccess.remove_absolute(path)
	if ok:
		print("Packing queue, grip, warehouse round trip, orders, saves and original conveyor passed")
	quit(0 if ok else 1)


func _test_press() -> bool:
	station.bottle_fill_time = 0.6
	var press = station.bottler
	assert(not belt.visible and not press.stream.visible)
	for kind in [&"apple", &"plum", &"pear"]:
		assert(station.start_distilling(5, kind))
		await _frames(17)
		assert(press.stream.visible and press.spawn.get_child_count() == 1)
		var glass = press.spawn.get_child(0)
		var mouth: Vector2 = glass.mouth.global_position
		assert(press.piston.global_position.is_equal_approx(mouth + Vector2.UP * 8))
		assert(is_equal_approx(glass.position.y, -glass.foot_offset()))
		assert(not glass.input_pickable and game.bottle_counts[kind] == 0)
		paused = true
		var elapsed: float = press.motion.get_total_elapsed_time()
		await _frames(8)
		assert(press.motion.get_total_elapsed_time() == elapsed)
		paused = false
		await _frames(30)
		assert(not press.stream.visible and press.piston.position.y == press.PARK)
		assert(press._waiting and station._full_bottle == glass and glass.input_pickable)
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		glass._on_input_event(null, click, 0)
		assert(not press._waiting and game.bottle_counts[kind] == 1)
	return press.spawn.get_child_count() == 0


func _test_pipeline() -> bool:
	game.gold = 4
	assert(not station.install_conveyor() and not belt.visible)
	game.gold = 50
	assert(station.add_boiler() and station.add_boiler())
	assert(station.start_distilling(10, &"apple"))
	assert(station.start_distilling(5, &"plum"))
	assert(station.start_distilling(20, &"pear"))
	await _frames(15)
	var first = station._full_bottle
	assert(first.input_pickable and station.install_conveyor())
	assert(belt.belt.sections == 3 and belt.belt.length_px() == 168.0)
	assert(belt.arm.global_position.x == belt.exit_point.global_position.x)
	assert(belt.exit_point.global_position.x < game.bottle_crate.dock.opening().x - 80.0)
	assert(first.sprite.material.get_shader_parameter("cork_seat") == 1.0)
	assert(not station.install_conveyor() and not first.input_pickable and game.gold == 30)
	assert(station.take_full_bottle(game) == null)
	var received := []
	station.bottle_collected.connect(func(kind): received.append(kind))
	for i in 120:
		await process_frame
		if first.get_parent() == belt.arm._grip:
			break
	assert(first.get_parent() == belt.arm._grip and station.pending_units(&"apple") == 2)
	assert(station._full_bottle != first and received.is_empty())
	assert(first.global_scale.is_equal_approx(station.bottle_spawn_point.global_scale))
	assert(station.upgrade_tank())
	game.inventory_panel.open()
	var pose: Vector2 = first.global_position
	await _frames(30)
	assert(paused and first.global_position == pose and game.bottle_counts.apple == 0)
	game.inventory_panel.dismiss()

	# The pickup stop and gripper can each hold one. Backpressure holds the
	# third bottle at the nozzle without spending, stealing or overwriting it.
	for i in 100:
		await process_frame
		if belt._stop and belt._incoming and not belt._moving and station._batch_fruit_kind == &"plum":
			break
	assert(belt._stop and belt._incoming and not belt._moving and station._batch_fruit_kind == &"plum")
	assert(belt._incoming.global_position.x == station.bottle_spawn_point.global_position.x)
	assert(station.bottler._blocked and not station.bottler.stream.visible)
	assert(not belt._incoming.input_pickable and not belt._stop.input_pickable)
	assert(received.is_empty() and station.pending_units(&"plum") == 1)
	await _reload()
	assert(game.bottle_counts.apple == 0 and station.pending_units(&"apple") == 2)
	assert(station.pending_units(&"plum") == 1 and station.pending_units(&"pear") == 4)
	station.bottle_collected.connect(func(kind): received.append(kind))
	for i in 340:
		await process_frame
		if game.bottle_crate.dock.packed == 2:
			break
	assert(received == [&"apple", &"apple"] and not game.bottle_crate.dock.busy)
	# Save with the released glass still settling behind the front board.
	await _reload()
	assert(game.bottle_crate.dock.packed == 2 and station.pending_units(&"apple") == 0)
	station.bottle_collected.connect(func(kind): received.append(kind))
	game._camera.pan_to(-960)
	await _frames(720)
	assert(received == [&"apple", &"apple", &"plum", &"pear", &"pear", &"pear", &"pear"])
	assert(game.bottle_counts == {&"apple": 2, &"plum": 1, &"pear": 4})
	var dock = game.bottle_crate.dock
	assert(dock.packed == 7 and not is_instance_valid(dock.forklift))
	assert(station.state == station.State.IDLE and not belt.arm.busy and not dock.busy)
	assert(belt._stop == null and belt._incoming == null)
	assert(not station.bottler._blocked)
	var travel: float = belt._travel
	await _frames(30)
	assert(belt._travel == travel and game.get_node("UI/InventoryButton/Total/Count").text == "7")
	game._camera.pan_to(960)
	await _frames(3)
	var at := Vector2(1844, 955)
	_click(at)
	assert(paused and game.inventory_panel.visible)
	game.inventory_panel.dismiss()
	# A loose pickup at the same point wins the click without advancing the dock.
	game.OrchardSave._restore_drop(game, {"kind": &"plum", "at": at})
	await physics_frame
	_click(at)
	for i in 3:
		await physics_frame
	assert(not paused and game.bottle_counts.plum == 2)
	return dock.packed == 7


func _test_shipping() -> bool:
	game.gold = 5
	game.bottle_counts.apple = 7
	game.current_order = OrchardOrder.new("Sale", {&"apple": 3}, 0)
	var needs: Dictionary[StringName, int] = {&"apple": 4, &"plum": 1, &"pear": 0}
	game.workshop.special._create(needs)
	game._show_special()
	assert(station.install_conveyor())
	var dock = game.bottle_crate.dock
	assert(dock.packed == 0)
	assert(station.start_distilling(10, &"plum"))
	for i in 145:
		await process_frame
		if belt.arm.busy and not belt._stop:
			break
	assert(belt.arm.busy and game.special_scroll.action.disabled)
	game._ship_order()
	assert(paused and dock.packed == 0)
	game.order_picker.cards[0].action.pressed.emit()
	for i in 120:
		await process_frame
		if game.bottle_counts.plum:
			break
	assert(game.bottle_counts.plum == 1 and not game.special_scroll.action.disabled)
	assert(dock.packed == 1 and not dock.busy)
	game.workshop.restored_frame = "rivet"
	game._ship_special()
	assert(game.bottle_counts.apple == 0 and game.bottle_counts.plum == 0)
	assert(dock.packed == 1)
	game.bench.dismiss()
	await _frames(160)
	return game.bottle_counts.plum == 1 and dock.packed == 2


func _test_forklift() -> bool:
	# Legacy conveyor saves have no crate counter. Existing stock isn't cargo.
	var legacy: Dictionary = station.snapshot()
	legacy.erase("packed")
	legacy.belt = true
	game.bottle_counts.pear = 17
	station.restore(legacy)
	assert(game.bottle_crate.dock.packed == 0)
	var bay = game.bottle_crate.warehouse
	assert(bay.shutter.position.y == 0.0)
	game.gold = game.sapling_cost
	assert(not game.plant_tree(&"pear", bay.global_position.x))
	assert(not game.plant_tree(&"pear", 3290))
	assert(game.planting_error(2130).is_empty() and game.planting_error(2700).is_empty())
	assert(station.start_distilling(65, &"plum"))
	for i in 1500:
		await process_frame
		if game.bottle_counts.plum == 11:
			break
	assert(game.bottle_crate.dock.packed == 11 and not game.bottle_crate.dock.busy)
	assert(not is_instance_valid(game.bottle_crate.dock.forklift))
	assert(bay.shutter.position.y == 0.0)
	await _reload()
	assert(game.bottle_crate.dock.packed == 11 and station.pending_units(&"plum") == 2)
	for i in 200:
		await process_frame
		if game.bottle_crate.dock.busy:
			break
	assert(game.bottle_counts.plum == 12 and game.bottle_crate.dock.packed == 12)
	assert(is_instance_valid(game.bottle_crate.dock.forklift))
	# A save while the truck is on its way keeps the full crate, with no extra credit.
	await _reload()
	bay = game.bottle_crate.warehouse
	game.get_node("UI").find_child("WarehouseView", true, false).pressed.emit()
	var dock = game.bottle_crate.dock
	var truck = dock.forklift
	var load_case = dock.crate
	var parked: Vector2 = truck.position
	assert(parked.x > 1500 and bay.BAY.has_point(bay.to_local(truck.global_position)))
	var east: float = game._camera.world_right
	assert(game._camera.position.x + 960 == east)
	var eave: float = bay.global_position.x + (bay.FACADE.get_width() - bay.SILL.x) * bay.ART_SCALE
	assert(eave > east - 50 and eave < east)
	await _frames(12)
	assert(truck.position == parked and bay.shutter.position.y < 0)
	assert(dock.busy and dock.packed == 12)
	assert(game.bottle_counts.plum == 12 and station.pending_units(&"plum") == 1)
	for i in 100:
		await process_frame
		if belt._stop:
			break
	assert(belt._stop and not belt.arm.busy and dock.busy)
	game.current_order = OrchardOrder.new("Sale", {&"plum": 3}, 0)
	game._ship_order()
	var at: Vector2 = truck.position
	var door_y: float = bay.shutter.position.y
	await _frames(25)
	assert(paused and truck.position == at and dock.packed == 12 and game.bottle_counts.plum == 9)
	assert(bay.shutter.position.y == door_y)
	game.order_picker.cards[0].action.pressed.emit()
	await _frames(55)
	assert(truck.position.x > 0 and truck.position.x < parked.x)
	assert(bay.shutter.position.y == -bay.BAY.size.y and load_case.get_parent() == dock)
	for i in 360:
		await process_frame
		if load_case.global_position.y < dock.global_position.y - 40:
			break
	assert(load_case.get_parent() == truck.carriage and dock.busy)
	assert(truck.position.is_zero_approx() and load_case.global_transform.x.x > 0)
	assert(load_case.global_position.y < dock.global_position.y - 40)
	for i in 120:
		await process_frame
		if not dock.busy:
			break
	assert(not dock.busy and dock.packed == 0 and dock.crate != load_case and belt.arm.busy)
	assert(is_instance_valid(truck) and load_case.get_parent() == truck.carriage)
	# A pan away must not delete the returning load or leave the shutter open.
	assert(truck.position.x > 136 and truck.position.x < parked.x)
	game._camera.pan_to(-960)
	for i in 235:
		await process_frame
		if bay.shutter.position.y > -bay.BAY.size.y:
			break
	assert(is_instance_valid(truck) and truck.position.is_equal_approx(parked))
	assert(load_case.get_parent() == truck.carriage and bay.BAY.has_point(bay.to_local(load_case.global_position)))
	assert(bay.shutter.position.y < 0 and truck.carriage.position.is_zero_approx())
	await _frames(65)
	assert(bay.shutter.position.y == 0.0)
	assert(not is_instance_valid(truck) and not is_instance_valid(load_case))
	assert(game.bottle_counts.plum == 10 and dock.packed == 1)
	assert(station.pending_units(&"plum") == 0 and game.bottle_counts.pear == 17)
	await _reload()
	return game.bottle_crate.dock.packed == 1 and game.bottle_counts.plum == 10


func _test_original() -> bool:
	game.gold = 5
	assert(station.install_conveyor() and belt.arm == null)
	assert(belt.belt.sections == 5 and belt.belt.length_px() == 232.0)
	assert(station.start_distilling(10, &"pear"))
	await _frames(235)
	return game.bottle_counts.pear == 2 and station.available_slot() == 0 and not game.bottle_crate.dock
