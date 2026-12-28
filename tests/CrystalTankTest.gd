extends SceneTree

## godot --headless --fixed-fps 60 --path . --script tests/CrystalTankTest.gd
const GAME := preload("res://scenes/Game.tscn")
var game
var station
var path: String

func _initialize() -> void:
	_run.call_deferred()

func _load_game() -> void:
	game = GAME.instantiate()
	game.workshop.path = path
	root.add_child(game)
	if game.current_order == null:
		game.order_picker.cards[0].action.pressed.emit()
	for timer in [game.squirrel_peek_timer, game.pig_visit_timer, game.fox_visit_timer, game.hedgehog_visit_timer]:
		timer.stop()
	for tree in game.trees:
		tree.max_fruits = 0
	station = game.still
	station.distill_time = 0.05
	station.bottle_fill_time = 0.1

func _reload() -> void:
	assert(game.workshop.save())
	game.queue_free()
	await process_frame
	_load_game()

func _frames(count: int) -> void:
	for i in count:
		await process_frame

func _collect() -> void:
	var click := InputEventMouseButton.new()
	click.pressed = true
	click.button_index = MOUSE_BUTTON_LEFT
	station._full_bottle._on_input_event(null, click, 0)

func _run() -> void:
	var temp := FileAccess.create_temp(FileAccess.WRITE, "tank-test", "cfg", true)
	path = temp.get_path_absolute()
	temp.close()
	var clean := ConfigFile.new()
	clean.set_value("workshop", "version", 2)
	assert(clean.save(path) == OK)
	_load_game()
	# Starter and pre-upgrade saves keep the original behavior.
	var old: Dictionary = station.snapshot()
	old.erase("tank")
	station.restore(old)
	assert(station.tank_level == 0)
	game.gold = 9
	assert(not station.upgrade_tank() and game.gold == 9)
	assert(station.start_distilling(10, &"apple"))
	await _frames(18)
	assert(station.available_slot() == -1)
	var waiting = station._full_bottle
	game.gold = 70
	station._tank_button.pressed.emit()
	assert(station.tank_level == 1 and game.gold == 60)
	assert(station.available_slot() == 0 and station._full_bottle == waiting)
	assert(station.pending_units(&"apple") == 2)
	# Full storage leaves the third batch in the tower until space opens.
	assert(station.start_distilling(5, &"pear"))
	await _frames(9)
	assert(station.start_distilling(5, &"plum"))
	await _frames(9)
	assert(station.available_slot() == -1)
	assert(station.artwork._tank._contents == [&"apple", &"pear"])
	_collect()
	await _frames(28)
	assert(station.available_slot() == -1 and station.pending_units(&"apple") == 1)
	await _reload()
	await _frames(48)
	assert(station.tank_level == 1 and station.available_slot() == -1)
	assert(game.bottle_counts.apple == 1 and station.pending_units(&"apple") == 1)
	_collect()
	assert(station.available_slot() == 0 and station._batch_fruit_kind == &"pear")
	assert(station.artwork._tank._contents == [&"plum", &"pear"])
	# A freed slot can be reused without changing delivery order.
	assert(station.upgrade_tank() and game.gold == 40)
	assert(station.upgrade_tank() and game.gold == 5)
	assert(not station.upgrade_tank() and game.gold == 5)
	for kind in [&"apple", &"plum", &"pear", &"apple"]:
		assert(station.start_distilling(5, kind))
		await _frames(9)
	assert(station.artwork._tank._count == 6 and station.available_slot() == 0)
	assert(station.install_conveyor())
	await _frames(14)
	await _reload()
	assert(station.tank_level == 3 and station.conveyor_installed)
	assert(station.pending_units(&"apple") == 2 and station.pending_units(&"pear") == 2)
	var received := []
	station.bottle_collected.connect(func(kind): received.append(kind))
	await _frames(760)
	assert(received == [&"pear", &"plum", &"apple", &"plum", &"pear", &"apple"])
	assert(game.bottle_counts.apple == 4 and game.bottle_counts.pear == 2 and game.bottle_counts.plum == 2)
	assert(station.artwork._tank._count == 0 and station.state == station.State.IDLE)
	await _test_tank_redraws()
	game.queue_free()
	await process_frame
	# Let the audio mixer release the last pickup sound.
	OS.delay_msec(80)
	await process_frame
	DirAccess.remove_absolute(path)
	print("Crystal tank upgrade, capacity, overflow, save and queue tests passed")
	quit()

func _test_tank_redraws() -> void:
	var tank = station.artwork._tank
	game._camera.pan_to(960)
	await _frames(4)
	var draws := [0, 0]
	tank.draw.connect(func(): draws[0] += 1)
	tank._glass.draw.connect(func(): draws[1] += 1)
	await _frames(4)
	assert(draws[0] == 0 and draws[1] > 0)
	game._camera.pan_to(-960)
	await _frames(2)
	var before: int = draws[1]
	var clock: float = tank._time
	await _frames(4)
	assert(draws[1] == before and tank._time > clock)
	game._camera.pan_to(960)
	await _frames(2)
	assert(draws[1] > before)
