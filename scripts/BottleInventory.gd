extends ColorRect

## A view of the same stock used by orders and saved games. The crate only
## displays a sample, so its slots never determine how many bottles we own.
const Order = preload("res://scripts/OrchardOrder.gd")

var bottle_textures := {}
var _game: Node2D
var _launcher: TextureButton
var _counter: Label
var _summary: Label
var _icons: Dictionary[StringName, TextureRect] = {}
var _counts: Dictionary[StringName, Label] = {}
var _requests: Dictionary[StringName, Label] = {}
var _details: Dictionary[StringName, Label] = {}
var _done := Button.new()
var _previous: Control


func setup(game: Node2D) -> void:
	_game = game
	name = "BottleInventory"
	theme = preload("res://assets/robot_picker_theme.tres")
	process_mode = PROCESS_MODE_ALWAYS
	color = Color(0.07, 0.025, 0.01, 0.58)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()
	_launcher = game.get_node("UI/InventoryButton")
	_counter = _launcher.get_node("Total/Count")
	_launcher.pressed.connect(open)
	_launcher.mouse_entered.connect(_highlight_launcher)
	_launcher.mouse_exited.connect(_highlight_launcher)
	_launcher.focus_entered.connect(_highlight_launcher)
	_launcher.focus_exited.connect(_highlight_launcher)
	game.bottle_crate.get_node("Inspect").pressed.connect(open)
	update_total()
	_build_panel()


func _highlight_launcher() -> void:
	var highlight := _launcher.is_hovered() or _launcher.has_focus()
	_launcher.self_modulate = Color(1.15, 1.1, 0.92) if highlight else Color.WHITE


func _build_panel() -> void:
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	var rim := ShaderMaterial.new()
	rim.shader = preload("res://assets/workshop_frame.gdshader")
	panel.material = rim
	var frame: StyleBoxTexture = theme.get_stylebox("panel", "PopupPanel").duplicate()
	frame.content_margin_left = 90
	frame.content_margin_right = 90
	frame.content_margin_top = 64
	frame.content_margin_bottom = 64
	panel.add_theme_stylebox_override("panel", frame)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 672
	column.add_theme_constant_override("separation", 16)
	panel.add_child(column)
	_label(column, 38, true).text = "Bottle inventory"
	_summary = _label(column, 23)

	# Set the bottles just inside the top edge of one continuous wooden shelf.
	var display := VBoxContainer.new()
	display.add_theme_constant_override("separation", -21)
	column.add_child(display)
	var bottles := HBoxContainer.new()
	display.add_child(bottles)
	var plank := AtlasTexture.new()
	plank.atlas = preload("res://assets/bottle_stand.png")
	plank.region = Rect2(221, 300, 1094, 174)
	var shelf := TextureRect.new()
	shelf.texture = plank
	shelf.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shelf.custom_minimum_size.y = 44
	shelf.show_behind_parent = true
	display.add_child(shelf)

	var labels := HBoxContainer.new()
	column.add_child(labels)
	for kind in Order.FRUITS:
		_icons[kind] = _bottle_icon(_game.bottle_scenes[kind])
		bottle_textures[kind] = _icons[kind].texture
		bottles.add_child(_icons[kind])
		var slot := VBoxContainer.new()
		slot.size_flags_horizontal = SIZE_EXPAND_FILL
		labels.add_child(slot)
		_label(slot, 24, true).text = String(kind).capitalize()
		_counts[kind] = _label(slot, 36, true)
		_requests[kind] = _label(slot, 18)
		_details[kind] = _label(slot, 19)

	_done.text = "Done"
	_done.custom_minimum_size = Vector2(192, 50)
	_done.size_flags_horizontal = SIZE_SHRINK_CENTER
	_done.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_done.pressed.connect(dismiss)
	_done.focus_next = ^"."
	_done.focus_previous = ^"."
	column.add_child(_done)


func _bottle_icon(scene: PackedScene) -> TextureRect:
	# Use the scene's actual sprite without running pickup logic in the menu.
	var bottle := scene.instantiate()
	var icon := TextureRect.new()
	icon.texture = bottle.get_node("Sprite2D").texture
	bottle.free()
	icon.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_horizontal = SIZE_EXPAND_FILL
	icon.custom_minimum_size.y = 194
	var shadow := TextureRect.new()
	shadow.texture = preload("res://assets/ground_shadow.tres")
	shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shadow.show_behind_parent = true
	icon.add_child(shadow)
	shadow.set_anchors_preset(PRESET_CENTER_BOTTOM)
	shadow.offset_left = -65
	shadow.offset_right = 65
	shadow.offset_top = -12
	shadow.offset_bottom = 2
	return icon


func _label(parent: Control, font_size: int, bold := false) -> Label:
	var label := Label.new()
	if bold:
		label.theme_type_variation = &"PickerTitle"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label


func update_total() -> void:
	var total := 0
	for kind in Order.FRUITS:
		total += _game.bottle_counts[kind]
	_counter.text = str(total) if total < 1000 else "999+"
	_launcher.accessibility_name = "Bottle inventory, %d in stock" % total
	if not visible:
		return
	_summary.text = "%d bottles in stock" % total
	if total == 0:
		_summary.text = "Collect a full bottle to start filling the shelf."
	elif total == 1:
		_summary.text = "1 bottle in stock"
	var special: Order = _game.workshop.special.pending
	for kind in Order.FRUITS:
		var count: int = _game.bottle_counts[kind]
		_icons[kind].modulate.a = 1.0 if count else 0.36
		_counts[kind].text = str(count)
		var needed: int = _game.bottles_requested(kind)
		var special_count := special.needs[kind] if special else 0
		var regular := needed - special_count
		_requests[kind].visible = special != null
		if special:
			_requests[kind].text = "Regular %d   ·   Special %d" % [regular, special_count]
		var detail := _details[kind]
		if needed == 0:
			detail.text = "Not requested"
			detail.add_theme_color_override("font_color", Color("#705034"))
		elif count < needed:
			detail.text = "Need %d more" % (needed - count)
			detail.add_theme_color_override("font_color", Color("#963516"))
		else:
			detail.text = "Enough for both" if regular > 0 and special_count > 0 else "Enough for order"
			detail.add_theme_color_override("font_color", Color("#31652c"))


func open() -> void:
	if get_tree().paused:
		return
	_previous = get_viewport().gui_get_focus_owner()
	get_tree().paused = true
	show()
	update_total()
	_done.grab_focus()


func dismiss() -> void:
	hide()
	get_tree().paused = false
	if is_instance_valid(_previous) and _previous.is_visible_in_tree():
		_previous.grab_focus()


func _input(event: InputEvent) -> void:
	if get_tree().paused and not visible:
		return
	var toggle: bool = event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_I
	if toggle or (visible and event.is_action_pressed("ui_cancel")):
		get_viewport().set_input_as_handled()
		if visible:
			dismiss()
		else:
			open()
