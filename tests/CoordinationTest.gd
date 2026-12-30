extends SceneTree

## godot --headless --fixed-fps 60 --path . --script tests/CoordinationTest.gd
const GAME = preload("res://scenes/Game.tscn")
const Crew = preload("res://scripts/OrchardCrew.gd")
const Fruit = preload("res://scripts/Fruit.gd")
const Barrel = preload("res://scripts/Barrel.gd")
const Order = preload("res://scripts/OrchardOrder.gd")
var game

func _initialize() -> void:
	_run.call_deferred()

func _start(path := "") -> void:
	game = GAME.instantiate()
	game.workshop.path = path
	root.add_child(game)
	if game.current_order == null:
		game.order_picker.cards[0].action.pressed.emit()
	for timer in [game.squirrel_peek_timer, game.pig_visit_timer, game.fox_visit_timer, game.hedgehog_visit_timer]:
		timer.stop()
	for tree in game.trees:
		tree.max_fruits = 0
	for robot in game._helpers:
		robot.set_physics_process(false)

func _run() -> void:
	_start()
	var ok := _test_routing()
	game.queue_free()
	await process_frame
	_start()
	ok = ok and _test_ground_search()
	game.queue_free()
	await process_frame
	_start()
	ok = ok and _test_crew()
	game.queue_free()
	await process_frame
	_start()
	ok = ok and await _test_automatic_handoff()
	game.queue_free()
	await process_frame
	_start()
	ok = ok and await _test_ports()
	game.queue_free()
	await process_frame
	var temp := FileAccess.create_temp(FileAccess.WRITE, "coordination-test", "cfg", true)
	var path := temp.get_path_absolute()
	temp.close()
	_start()
	ok = ok and await _test_pip(path)
	game.queue_free()
	await process_frame
	_start()
	ok = ok and await _test_debug_pip(path)
	game.queue_free()
	await process_frame
	OS.delay_msec(100)
	DirAccess.remove_absolute(path)
	if ok:
		print("Barrel routing, hopper priorities and Pip handoff tests passed")
	quit(0 if ok else 1)

func _test_routing() -> bool:
	var first = game.barrels[0]
	var second = game.barrels[1]
	var last = game.barrels[2]
	second.add_fruit(&"apple", null)
	for i in 4:
		last.add_fruit(&"apple", null)
	assert(game._route_fruit(&"apple", null))
	assert(last.current_amount == 5 and second.current_amount == 1 and first.current_amount == 0)
	assert(game._route_fruit(&"apple", null) and second.current_amount == 2)
	assert(game._route_fruit(&"pear", null) and first.current_amount == 1)
	return not game._route_fruit(&"plum", null)

func _test_ground_search() -> bool:
	var first = game._helpers[0]
	var second = game._helpers[1]
	var apple = game.varieties.apple
	var pear = game.varieties.pear
	# Dropped cargo is in the left orchard, but its tree is in the middle.
	var origin := Vector2(-500, 968)
	var fresh := {"state": Fruit.State.FRESH_ON_GROUND, "angle": 0, "left": 10.0}
	apple._spawn_fruit_at(origin + Vector2.LEFT * 20, null, fresh)
	apple._spawn_fruit_at(origin + Vector2.RIGHT * 20, null,
		{"state": Fruit.State.ROTTEN, "angle": 0, "left": 5.0})
	pear._spawn_fruit_at(origin, null, fresh)
	var a = apple.active_fruits[0]
	var b = apple.active_fruits[1]
	game.crew.assign(first, Crew.FREE, 0)
	assert(game._find_robot_fruit(origin, first) == pear.active_fruits[0])
	game.crew.assign(first, Crew.APPLE, 1)
	assert(game._find_robot_fruit(origin, first) == null)
	game.crew.assign(first, Crew.APPLE, 2)
	# Equal distance keeps insertion order. Claims must change between calls.
	assert(game._find_robot_fruit(origin, first) == a)
	first._target = a
	assert(game._find_robot_fruit(origin, first) == a)
	second._target = a
	assert(game._find_robot_fruit(origin, first) == b)
	second.configure(["shaker"], Color.TRANSPARENT)
	second._target = a
	assert(game._find_robot_fruit(origin, first) == a)
	for barrel in game.barrels:
		assert(barrel.add_fruit(&"plum", null))
	assert(game._find_robot_fruit(origin, first) == a)
	assert(game.hopper.reserve("other", game.hopper.capacity) == game.hopper.capacity)
	return game._find_robot_fruit(origin, first) == null

