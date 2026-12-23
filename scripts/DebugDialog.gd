extends ColorRect

const PANEL_THEME := preload("res://assets/robot_picker_theme.tres")

var game
var shop: Control
var amount := LineEdit.new()
var status := Label.new()
var animals := HBoxContainer.new()
var spawn_pip: Button
var visits: Dictionary[Button, Timer] = {}

func setup(world: Node2D, controls: VBoxContainer, sapling_shop: Control) -> void:
	game = world
	shop = sapling_shop
	name = "DebugDialog"
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = PANEL_THEME
	color = Color(0.06, 0.035, 0.01, 0.52)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()

	var launcher := _button("Debug (F3)", open)
	launcher.theme = theme
	launcher.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	launcher.focus_mode = Control.FOCUS_NONE
	controls.add_child(launcher)

	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", theme.get_stylebox("panel", "PopupPanel"))
	panel.custom_minimum_size.y = 624
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 16)
	panel.add_child(column)
	var title := Label.new()
	title.text = "Orchard debug"
	title.theme_type_variation = &"PickerTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	column.add_child(row)
	amount.custom_minimum_size.x = 240
	amount.alignment = HORIZONTAL_ALIGNMENT_CENTER
	amount.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	amount.placeholder_text = "Gold balance"
	var field := StyleBoxFlat.new()
	field.bg_color = Color("#fff4d7")
	field.border_color = Color("#aa713b")
	field.set_border_width_all(2)
	field.set_corner_radius_all(7)
	amount.add_theme_stylebox_override("normal", field)
	amount.add_theme_stylebox_override("focus", theme.get_stylebox("focus", "Button"))
	amount.add_theme_color_override("font_color", Color("#512d17"))
	amount.add_theme_color_override("caret_color", Color("#512d17"))
	amount.add_theme_color_override("selection_color", Color("#985325"))
	amount.text_submitted.connect(_set_gold)
	row.add_child(amount)
	var apply := _button("Set gold", func(): _set_gold(amount.text))
	apply.icon = preload("res://assets/gold_coin.svg")
	apply.expand_icon = true
	apply.add_theme_constant_override("icon_max_width", 28)
	row.add_child(apply)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(status)

	column.add_child(HSeparator.new())
	spawn_pip = _button("Spawn second Pip", _spawn_pip)
	spawn_pip.custom_minimum_size.x = 272
	spawn_pip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	spawn_pip.add_theme_stylebox_override("disabled", theme.get_stylebox("normal", "Button"))
	spawn_pip.add_theme_color_override("font_disabled_color", theme.get_color("font_color", "Button"))
	spawn_pip.tooltip_text = "Add a second hummingbird for this session"
	column.add_child(spawn_pip)
	column.add_child(HSeparator.new())
	var prompt := Label.new()
	prompt.text = "Choose an animal to visit now"
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(prompt)
	animals.add_theme_constant_override("separation", 12)
	column.add_child(animals)
	var close := _button("Close", dismiss)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(close)

func _button(caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(152, 48)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(action)
	return button

func add_animal(caption: String, icon: Texture2D, timer: Timer, visit: Callable) -> void:
	var button := _button(caption, _trigger.bind(timer, visit))
	button.custom_minimum_size.y = 120
	# Reserve the same space above each caption for the different sprite shapes.
	for state in ["normal", "hover", "pressed", "disabled"]:
		var style := theme.get_stylebox("hover" if state == "hover" else "normal", "Button").duplicate()
		style.content_margin_top = 74
		button.add_theme_stylebox_override(state, style)
	var portrait := TextureRect.new()
	portrait.texture = icon
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.position = Vector2(12, 6)
	portrait.size = Vector2(128, 72)
	button.add_child(portrait)
	animals.add_child(button)
	visits[button] = timer

func open() -> void:
	if get_tree().paused or shop.visible:
		return
	get_tree().paused = true
	amount.text = str(game.gold)
	status.text = "Current balance is %d gold" % game.gold
	spawn_pip.disabled = game.pip.has_node("Pip2")
	spawn_pip.text = "Second Pip active" if spawn_pip.disabled else "Spawn second Pip"
	spawn_pip.modulate.a = 0.65 if spawn_pip.disabled else 1.0
	for button in visits:
		# One-shot visit timers are stopped until the animal leaves.
		button.disabled = visits[button].is_stopped()
		button.modulate.a = 0.65 if button.disabled else 1.0
		button.tooltip_text = "Already visiting" if button.disabled else ""
	show()
	amount.grab_focus()
	amount.select_all()

func dismiss() -> void:
	hide()
	get_tree().paused = false

func _spawn_pip() -> void:
	if game.pip.has_node("Pip2"):
		return
	var second := preload("res://scenes/Pip.tscn").instantiate()
	second.name = "Pip2"
	# Stack the two rests on the existing post.
	second.position.y = -145.0
	game.pip.add_child(second)
	second.join_team(game.pip)
	dismiss()
	game.show_orchard()

func _set_gold(text: String) -> void:
	var value := text.strip_edges()
	if not value.is_valid_int() or value.to_int() < 0:
		status.text = "Enter a whole number of 0 or more"
		return
	game.gold = value.to_int()
	amount.text = str(game.gold)
	status.text = "Balance set to %d gold" % game.gold

func _trigger(timer: Timer, visit: Callable) -> void:
	if timer.is_stopped():
		return
	timer.stop()
	dismiss()
	game.show_orchard()
	visit.call()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		if visible:
			dismiss()
		else:
			open()
		get_viewport().set_input_as_handled()
	elif visible and event.is_action_pressed("ui_cancel"):
		dismiss()
		get_viewport().set_input_as_handled()
