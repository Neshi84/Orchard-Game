extends ColorRect

const Crew = preload("res://scripts/OrchardCrew.gd")
const Art = preload("res://scripts/assembly/PartArt.gd")

var crew: Crew
var selected: Node2D
var _name := Label.new()
var _status := Label.new()
var _face := Control.new()
var _head := preload("res://scripts/robots/RivetHead.gd").new()
var _modes: Array[Button] = []
var _areas: Array[Button] = []
var _follow := CheckButton.new()
var _column := VBoxContainer.new()

func setup(assignments: Crew, controls: VBoxContainer) -> void:
	crew = assignments
	name = "CrewPanel"
	theme = preload("res://assets/robot_picker_theme.tres")
	process_mode = PROCESS_MODE_ALWAYS
	color = Color(0.07, 0.025, 0.01, 0.63)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()
	var launcher := _button(controls, "Manage crew", open, 234)
	launcher.theme = theme
	launcher.size_flags_horizontal = SIZE_SHRINK_BEGIN
	launcher.icon = Art.gear()
	launcher.add_theme_constant_override("icon_max_width", 35)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	var frame := theme.get_stylebox("panel", "PopupPanel").duplicate() as StyleBoxTexture
	frame.content_margin_top = 62
	frame.content_margin_bottom = 66
	frame.content_margin_left = 84
	frame.content_margin_right = 84
	panel.add_theme_stylebox_override("panel", frame)
	center.add_child(panel)
	panel.add_child(_column)
	_column.add_theme_constant_override("separation", 14)
	_title("Orchard crew", 36)
	_follow.text = "Follow order with all unpinned helpers"
	_follow.size_flags_horizontal = SIZE_SHRINK_CENTER
	_follow.toggled.connect(_all)
	_column.add_child(_follow)
	var row := _row()
	_button(row, "‹   Prev", _cycle.bind(-1), 122)
	row.add_child(_face)
	_face.custom_minimum_size = Vector2(145, 108)
	_head.position = Vector2(72, 60)
	_head.scale = Vector2.ONE * 1.08
	_face.add_child(_head)
	var card := VBoxContainer.new()
	card.alignment = BoxContainer.ALIGNMENT_CENTER
	card.custom_minimum_size.x = 340
	row.add_child(card)
	_name.theme_type_variation = &"PickerTitle"
	card.add_child(_name)
	card.add_child(_status)
	_button(row, "Next   ›", _cycle.bind(1), 122)
	_title("Assignment", 24)
	var options := _row()
	for i in Crew.MODES.size():
		var button := _button(options, Crew.MODES[i], _change.bind(i, false), 162 if i < Crew.APPLE else 142)
		if i >= Crew.APPLE:
			button.icon = Crew.ICONS[Crew.FRUITS[i - Crew.APPLE]]
		_modes.append(button)
	_title("Work area", 24)
	var zones := _row()
	for i in Crew.AREAS.size():
		_areas.append(_button(zones, Crew.AREAS[i], _change.bind(i, true), 188))
	_title("Picking a fruit pins this helper. The team switch keeps pins and work areas.", 18)
	var actions := _row()
	_button(actions, "Find robot", _locate, 184)
	_button(actions, "Customize", _customize, 184)
	_button(actions, "Done", dismiss, 184)

func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	_column.add_child(row)
	return row

func _title(caption: String, px: int) -> void:
	var label := Label.new()
	label.theme_type_variation = &"PickerTitle"
	label.text = caption
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", px)
	_column.add_child(label)

func _button(parent: Control, caption: String, action: Callable, width: int) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(width, 52)
	button.size_flags_vertical = SIZE_SHRINK_CENTER
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.focus_mode = FOCUS_NONE
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 28)
	button.add_theme_font_size_override("font_size", 20)
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func open(robot: Node2D = null) -> void:
	if get_tree().paused:
		return
	selected = robot if robot else crew.game._helpers[0]
	get_tree().paused = true
	_refresh()
	show()

func _cycle(step: int) -> void:
	var robots: Array = crew.game._helpers
	selected = robots[posmod(robots.find(selected) + step, robots.size())]
	_refresh()

func _change(index: int, zone: bool) -> void:
	var job := crew.job(selected)
	crew.assign(selected, job.mode if zone else index, index if zone else job.area)
	_refresh()

func _all(enabled: bool) -> void:
	crew.set_follow(enabled)
	crew.game.order_scroll.follow.set_pressed_no_signal(enabled)
	_refresh()

func _process(delta: float) -> void:
	if visible:
		_head.animate(delta, Vector2.RIGHT, 1.0, false, false)

func _refresh() -> void:
	var job := crew.job(selected)
	_name.text = crew.gear.display_name(selected)
	_name.tooltip_text = selected.get_meta("crew_id")
	var data := crew.gear.profile(selected)
	_head.skin_id = data.skin
	_head.style = data.head if data.skin == crew.gear.ORIGINAL else _head.DEFAULT
	_head.phase = selected.artwork.head.phase
	_head.queue_redraw()
	_status.text = "%s\n%s" % [crew.gear.tool_name(selected), selected.get_node("TaskBadge/Status").text]
	_follow.set_pressed_no_signal(crew.following)
	_highlight(_modes, job.mode)
	_highlight(_areas, job.area)

func _highlight(buttons: Array[Button], index: int) -> void:
	for i in buttons.size():
		var button := buttons[i]
		for variant in ["normal", "hover", "pressed"]:
			var style := theme.get_stylebox(variant, "Button").duplicate() as StyleBoxFlat
			if i == index:
				style.bg_color = Color("#39612d")
				style.border_color = Color("#ffbd41")
				style.set_border_width_all(3)
			button.add_theme_stylebox_override(variant, style)

func _customize() -> void:
	hide()
	crew.game.bench.customize(selected)

func _locate() -> void:
	dismiss()
	crew.game._camera.pan_to(selected.global_position.x)

func dismiss() -> void:
	hide()
	get_tree().paused = false

func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		dismiss()
