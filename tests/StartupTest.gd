extends SceneTree

## godot --headless --fixed-fps 60 --path . --script tests/StartupTest.gd
const Menu = preload("res://scenes/MainMenu.tscn")
const Progress = preload("res://scripts/assembly/WorkshopProgress.gd")
var path: String

func _initialize() -> void:
	_run.call_deferred()

func _menu():
	paused = false
	var menu = Menu.instantiate()
	menu.save_path = path
	change_scene_to_node(menu)
	await scene_changed
	return menu

func _run() -> void:
	var temp := FileAccess.create_temp(FileAccess.WRITE, "orchard-start", "cfg", true)
	path = temp.get_path_absolute()
	temp.close()
	var ok := await _exercise()
	if current_scene:
		current_scene.queue_free()
	await process_frame
	# The fixed-step scene can finish before the audio thread releases the grove loop.
	OS.delay_msec(100)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	if ok:
		print("Menu navigation, save protection, fresh game and resume passed")
	quit(0 if ok else 1)

func _exercise() -> bool:
	assert(not Progress.can_continue(path))
	var old := ConfigFile.new()
	old.set_value("workshop","version",2)
	old.set_value("workshop","built",{"kettle":1})
	assert(old.save(path) == OK and Progress.can_continue(path))
	DirAccess.remove_absolute(path)
	var menu = await _menu()
	assert(menu.resume.disabled)
	menu.settings.pressed.emit()
	assert(menu.options.visible and menu.options.cancel.has_focus())
	menu.options.cancel.pressed.emit()
	assert(not menu.options.visible and menu.settings.has_focus())
	for i in 495:
		await process_frame
	assert(not FileAccess.file_exists(path))
	menu.fresh.pressed.emit()
	menu.fresh.pressed.emit()
	await scene_changed
	assert(current_scene.fresh_start)
	current_scene.gold = 137
	assert(current_scene.workshop.save())
	assert(Progress.can_continue(path))
	menu = await _menu()
	assert(not menu.resume.disabled)
	var original := FileAccess.get_sha256(path)
	menu.fresh.pressed.emit()
	assert(menu.confirm.visible and menu.confirm.cancel.has_focus())
	menu.confirm.cancel.pressed.emit()
	assert(menu.fresh.has_focus() and original == FileAccess.get_sha256(path))
	menu.resume.pressed.emit()
	await scene_changed
	assert(current_scene.gold == 137)
	menu = await _menu()
	menu.fresh.pressed.emit()
	menu.confirm.confirmed.emit()
	await scene_changed
	assert(current_scene.gold == 0)
	await process_frame
	return Progress.can_continue(path)
