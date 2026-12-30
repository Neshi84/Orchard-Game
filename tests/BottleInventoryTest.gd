extends SceneTree

const GAME = preload("res://scenes/Game.tscn")
var game


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var temp := FileAccess.create_temp(FileAccess.WRITE, "bottle-inventory", "cfg", true)
	var path := temp.get_path_absolute()
	temp.close()
	game = GAME.instantiate()
	game.workshop.path = ""
	root.add_child(game)
	await process_frame
	var passed: bool = await _test(path)
	paused = false
	if is_instance_valid(game):
		game.queue_free()
	await process_frame
	OS.delay_msec(100)
	DirAccess.remove_absolute(path)
	if passed:
		print("Bottle inventory, focus, shipping and saved surplus passed")
	quit(0 if passed else 1)


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event, true)


func _click(control: Control) -> void:
	_click_at(control.get_global_transform_with_canvas() * (control.size / 2.0))


func _click_at(point: Vector2) -> void:
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = point
		root.push_input(click, true)


func _test(path: String) -> bool:
	var panel = game.inventory_panel
	var button = game.get_node("UI/InventoryButton")
	var total = button.get_node("Total/Count")
	_key(KEY_I)
	assert(paused and game.order_picker.visible and not panel.visible)
	game.order_picker.cards[0].action.pressed.emit()
	var kind: StringName = game.current_order.needs.keys()[0]
	var requested: int = game.current_order.quantity
	_click(button)
	assert(paused and panel.visible and panel._done.has_focus())
	assert(total.text == "0" and panel._counts[kind].text == "0")
	assert(panel._details[kind].text == "Need %d more" % requested)
	_click(game.hopper.get_node("Inspect"))
	assert(not game.hopper_panel.visible and panel.visible)
	_key(KEY_ESCAPE)
	assert(not paused and not panel.visible and not game.get_node("UI/PauseMenu").visible)
	assert(button.has_focus())

	# Collect more than the visible slots, including varieties outside the order.
	for fruit in OrchardOrder.FRUITS:
		game.still.bottle_collected.emit(fruit)
	for i in requested:
		game.still.bottle_collected.emit(kind)
	assert(total.text == str(requested + 3))
	_click(game.bottle_crate.get_node("Inspect"))
	assert(paused and panel.visible)
	assert(panel._counts[kind].text == str(requested + 1))
	assert(panel._details[kind].text == "Enough for order")
	_key(KEY_I)
	assert(not paused and not panel.visible)
	game.order_scroll.action.pressed.emit()
	assert(game.order_picker.visible and total.text == "3")
	game.order_picker.cards[0].action.pressed.emit()
	game.workshop.path = path
	assert(game.workshop.save())
	game.queue_free()
	await process_frame

	game = GAME.instantiate()
	game.workshop.path = path
	root.add_child(game)
	await process_frame
	assert(game.get_node("UI/InventoryButton/Total/Count").text == "3")
	_key(KEY_I)
	panel = game.inventory_panel
	assert(paused and panel.visible)
	for fruit in OrchardOrder.FRUITS:
		assert(panel._counts[fruit].text == "1")
	_click(panel._done)
	assert(not panel.visible and not paused)

	# A recovered drop in front of the crate must receive the click first.
	var at: Vector2 = game.bottle_crate.global_position + Vector2(-48, 12)
	game.OrchardSave._restore_drop(game, {"kind": &"plum", "at": at})
	await physics_frame
	_click_at(game.get_canvas_transform() * at)
	for i in 3:
		await physics_frame
	assert(game.bottle_counts.plum == 2 and not panel.visible)
	_click(game.bottle_crate.get_node("Inspect"))
	assert(panel.visible and panel._counts.plum.text == "2")
	_key(KEY_ESCAPE)
	return true
