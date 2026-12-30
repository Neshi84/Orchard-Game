extends SceneTree

const MENU := preload("res://scenes/MainMenu.tscn")
const GAME := preload("res://scenes/Game.tscn")
var heard: Array[StringName] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var prefs := FileAccess.create_temp(FileAccess.WRITE, "orchard-levels", "cfg", true)
	var path := prefs.get_path_absolute()
	prefs.close()
	var menu = MENU.instantiate()
	menu.save_path = path + ".orchard"
	root.add_child(menu)
	assert(menu.feedback.path.is_empty())
	menu.feedback.path = path
	menu.settings.pressed.emit()
	var dialog = menu.options
	assert(dialog.sliders.size() == 5)
	dialog.sliders.Robots.value = 37
	dialog.sliders.Robots.drag_ended.emit(true)
	assert(menu.feedback._players[1].bus == &"Robots" and menu.feedback._players[1].playing)
	dialog.sliders.Machinery.value = 0
	dialog.mute.button_pressed = true
	dialog.cancel.pressed.emit()
	assert(not FileAccess.file_exists(menu.save_path))
	menu.queue_free()
	await process_frame

	var game = GAME.instantiate()
	game.workshop.path = ""
	root.add_child(game)
	game.order_picker._choose(game.order_picker.cards[0])
	var feedback = game.feedback
	assert(feedback.path.is_empty())
	feedback.path = path
	feedback.load_levels()
	assert(feedback.muted and AudioServer.is_bus_mute(0))
	assert(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Machinery")))
	assert(is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"Robots"))), 0.37))
	var pause = game.get_node("UI/PauseMenu")
	pause._set_open(true)
	pause.sound_button.pressed.emit()
	assert(paused and pause.options.visible and pause.options.sliders.Robots.value == 37)
	pause.options._reset()
	assert(not feedback.muted and not AudioServer.is_bus_mute(0))
	assert(not AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Machinery")))
	var escape := InputEventAction.new()
	escape.action = &"ui_cancel"
	escape.pressed = true
	root.push_input(escape, true)
	assert(paused and not pause.options.visible and pause.sound_button.has_focus())
	pause.resume_button.pressed.emit()
	assert(not paused)
	feedback.load_levels()
	assert(not feedback.muted and feedback.levels.Robots == 100)
	feedback.path = ""
	DirAccess.remove_absolute(path)
	await process_frame
	feedback.started.connect(func(cue): heard.append(cue))
	game.request_save()
	await process_frame
	assert(heard.is_empty())
	assert(not game._purchase_upgrade(5))
	feedback.play(&"press")
	await process_frame
	assert(heard == [&"blocked"])
	game.gold = 6
	assert(game._purchase_upgrade(5))
	await process_frame
	assert(heard.back() == &"buy")
	var order = game.workshop.special
	for i in order.threshold:
		order.regular_shipped()
	game._show_special()
	for kind in order.pending.needs:
		game.bottle_counts[kind] = order.pending.needs[kind]
	game._ship_special()
	game.bench._choose_buttons.rivet.pressed.emit()
	await process_frame
	assert(heard.back() == &"reward")
	game.bench.dismiss()
	await _check_motion(game)
	game.queue_free()
	await process_frame
	OS.delay_msec(100)
	print("Sound preferences, pause, UI priority, rewards, robot voices and resumed filling passed")
	quit()


func _check_motion(game) -> void:
	var robot = game.robot_helper
	var mix = game.audio
	game._camera.pan_to(960)
	robot.position.x = 740
	mix.started.connect(
		func(cue, voice):
			heard.append(cue)
			if cue == &"roll":
				assert(voice.pitch_scale > 1.2)
			voice.stop.call_deferred()
	)
	for row in [["original", &"tracks"], ["racer", &"roll"], ["mossy", &"creak"], ["bee", &"bee"]]:
		robot.configure(["tracks"], Color.TRANSPARENT, robot.Gear.Head.DEFAULT, row[0])
		if row[0] == "bee":
			robot.airborne.emit()
		else:
			robot.travelling.emit()
		assert(heard.back() == row[1])
		await create_timer(0.37).timeout
	var saved: Dictionary = game.still.snapshot()
	saved.batches = [{"slot": 0, "kind": &"apple", "amount": 1, "left": -1.0}]
	saved.queue = [0]
	saved.elapsed = 0.36
	game.still.restore(saved)
	assert(heard.back() == &"fill" and &"start" not in heard)
	await create_timer(0.32).timeout
	assert(not game.still.bottler.stream.visible)
	assert(game.still.state == game.still.State.WAITING_FOR_PICKUP)