func _test_crew() -> bool:
	var k = game.robot_helper
	var r = game.get_node("Rivet")
	var hopper = game.hopper
	game.current_order = Order.new("Market", {&"plum": 2, &"pear": 1}, 0)
	for i in 4:
		game.barrels[2].add_fruit(&"pear", null)
	game.crew.refresh()
	assert(hopper.following and hopper.priorities() == [&"pear", &"plum"])
	assert(k.selected_fruit == &"" and r.selected_fruit == &"")
	game._spawn_helper("rivet")
	assert(game.crew.job(game._helpers[2]).mode == Crew.FREE)
	var apple = game.varieties.apple
	apple._spawn_fruit_at(Vector2(170, 968), null, {"state": Fruit.State.FRESH_ON_GROUND, "angle": 0, "left": 10.0})
	k._target = apple.active_fruits[0]
	assert(hopper.reserve(k.crew_id) == 1)
	game.crew_panel.open(r)
	assert(game.crew_panel._modes.size() == 4)
	game.crew_panel._modes[Crew.PLUM - Crew.FREE].pressed.emit()
	game.crew_panel._areas[1].pressed.emit()
	game.crew_panel.dismiss()
	# Changing the outlet policy must never cancel a robot's live pickup or its pin.
	hopper.set_follow(false)
	game.crew.refresh()
	assert(k._target == apple.active_fruits[0] and hopper.has_claim(k.crew_id))
	assert(r.selected_fruit == &"plum" and not game.crew.covers(game.varieties.pear, r))
	hopper.set_follow(true)
	k.cancel_target()
	# The rotation cursor points to apple before and after the pear transfer.
	# Lane two should still choose plum once the pear order is covered.
	hopper.restore({"level": 4, "stock": {&"apple": 3, &"plum": 2, &"pear": 2}})
	hopper._transfer()
	assert(game.barrels[2].current_amount == 5 and game.barrels[0].current_amount == 1)
	assert(hopper.stock.pear == 1 and hopper.stock.apple == 3 and hopper.stock.plum == 1)
	assert(hopper.priorities() == [&"plum"])
	game.bottle_counts.plum = 2
	assert(hopper.priorities().is_empty())
	game.current_order = Order.new("Market", {&"apple": 1, &"plum": 3}, 0)
	assert(hopper.priorities() == [&"plum", &"apple"])
	game.barrels[1].add_fruit(&"apple", null)
	assert(hopper.priorities() == [&"apple", &"plum"])
	# The apple sale is covered, so the missing regular plum comes first.
	# Two stored pears and one full barrel already cover the special pears.
	game.workshop.special.restore({"needs": {&"apple": 4, &"plum": 3, &"pear": 3}})
	game.bottle_counts.apple = 4
	game.bottle_counts.pear = 2
	assert(hopper.priorities() == [&"plum", &"apple"])
	game.bottle_counts.apple += 1
	game.bottle_counts.plum = 6
	assert(hopper.priorities().is_empty())
	game.workshop.special.clear()
	game.current_order = null
	return hopper.priorities().is_empty() and r.selected_fruit == &"plum"

func _test_automatic_handoff() -> bool:
	game.gold = 15
	assert(game.crew.gear.toggle(game, game.get_node("Rivet"), "claw"))
	# Both robots can help with pears, even though apples are listed first.
	game.current_order = Order.new("Market", {&"apple": 2, &"pear": 1}, 0)
	var pear = game.varieties.pear
	var point = pear.spawn_points[0]
	point.set_meta("occupied", true)
	pear._spawn_fruit_at(point.global_position, point, {"state": Fruit.State.RIPE, "left": 10.0})
	pear._spawn_fruit_at(Vector2(645, 968), null, {"state": Fruit.State.FRESH_ON_GROUND, "angle": 0, "left": 10.0})
	for i in 3:
		game.barrels[2].add_fruit(&"pear", null)
	game.crew.refresh()
	for robot in game._helpers:
		assert(robot.selected_fruit == &"")
		robot.set_physics_process(true)
	for i in 320:
		await process_frame
		if game.barrels[2].current_amount == 5:
			break
	assert(game.barrels[2].current_amount == 5 and pear.active_fruits.is_empty())
	assert(game.barrels[0].current_amount == 0 and game.barrels[1].current_amount == 0)
	for i in 240:
		await process_frame
	game.gold = 5
	assert(game.still.install_conveyor())
	assert(game.still.start_distilling(5, &"apple"))
	# The delivery should already be at the dock when the existing job clears.
	for i in 580:
		await process_frame
		if game.bottle_counts.apple == 1:
			break
	assert(game.bottle_counts.apple == 1 and game.pip.cargo.get("kind") == &"pear")
	for i in 20:
		await process_frame
	return game.pip.cargo.is_empty() and game.still.pending_units(&"pear") == 1

