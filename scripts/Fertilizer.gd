extends Control

const BAG = preload("res://assets/fertilizer.png")
const TreeScript = preload("res://scripts/Tree.gd")
var inventory := 0
var _trees: Array
var _sty: Node2D
var _camera: Camera2D
var _launcher := Button.new()
var _cancel := Button.new()
var _selecting := false
var _boosted: Array[Node2D] = []
var _badge := StyleBoxFlat.new()

func setup(controls: VBoxContainer, sty: Node2D, trees: Array, camera: Camera2D) -> void:
	name = "Fertilizer"
	theme = preload("res://assets/robot_picker_theme.tres")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_trees = trees
	_sty = sty
	_camera = camera
	_sty.collected.connect(_collect)
	_sty.bag_ready.connect(_refresh)
	_badge.set_corner_radius_all(15)
	_badge.set_border_width_all(3)
	_badge.border_color = Color("#ffcc64")
	_badge.bg_color = Color("#244523")
	for button in [_launcher, _cancel]:
		button.theme = theme
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_launcher.icon = BAG
	_launcher.expand_icon = true
	_launcher.add_theme_constant_override("icon_max_width", 38)
	_launcher.custom_minimum_size = Vector2(234, 52)
	_launcher.pressed.connect(_use_or_find)
	controls.add_child(_launcher)
	_cancel.text = "Cancel"
	_cancel.position = Vector2(887, 132)
	_cancel.custom_minimum_size = Vector2(146, 44)
	_cancel.pressed.connect(_finish)
	add_child(_cancel)
	_refresh()

func _collect(amount: int) -> void:
	add_bags(amount)
	_use_or_find()

func add_bags(amount: int) -> void:
	inventory += amount
	_refresh()

func _refresh() -> void:
	_launcher.visible = not _selecting and (inventory > 0 or _sty.waiting > 0)
	_launcher.text = "Fertilizer × %d" % inventory if inventory else "Find fertilizer"
	_launcher.tooltip_text = "Double fruit production for %d seconds" % TreeScript.BOOST_SECONDS if inventory else "Pick up the bag at the pigsty"
	_cancel.visible = _selecting
	mouse_filter = MOUSE_FILTER_STOP if _selecting else MOUSE_FILTER_IGNORE
	set_process(_selecting or not _boosted.is_empty())
	queue_redraw()

func _use_or_find() -> void:
	if inventory == 0:
		_camera.pan_to(_sty.global_position.x)
		return
	_selecting = true
	# Make sure there's a tree to choose even when the pigsty is far away.
	var visible_target := false
	for tree in _trees:
		if _available(tree) and absf(_center(tree).x - size.x * 0.5) < size.x * 0.43:
			visible_target = true
			break
	if not visible_target:
		for tree in _trees:
			if _available(tree):
				_camera.pan_to(tree.global_position.x)
				break
	_refresh()

func _available(tree: Node2D) -> bool:
	return tree.sapling_kind == &"" and tree.fertilizer_left <= 0.0

func _center(tree: Node2D) -> Vector2:
	return tree.get_global_transform_with_canvas().origin

func _target(point: Vector2) -> Node2D:
	var closest: Node2D
	var best := 130.0
	for tree in _trees:
		var offset := point - _center(tree)
		if absf(offset.x) < best and offset.y > -238 and offset.y < 180:
			closest = tree
			best = absf(offset.x)
	return closest

func _gui_input(event: InputEvent) -> void:
	if _selecting and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		var tree := _target(event.position)
		if tree and inventory > 0 and tree.fertilize():
			inventory -= 1
			_boosted.append(tree)
			_finish()

func _input(event: InputEvent) -> void:
	if _selecting and (event.is_action_pressed("ui_cancel") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT)):
		get_viewport().set_input_as_handled()
		_finish()

func _finish() -> void:
	_selecting = false
	_refresh()

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		hide()
	elif what == NOTIFICATION_UNPAUSED:
		show()

func _process(_delta: float) -> void:
	for i in range(_boosted.size()-1, -1, -1):
		if not is_instance_valid(_boosted[i]) or _boosted[i].fertilizer_left <= 0.0:
			_boosted.remove_at(i)
			_refresh()
	queue_redraw()

func _draw() -> void:
	var font := theme.get_font("font", "Button")
	var hover := _target(get_local_mouse_position()) if _selecting else null
	if _selecting:
		var hint := "Choose a tree  •  2× fruit production for %ds" % TreeScript.BOOST_SECONDS
		if hover and not _available(hover):
			hint = "Already fertilized" if hover.fertilizer_left > 0 else "This sapling needs to grow first"
		draw_style_box(_badge, Rect2(655, 38, 610, 84))
		draw_string(font, Vector2(655, 73), hint, HORIZONTAL_ALIGNMENT_CENTER, 610, 22, Color("#fff1c3"))
		draw_string(font, Vector2(655, 103), "A / D or middle drag to pan", HORIZONTAL_ALIGNMENT_CENTER, 610, 17, Color("#d0eda2"))
	for tree in _trees:
		var position_on_screen := _center(tree) + Vector2(0, -211)
		if tree.fertilizer_left > 0.0:
			_draw_badge(font, position_on_screen, "2×  %ds" % ceili(tree.fertilizer_left))
		elif _selecting and _available(tree):
			_draw_badge(font, position_on_screen, "Apply")
			if tree == hover:
				draw_arc(_center(tree) - Vector2(0, 64), 150, 0, TAU, 72, Color("#e4ff74"), 4, true)

func _draw_badge(font: Font, center: Vector2, caption: String) -> void:
	draw_style_box(_badge, Rect2(center - Vector2(65, 22), Vector2(130, 44)))
	draw_texture_rect(BAG, Rect2(center - Vector2(57, 18), Vector2(36, 36)), false)
	draw_string(font, center + Vector2(-22, 7), caption, HORIZONTAL_ALIGNMENT_CENTER, 80, 18, Color("#fff4c9"))
