extends ColorRect

const Hopper = preload("res://scripts/FruitHopper.gd")
var hopper: Hopper
var _column := VBoxContainer.new()
var _heading: Label
var _status: Label
var _detail: Label
var _storage: Label
var _speed: Label
var _follow := CheckButton.new()
var _priority: Label
var _fruits := {}
var _bar := ProgressBar.new()
var _done := Button.new()
var _upgrade := Button.new()
var _next: Label
var _price: Label
var _previous: Control


func setup(station: Hopper) -> void:
	hopper = station
	name = "HopperPanel"
	theme = preload("res://assets/robot_picker_theme.tres")
	process_mode = PROCESS_MODE_ALWAYS
	color = Color(0.07, 0.025, 0.01, 0.58)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	var rim := ShaderMaterial.new()
	rim.shader = preload("res://assets/workshop_frame.gdshader")
	panel.material = rim
	var frame: StyleBoxTexture = theme.get_stylebox("panel", "PopupPanel").duplicate()
	frame.content_margin_left = 85
	frame.content_margin_right = 85
	frame.content_margin_top = 65
	frame.content_margin_bottom = 66
	panel.add_theme_stylebox_override("panel", frame)
	center.add_child(panel)
	panel.add_child(_column)
	_column.custom_minimum_size.x = 606
	_column.add_theme_constant_override("separation", 14)
	_heading = _label(_column, 33, true)
	_status = _label(_column, 24, true)
	_detail = _label(_column, 19)
	_column.add_child(_bar)
	_bar.custom_minimum_size.y = 17
	_bar.show_percentage = false
	for key in ["background", "fill"]:
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(8)
		style.bg_color = Color("#704522") if key == "background" else Color("#6a933a")
		_bar.add_theme_stylebox_override(key, style)
	_storage = _label(_column, 21)
	var row := HBoxContainer.new()
	_column.add_child(row)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	for kind in Hopper.KINDS:
		var icon := TextureRect.new()
		icon.texture = Hopper.ICONS[kind]
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.custom_minimum_size = Vector2(42, 46)
		row.add_child(icon)
		_fruits[kind] = _label(row, 20, true)
		_fruits[kind].custom_minimum_size.x = 116
	_speed = _label(_column, 20)
	_follow.text = "Follow orders"
	_follow.size_flags_horizontal = SIZE_SHRINK_CENTER
	_follow.custom_minimum_size = Vector2(268, 46)
	_follow.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_follow.tooltip_text = "Send fruit needed for the current order to the barrels first."
	_follow.toggled.connect(hopper.set_follow)
	_column.add_child(_follow)
	_priority = _label(_column, 19)
	hopper.follow_changed.connect(_refresh_priority)
	_next = _label(_column, 24, true)
	_price = _label(_column, 19)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 20)
	_column.add_child(actions)
	actions.add_child(_upgrade)
	_upgrade.custom_minimum_size = Vector2(265, 48)
	_upgrade.add_theme_stylebox_override("disabled", theme.get_stylebox("normal", "Button"))
	_upgrade.add_theme_color_override("font_disabled_color", Color("#caaf92"))
	_upgrade.pressed.connect(_buy)
	actions.add_child(_done)
	_done.custom_minimum_size = Vector2(185, 48)
	_done.size_flags_horizontal = SIZE_SHRINK_CENTER
	_done.text = "Done"
	_done.pressed.connect(dismiss)
	hopper.get_node("Inspect").pressed.connect(open)


func _label(parent: Control, size_px: int, bold := false) -> Label:
	var label := Label.new()
	if bold:
		label.theme_type_variation = &"PickerTitle"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size_px)
	parent.add_child(label)
	return label


func _refresh_priority() -> void:
	_follow.set_pressed_no_signal(hopper.following)
	var names := PackedStringArray()
	for kind in hopper.priorities():
		names.append(String(kind).capitalize())
	if not hopper.following:
		_priority.text = "The hopper takes turns sending each available fruit."
	elif names.is_empty():
		_priority.text = "Orders covered. Rotating through available fruit."
	else:
		_priority.text = "Fruit priority    ·    " + "  ›  ".join(names)


func _refresh() -> void:
	_refresh_priority()
	_heading.text = "%s   ·   Level %d" % [Hopper.TITLES[hopper.level - 1], hopper.level]
	_status.text = hopper.status()
	var color := Color("#508039")
	if hopper.free_slots <= 0:
		color = Color("#ac3720")
	elif hopper.blocked:
		color = Color("#a4550d")
	_status.add_theme_color_override("font_color", color)
	_bar.get_theme_stylebox("fill").bg_color = color
	if hopper.blocked:
		_detail.text = "Waiting for a compatible barrel to open."
	elif hopper.free_slots <= 0 and hopper.stored:
		_detail.text = "Running at full speed. Rivet will resume when a slot opens."
	elif hopper.reserved > 0:
		_detail.text = "Space is reserved for fruit the crew is picking."
	else:
		_detail.text = "Fruit goes straight into the hopper when Rivet picks it."
	_bar.max_value = hopper.capacity
	_bar.value = hopper.stored
	_storage.text = (
		"%d / %d stored     ·     %d reserved     ·     %d free"
		% [hopper.stored, hopper.capacity, hopper.reserved, maxi(0, hopper.free_slots)]
	)
	for kind in Hopper.KINDS:
		_fruits[kind].text = "%ss  %d" % [String(kind).capitalize(), hopper.stock[kind]]
	_speed.text = "Transfer rate    %s fruit per second" % hopper.rate
	var index := hopper.level
	_upgrade.visible = index < Hopper.TITLES.size()
	_price.visible = _upgrade.visible
	if _upgrade.visible:
		_next.text = "Next   ·   " + Hopper.TITLES[index]
		var gold: int = hopper.get_parent().gold
		_price.text = (
			"%d slots    ·    %s fruit/sec    ·    %d gold available"
			% [hopper.capacities[index], hopper.rates[index], gold]
		)
		_upgrade.text = "Upgrade   ·   %d gold" % hopper.costs[index]
		_upgrade.disabled = gold < hopper.costs[index]
	else:
		_next.text = "Fully upgraded"


func _buy() -> void:
	if hopper.upgrade():
		_refresh()
		_done.grab_focus()


func open() -> void:
	if get_tree().paused:
		return
	_previous = get_viewport().gui_get_focus_owner()
	get_tree().paused = true
	_refresh()
	show()
	_done.grab_focus()


func dismiss() -> void:
	hide()
	get_tree().paused = false
	if is_instance_valid(_previous):
		_previous.grab_focus()


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		dismiss()