func _test_pip(path: String) -> bool:
	assert(game.still.start_distilling(5, &"pear"))
	game.barrels[0].restore({"state": Barrel.State.READY, "kind": &"apple", "amount": 5})
	game.barrels[1].restore({"state": Barrel.State.READY, "kind": &"plum", "amount": 5})
	for frame in 310:
		await process_frame
		if not game.pip.cargo.is_empty() and not game.pip._busy:
			break
	assert(game.still.available_slot() == -1 and game.pip.cargo.get("kind") == &"apple")
	assert(game.barrels[0].current_amount == 0 and game.barrels[1].state == Barrel.State.READY)
	assert(game.crew.underway(&"apple") == 1 and game.pip.bird.reach == 0.0)
	game.workshop.path = path
	assert(game.workshop.save())
	game.queue_free()
	await process_frame
	_start(path)
	assert(game.pip.bird.level == 1.0 and game.pip.bird.flying and game.pip.cargo.kind == &"apple")
	assert(game.pip._waiting.size() == 1 and game.crew.underway(&"apple") == 1)
	# A player can still take the last slot while Pip is reaching for it.
	game.gold = 15
	assert(game.still.add_boiler())
	for i in 5:
		await process_frame
	assert(game.pip._busy)
	game.barrels[1]._empty_into_still()
	for i in 36:
		await process_frame
	assert(game.pip.cargo.kind == &"apple" and game.pip._waiting.is_empty())
	assert(game.still.pending_units(&"plum") == 1 and game.still.pending_units(&"apple") == 0)
	assert(game.still.add_boiler())
	for i in 65:
		await process_frame
	return game.pip.cargo.is_empty() and game.still.pending_units(&"apple") == 1 and game.crew.underway(&"apple") == 1

func _test_ports() -> bool:
	var art = game.still.artwork
	var pip = game.pip
	assert(art.port_visible(0) and not art.port_visible(1))
	game.gold = 30
	for i in 3:
		assert(game.still.add_boiler())
	for i in 32:
		await process_frame
	assert(art.port_visible(3))
	assert(game.still.start_distilling(5, &"pear"))
	assert(game.still.start_distilling(5, &"apple"))
	pip.restore_delivery({"kind": &"plum", "amount": 5})
	for i in 6:
		await process_frame
	assert(pip.bird.reach > 0.0)
	# Claim the third row mid-reach. Pip must move before releasing the load.
	assert(game.still.start_distilling(5, &"apple"))
	for i in 105:
		await process_frame
		if art._pouring_port >= 0:
			break
	assert(art._pouring_port == 3 and game.still._slots[3].fruit == &"plum")
	for i in 3:
		await process_frame
	var expected: Vector2 = art.port_position(3) + Vector2.UP * art.POUR_GAP
	assert(pip.bird.tip.global_position.distance_to(expected) < 0.5)
	for i in 54:
		await process_frame
	return art._pouring_port == -1 and pip.cargo.is_empty()

func _test_debug_pip(path: String) -> bool:
	var debug = game.get_node("UI/DebugDialog")
	var lead = game.pip
	assert(game.still.start_distilling(5, &"pear"))
	game.barrels[0].restore({"state": Barrel.State.READY, "kind": &"apple", "amount": 5})
	debug.open()
	assert(paused and not debug.spawn_pip.disabled)
	debug.spawn_pip.pressed.emit()
	var second = lead.get_node("Pip2")
	assert(not paused and second.station == lead.station)
	assert(second.bird.global_position.distance_to(lead.bird.global_position) > 100)
	debug.open()
	assert(debug.spawn_pip.disabled)
	debug.dismiss()
	# The team sees jobs queued before spawning and on newly built racks.
	game._add_barrel_upgrade()
	game._add_barrel_upgrade()
	game.barrels[3].restore({"state": Barrel.State.READY, "kind": &"plum", "amount": 5})
	for i in 325:
		await process_frame
		if lead.deliveries().size() == 2 and not lead._busy and not second._busy:
			break
	assert(lead.cargo.kind != second.cargo.kind and lead._waiting.is_empty())
	assert(lead.bird.global_position.distance_to(second.bird.global_position) > 100)
	assert(game.crew.underway(&"apple") == 1 and game.crew.underway(&"plum") == 1)
	game.workshop.path = path
	assert(game.workshop.save())
	# Keep the two-load checkpoint to replay with only the original Pip.
	game.workshop.path = ""
	game.gold = 15
	assert(game.still.add_boiler() and game.still.add_boiler())
	var ports := []
	for i in 175:
		await process_frame
		var row: int = game.still.artwork._pouring_port
		if row >= 0 and row not in ports:
			ports.append(row)
		assert(lead.bird.reach == 0.0 or second.bird.reach == 0.0)
	assert(ports == [1, 2])
	assert(lead.deliveries().is_empty())
	assert(game.still.pending_units(&"apple") == 1 and game.still.pending_units(&"plum") == 1)
	game.queue_free()
	await process_frame
	_start(path)
	assert(not game.pip.has_node("Pip2") and game.pip.deliveries().size() == 2)
	game.gold = 15
	assert(game.still.add_boiler() and game.still.add_boiler())
	for i in 135:
		await process_frame
	assert(game.still.pending_units(&"apple") == 1 and game.still.pending_units(&"plum") == 1)
	return game.pip.deliveries().is_empty()
